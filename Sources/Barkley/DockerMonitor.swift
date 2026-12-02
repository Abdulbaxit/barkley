import Foundation

/// Your Docker containers, through the docker CLI. Barkley only starts and stops them; it
/// never removes containers or images.
final class DockerMonitor {
    struct Container: Equatable {
        let name: String
        let isRunning: Bool
    }

    enum State: Equatable {
        case unknown
        case daemonOff
        case containers([Container])
    }

    var onChange: (() -> Void)?
    private(set) var state: State = .unknown
    let isInstalled: Bool
    private let docker: String?
    private let queue = DispatchQueue(label: "io.github.abdulbaxit.barkley.docker")
    private var timer: Timer?

    init() {
        docker = Shell.find("docker")
        isInstalled = docker != nil
    }

    func start() {
        guard timer == nil else { return }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in self?.refresh() }
        timer?.tolerance = 2
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        guard let docker else { return }
        queue.async {
            let result = Shell.run(docker, ["ps", "-a", "--format", "{{.Names}}\t{{.State}}"], timeout: 8)
            let state: State
            if let result, result.status == 0 {
                let containers = result.output.split(separator: "\n").compactMap { line -> Container? in
                    let fields = line.split(separator: "\t")
                    guard fields.count == 2 else { return nil }
                    return Container(name: String(fields[0]), isRunning: fields[1] == "running")
                }
                state = .containers(containers.sorted { $0.name < $1.name })
            } else {
                state = .daemonOff
            }
            DispatchQueue.main.async {
                guard state != self.state else { return }
                self.state = state
                self.onChange?()
            }
        }
    }

    func toggle(_ container: Container) {
        guard let docker else { return }
        queue.async {
            _ = Shell.run(docker, [container.isRunning ? "stop" : "start", container.name], timeout: 60)
            self.refresh()
        }
    }
}
