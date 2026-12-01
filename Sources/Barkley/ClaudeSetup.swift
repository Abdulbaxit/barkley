import Foundation

/// Connects Claude Code to Barkley: writes the hook script and adds it to
/// ~/.claude/settings.json, keeping a backup of the file first.
enum ClaudeSetup {
    static let supportDirectory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Barkley", isDirectory: true)
    static let hookScript = supportDirectory.appendingPathComponent("claude-hook.sh")
    static let settingsFile = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude/settings.json")

    private static let marker = "Barkley/claude-hook.sh"
    private static let command = "\"$HOME/Library/Application Support/Barkley/claude-hook.sh\""
    private static let statusEvents = [
        "SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure",
        "Notification", "Stop", "SubagentStop", "SessionEnd", "TaskCreated", "TaskCompleted",
    ]

    static let script = """
    #!/bin/sh
    # Barkley: forwards Claude Code hook events to the Barkley Touch Bar app.
    # If Barkley isn't running, it exits quietly and Claude Code carries on as normal.
    dir="$HOME/Library/Application Support/Barkley"
    port=$(cat "$dir/port" 2>/dev/null) || exit 0
    token=$(cat "$dir/token" 2>/dev/null) || exit 0
    wait=3
    [ "$1" = "permission" ] && wait=${BARKLEY_PERMISSION_WAIT:-115}
    tty=$(ps -o tty= -p $$ 2>/dev/null | tr -d ' ')
    curl -s --max-time "$wait" -X POST "http://127.0.0.1:$port/hook" \\
      -H "X-Barkley-Token: $token" -H "X-Barkley-Host: ${__CFBundleIdentifier:-}" \\
      -H "X-Barkley-TTY: $tty" \\
      -H "Content-Type: application/json" --data-binary @- 2>/dev/null
    exit 0

    """

    enum SetupError: LocalizedError {
        case unreadableSettings

        var errorDescription: String? {
            "~/.claude/settings.json isn't valid JSON, so Barkley left it unchanged."
        }
    }

    // MARK: Connection files

    static func writeConnection(port: UInt16, token: String) {
        let files = FileManager.default
        try? files.createDirectory(at: supportDirectory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        for (name, value) in [("port", String(port)), ("token", token)] {
            let path = supportDirectory.appendingPathComponent(name).path
            files.createFile(atPath: path, contents: Data(value.utf8), attributes: [.posixPermissions: 0o600])
            try? files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path)
        }
    }

    static func clearConnection() {
        try? FileManager.default.removeItem(at: supportDirectory.appendingPathComponent("port"))
    }

    // MARK: Hooks in settings.json

    static var isInstalled: Bool {
        guard let settings = try? readSettings(), let hooks = settings["hooks"] as? [String: Any] else { return false }
        return hooks.values.contains { groups in
            (groups as? [[String: Any]])?.contains(where: isOurs) ?? false
        }
    }

    /// Connected by an older Barkley that didn't listen for every event this one uses.
    static var needsUpdate: Bool {
        guard let settings = try? readSettings(), let hooks = settings["hooks"] as? [String: Any], isInstalled else { return false }
        return statusEvents.contains { event in
            !((hooks[event] as? [[String: Any]])?.contains(where: isOurs) ?? false)
        }
    }

    /// The hook script is Barkley's own file, so it's brought up to date on launch; settings.json
    /// is only changed when you ask.
    static func refreshScript() {
        guard isInstalled, (try? String(contentsOf: hookScript, encoding: .utf8)) != script else { return }
        try? Data(script.utf8).write(to: hookScript, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hookScript.path)
    }

    /// Returns the backup of the previous settings.json, if there was one.
    @discardableResult
    static func install(answerPermissions: Bool) throws -> URL? {
        let files = FileManager.default
        try files.createDirectory(at: supportDirectory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try Data(script.utf8).write(to: hookScript, options: .atomic)
        try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hookScript.path)

        var settings = try readSettings()
        let backup = try backUpSettings()
        var hooks = removingOurs(from: settings["hooks"] as? [String: Any] ?? [:])

        for event in statusEvents {
            let handler: [String: Any] = ["type": "command", "command": command, "async": true]
            append(["hooks": [handler]], to: event, in: &hooks)
        }
        if answerPermissions {
            let handler: [String: Any] = ["type": "command", "command": command + " permission", "timeout": 120]
            append(["matcher": "*", "hooks": [handler]], to: "PermissionRequest", in: &hooks)
        }

        settings["hooks"] = hooks
        try writeSettings(settings)
        return backup
    }

    static func uninstall() throws {
        guard files.fileExists(atPath: settingsFile.path) else { return }
        var settings = try readSettings()
        let hooks = removingOurs(from: settings["hooks"] as? [String: Any] ?? [:])
        settings["hooks"] = hooks.isEmpty ? nil : hooks
        try backUpSettings()
        try writeSettings(settings)
    }

    private static var files: FileManager { .default }

    private static func isOurs(_ group: [String: Any]) -> Bool {
        (group["hooks"] as? [[String: Any]])?.contains { ($0["command"] as? String)?.contains(marker) == true } ?? false
    }

    private static func removingOurs(from hooks: [String: Any]) -> [String: Any] {
        var result: [String: Any] = [:]
        for (event, value) in hooks {
            guard let groups = value as? [[String: Any]] else {
                result[event] = value
                continue
            }
            let kept = groups.filter { !isOurs($0) }
            if !kept.isEmpty { result[event] = kept }
        }
        return result
    }

    private static func append(_ group: [String: Any], to event: String, in hooks: inout [String: Any]) {
        var groups = hooks[event] as? [[String: Any]] ?? []
        groups.append(group)
        hooks[event] = groups
    }

    private static func readSettings() throws -> [String: Any] {
        guard let data = try? Data(contentsOf: settingsFile) else { return [:] }
        guard let settings = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw SetupError.unreadableSettings
        }
        return settings
    }

    @discardableResult
    private static func backUpSettings() throws -> URL? {
        guard files.fileExists(atPath: settingsFile.path) else { return nil }
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let backup = settingsFile.deletingLastPathComponent().appendingPathComponent("settings.json.barkley-backup-\(stamp)")
        try files.copyItem(at: settingsFile, to: backup)
        return backup
    }

    private static func writeSettings(_ settings: [String: Any]) throws {
        try files.createDirectory(at: settingsFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        try data.write(to: settingsFile, options: .atomic)
    }
}
