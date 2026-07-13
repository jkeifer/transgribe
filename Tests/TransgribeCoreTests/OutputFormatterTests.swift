import Foundation
import Testing
@testable import TransgribeCore

@Suite("OutputFormatter")
struct OutputFormatterTests {
    let sampleResult = TranscriptionResult(
        file: "test.wav",
        model: "whisper-tiny.en",
        language: "en",
        durationSeconds: 12.5,
        segments: [
            TranscriptionSegment(start: 0.0, end: 4.2, text: "Hello, world."),
            TranscriptionSegment(start: 4.2, end: 8.1, text: "This is a test."),
        ],
        text: "Hello, world. This is a test."
    )

    @Test("JSON output is valid JSON")
    func jsonOutput() throws {
        let formatter = OutputFormatter()
        let output = try formatter.format(sampleResult, as: .json)

        let data = try #require(output.data(using: .utf8))
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(json["file"] as? String == "test.wav")
        #expect(json["model"] as? String == "whisper-tiny.en")
        #expect(json["language"] as? String == "en")
        #expect(json["duration_seconds"] as? Double == 12.5)
        #expect(json["text"] as? String == "Hello, world. This is a test.")

        let segments = try #require(json["segments"] as? [[String: Any]])
        #expect(segments.count == 2)
        #expect(segments[0]["start"] as? Double == 0.0)
        #expect(segments[0]["end"] as? Double == 4.2)
        #expect(segments[0]["text"] as? String == "Hello, world.")
    }

    @Test("text output is just the text field")
    func textOutput() throws {
        let formatter = OutputFormatter()
        let output = try formatter.format(sampleResult, as: .text)
        #expect(output == "Hello, world. This is a test.")
    }

    @Test("JSON output with empty segments")
    func jsonEmptySegments() throws {
        let result = TranscriptionResult(
            file: "empty.wav",
            model: "whisper-tiny.en",
            language: "en",
            durationSeconds: 0.0,
            segments: [],
            text: ""
        )
        let formatter = OutputFormatter()
        let output = try formatter.format(result, as: .json)
        let data = try #require(output.data(using: .utf8))
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect((json["segments"] as? [[String: Any]])?.isEmpty == true)
        #expect(json["text"] as? String == "")
    }

    @Test("JSON language is null when not detected")
    func jsonNullLanguage() throws {
        let result = TranscriptionResult(
            file: "a.wav", model: "parakeet-v3", language: nil,
            durationSeconds: 1.0, segments: [], text: "hi"
        )
        let json = try OutputFormatter().format(result, as: .json)
        let object = try #require(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        #expect(object["language"] is NSNull)
    }
}
