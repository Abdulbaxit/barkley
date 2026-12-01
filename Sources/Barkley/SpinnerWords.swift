import Foundation

/// What Barkley says while Claude works, like Claude Code's own spinner. Claude Code picks its
/// word on screen and doesn't share it, so Barkley picks his own: a new one each turn.
enum SpinnerWords {
    static let all = [
        "Thinking", "Pondering", "Tinkering", "Brewing", "Cooking", "Crafting", "Creating", "Musing",
        "Noodling", "Puttering", "Mulling", "Whittling", "Scheming", "Conjuring", "Weaving", "Untangling",
        "Polishing", "Sketching", "Figuring", "Plotting", "Simmering", "Stirring", "Juggling", "Wrangling",
        "Hatching", "Shaping", "Assembling", "Composing", "Computing", "Decoding", "Deliberating",
        "Contemplating", "Percolating", "Marinating", "Fiddling", "Tidying", "Building", "Puzzling",
        // Barkley's own
        "Sniffing around", "Fetching", "Digging", "Wagging", "Pawing through it", "Chasing it down",
        "Herding bits", "Chewing on it", "Burying a bone", "Nosing around", "Zooming",
    ]

    static func pick(avoiding previous: String? = nil) -> String {
        all.filter { $0 != previous }.randomElement() ?? "Thinking"
    }

    /// "12s", "1m 12s", "1h 4m", the way Claude Code counts.
    static func elapsed(since start: Date, until end: Date = Date()) -> String {
        let seconds = max(0, Int(end.timeIntervalSince(start)))
        if seconds < 60 { return "\(seconds)s" }
        if seconds < 3600 { return "\(seconds / 60)m \(seconds % 60)s" }
        return "\(seconds / 3600)h \(seconds % 3600 / 60)m"
    }
}
