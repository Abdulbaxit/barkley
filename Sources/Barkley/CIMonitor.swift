import Foundation

/// The checks on the pull request for the branch Claude Code is working on, through the gh CLI.
final class CIMonitor {
    enum Outcome: Equatable {
        case passing, failing, running
    }

    struct PullRequest: Equatable {
        let number: Int
        let title: String
        let url: URL
        let outcome: Outcome?
    }

    var onChange: (() -> Void)?
    /// Called when a run that was in progress passes or fails.
    var onFinished: ((Outcome) -> Void)?
    private(set) var pullRequest: PullRequest?
    let isInstalled: Bool

    /// The repository to watch; set from the latest Claude Code session.
    var directory: String? {
        didSet { if directory != oldValue { refresh() } }
    }

    private let gh: String?
    private let queue = DispatchQueue(label: "io.github.abdulbaxit.barkley.ci")
    private var timer: Timer?

    init() {
        gh = Shell.find("gh")
        isInstalled = gh != nil
    }

    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 45, repeats: true) { [weak self] _ in self?.refresh() }
        timer?.tolerance = 5
        refresh()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        guard let gh, let directory, timer != nil else { return update(nil) }
        queue.async {
            let result = Shell.run(gh, ["pr", "view", "--json", "number,title,url,statusCheckRollup"], in: directory, timeout: 20)
            let pullRequest = result.flatMap { $0.status == 0 ? Self.parse($0.output) : nil }
            DispatchQueue.main.async { self.update(pullRequest) }
        }
    }

    private func update(_ pullRequest: PullRequest?) {
        guard pullRequest != self.pullRequest else { return }
        let before = self.pullRequest
        self.pullRequest = pullRequest
        onChange?()
        if before?.number == pullRequest?.number, before?.outcome == .running,
           let outcome = pullRequest?.outcome, outcome != .running {
            onFinished?(outcome)
        }
    }

    static func parse(_ json: String) -> PullRequest? {
        guard let data = json.data(using: .utf8),
              let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let number = object["number"] as? Int,
              let url = (object["url"] as? String).flatMap(URL.init(string:)) else { return nil }
        let checks = object["statusCheckRollup"] as? [[String: Any]] ?? []
        return PullRequest(number: number, title: object["title"] as? String ?? "", url: url, outcome: outcome(of: checks))
    }

    /// Check runs report status and conclusion; older commit statuses report a state.
    static func outcome(of checks: [[String: Any]]) -> Outcome? {
        guard !checks.isEmpty else { return nil }
        let failed: Set<String> = ["FAILURE", "ERROR", "TIMED_OUT", "CANCELLED", "ACTION_REQUIRED", "STARTUP_FAILURE"]
        var running = false
        for check in checks {
            if let state = check["state"] as? String {
                if failed.contains(state) { return .failing }
                if state == "PENDING" || state == "EXPECTED" { running = true }
            } else {
                if (check["status"] as? String) != "COMPLETED" { running = true }
                if let conclusion = check["conclusion"] as? String, failed.contains(conclusion) { return .failing }
            }
        }
        return running ? .running : .passing
    }
}
