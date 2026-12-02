import Foundation

/// Turns Claude Code hook events into what Barkley shows, and holds permission requests until
/// they're answered on the Touch Bar.
final class ClaudeHub {
    /// Where the hook server puts the terminal a hook came from.
    static let ttyKey = "_barkley_tty"

    enum Phase: Int, Comparable {
        case ready, done, thinking, working, needsYou

        static func < (lhs: Phase, rhs: Phase) -> Bool { lhs.rawValue < rhs.rawValue }

        var title: String {
            switch self {
            case .ready: return "Ready"
            case .done: return "Done"
            case .thinking: return "Thinking"
            case .working: return "Working"
            case .needsYou: return "Needs you"
            }
        }
    }

    struct Session {
        let id: String
        var project: String
        /// The folder Claude Code is working in, for the CI widget.
        var directory: String?
        var host: String?
        var phase: Phase
        var detail: String
        var updated: Date
        /// Barkley's spinner word for this turn, e.g. "Puttering".
        var verb = SpinnerWords.pick()
        /// When the current turn began, for the "12s" timer; nil between turns.
        var turnStarted: Date?
        /// How long the last finished turn took.
        var turnTook: String?
        /// The latest line Claude wrote in this turn.
        var said: String?
        var transcript: String?
        /// The terminal it runs in, e.g. "ttys003"; nil inside an editor's Claude panel.
        var tty: String?
        var model: String?
        /// Claude's to-do list for this session.
        var tasks: [Todo] = []
        /// How much of the context window the latest request used, in tokens.
        var contextTokens: Int?
        /// When a command last failed, for his worried face.
        var failedAt: Date?
        /// The tool Claude is using right now, and for Bash its whole command; nil between tools.
        var tool: String?
        var command: String?

        /// Done and total, while there's a list worth showing.
        var progress: (done: Int, total: Int, current: String?)? {
            guard !tasks.isEmpty else { return nil }
            let done = tasks.filter { $0.status == .completed }.count
            let current = tasks.first { $0.status == .inProgress }.map { $0.activeForm ?? $0.subject }
            return (done, tasks.count, current)
        }

        /// The share of the context window used, from 0 to 1.
        var contextUsed: Double? {
            guard let tokens = contextTokens, tokens > 0 else { return nil }
            let window = (model?.contains("[1m]") == true || tokens > 200_000) ? 1_000_000 : 200_000
            return min(1, Double(tokens) / Double(window))
        }
    }

    struct Todo {
        enum Status: String {
            case pending, inProgress = "in_progress", completed
        }

        let id: String
        var subject: String
        var activeForm: String?
        var status: Status
    }

    /// One of the multiple-choice questions Claude asks with AskUserQuestion.
    struct Question {
        let text: String
        let header: String
        let options: [String]
        let multiSelect: Bool
    }

    enum Decision {
        case allow, allowAlways, deny, askInClaude
        /// Choose an option of the current question; for a multiple-choice one, tick or untick it.
        case pick(Int)
        /// Done ticking a multiple-choice question.
        case donePicking
    }

    struct Request {
        let id: UUID
        let sessionID: String
        let summary: String
        /// What's being asked, as short as possible: a Bash command on its own.
        let question: String
        let suggestions: Any?
        let reply: (Data?) -> Void
        /// Set when Claude is asking you questions rather than for permission.
        var questions: [Question] = []
        var toolInput: [String: Any] = [:]
        var step = 0
        var answers: [String: String] = [:]
        /// Ticked options of a multiple-choice question.
        var picked: Set<Int> = []

        /// "Always allow" sends back the rule Claude Code itself suggested, so it needs one.
        var canAlwaysAllow: Bool { questions.isEmpty && (suggestions as? [Any])?.isEmpty == false }
        var currentQuestion: Question? { questions.indices.contains(step) ? questions[step] : nil }
    }

    private enum Outcome {
        case decided(Decision), timedOut, abandoned
    }

    var permissionTimeout: TimeInterval = 110
    var onChange: (() -> Void)?
    var onAttention: (() -> Void)?
    var onFinished: (() -> Void)?

    private(set) var sessions: [String: Session] = [:]
    private var requests: [Request] = []

    /// The session to show: whichever needs you most, then the most recent.
    var headline: Session? {
        sessions.values.max { ($0.phase, $0.updated) < ($1.phase, $1.updated) }
    }

    var currentRequest: Request? { requests.first }

    func receive(_ event: [String: Any], host: String?) {
        guard let name = event["hook_event_name"] as? String,
              let sessionID = event["session_id"] as? String else { return }

        if name == "SessionEnd" {
            sessions[sessionID] = nil
            for request in requests where request.sessionID == sessionID {
                resolve(request.id, outcome: .abandoned)
            }
            onChange?()
            return
        }

        var session = sessions[sessionID] ?? newSession(sessionID, event)
        if let host { session.host = host }
        if let cwd = event["cwd"] as? String {
            session.directory = cwd
            session.project = (cwd as NSString).lastPathComponent
        }
        if let transcript = event["transcript_path"] as? String { session.transcript = transcript }
        if let tty = event[Self.ttyKey] as? String { session.tty = tty }
        trackTasks(event, in: &session)

        switch name {
        case "SessionStart":
            session.phase = .ready
            session.detail = "Waiting for your prompt"
            if let model = event["model"] as? String { session.model = model }
        case "UserPromptSubmit":
            session.phase = .thinking
            session.detail = ""
            session.verb = SpinnerWords.pick(avoiding: session.verb)
            session.turnStarted = Date()
            session.turnTook = nil
            session.said = nil
        case "PreToolUse":
            session.phase = .working
            session.detail = Self.describe(event)
            session.tool = event["tool_name"] as? String
            session.command = (event["tool_input"] as? [String: Any])?["command"] as? String
        case "PostToolUse", "SubagentStop":
            guard !hasRequest(for: sessionID) else { break }
            session.phase = .thinking
            session.detail = ""
        case "PostToolUseFailure":
            guard !hasRequest(for: sessionID) else { break }
            session.phase = .thinking
            // Stopping a command yourself isn't a failure.
            if event["is_interrupt"] as? Bool != true {
                session.failedAt = Date()
                session.detail = "Failed · " + Self.describe(event)
            } else {
                session.detail = ""
            }
        case "Notification":
            switch event["notification_type"] as? String {
            case "permission_prompt", "elicitation_dialog", "agent_needs_input":
                guard !hasRequest(for: sessionID) else { break }
                session.phase = .needsYou
                session.detail = event["message"] as? String ?? "Claude is waiting for you"
                onAttention?()
            case "idle_prompt":
                session.phase = .ready
                session.detail = "Waiting for your prompt"
            default:
                break
            }
        case "Stop":
            session.phase = .done
            session.detail = "Finished"
            session.turnTook = session.turnStarted.map { SpinnerWords.elapsed(since: $0) }
            session.turnStarted = nil
            if let message = event["last_assistant_message"] as? String, let line = TranscriptReader.lastLine(of: message) {
                session.said = line
            }
            onFinished?()
        default:
            break
        }

        if name != "PreToolUse" {
            session.tool = nil
            session.command = nil
        }
        session.updated = Date()
        sessions[sessionID] = session
        onChange?()
        readTranscript(of: sessionID)
    }

    /// Follows both of Claude Code's to-do lists: TodoWrite, which sends the whole list each time,
    /// and the newer tasks, which arrive one at a time.
    private func trackTasks(_ event: [String: Any], in session: inout Session) {
        let name = event["hook_event_name"] as? String
        let input = event["tool_input"] as? [String: Any] ?? [:]
        switch (name, event["tool_name"] as? String) {
        case ("PostToolUse", "TodoWrite"):
            let todos = input["todos"] as? [[String: Any]] ?? []
            session.tasks = todos.enumerated().compactMap { index, todo in
                guard let content = todo["content"] as? String else { return nil }
                let status = Todo.Status(rawValue: todo["status"] as? String ?? "") ?? .pending
                return Todo(id: String(index), subject: content, activeForm: todo["activeForm"] as? String, status: status)
            }
        case ("TaskCreated", _):
            guard let id = event["task_id"] as? String, !session.tasks.contains(where: { $0.id == id }) else { break }
            session.tasks.append(Todo(id: id, subject: event["task_subject"] as? String ?? "A task", activeForm: nil, status: .pending))
        case ("TaskCompleted", _):
            guard let id = event["task_id"] as? String, let index = session.tasks.firstIndex(where: { $0.id == id }) else { break }
            session.tasks[index].status = .completed
        case ("PostToolUse", "TaskUpdate"):
            guard let id = (input["taskId"] as? String) ?? (input["taskId"] as? Int).map(String.init),
                  let index = session.tasks.firstIndex(where: { $0.id == id }) else { break }
            switch input["status"] as? String {
            case "deleted"?: session.tasks.remove(at: index)
            case let status?: session.tasks[index].status = Todo.Status(rawValue: status) ?? session.tasks[index].status
            case nil: break
            }
            if session.tasks.indices.contains(index), let form = input["activeForm"] as? String { session.tasks[index].activeForm = form }
        default:
            break
        }
    }

    private var reading: Set<String> = []
    private var lastRead: [String: (size: UInt64, turn: Date?)] = [:]

    /// Picks up the latest line Claude wrote and how full its context is, off the main thread.
    /// Only lines from the current turn count, so a new prompt doesn't show the last answer.
    func readTranscript(of sessionID: String) {
        guard let session = sessions[sessionID], let path = session.transcript, !reading.contains(sessionID) else { return }
        let turnStarted = session.turnStarted
        // Transcripts get large; only read one again once it has grown.
        let size = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.uint64Value ?? 0
        if let last = lastRead[sessionID], last.size == size, last.turn == turnStarted { return }
        lastRead[sessionID] = (size, turnStarted)
        reading.insert(sessionID)
        DispatchQueue.global(qos: .utility).async {
            let found = TranscriptReader.read(path, since: turnStarted)
            DispatchQueue.main.async {
                self.reading.remove(sessionID)
                guard var session = self.sessions[sessionID] else { return }
                var changed = false
                if let tokens = found.contextTokens, tokens != session.contextTokens {
                    session.contextTokens = tokens
                    changed = true
                }
                if let line = found.line, turnStarted != nil, session.turnStarted == turnStarted, session.said != line {
                    session.said = line
                    changed = true
                }
                guard changed else { return }
                self.sessions[sessionID] = session
                self.onChange?()
            }
        }
    }

    /// While Claude is mid-turn, new lines arrive without a hook event; called every few seconds.
    func readActiveTranscripts() {
        for (id, session) in sessions where session.turnStarted != nil { readTranscript(of: id) }
    }

    /// Holds a PermissionRequest until it's answered. Returns a closure to call if the hook
    /// gives up first, for example because the prompt was answered in Claude Code itself.
    func receivePermission(_ event: [String: Any], host: String?, reply: @escaping (Data?) -> Void) -> () -> Void {
        guard let sessionID = event["session_id"] as? String else {
            reply(nil)
            return {}
        }
        let input = event["tool_input"] as? [String: Any] ?? [:]
        let questions = event["tool_name"] as? String == "AskUserQuestion" ? Self.questions(in: input) : []
        var request = Request(
            id: UUID(),
            sessionID: sessionID,
            summary: questions.isEmpty ? Self.describe(event) : "Claude has a question",
            question: (event["tool_name"] as? String == "Bash" ? input["command"] as? String : nil)
                ?? Self.describe(event),
            suggestions: event["permission_suggestions"],
            reply: reply
        )
        request.questions = questions
        request.toolInput = input
        requests.append(request)

        var session = sessions[sessionID] ?? newSession(sessionID, event)
        if let host { session.host = host }
        session.phase = .needsYou
        session.detail = request.summary
        session.updated = Date()
        sessions[sessionID] = session

        onAttention?()
        onChange?()

        let id = request.id
        DispatchQueue.main.asyncAfter(deadline: .now() + permissionTimeout) { [weak self] in
            self?.resolve(id, outcome: .timedOut)
        }
        return { [weak self] in self?.resolve(id, outcome: .abandoned) }
    }

    func decide(_ decision: Decision) {
        guard var request = requests.first else { return }
        switch decision {
        case let .pick(index):
            guard let question = request.currentQuestion, question.options.indices.contains(index) else { return }
            if question.multiSelect {
                if request.picked.contains(index) { request.picked.remove(index) } else { request.picked.insert(index) }
                requests[0] = request
                onChange?()
                return
            }
            request.answers[question.text] = question.options[index]
            nextQuestion(request)
        case .donePicking:
            guard let question = request.currentQuestion, !request.picked.isEmpty else { return }
            request.answers[question.text] = request.picked.sorted().map { question.options[$0] }.joined(separator: ", ")
            nextQuestion(request)
        default:
            resolve(request.id, outcome: .decided(decision))
        }
    }

    private func nextQuestion(_ request: Request) {
        var request = request
        request.step += 1
        request.picked = []
        requests[0] = request
        if request.currentQuestion == nil {
            resolve(request.id, outcome: .decided(.allow))
        } else {
            onChange?()
        }
    }

    /// Reads AskUserQuestion's input: up to four questions, each with two to four options.
    static func questions(in input: [String: Any]) -> [Question] {
        (input["questions"] as? [[String: Any]] ?? []).compactMap { item in
            guard let text = item["question"] as? String else { return nil }
            let options = (item["options"] as? [[String: Any]] ?? []).compactMap { $0["label"] as? String }
            guard !options.isEmpty else { return nil }
            return Question(text: text, header: item["header"] as? String ?? "", options: options,
                            multiSelect: item["multiSelect"] as? Bool ?? false)
        }
    }

    private func resolve(_ id: UUID, outcome: Outcome) {
        guard let index = requests.firstIndex(where: { $0.id == id }) else { return }
        let request = requests.remove(at: index)

        if case let .decided(decision) = outcome {
            if !request.questions.isEmpty, case .allow = decision {
                // Answers go back inside the tool's input, the way Claude Code's own dialog sends them.
                var input = request.toolInput
                input["answers"] = request.answers
                request.reply(Self.response(.allow, suggestions: nil, updatedInput: input))
            } else {
                request.reply(Self.response(decision, suggestions: request.suggestions))
            }
        } else {
            request.reply(nil)
        }

        if var session = sessions[request.sessionID] {
            if let next = requests.first(where: { $0.sessionID == request.sessionID }) {
                session.detail = next.summary
            } else {
                switch outcome {
                case .decided(.allow) where !request.questions.isEmpty:
                    session.phase = .thinking
                    session.detail = "Answered on the Touch Bar"
                case .decided(.allow), .decided(.allowAlways):
                    session.phase = .working
                    session.detail = "Allowed · " + request.summary
                case .decided(.deny):
                    session.phase = .thinking
                    session.detail = "Denied · " + request.summary
                case .decided(.askInClaude), .timedOut:
                    session.phase = .needsYou
                    session.detail = "Answer in Claude Code"
                case .abandoned, .decided(.pick), .decided(.donePicking):
                    session.phase = .thinking
                    session.detail = ""
                }
            }
            session.updated = Date()
            sessions[request.sessionID] = session
        }
        onChange?()
    }

    private func hasRequest(for sessionID: String) -> Bool {
        requests.contains { $0.sessionID == sessionID }
    }

    private func newSession(_ id: String, _ event: [String: Any]) -> Session {
        let project = (event["cwd"] as? String).map { ($0 as NSString).lastPathComponent } ?? "Claude Code"
        return Session(
            id: id, project: project, directory: event["cwd"] as? String, host: nil,
            phase: .ready, detail: "Waiting for your prompt", updated: Date()
        )
    }

    /// The JSON a PermissionRequest hook prints to give Claude Code its answer.
    static func response(_ decision: Decision, suggestions: Any?, updatedInput: [String: Any]? = nil) -> Data? {
        var verdict: [String: Any]
        switch decision {
        case .allow:
            verdict = ["behavior": "allow"]
            if let updatedInput { verdict["updatedInput"] = updatedInput }
        case .allowAlways:
            verdict = ["behavior": "allow"]
            if let suggestions { verdict["updatedPermissions"] = suggestions }
        case .deny:
            verdict = ["behavior": "deny", "message": "The user denied this from the Touch Bar."]
        case .askInClaude, .pick, .donePicking:
            return nil
        }
        let body: [String: Any] = ["hookSpecificOutput": ["hookEventName": "PermissionRequest", "decision": verdict]]
        return try? JSONSerialization.data(withJSONObject: body)
    }

    /// A short line for what a tool call is doing, e.g. "Editing page.tsx".
    static func describe(_ event: [String: Any]) -> String {
        let tool = event["tool_name"] as? String ?? "a tool"
        let input = event["tool_input"] as? [String: Any] ?? [:]

        func file(_ key: String = "file_path") -> String {
            (input[key] as? String).map { ($0 as NSString).lastPathComponent } ?? "a file"
        }
        // Generous: the Touch Bar trims what doesn't fit the room it has.
        func clip(_ text: String, _ limit: Int = 200) -> String {
            let line = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
            return line.count > limit ? String(line.prefix(limit - 1)) + "…" : line
        }

        switch tool {
        case "Bash": return "Running " + clip(input["command"] as? String ?? "a command")
        case "Edit", "MultiEdit": return "Editing " + file()
        case "Write": return "Writing " + file()
        case "Read": return "Reading " + file()
        case "NotebookEdit": return "Editing " + file("notebook_path")
        case "Grep": return "Searching for " + clip(input["pattern"] as? String ?? "text", 80)
        case "Glob": return "Finding " + clip(input["pattern"] as? String ?? "files", 80)
        case "WebFetch": return "Reading " + (URL(string: input["url"] as? String ?? "")?.host ?? "a web page")
        case "WebSearch": return "Searching the web"
        case "Task", "Agent": return "Running a subagent"
        case "TodoWrite", "TaskCreate", "TaskUpdate": return "Updating its to-do list"
        case "AskUserQuestion": return "Asking you a question"
        default:
            let parts = tool.components(separatedBy: "__")
            if parts.count >= 3, parts[0] == "mcp" { return "Using " + parts[1] }
            return "Using " + tool
        }
    }
}
