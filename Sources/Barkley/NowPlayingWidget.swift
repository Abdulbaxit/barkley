import AppKit

/// What's playing in Music or Spotify, with its artwork. Tap for controls and a slider to skip
/// through the song. macOS stopped sharing other apps' "now playing" info in 15.4, so this asks
/// the two apps directly with AppleScript (macOS asks you once for each, under Automation). It
/// only asks while one of them is open, so it never launches them.
final class NowPlayingWidget: NSObject {
    enum Player: String, CaseIterable {
        case spotify = "com.spotify.client"
        case music = "com.apple.Music"
    }

    struct Track: Equatable {
        let player: Player
        let title: String
        let artist: String
        let duration: Double
        var position: Double
        let isPlaying: Bool
        let artworkURL: String?
    }

    let button = NSButton()
    var onChange: (() -> Void)?
    /// Shows these views in a second bar; the bar controller adds a back button.
    var present: (([NSView]) -> Void)?
    private(set) var track: Track?
    private var artworkKey: String?
    private var timer: Timer?
    private var busy = false

    private weak var slider: NSSlider?
    private weak var timeLabel: NSTextField?
    private weak var playButton: NSButton?

    override init() {
        super.init()
        button.imagePosition = .imageLeading
        button.target = self
        button.action = #selector(tapped)
        button.toolTip = "Now playing"
    }

    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
        timer?.tolerance = 0.5
        refresh()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        show(nil)
    }

    // MARK: Reading

    private func refresh() {
        let running = Player.allCases.filter { !NSRunningApplication.runningApplications(withBundleIdentifier: $0.rawValue).isEmpty }
        guard timer != nil, !running.isEmpty else { return show(nil) }
        guard !busy else { return }
        busy = true
        DispatchQueue.global(qos: .utility).async {
            // Whichever is playing; otherwise the first with a paused song.
            let tracks = running.compactMap(Self.read)
            let track = tracks.first(where: \.isPlaying) ?? tracks.first
            DispatchQueue.main.async {
                self.busy = false
                self.show(track)
            }
        }
    }

    private static func read(_ player: Player) -> Track? {
        let duration = player == .spotify ? "((duration of t) / 1000)" : "(duration of t)"
        let artwork = player == .spotify ? " & \"\\n\" & (artwork url of t)" : ""
        let source = """
        tell application id "\(player.rawValue)"
            if player state is stopped then return "stopped"
            set t to current track
            return (player state as string) & "\\n" & (name of t) & "\\n" & (artist of t) & "\\n" & \(duration) & "\\n" & (player position)\(artwork)
        end tell
        """
        guard let result = Shell.run("/usr/bin/osascript", ["-e", source], timeout: 4), result.status == 0 else { return nil }
        let lines = result.output.components(separatedBy: "\n")
        guard lines.count >= 5 else { return nil }
        func number(_ text: String) -> Double { Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) ?? 0 }
        return Track(
            player: player, title: lines[1], artist: lines[2], duration: number(lines[3]), position: number(lines[4]),
            isPlaying: lines[0] == "playing", artworkURL: lines.count > 5 ? lines[5].trimmingCharacters(in: .whitespacesAndNewlines) : nil
        )
    }

    private func show(_ track: Track?) {
        let changedSong = track?.title != self.track?.title || track?.player != self.track?.player
        let changedPlaying = track?.isPlaying != self.track?.isPlaying
        let wasShown = self.track != nil
        self.track = track
        if let track {
            let label = track.artist.isEmpty ? track.title : "\(track.title) – \(track.artist)"
            button.title = label.count > 20 ? String(label.prefix(19)) + "…" : label
            if changedSong { loadArtwork(for: track) }
            updateControls()
        }
        if (track != nil) != wasShown || changedSong || changedPlaying { onChange?() }
    }

    private func loadArtwork(for track: Track) {
        let key = track.player.rawValue + track.title
        artworkKey = key
        button.image = icon(for: track.player)
        DispatchQueue.global(qos: .utility).async {
            let data: Data?
            if track.player == .spotify, let link = track.artworkURL, let url = URL(string: link), url.scheme == "https" {
                data = try? Data(contentsOf: url)
            } else if track.player == .music {
                data = Self.musicArtwork()
            } else {
                data = nil
            }
            guard let data, let image = NSImage(data: data) else { return }
            DispatchQueue.main.async {
                guard self.artworkKey == key else { return }
                self.button.image = Self.rounded(image, size: 22)
            }
        }
    }

    /// Music hands artwork back as raw data, which osascript prints as hex: «data PNGf89504E…».
    private static func musicArtwork() -> Data? {
        let source = "tell application id \"com.apple.Music\" to return raw data of artwork 1 of current track"
        guard let result = Shell.run("/usr/bin/osascript", ["-e", source], timeout: 5), result.status == 0,
              let start = result.output.range(of: "«data "), result.output.count > 12 else { return nil }
        let hex = result.output[start.upperBound...].dropFirst(4).prefix { $0.isHexDigit }
        var data = Data(capacity: hex.count / 2)
        var index = hex.startIndex
        while index < hex.endIndex, let next = hex.index(index, offsetBy: 2, limitedBy: hex.endIndex) {
            guard let byte = UInt8(hex[index..<next], radix: 16) else { return nil }
            data.append(byte)
            index = next
        }
        return data.isEmpty ? nil : data
    }

    private func icon(for player: Player) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: player.rawValue) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 22, height: 22)
        return icon
    }

    private static func rounded(_ image: NSImage, size: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4).addClip()
            image.draw(in: rect)
            return true
        }
    }

    // MARK: Controls

    @objc private func tapped() {
        guard track != nil else { return }
        Haptics.shared.tap()
        let previous = symbolButton("backward.fill", #selector(previousTapped))
        let play = symbolButton("playpause.fill", #selector(playTapped))
        let next = symbolButton("forward.fill", #selector(nextTapped))
        let slider = NSSlider(value: 0, minValue: 0, maxValue: 1, target: self, action: #selector(seek(_:)))
        slider.isContinuous = false
        slider.translatesAutoresizingMaskIntoConstraints = false
        slider.widthAnchor.constraint(equalToConstant: 300).isActive = true
        let time = NSTextField(labelWithString: "")
        time.font = .monospacedDigitSystemFont(ofSize: 14, weight: .regular)
        time.textColor = .secondaryLabelColor
        self.slider = slider
        timeLabel = time
        playButton = play
        updateControls()
        present?([previous, play, next, slider, time])
    }

    private func updateControls() {
        guard let track else { return }
        if let slider, slider.window == nil || !isTracking(slider) {
            slider.maxValue = max(1, track.duration)
            slider.doubleValue = track.position
        }
        timeLabel?.stringValue = Self.clock(track.position) + " / " + Self.clock(track.duration)
        playButton?.image = NSImage(systemSymbolName: track.isPlaying ? "pause.fill" : "play.fill", accessibilityDescription: "Play or pause")
    }

    private func isTracking(_ slider: NSSlider) -> Bool { slider.cell?.isHighlighted ?? false }

    @objc private func previousTapped() { command("previous track") }
    @objc private func playTapped() { command("playpause") }
    @objc private func nextTapped() { command("next track") }

    @objc private func seek(_ sender: NSSlider) {
        command("set player position to \(Int(sender.doubleValue))")
    }

    private func command(_ verb: String) {
        guard let player = track?.player else { return }
        Haptics.shared.tap()
        DispatchQueue.global(qos: .userInitiated).async {
            _ = Shell.run("/usr/bin/osascript", ["-e", "tell application id \"\(player.rawValue)\" to \(verb)"], timeout: 4)
            DispatchQueue.main.async { self.refresh() }
        }
    }

    private func symbolButton(_ symbol: String, _ action: Selector) -> NSButton {
        let button = NSButton(title: "", target: self, action: action)
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        button.imagePosition = .imageOnly
        return button
    }

    private static func clock(_ seconds: Double) -> String {
        let total = max(0, Int(seconds))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
