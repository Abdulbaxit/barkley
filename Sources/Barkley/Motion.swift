import AppKit

/// How Barkley's whole body moves. His face changes separately, on top.
enum Motion: Equatable {
    case still
    // These loop until something else takes over.
    case sway, hop, bob, shake, breathe, wobble, swoon, giggle
    /// Little steps while he strolls along the bar, and quicker ones running back.
    case walk, run
    /// A small nervous shiver, when a command fails.
    case tremble
    case lean(CGFloat)
    // These play once.
    case hopOnce, hops, fidget
    /// A big stretch after waking up: tall, then flat, then back.
    case stretch

    var duration: TimeInterval? {
        switch self {
        case .hopOnce: return 0.5
        case .hops: return 1.0
        case .fidget: return 1.0
        case .stretch: return 1.6
        default: return nil
        }
    }

    /// Slow motions redraw less often, to save power.
    var framesPerSecond: Double {
        switch self {
        case .breathe: return 8
        case .sway: return 10
        case .bob, .walk: return 20
        default: return 30
        }
    }

    /// Moves that carry on for as long as a mood lasts, rather than playing once. These are the
    /// ones left out to save power.
    var isOngoing: Bool {
        switch self {
        case .sway, .breathe, .bob: return true
        default: return false
        }
    }

    func pose(at seconds: TimeInterval) -> Mascot.Pose {
        let t = CGFloat(seconds)
        func wave(_ period: CGFloat) -> CGFloat { sin(2 * .pi * t / period) }
        switch self {
        case .still:
            return .still
        case .sway: // a slow lean side to side, while Claude works
            return Mascot.Pose(tilt: 3 * wave(2.4))
        case .hop, .hops: // bouncing on the spot
            return Self.hop(t.truncatingRemainder(dividingBy: 0.5) / 0.5)
        case .hopOnce:
            return Self.hop(min(1, t / 0.5))
        case .bob: // a quick little bounce, while you type
            return Mascot.Pose(lift: 0.025 * abs(sin(.pi * t / 0.35)))
        case .shake: // bursts of shaking, when he needs you
            let burst = t.truncatingRemainder(dividingBy: 1.4)
            guard burst < 0.5 else { return .still }
            let fade = 1 - burst / 0.5
            let jiggle = sin(2 * .pi * burst / 0.1)
            return Mascot.Pose(dx: 0.05 * fade * jiggle, tilt: 2.5 * fade * jiggle)
        case .breathe: // slow breaths, while he naps
            return Mascot.Pose(squash: 0.04 * (1 - cos(2 * .pi * t / 3.5)) / 2)
        case .wobble: // dizzy
            return Mascot.Pose(dx: 0.03 * cos(2 * .pi * t / 0.7), tilt: 7 * wave(0.7))
        case .swoon: // a dreamy sway, with heart eyes
            return Mascot.Pose(tilt: 5 * wave(1.2))
        case .giggle:
            return Mascot.Pose(lift: 0.02 * abs(sin(.pi * t / 0.14)), tilt: 2 * wave(0.28))
        case .lean(let degrees):
            return Mascot.Pose(tilt: degrees)
        case .walk: // a step every quarter second, rocking side to side
            return Mascot.Pose(lift: 0.025 * abs(sin(.pi * t / 0.25)), tilt: 3 * wave(0.5))
        case .run:
            return Mascot.Pose(lift: 0.03 * abs(sin(.pi * t / 0.14)), tilt: -5 + 2 * wave(0.28))
        case .tremble:
            return Mascot.Pose(dx: 0.012 * wave(0.07), tilt: 0.8 * wave(0.11))
        case .stretch:
            // Up tall for the first half, a flat squash, then settle.
            let p = min(1, t / 1.6)
            let squash = p < 0.5 ? -0.05 * sin(.pi * p / 0.5) : 0.1 * sin(.pi * (p - 0.5) / 0.5)
            return Mascot.Pose(lift: p < 0.5 ? 0.02 * sin(.pi * p / 0.5) : 0, tilt: 0, squash: squash)
        case .fidget: // a little wiggle now and then, when he's idle
            return Mascot.Pose(tilt: 4 * max(0, 1 - t) * wave(0.5))
        }
    }

    /// One bounce, from `p` 0 to 1: crouch down flat, then spring up a little taller.
    private static func hop(_ p: CGFloat) -> Mascot.Pose {
        let s = -sin(2 * .pi * p)
        return s < 0
            ? Mascot.Pose(lift: 0.03 * s, squash: -0.12 * s)
            : Mascot.Pose(lift: 0.035 * s, squash: -0.015 * s)
    }
}
