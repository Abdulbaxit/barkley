import Foundation

/// Finds the latest thing Claude wrote in a session's transcript (a JSONL file Claude Code
/// names in every hook event). Transcripts run to hundreds of megabytes, so only the end is read.
enum TranscriptReader {
    private static let tailBytes: UInt64 = 256 * 1024

    private static let timestamps: ISO8601DateFormatter = {
        let format = ISO8601DateFormatter()
        format.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return format
    }()

    /// The latest line Claude wrote, optionally only if it was written after `since`.
    static func latestLine(in path: String, since: Date? = nil) -> String? {
        read(path, since: since ?? .distantPast).line
    }

    /// The latest line Claude wrote since `since` (none without a date), and how many tokens of
    /// context its latest request used.
    static func read(_ path: String, since: Date?) -> (line: String?, contextTokens: Int?) {
        guard let file = FileHandle(forReadingAtPath: path) else { return (nil, nil) }
        defer { try? file.close() }
        let size = file.seekToEndOfFile()
        file.seek(toFileOffset: size > tailBytes ? size - tailBytes : 0)
        let data = file.readDataToEndOfFile()

        var found: String?
        var lookingForLine = since != nil
        var tokens: Int?
        // The first line is usually cut off by the seek, which the JSON check below drops.
        for line in data.split(separator: UInt8(ascii: "\n")).reversed() {
            guard let entry = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any],
                  entry["type"] as? String == "assistant",
                  entry["isSidechain"] as? Bool != true,
                  let message = entry["message"] as? [String: Any],
                  let content = message["content"] as? [[String: Any]] else { continue }
            if tokens == nil, let usage = message["usage"] as? [String: Any] {
                tokens = ["input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens", "output_tokens"]
                    .compactMap { usage[$0] as? Int }.reduce(0, +)
            }
            if lookingForLine {
                if let since, let stamp = (entry["timestamp"] as? String).flatMap(timestamps.date(from:)), stamp < since {
                    lookingForLine = false
                } else if let text = content.last(where: { $0["type"] as? String == "text" })?["text"] as? String,
                          let line = lastLine(of: text) {
                    found = line
                    lookingForLine = false
                }
            }
            if !lookingForLine, tokens != nil { break }
        }
        return (found, tokens)
    }

    /// The last non-empty line outside code blocks, without Markdown.
    static func lastLine(of text: String) -> String? {
        let prose = text.replacingOccurrences(of: "(?s)```.*?(```|$)", with: "", options: .regularExpression)
        let lines = prose.split(whereSeparator: \.isNewline)
            .map { clean(String($0)) }
            .filter { !$0.isEmpty && !$0.allSatisfy { "-|:".contains($0) || $0 == " " } }
        guard let line = lines.last else { return nil }
        return line.count > 300 ? String(line.prefix(299)) + "…" : line
    }

    private static func clean(_ line: String) -> String {
        var line = line.trimmingCharacters(in: .whitespaces)
        line = line.replacingOccurrences(of: #"^(#+|>|[-*+]|\d+\.)\s+"#, with: "", options: .regularExpression)
        for mark in ["**", "`", "__"] { line = line.replacingOccurrences(of: mark, with: "") }
        line = line.replacingOccurrences(of: #"\[([^\]]+)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
        return line.trimmingCharacters(in: .whitespaces)
    }
}
