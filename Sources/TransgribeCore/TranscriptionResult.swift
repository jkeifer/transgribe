import Foundation

/// A single segment of transcribed audio with timing information.
public struct TranscriptionSegment: Codable, Sendable {
    public let start: Double
    public let end: Double
    public let text: String

    public init(start: Double, end: Double, text: String) {
        self.start = start
        self.end = end
        self.text = text
    }
}

/// The complete result of a transcription operation.
public struct TranscriptionResult: Sendable {
    public let file: String
    public let model: String
    public let language: String?
    public let durationSeconds: Double
    public let segments: [TranscriptionSegment]
    public let text: String

    public init(
        file: String,
        model: String,
        language: String?,
        durationSeconds: Double,
        segments: [TranscriptionSegment],
        text: String
    ) {
        self.file = file
        self.model = model
        self.language = language
        self.durationSeconds = durationSeconds
        self.segments = segments
        self.text = text
    }
}
