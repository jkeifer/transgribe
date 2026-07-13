import Testing
@testable import TransgribeCore

@Suite("Nemotron segment coalescing")
struct NemotronSegmentsTests {
    @Test("empty tokens with text yields one full-span segment")
    func emptyTokens() {
        let segs = coalesceNemotronSegments([], fullText: "hello world", duration: 4.0)
        #expect(segs.count == 1)
        #expect(segs[0].text == "hello world")
        #expect(segs[0].start == 0)
        #expect(segs[0].end == 4.0)
    }

    @Test("empty tokens and empty text yields no segments")
    func emptyEverything() {
        #expect(coalesceNemotronSegments([], fullText: "", duration: 4.0).isEmpty)
    }

    @Test("splits on sentence-final punctuation, reconstructs word spacing")
    func sentenceSplit() {
        // SentencePiece word-boundary marker is "▁".
        let tokens = [
            TimedToken(text: "▁Hello", start: 0.0, end: 0.4),
            TimedToken(text: "▁there", start: 0.4, end: 0.8),
            TimedToken(text: ".", start: 0.8, end: 0.9),
            TimedToken(text: "▁Bye", start: 1.0, end: 1.4),
            TimedToken(text: "!", start: 1.4, end: 1.5),
        ]
        let segs = coalesceNemotronSegments(tokens, fullText: "Hello there. Bye!", duration: 2.0)
        #expect(segs.count == 2)
        #expect(segs[0].text == "Hello there.")
        #expect(segs[0].start == 0.0)
        #expect(segs[0].end == 0.9)
        #expect(segs[1].text == "Bye!")
        #expect(segs[1].start == 1.0)
        #expect(segs[1].end == 1.5)
    }

    @Test("trailing tokens without terminal punctuation form a final segment")
    func trailingSegment() {
        let tokens = [
            TimedToken(text: "▁no", start: 0.0, end: 0.3),
            TimedToken(text: "▁end", start: 0.3, end: 0.6),
        ]
        let segs = coalesceNemotronSegments(tokens, fullText: "no end", duration: 1.0)
        #expect(segs.count == 1)
        #expect(segs[0].text == "no end")
        #expect(segs[0].end == 0.6)
    }
}
