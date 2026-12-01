import Foundation
import Network

/// A tiny HTTP server on 127.0.0.1 that the Claude Code hook script posts events to. Every
/// request must carry the token Barkley writes next to the port file, readable only by you.
final class HookServer {
    let token = HookServer.makeToken()
    private(set) var port: UInt16?

    var onReady: ((UInt16) -> Void)?
    var onEvent: (([String: Any], String?) -> Void)?
    /// Called on the main queue. Call `reply` with the JSON for the hook to print, or nil for no
    /// verdict; the returned closure is called if the hook disconnects first.
    var onPermission: (([String: Any], String?, @escaping (Data?) -> Void) -> () -> Void)?

    private let queue = DispatchQueue(label: "io.github.abdulbaxit.barkley.hooks")
    private var listener: NWListener?

    func start() throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
        let listener = try NWListener(using: parameters)
        listener.stateUpdateHandler = { [weak self, weak listener] state in
            guard case .ready = state, let port = listener?.port?.rawValue else { return }
            DispatchQueue.main.async {
                self?.port = port
                self?.onReady?(port)
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else { return connection.cancel() }
            connection.start(queue: self.queue)
            self.read(connection, buffer: Data())
        }
        listener.start(queue: queue)
        self.listener = listener
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    private func read(_ connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            var buffer = buffer
            if let data { buffer.append(data) }
            if let request = HTTPRequest(buffer) {
                self.handle(request, on: connection)
            } else if isComplete || error != nil || buffer.count > 1_000_000 {
                connection.cancel()
            } else {
                self.read(connection, buffer: buffer)
            }
        }
    }

    private func handle(_ request: HTTPRequest, on connection: NWConnection) {
        guard request.method == "POST", request.path == "/hook" else {
            return respond(connection, status: "404 Not Found")
        }
        guard let given = request.headers["x-barkley-token"], Self.matches(given, token) else {
            return respond(connection, status: "403 Forbidden")
        }
        guard var event = (try? JSONSerialization.jsonObject(with: request.body)) as? [String: Any] else {
            return respond(connection, status: "400 Bad Request")
        }
        // The terminal Claude Code runs in, e.g. "ttys003", for quick replies.
        if let tty = request.headers["x-barkley-tty"], tty.range(of: #"^ttys?[0-9]+$"#, options: .regularExpression) != nil {
            event[ClaudeHub.ttyKey] = tty
        }
        let host = request.headers["x-barkley-host"].flatMap { $0.isEmpty ? nil : $0 }

        guard event["hook_event_name"] as? String == "PermissionRequest", let onPermission else {
            respond(connection, status: "204 No Content")
            DispatchQueue.main.async { self.onEvent?(event, host) }
            return
        }

        let abandon = Abandon()
        watchForDisconnect(connection) { DispatchQueue.main.async { abandon.call?() } }
        DispatchQueue.main.async {
            abandon.call = onPermission(event, host) { [weak self] data in
                self?.queue.async {
                    self?.respond(connection, status: data == nil ? "204 No Content" : "200 OK", body: data)
                }
            }
        }
    }

    /// The hook gives up when Claude Code is answered elsewhere; a read that ends tells us so.
    private func watchForDisconnect(_ connection: NWConnection, then: @escaping () -> Void) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { _, _, isComplete, error in
            if isComplete || error != nil { then() }
        }
    }

    private func respond(_ connection: NWConnection, status: String, body: Data? = nil) {
        var head = "HTTP/1.1 \(status)\r\nConnection: close\r\nContent-Length: \(body?.count ?? 0)\r\n"
        if body != nil { head += "Content-Type: application/json\r\n" }
        var data = Data((head + "\r\n").utf8)
        if let body { data.append(body) }
        connection.send(content: data, completion: .contentProcessed { _ in connection.cancel() })
    }

    private static func makeToken() -> String {
        (0..<32).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined()
    }

    private static func matches(_ a: String, _ b: String) -> Bool {
        let x = Array(a.utf8), y = Array(b.utf8)
        guard x.count == y.count else { return false }
        return zip(x, y).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }

    private final class Abandon {
        var call: (() -> Void)?
    }
}

struct HTTPRequest {
    let method: String
    let path: String
    let headers: [String: String]
    let body: Data

    /// Parses a complete request, or returns nil while more bytes are still to come.
    init?(_ data: Data) {
        guard let end = data.range(of: Data("\r\n\r\n".utf8)),
              let head = String(data: data[data.startIndex..<end.lowerBound], encoding: .utf8) else { return nil }
        var lines = head.components(separatedBy: "\r\n")
        let requestLine = lines.removeFirst().split(separator: " ")
        guard requestLine.count >= 2 else { return nil }

        var headers: [String: String] = [:]
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else { continue }
            headers[line[..<colon].lowercased()] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
        let length = Int(headers["content-length"] ?? "") ?? 0
        guard data.endIndex - end.upperBound >= length else { return nil }

        method = String(requestLine[0])
        path = String(requestLine[1])
        self.headers = headers
        body = data.subdata(in: end.upperBound..<end.upperBound + length)
    }
}
