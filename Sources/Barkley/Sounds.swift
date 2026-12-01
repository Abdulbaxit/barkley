import AppKit

/// Short sounds for taps and for what Claude Code does, chosen in Settings from Barkley's own
/// interface sounds, macOS's sound effects and any you add to ~/Library/Sounds. Each moment
/// has its own, or none.
final class Sounds {
    enum Event: String, CaseIterable, Identifiable {
        case barkley, button, tickle, needsYou, finished

        var id: String { rawValue }

        var title: String {
            switch self {
            case .barkley: return "Tapping Barkley"
            case .button: return "Tapping a button or widget"
            case .tickle: return "Holding Barkley"
            case .needsYou: return "Claude needs you"
            case .finished: return "Claude is done"
            }
        }

        var settingsKey: String { "sound." + rawValue }

        var defaultSound: String {
            switch self {
            case .barkley: return UISounds.prefix + "softPop"
            case .button: return UISounds.prefix + "tap"
            case .tickle: return UISounds.prefix + "bubble"
            case .needsYou, .finished: return Sounds.none
            }
        }
    }

    static let shared = Sounds()
    static let none = "None"
    static let userFolder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Sounds", isDirectory: true)
    private static let systemFolder = URL(fileURLWithPath: "/System/Library/Sounds", isDirectory: true)
    private static let fileTypes: Set<String> = ["aiff", "aif", "wav", "caf", "m4a", "mp3"]

    var enabled = true
    /// From 0 to 1.
    var volume: Float = 0.4

    func play(_ event: Event) {
        guard enabled else { return }
        play(named: UserDefaults.standard.string(forKey: event.settingsKey) ?? event.defaultSound)
    }

    /// For Settings: plays a sound as you pick it, even while sounds are off.
    func preview(_ name: String) {
        play(named: name)
    }

    private func play(named name: String) {
        guard name != Self.none, volume > 0 else { return }
        let original = name.hasPrefix(UISounds.prefix) ? UISounds.make(name) : NSSound(named: NSSound.Name(name))
        // A copy for each tap, so quick taps overlap instead of cutting each other off.
        guard let sound = original?.copy() as? NSSound else { return }
        sound.volume = volume
        sound.play()
    }

    /// Every sound NSSound can find by name: yours in ~/Library/Sounds, then macOS's.
    static func available() -> [String] {
        var names: [String] = []
        for folder in [userFolder, systemFolder] {
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for file in files where fileTypes.contains(file.pathExtension.lowercased()) {
                let name = file.deletingPathExtension().lastPathComponent
                if !names.contains(name) { names.append(name) }
            }
        }
        return names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// Copies a sound file into ~/Library/Sounds, where macOS's own pickers find it too.
    /// Returns its name.
    static func add(_ file: URL) throws -> String {
        try FileManager.default.createDirectory(at: userFolder, withIntermediateDirectories: true)
        let destination = userFolder.appendingPathComponent(file.lastPathComponent)
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.copyItem(at: file, to: destination)
        return file.deletingPathExtension().lastPathComponent
    }
}
