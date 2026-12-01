import AppKit

/// Word suggestions from macOS's own spell checker, which runs on this Mac.
enum Suggestions {
    struct Suggestion {
        /// What the bar shows.
        let label: String
        /// What gets typed, after deleting `replacing` characters.
        let text: String
        let replacing: Int
    }

    /// Like Apple's: a few common openers before anything is typed.
    static let starters = ["I", "The", "I'm"].map { Suggestion(label: $0, text: $0 + " ", replacing: 0) }

    /// Completions for the word being typed, or corrections for the previous word just after a
    /// space.
    static func make(current: String, previous: String) -> [Suggestion] {
        if current.isEmpty {
            guard !previous.isEmpty, isMisspelled(previous) else { return [] }
            return guesses(for: previous).prefix(3).map {
                Suggestion(label: $0, text: $0 + " ", replacing: previous.count + 1)
            }
        }
        guard current.count >= 2 else { return [] }

        // Shorter completions first; they're usually the common words. A half-typed word always
        // looks misspelled, so corrections only come in when nothing completes it ("tomorow").
        var words = completions(for: current).filter { $0.count <= 16 }.enumerated()
            .sorted { ($0.element.count, $0.offset) < ($1.element.count, $1.offset) }
            .map(\.element)
        if words.count < 2, current.count >= 4, isMisspelled(current) { words += guesses(for: current).prefix(3) }

        var seen: Set<String> = [current.lowercased()]
        return words
            .filter { seen.insert($0.lowercased()).inserted }
            .prefix(4)
            .map { word in
                let shown = matchCase(word, to: current)
                return Suggestion(label: shown, text: shown + " ", replacing: current.count)
            }
    }

    private static func range(_ word: String) -> NSRange {
        NSRange(location: 0, length: (word as NSString).length)
    }

    /// Your first spelling language. Detecting it from a single short word goes wrong: "teh"
    /// passes as some other language.
    private static var language: String {
        NSSpellChecker.shared.userPreferredLanguages.first ?? "en"
    }

    private static func isMisspelled(_ word: String) -> Bool {
        NSSpellChecker.shared.checkSpelling(
            of: word, startingAt: 0, language: language, wrap: false, inSpellDocumentWithTag: 0, wordCount: nil
        ).location != NSNotFound
    }

    /// macOS's own best correction first, then its other guesses.
    private static func guesses(for word: String) -> [String] {
        let checker = NSSpellChecker.shared
        let best = checker.correction(forWordRange: range(word), in: word, language: language, inSpellDocumentWithTag: 0)
        let others = checker.guesses(forWordRange: range(word), in: word, language: language, inSpellDocumentWithTag: 0) ?? []
        return [best].compactMap { $0 } + others.filter { $0 != best }
    }

    private static func completions(for word: String) -> [String] {
        NSSpellChecker.shared.completions(forPartialWordRange: range(word), in: word, language: language, inSpellDocumentWithTag: 0) ?? []
    }

    private static func matchCase(_ word: String, to typed: String) -> String {
        guard let first = typed.first, first.isUppercase else { return word }
        return word.prefix(1).uppercased() + word.dropFirst()
    }
}
