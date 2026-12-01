import Foundation
import IOKit.ps

/// CPU use across all cores, measured between two calls.
final class CPUMeter {
    private var previous: host_cpu_load_info?

    func percent() -> Int? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        defer { previous = info }
        guard let previous else { return nil }

        let now = info.cpu_ticks, before = previous.cpu_ticks
        let user = Double(now.0 &- before.0)
        let system = Double(now.1 &- before.1)
        let idle = Double(now.2 &- before.2)
        let nice = Double(now.3 &- before.3)
        let total = user + system + idle + nice
        guard total > 0 else { return nil }
        return Int(((user + system + nice) / total * 100).rounded())
    }
}

enum Battery {
    struct Reading {
        let percent: Int
        let isCharging: Bool
        let isPluggedIn: Bool
    }

    static func read() -> Reading? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  let current = description[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = description[kIOPSMaxCapacityKey] as? Int, maximum > 0 else { continue }
            return Reading(
                percent: current * 100 / maximum,
                isCharging: description[kIOPSIsChargingKey] as? Bool ?? false,
                isPluggedIn: description[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
            )
        }
        return nil
    }
}
