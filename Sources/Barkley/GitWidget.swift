import AppKit

/// The branch and how many files have changed in the folder Claude Code is working in. Tap to
/// copy the branch name.
final class GitWidget: NSObject {
    struct Status: Equatable {
        let branch: String
        let changes: Int
        let ahead: Int
        let behind: Int
    }

    let button = NSButton()
    var onChange: (() -> Void)?
    var directory: String? {
        didSet { if directory != oldValue { refresh() } }
    }
    private(set) var status: Status?
    private var timer: Timer?
    private let git = Shell.find("git")

    override init() {
        super.init()
        button.image = NSImage(systemSymbolName: "arrow.triangle.branch", accessibilityDescription: "Branch")
        button.imagePosition = .imageLeading
        button.target = self
        button.action = #selector(tapped)
        button.toolTip = "Tap to copy the branch name"
    }

    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in self?.refresh() }
        timer?.tolerance = 2
        refresh()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        show(nil)
    }

    private func refresh() {
        guard timer != nil, let git, let directory else { return show(nil) }
        DispatchQueue.global(qos: .utility).async {
            // --no-optional-locks: never hold the index lock, so it can't get in the way of your own git commands.
            let result = Shell.run(git, ["--no-optional-locks", "-C", directory, "status", "--porcelain=v2", "--branch"], timeout: 5)
            let status = result.flatMap { $0.status == 0 ? Self.parse($0.output) : nil }
            DispatchQueue.main.async { self.show(status) }
        }
    }

    private func show(_ status: Status?) {
        guard status != self.status else { return }
        self.status = status
        if let status {
            let name = status.branch.count > 16 ? String(status.branch.prefix(15)) + "…" : status.branch
            var title = name
            if status.changes > 0 { title += " ±\(status.changes)" }
            if status.ahead > 0 { title += " ↑\(status.ahead)" }
            if status.behind > 0 { title += " ↓\(status.behind)" }
            button.title = title
        }
        onChange?()
    }

    @objc private func tapped() {
        guard let branch = status?.branch else { return }
        Haptics.shared.tap()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(branch, forType: .string)
        let title = button.title
        button.title = "Copied"
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            if self?.button.title == "Copied" { self?.button.title = title }
        }
    }

    /// Reads `git status --porcelain=v2 --branch`.
    static func parse(_ output: String) -> Status? {
        var branch: String?
        var commit: String?
        var changes = 0, ahead = 0, behind = 0
        for line in output.split(separator: "\n") {
            if line.hasPrefix("# branch.head ") {
                branch = String(line.dropFirst("# branch.head ".count))
            } else if line.hasPrefix("# branch.oid ") {
                commit = String(line.dropFirst("# branch.oid ".count))
            } else if line.hasPrefix("# branch.ab ") {
                for part in line.dropFirst("# branch.ab ".count).split(separator: " ") {
                    if part.hasPrefix("+") { ahead = Int(part.dropFirst()) ?? 0 }
                    if part.hasPrefix("-") { behind = Int(part.dropFirst()) ?? 0 }
                }
            } else if !line.hasPrefix("#") {
                changes += 1
            }
        }
        guard var name = branch else { return nil }
        if name == "(detached)" { name = commit.map { String($0.prefix(7)) } ?? "detached" }
        return Status(branch: name, changes: changes, ahead: ahead, behind: behind)
    }
}
