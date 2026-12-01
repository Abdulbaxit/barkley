import Foundation

/// Answers Claude Code from the Touch Bar by typing into the exact terminal tab it runs in, found
/// by its tty. Works with Terminal and iTerm2, which let other apps type into a given tab (macOS
/// asks you once, under Automation). Claude Code inside an editor has no tab to type into.
enum QuickReply {
    enum Message {
        case text(String)
        case escape
    }

    private static let terminals = ["com.apple.Terminal", "com.googlecode.iterm2"]

    static func isPossible(host: String?, tty: String?) -> Bool {
        guard let host, tty != nil else { return false }
        return terminals.contains(host)
    }

    /// Sends off the main thread and reports whether it got there.
    static func send(_ message: Message, host: String, tty: String, done: @escaping (Bool) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let sent = claudeIsInFront(on: tty) && run(script(message, host: host, tty: tty))
            DispatchQueue.main.async { done(sent) }
        }
    }

    /// Only types while Claude Code is the program in front in that tab. If it has quit, the
    /// words would land in the shell instead, and "yes" there runs forever.
    private static func claudeIsInFront(on tty: String) -> Bool {
        guard let ps = Shell.run("/bin/ps", ["-t", tty, "-o", "stat=,comm="], timeout: 3) else { return false }
        return ps.output.split(separator: "\n").contains { line in
            let fields = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            guard fields.count == 2 else { return false }
            // "claude", or "claude.exe" when installed with npm.
            let name = (String(fields[1]) as NSString).lastPathComponent.lowercased()
            return fields[0].contains("+") && (name == "claude" || name.hasPrefix("claude."))
        }
    }

    private static func script(_ message: Message, host: String, tty: String) -> String {
        let device = "/dev/" + tty
        // Fixed words and a tty already checked against ^ttys?[0-9]+$, so nothing to escape.
        let text: String
        switch message {
        case let .text(words): text = "\"\(words.replacingOccurrences(of: "\"", with: ""))\""
        case .escape: text = "(ASCII character 27)"
        }

        if host == "com.googlecode.iterm2" {
            let newline = { if case .escape = message { return " newline no" } else { return "" } }()
            return """
            tell application id "com.googlecode.iterm2"
                repeat with w in windows
                    repeat with t in tabs of w
                        repeat with s in sessions of t
                            if tty of s is "\(device)" then
                                tell s to write text \(text)\(newline)
                                return "sent"
                            end if
                        end repeat
                    end repeat
                end repeat
            end tell
            """
        }
        // Terminal types the text and presses Return; after Esc, Claude ignores the empty line.
        return """
        tell application id "com.apple.Terminal"
            repeat with w in windows
                repeat with t in tabs of w
                    if tty of t is "\(device)" then
                        do script \(text) in t
                        return "sent"
                    end if
                end repeat
            end repeat
        end tell
        """
    }

    private static func run(_ source: String) -> Bool {
        guard let result = Shell.run("/usr/bin/osascript", ["-e", source], timeout: 10) else { return false }
        return result.status == 0 && result.output.contains("sent")
    }
}
