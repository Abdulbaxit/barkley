import AppKit
import IOKit

/// Clicks the trackpad's Taptic Engine. The Touch Bar has no motor of its own, so this is how
/// a tap on it can be felt (the approach HapticKey and MTMR use).
final class Haptics {
    /// The raw values are MultitouchSupport's built-in actuation IDs (Max is two strong ones).
    enum Strength: Int32, CaseIterable {
        case light = 3
        case medium = 4
        case strong = 6
        case max = 99

        var title: String {
            switch self {
            case .light: return "Light"
            case .medium: return "Medium"
            case .strong: return "Strong"
            case .max: return "Max"
            }
        }

        fileprivate var actuations: [Int32] {
            self == .max ? [6, 6] : [rawValue]
        }
    }

    static let shared = Haptics()

    var enabled = true
    var strength: Strength = .strong

    private typealias Create = @convention(c) (UInt64) -> Unmanaged<CFTypeRef>?
    private typealias OpenClose = @convention(c) (CFTypeRef) -> Int32
    private typealias Actuate = @convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32

    private let create: Create?
    private let open: OpenClose?
    private let close: OpenClose?
    private let actuate: Actuate?
    private var actuator: CFTypeRef?

    var isAvailable: Bool { actuator != nil }

    private init() {
        let handle = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY)
        func load<T>(_ name: String, _: T.Type) -> T? {
            guard let handle, let symbol = dlsym(handle, name) else { return nil }
            return unsafeBitCast(symbol, to: T.self)
        }
        create = load("MTActuatorCreateFromDeviceID", Create.self)
        open = load("MTActuatorOpen", OpenClose.self)
        close = load("MTActuatorClose", OpenClose.self)
        actuate = load("MTActuatorActuate", Actuate.self)
        actuator = findActuator()
    }

    /// A tap on one of Barkley's buttons: a click, and the tap sound unless `sound` is false.
    func tap(sound: Bool = true) {
        play(strength)
        if sound { Sounds.shared.play(.button) }
    }

    /// Something needs you: two of the firmest clicks.
    func alert() {
        play(.max)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { self.play(.max) }
    }

    /// Something finished: one click a step softer than your taps.
    func done() { play(strength == .light ? .light : .medium) }

    func play(_ strength: Strength) {
        for (index, actuation) in strength.actuations.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.025 * Double(index)) { self.actuate(actuation) }
        }
    }

    /// HapticKey passes 2.0 as the last value for a press; with 0 the click is noticeably weaker.
    private func actuate(_ actuation: Int32) {
        guard enabled, let actuator, let open, let actuate, let close else { return }
        guard open(actuator) == KERN_SUCCESS else {
            self.actuator = findActuator()
            return
        }
        _ = actuate(actuator, actuation, 0, 0, 2.0)
        _ = close(actuator)
    }

    /// Every AppleMultitouchDevice has a "Multitouch ID"; the trackpad's is the one whose
    /// actuator opens (the Touch Bar's digitiser has none).
    private func findActuator() -> CFTypeRef? {
        guard let create, let open, let close else { return nil }
        for id in Self.multitouchIDs() {
            guard let actuator = create(id)?.takeRetainedValue() else { continue }
            if open(actuator) == KERN_SUCCESS {
                _ = close(actuator)
                return actuator
            }
        }
        return nil
    }

    private static func multitouchIDs() -> [UInt64] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleMultitouchDevice"), &iterator) == KERN_SUCCESS else {
            return []
        }
        defer { IOObjectRelease(iterator) }
        var ids: [UInt64] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            if let value = IORegistryEntryCreateCFProperty(service, "Multitouch ID" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? NSNumber {
                ids.append(value.uint64Value)
            }
        }
        return ids
    }
}
