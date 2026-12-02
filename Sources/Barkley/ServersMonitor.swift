import Foundation

/// Local servers you're running (dev servers, databases), from the ports your own processes
/// listen on. macOS's own listeners are left out.
final class ServersMonitor {
    struct Server: Equatable {
        let port: Int
        let name: String

        /// Databases and queues don't open in a browser.
        var opensInBrowser: Bool { !Self.nonWebPorts.contains(port) }
        var url: URL? { URL(string: "http://localhost:\(port)") }

        private static let nonWebPorts: Set<Int> = [5432, 3306, 6379, 27017, 5672, 11211, 9092, 1433]
    }

    var onChange: (() -> Void)?
    private(set) var servers: [Server] = []
    private let lsof = Shell.find("lsof")
    private let queue = DispatchQueue(label: "io.github.abdulbaxit.barkley.servers")
    private var timer: Timer?

    /// Programs that are usually a server you started yourself.
    private static let devCommands: Set<String> = [
        "node", "Python", "python", "python3", "ruby", "java", "php", "deno", "bun", "go", "dotnet",
        "uvicorn", "gunicorn", "nginx", "httpd", "caddy", "postgres", "redis-server", "mysqld",
        "mongod", "com.docker.backend", "ollama",
    ]
    /// macOS's own listeners; ControlCenter, for one, sits on 5000 and 7000 for AirPlay.
    private static let systemCommands: Set<String> = [
        "ControlCenter", "rapportd", "sharingd", "launchd", "Barkley", "identityservicesd",
        "AirPlayXPCHelper", "remoted", "mDNSResponder", "UserEventAgent",
    ]
    private static let names = [
        "com.docker.backend": "Docker", "Python": "Python", "python3": "Python",
        "node": "Node", "postgres": "Postgres", "redis-server": "Redis",
    ]

    private static func isDevPort(_ port: Int) -> Bool {
        [3000...3999, 4000...4999, 5000...5999, 8000...8999].contains { $0.contains(port) }
            || [5173, 9000, 9090, 6379, 27017, 11434].contains(port)
    }

    func start() {
        guard timer == nil else { return }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.refresh() }
        timer?.tolerance = 3
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        guard let lsof else { return }
        queue.async {
            let output = Shell.run(lsof, ["-nP", "-iTCP", "-sTCP:LISTEN", "-Fcn"], timeout: 8)?.output ?? ""
            let servers = Self.parse(output)
            DispatchQueue.main.async {
                guard servers != self.servers else { return }
                self.servers = servers
                self.onChange?()
            }
        }
    }

    /// `lsof -F cn` prints a `c<command>` line, then an `n<address>:<port>` line per socket.
    /// Editors and other apps listen on random local ports too, so a listener only counts when
    /// it's a known server program or on a typical development port.
    static func parse(_ output: String) -> [Server] {
        var command = ""
        var byPort: [Int: Server] = [:]
        for line in output.split(separator: "\n") {
            switch line.first {
            case "c":
                command = String(line.dropFirst())
            case "n":
                guard !systemCommands.contains(command),
                      let colon = line.lastIndex(of: ":"),
                      let port = Int(line[line.index(after: colon)...]),
                      port < 49152,
                      devCommands.contains(command) || isDevPort(port) else { continue }
                byPort[port] = Server(port: port, name: names[command] ?? command)
            default:
                continue
            }
        }
        return byPort.values.sorted { $0.port < $1.port }
    }
}
