import Foundation

/// Protocol for pluggable transcription backends.
public protocol TranscriptionBackend: Sendable {
    /// Human-readable name for this backend.
    var name: String { get }

    /// Whether a model is currently loaded and ready for transcription.
    var isModelLoaded: Bool { get async }

    /// Load a model by its identifier. Optionally report download/load progress.
    func loadModel(modelId: String, progress: (@Sendable (Double) -> Void)?) async throws

    /// Transcribe audio from a 16kHz mono WAV file URL.
    /// The optional `onProgress` callback receives the 0-based window index currently being processed.
    func transcribe(audioURL: URL, onProgress: (@Sendable (Int) -> Void)?) async throws -> RawTranscriptionResult
}

/// Raw result from a transcription backend, before being enriched with file metadata.
public struct RawTranscriptionResult: Sendable {
    public let segments: [TranscriptionSegment]
    public let text: String
    public let processingTime: Double
    /// Language detected by the backend, or nil if it reports none.
    public let detectedLanguage: String?

    public init(
        segments: [TranscriptionSegment],
        text: String,
        processingTime: Double,
        detectedLanguage: String? = nil
    ) {
        self.segments = segments
        self.text = text
        self.processingTime = processingTime
        self.detectedLanguage = detectedLanguage
    }
}
