import Foundation

/// Everything that can sit on Barkley's bar, in the order you choose in Settings. Items before
/// the gap sit on the left; the gap pushes the rest to the right.
enum BarItem: String, CaseIterable, Identifiable {
    case escape, barkley, meeting, app, gap
    case music, focus, doNotDisturb, git, checks, docker, servers, clipboard, emoji
    case cpu, battery, clock, controls

    var id: String { rawValue }

    var title: String {
        switch self {
        case .escape: return "Esc key"
        case .barkley: return "Barkley and Claude Code"
        case .meeting: return "Next meeting (asks for Calendar access)"
        case .app: return "The app you're using"
        case .gap: return "Gap: items below sit on the right"
        case .music: return "Now playing in Music and Spotify"
        case .focus: return "Focus timer"
        case .doNotDisturb: return "Do Not Disturb (needs a Shortcut)"
        case .git: return "Git branch and changed files"
        case .checks: return "Pull request checks (uses gh)"
        case .docker: return "Docker containers"
        case .servers: return "Local servers"
        case .clipboard: return "Clipboard history"
        case .emoji: return "Emoji"
        case .cpu: return "CPU"
        case .battery: return "Battery"
        case .clock: return "Time"
        case .controls: return "Brightness and volume (replaces the Control Strip)"
        }
    }

    var symbol: String {
        switch self {
        case .escape: return "escape"
        case .barkley: return "face.smiling"
        case .meeting: return "calendar"
        case .app: return "app"
        case .gap: return "arrow.left.and.right"
        case .music: return "music.note"
        case .focus: return "timer"
        case .doNotDisturb: return "moon"
        case .git: return "arrow.triangle.branch"
        case .checks: return "checkmark.circle"
        case .docker: return "shippingbox"
        case .servers: return "network"
        case .clipboard: return "doc.on.clipboard"
        case .emoji: return "face.smiling"
        case .cpu: return "cpu"
        case .battery: return "battery.75"
        case .clock: return "clock"
        case .controls: return "speaker.wave.2"
        }
    }

    /// The setting that turns it on or off; Barkley and the gap are always there.
    var settingsKey: String? {
        switch self {
        case .escape: return "showEscape"
        case .barkley, .gap: return nil
        case .meeting: return "showMeeting"
        case .app: return "showApp"
        case .music: return "showNowPlaying"
        case .focus: return "showFocus"
        case .doNotDisturb: return "showDoNotDisturb"
        case .git: return "showGit"
        case .checks: return "showCI"
        case .docker: return "showDocker"
        case .servers: return "showServers"
        case .clipboard: return "showClipboard"
        case .emoji: return "showEmoji"
        case .cpu: return "showCPU"
        case .battery: return "showBattery"
        case .clock: return "showClock"
        case .controls: return "coverControlStrip"
        }
    }

    /// Reads the saved order, keeping anything new in its default place.
    static func order(from saved: String) -> [BarItem] {
        var order: [BarItem] = []
        for name in saved.split(separator: ",") {
            if let item = BarItem(rawValue: String(name)), !order.contains(item) { order.append(item) }
        }
        for (index, item) in allCases.enumerated() where !order.contains(item) {
            // After whatever came before it by default, or at the start.
            let before = allCases[..<index].last { order.contains($0) }
            let position = before.flatMap { order.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
            order.insert(item, at: position)
        }
        return order
    }

    static func save(_ order: [BarItem]) -> String {
        order.map(\.rawValue).joined(separator: ",")
    }
}
