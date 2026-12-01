import AppKit

/// Barkley's own interface sounds: short, soft taps, clicks, pops and chimes in the style of
/// modern phones and Macs. They're made in code when first played (pure tones and filtered
/// noise), so there are no recordings to download or license.
enum UISounds {
    struct Sound {
        /// What Settings saves, e.g. "ui.tap".
        let id: String
        let title: String
        let make: () -> [Double]
    }

    static let prefix = "ui."

    static let all: [Sound] = [
        Sound(id: prefix + "tap", title: "Tap") {
            mix([
                (0, noise(0.008, band: 3200, q: 1.2, decay: 0.0015), 0.6),
                (0, tone(0.03, from: 1500, to: 1100, decay: 0.008), 0.5),
            ])
        },
        Sound(id: prefix + "click", title: "Click") {
            mix([
                (0, noise(0.004, highPass: 2000, decay: 0.0008), 1),
                (0, tone(0.012, from: 2400, decay: 0.003), 0.35),
            ])
        },
        Sound(id: prefix + "tick", title: "Tick") {
            noise(0.006, band: 5500, q: 2, decay: 0.001)
        },
        Sound(id: prefix + "key", title: "Key") {
            mix([
                (0, noise(0.012, band: 1800, q: 0.8, decay: 0.002), 0.8),
                (0, tone(0.03, from: 150, to: 120, decay: 0.008), 0.6),
            ])
        },
        Sound(id: prefix + "softPop", title: "Soft pop") {
            mix([
                (0, tone(0.07, from: 820, to: 300, sweep: 0.025, decay: 0.015), 1),
                (0, noise(0.003, lowPass: 3000, decay: 0.001), 0.2),
            ])
        },
        Sound(id: prefix + "bubble", title: "Bubble") {
            tone(0.09, from: 350, to: 1100, sweep: 0.07, decay: 0.025, attack: 0.003)
        },
        Sound(id: prefix + "droplet", title: "Droplet") {
            tone(0.08, from: 1100, to: 2600, sweep: 0.035, decay: 0.018, attack: 0.002)
        },
        Sound(id: prefix + "knock", title: "Knock") {
            mix([
                (0, tone(0.08, from: 170, partials: [(1, 1, 0.025), (2.7, 0.5, 0.01)]), 1),
                (0, noise(0.006, lowPass: 1500, decay: 0.002), 0.4),
            ])
        },
        Sound(id: prefix + "wood", title: "Wood") {
            marimba(880, length: 0.2)
        },
        Sound(id: prefix + "pluck", title: "Pluck") {
            pluck(587, length: 0.35)
        },
        Sound(id: prefix + "glass", title: "Glass tap") {
            bell(1568, length: 0.45)
        },
        Sound(id: prefix + "switchOn", title: "Switch on") {
            mix([
                (0, tone(0.03, from: 700, decay: 0.01), 1),
                (0.045, tone(0.035, from: 1050, decay: 0.012), 1),
            ])
        },
        Sound(id: prefix + "switchOff", title: "Switch off") {
            mix([
                (0, tone(0.03, from: 1050, decay: 0.01), 1),
                (0.045, tone(0.035, from: 700, decay: 0.012), 1),
            ])
        },
        Sound(id: prefix + "swoosh", title: "Swoosh") {
            swoosh(0.18, from: 500, to: 3500)
        },
        Sound(id: prefix + "chime", title: "Chime") {
            mix([(0, bell(1319, length: 0.4), 1), (0.09, bell(1976, length: 0.4), 0.8)])
        },
        Sound(id: prefix + "success", title: "Success") {
            mix([
                (0, marimba(1047, length: 0.25), 1),
                (0.08, marimba(1319, length: 0.25), 1),
                (0.16, marimba(1568, length: 0.3), 1),
            ])
        },
        Sound(id: prefix + "notify", title: "Notify") {
            mix([(0, bell(784, length: 0.45), 1), (0.14, bell(1047, length: 0.5), 1)])
        },
        Sound(id: prefix + "nudge", title: "Nudge") {
            mix([
                (0, tone(0.07, from: 330, partials: [(1, 1, 0.03), (2, 0.2, 0.015)]), 1),
                (0.1, tone(0.07, from: 330, partials: [(1, 1, 0.03), (2, 0.2, 0.015)]), 1),
            ])
        },
    ]

    static func sound(_ id: String) -> Sound? { all.first { $0.id == id } }

    private static var cache: [String: NSSound] = [:]

    /// The sound, made on first use and kept.
    static func make(_ id: String) -> NSSound? {
        if let made = cache[id] { return made }
        guard let sound = sound(id), let made = NSSound(data: wav(finish(sound.make()))) else { return nil }
        cache[id] = made
        return made
    }

    // MARK: Building blocks

    static let sampleRate = 44_100.0

    private static func count(_ seconds: Double) -> Int { Int(seconds * sampleRate) }

    /// A tone made of partials (pitch ratio, loudness, how fast it fades in seconds), gliding
    /// from `from` to `to` hertz over `sweep` seconds.
    static func tone(
        _ length: Double, from: Double, to: Double? = nil, sweep: Double? = nil,
        partials: [(ratio: Double, gain: Double, decay: Double)]? = nil, decay: Double = 0.05, attack: Double = 0.001
    ) -> [Double] {
        let to = to ?? from
        let sweep = sweep ?? length
        let partials = partials ?? [(1, 1, decay)]
        var out = [Double](repeating: 0, count: count(length))
        var phases = [Double](repeating: 0, count: partials.count)
        for index in out.indices {
            let t = Double(index) / sampleRate
            let glide = min(1, t / sweep)
            let pitch = from * pow(to / from, glide)
            var sample = 0.0
            for (p, partial) in partials.enumerated() {
                phases[p] += 2 * .pi * pitch * partial.ratio / sampleRate
                sample += sin(phases[p]) * partial.gain * exp(-t / partial.decay)
            }
            out[index] = sample * min(1, t / attack)
        }
        return out
    }

    /// A woody mallet: a strong fundamental and a quickly fading overtone near four times it.
    static func marimba(_ pitch: Double, length: Double) -> [Double] {
        tone(length, from: pitch, partials: [(1, 1, 0.06), (3.98, 0.35, 0.015), (9.9, 0.08, 0.006)])
    }

    /// A small bell or glass: overtones that aren't whole multiples, each fading at its own pace.
    static func bell(_ pitch: Double, length: Double) -> [Double] {
        tone(length, from: pitch, partials: [(1, 1, 0.2), (2.76, 0.4, 0.09), (5.4, 0.15, 0.04), (8.9, 0.06, 0.02)])
    }

    /// A plucked string (Karplus–Strong): a burst of noise fed round a short, damped loop.
    static func pluck(_ pitch: Double, length: Double) -> [Double] {
        var random = Random(seed: 7)
        let period = max(2, Int(sampleRate / pitch))
        var loop = lowPass((0..<period).map { _ in random.next() }, cutoff: 4000)
        // Centre the burst on zero, or the loop keeps an offset that thumps.
        let offset = loop.reduce(0, +) / Double(period)
        loop = loop.map { $0 - offset }
        var out = [Double](repeating: 0, count: count(length))
        for index in out.indices {
            let slot = index % period
            let next = loop[(slot + 1) % period]
            out[index] = loop[slot]
            loop[slot] = 0.996 * 0.5 * (loop[slot] + next)
        }
        return out
    }

    /// A burst of noise, filtered to a band, or above or below a frequency.
    static func noise(_ length: Double, band: Double? = nil, q: Double = 1, highPass: Double? = nil,
                      lowPass cutoff: Double? = nil, decay: Double) -> [Double] {
        var random = Random(seed: UInt64(length * 1_000_000) &+ 11)
        var out = (0..<count(length)).map { _ in random.next() }
        if let band { out = bandPass(out, centre: { _ in band }, q: q) }
        if let highPass { out = zip(out, lowPass(out, cutoff: highPass)).map { $0 - $1 } }
        if let cutoff { out = lowPass(out, cutoff: cutoff) }
        return out.enumerated().map { index, sample in sample * exp(-Double(index) / sampleRate / decay) }
    }

    /// Noise through a band that slides up, swelling and fading: the sound of something moving past.
    static func swoosh(_ length: Double, from: Double, to: Double) -> [Double] {
        var random = Random(seed: 3)
        let raw = (0..<count(length)).map { _ in random.next() }
        let total = Double(raw.count)
        let filtered = bandPass(raw, centre: { index in from * pow(to / from, Double(index) / total) }, q: 0.9)
        return filtered.enumerated().map { index, sample in
            let shape = sin(.pi * Double(index) / total)
            return sample * shape * shape
        }
    }

    static func mix(_ layers: [(start: Double, samples: [Double], gain: Double)]) -> [Double] {
        let length = layers.map { count($0.start) + $0.samples.count }.max() ?? 0
        var out = [Double](repeating: 0, count: length)
        for layer in layers {
            let first = count(layer.start)
            for (index, sample) in layer.samples.enumerated() { out[first + index] += sample * layer.gain }
        }
        return out
    }

    // MARK: Filters

    private static func lowPass(_ input: [Double], cutoff: Double) -> [Double] {
        let a = 1 - exp(-2 * .pi * cutoff / sampleRate)
        var level = 0.0
        return input.map { sample in
            level += a * (sample - level)
            return level
        }
    }

    /// A band-pass biquad (from the Audio EQ Cookbook) whose centre can move.
    private static func bandPass(_ input: [Double], centre: (Int) -> Double, q: Double) -> [Double] {
        var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
        return input.enumerated().map { index, x in
            let w = 2 * .pi * min(centre(index), sampleRate * 0.45) / sampleRate
            let alpha = sin(w) / (2 * q)
            let a0 = 1 + alpha
            let y = (alpha * x - alpha * x2 + 2 * cos(w) * y1 - (1 - alpha) * y2) / a0
            x2 = x1; x1 = x; y2 = y1; y1 = y
            return y
        }
    }

    // MARK: Output

    /// Evens out the level, with headroom, and makes sure it ends at silence.
    static func finish(_ samples: [Double]) -> [Double] {
        let peak = samples.map(abs).max() ?? 0
        guard peak > 0 else { return samples }
        let fade = count(0.003)
        return samples.enumerated().map { index, sample in
            let tail = min(1, Double(samples.count - index) / Double(fade))
            return sample / peak * 0.7 * tail
        }
    }

    /// 16-bit mono WAV data.
    static func wav(_ samples: [Double]) -> Data {
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = UInt32(samples.count * 2)
        data.append(contentsOf: Array("RIFF".utf8)); append(36 + bytes)
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8)); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(sampleRate)); append(UInt32(sampleRate * 2)); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); append(bytes)
        for sample in samples { append(Int16(max(-1, min(1, sample)) * 32_000)) }
        return data
    }

    /// Repeatable noise, so a sound is the same every time.
    private struct Random {
        var state: UInt64
        init(seed: UInt64) { state = seed &* 6_364_136_223_846_793_005 &+ 1 }
        mutating func next() -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(state >> 11) / Double(1 << 53) * 2 - 1
        }
    }
}
