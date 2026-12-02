import AppKit

/// What Barkley the pet is up to: dozing when you're away, bouncing while you type, and
/// reacting to being petted or to things finishing. Reads only how long since the last input,
/// never what you type.
final class Pet {
    enum Reaction {
        case celebrate, sad

        var badge: String {
            switch self {
            case .celebrate: return "✦"
            case .sad: return "…"
            }
        }
    }

    var onChange: (() -> Void)?
    /// Called when you come back after he's been asleep, with how long he slept.
    var onWake: ((TimeInterval) -> Void)?
    private(set) var isAsleep = false
    /// You've stepped away for a little while, but he isn't asleep yet: time for a stroll.
    private(set) var isWandering = false
    /// Away long enough for the Touch Bar to dim, so there's nothing to animate for.
    private(set) var isAway = false
    private var asleepSince: Date?
    private(set) var isTyping = false
    private(set) var reaction: Reaction?

    private var timer: Timer?
    private var reactionEnds: DispatchWorkItem?
    private static let sleepAfter: TimeInterval = 180
    /// The Touch Bar dims after about a minute without input, so he sets off well before.
    private static let wanderAfter: TimeInterval = 20
    private static let awayAfter: TimeInterval = 60

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.sample() }
        timer?.tolerance = 0.1
    }

    func react(_ reaction: Reaction, for seconds: TimeInterval = 3) {
        self.reaction = reaction
        onChange?()
        reactionEnds?.cancel()
        let end = DispatchWorkItem { [weak self] in
            self?.reaction = nil
            self?.onChange?()
        }
        reactionEnds = end
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: end)
    }

    private func sample() {
        let anyInput = CGEventType(rawValue: ~0)!
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        let sinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        let asleep = idle > Self.sleepAfter
        let typing = sinceKey < 1.2
        let wandering = idle > Self.wanderAfter && !asleep
        let away = idle > Self.awayAfter
        guard asleep != isAsleep || typing != isTyping || wandering != isWandering || away != isAway else { return }
        if asleep, !isAsleep { asleepSince = Date() }
        if !asleep, isAsleep, let since = asleepSince {
            asleepSince = nil
            onWake?(Date().timeIntervalSince(since) + Self.sleepAfter)
        }
        isAsleep = asleep
        isTyping = typing
        isWandering = wandering
        isAway = away
        onChange?()
    }
}
