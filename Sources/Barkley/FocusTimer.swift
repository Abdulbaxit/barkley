import Foundation

/// A focus (Pomodoro) timer: tap to start, tap again to pause.
final class FocusTimer {
    enum State: Equatable {
        case idle
        case running(until: Date)
        case paused(remaining: TimeInterval)
        case finished
    }

    var minutes = 25
    var onChange: (() -> Void)?
    var onFinished: (() -> Void)?
    private(set) var state: State = .idle
    private var total: TimeInterval = 25 * 60
    private var ticker: Timer?

    var remaining: TimeInterval {
        switch state {
        case .idle: return TimeInterval(minutes * 60)
        case let .running(until): return max(0, until.timeIntervalSinceNow)
        case let .paused(remaining): return remaining
        case .finished: return 0
        }
    }

    /// From 0 at the start to 1 when time's up.
    var progress: Double {
        guard total > 0 else { return 0 }
        return state == .idle ? 0 : 1 - remaining / total
    }

    var label: String {
        if state == .finished { return "Done!" }
        let seconds = Int(remaining.rounded(.up))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    func toggle() {
        switch state {
        case .idle, .finished:
            total = TimeInterval(minutes * 60)
            run(for: total)
        case .running:
            ticker?.invalidate()
            state = .paused(remaining: remaining)
            onChange?()
        case let .paused(remaining):
            run(for: remaining)
        }
    }

    func stop() {
        ticker?.invalidate()
        state = .idle
        onChange?()
    }

    private func run(for seconds: TimeInterval) {
        state = .running(until: Date().addingTimeInterval(seconds))
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        ticker?.tolerance = 0.1
        onChange?()
    }

    private func tick() {
        guard case .running = state else { return }
        if remaining <= 0 {
            ticker?.invalidate()
            state = .finished
            onChange?()
            onFinished?()
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
                if self?.state == .finished { self?.stop() }
            }
        } else {
            onChange?()
        }
    }
}
