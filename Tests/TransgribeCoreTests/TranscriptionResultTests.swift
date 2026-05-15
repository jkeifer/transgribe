import Foundation
import Testing
@testable import TransgribeCore

@Suite("TranscriptionResult")
struct TranscriptionResultTests {

    @Test("TranscriptionSegment is Codable")
    func segmentCodable() throws {
        let segment = TranscriptionSegment(start: 1.5, end: 3.2, text: "Hello")
        let encoder = JSONEncoder()
        let data = try encoder.encode(segment)
        let decoder = JSONDecoder()
        let decoded = try decoder.decode(TranscriptionSegment.self, from: data)
        #expect(decoded.start == 1.5)
        #expect(decoded.end == 3.2)
        #expect(decoded.text == "Hello")
    }

    @Test("TranscriptionResult assembles text from segments")
    func resultAssembly() {
        let result = TranscriptionResult(
            file: "test.wav",
            model: "whisper-tiny.en",
            language: "en",
            durationSeconds: 10.0,
            segments: [
                TranscriptionSegment(start: 0, end: 5, text: "First part."),
                TranscriptionSegment(start: 5, end: 10, text: "Second part."),
            ],
            text: "First part. Second part."
        )
        #expect(result.text == "First part. Second part.")
        #expect(result.segments.count == 2)
        #expect(result.file == "test.wav")
        #expect(result.model == "whisper-tiny.en")
        #expect(result.language == "en")
        #expect(result.durationSeconds == 10.0)
    }
}
