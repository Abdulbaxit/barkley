import AppKit

/// Plays a short, made-up Claude Code session, so the bar can be seen without connecting
/// Claude Code: a to-do list, a failed build, a permission prompt and a question. In showcase
/// mode (`Barkley --showcase`, for recording the README's GIF) it answers them itself and
/// finishes with a few tap animations.
final class Demo {
    private let hub: ClaudeHub
    private let sessionID = "barkley-demo"
    private var pending: [DispatchWorkItem] = []
    /// Answers prompts by itself, and taps Barkley at the end.
    var showcase = false
    var tapBarkley: (() -> Void)?

    init(hub: ClaudeHub) {
        self.hub = hub
    }

    func play() {
        stop()
        let host = ["com.anthropic.claudefordesktop", "com.todesktop.230313mzl4w4u92", "com.microsoft.VSCode", "com.apple.Terminal"]
            .first { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil }

        after(0) { self.send("SessionStart", ["model": "claude-opus-5-5"], host: host) }
        after(1.5) { self.send("UserPromptSubmit") }
        after(2.5) { self.todos(done: 0) }
        after(3.5) { self.send("PreToolUse", ["tool_name": "Edit", "tool_input": ["file_path": "/Users/you/barkley/BarController.swift"]]) }
        after(6) { self.todos(done: 1) }
        after(6.5) { self.send("PreToolUse", ["tool_name": "Bash", "tool_input": ["command": "swift build"]]) }
        after(8.5) {
            self.send("PostToolUseFailure", ["tool_name": "Bash", "tool_input": ["command": "swift build"], "error": "Exit code 1"])
        }
        after(12) { self.send("PreToolUse", ["tool_name": "Edit", "tool_input": ["file_path": "/Users/you/barkley/Mascot.swift"]]) }
        after(14.5) {
            let event = self.event("PermissionRequest", [
                "tool_name": "Bash",
                "tool_input": ["command": "git push origin main"],
                "permission_suggestions": [["type": "addRules", "destination": "session"]],
            ])
            _ = self.hub.receivePermission(event, host: host) { [weak self] _ in self?.askQuestion(host: host) }
            if self.showcase { self.after(2.5) { self.hub.decide(.allow) } }
        }
    }

    func stop() {
        pending.forEach { $0.cancel() }
        pending.removeAll()
    }

    private func askQuestion(host: String?) {
        after(1.5) { self.todos(done: 2) }
        after(3) {
            let event = self.event("PermissionRequest", [
                "tool_name": "AskUserQuestion",
                "tool_input": ["questions": [[
                    "question": "Which outfit should Barkley wear for the launch?",
                    "header": "Outfit",
                    "multiSelect": false,
                    "options": [
                        ["label": "Party hat", "description": ""],
                        ["label": "Sunglasses", "description": ""],
                        ["label": "Santa hat", "description": ""],
                    ],
                ]]],
            ])
            _ = self.hub.receivePermission(event, host: host) { [weak self] _ in self?.finish() }
            if self.showcase { self.after(3) { self.hub.decide(.pick(0)) } }
        }
    }

    private func finish() {
        after(1.5) { self.todos(done: 3) }
        after(2) { self.send("Stop", ["last_assistant_message": "All done: Barkley is ready to ship."]) }
        if showcase {
            for delay in [6.0, 10.5, 15.0] {
                after(delay) { self.tapBarkley?() }
            }
            after(20) { self.send("SessionEnd") }
        } else {
            after(12) { self.send("SessionEnd") }
        }
    }

    private func todos(done: Int) {
        let steps = [("Draw the robot", "Drawing the robot"), ("Teach him to hop", "Teaching him to hop"), ("Ship it", "Shipping it")]
        let todos: [[String: Any]] = steps.enumerated().map { index, step in
            ["content": step.0, "activeForm": step.1, "status": index < done ? "completed" : index == done ? "in_progress" : "pending"]
        }
        send("PostToolUse", ["tool_name": "TodoWrite", "tool_input": ["todos": todos]])
    }

    private func send(_ name: String, _ extra: [String: Any] = [:], host: String? = nil) {
        hub.receive(event(name, extra), host: host)
    }

    private func event(_ name: String, _ extra: [String: Any]) -> [String: Any] {
        var event: [String: Any] = ["hook_event_name": name, "session_id": sessionID, "cwd": "/Users/you/barkley"]
        event.merge(extra) { $1 }
        return event
    }

    private func after(_ seconds: TimeInterval, _ work: @escaping () -> Void) {
        let item = DispatchWorkItem(block: work)
        pending.append(item)
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: item)
    }
}
