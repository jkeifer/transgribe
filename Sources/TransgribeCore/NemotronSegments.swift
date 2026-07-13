import Foundation

/// A single decoded token with its time span, decoupled from FluidAudio's type
/// so the coalescing logic stays pure and testable.
public struct TimedToken: Sendable, Equatable {
    public let text: String
    public let start: Double
    public let end: Double

    public init(text: String, start: Double, end: Double) {
        self.text = text
        self.start = start
        self.end = end
    }
}

private let sentenceTerminators: Set<Character> = [".", "!", "?"]

/// Group decoded tokens into readable segments, splitting on sentence-final
/// punctuation. SentencePiece word-boundary markers ("▁") become spaces. Falls
/// back to a single full-span segment when there are no token timings.
public func coalesceNemotronSegments(
    _ tokens: [TimedToken],
    fullText: String,
    duration: Double
) -> [TranscriptionSegment] {
    guard !tokens.isEmpty else {
        let trimmed = fullText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? [] : [TranscriptionSegment(start: 0, end: duration, text: trimmed)]
    }

    var segments: [TranscriptionSegment] = []
    var current: [TimedToken] = []

    func flush() {
        guard let first = current.first, let last = current.last else { return }
        let text = current
            .map { $0.text.replacingOccurrences(of: "▁", with: " ") }
            .joined()
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespaces)
        if !text.isEmpty {
            segments.append(TranscriptionSegment(start: first.start, end: last.end, text: text))
        }
        current = []
    }

    for token in tokens {
        current.append(token)
        let trimmed = token.text.trimmingCharacters(in: .whitespaces)
        if let lastChar = trimmed.last, sentenceTerminators.contains(lastChar) {
            flush()
        }
    }
    flush()

    return segments
}
