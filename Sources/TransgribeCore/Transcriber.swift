import AVFoundation
import Foundation

/// Orchestrates the transcription pipeline: audio source -> backend -> result.
public struct Transcriber: Sendable {
    private let backend: any TranscriptionBackend

    public init(backend: any TranscriptionBackend) {
        self.backend = backend
    }

    public enum TranscriberError: Error, LocalizedError {
        case noModelDownloaded
        case audioDurationUnavailable

        public var errorDescription: String? {
            switch self {
            case .noModelDownloaded:
                return "No model is downloaded. Run 'gribe models download <model-id>' first."
            case .audioDurationUnavailable:
                return "Could not determine audio duration."
            }
        }
    }

    /// Run the full transcription pipeline.
    /// - Parameters:
    ///   - modelProgress: Fraction (0–1) for model download, if needed.
    ///   - transcriptionProgress: Fraction (0–1) for transcription progress.
    public func transcribe(
        source: any AudioSource,
        modelId: String,
        language: String = "en",
        originalFile: String,
        modelProgress: (@Sendable (Double) -> Void)? = nil,
        transcriptionProgress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> TranscriptionResult {
        // Load audio
        let audioURL = try await source.loadAudio()
        defer { source.cleanup() }

        // Load model if needed
        if await !backend.isModelLoaded {
            try await backend.loadModel(modelId: modelId, progress: modelProgress)
        }

        // Get audio duration
        let duration = try audioDuration(url: audioURL)

        // Whisper processes audio in 30-second windows
        let totalWindows = max(Int(ceil(duration / 30.0)), 1)

        let onWindowProgress: (@Sendable (Int) -> Void)?
        if let transcriptionProgress {
            onWindowProgress = { windowId in
                let fraction = min(Double(windowId + 1) / Double(totalWindows), 1.0)
                transcriptionProgress(fraction)
            }
        } else {
            onWindowProgress = nil
        }

        // Transcribe
        let rawResult = try await backend.transcribe(audioURL: audioURL, onProgress: onWindowProgress)

        let resolvedLanguage = rawResult.detectedLanguage.isEmpty ? language : rawResult.detectedLanguage

        return TranscriptionResult(
            file: originalFile,
            model: modelId,
            language: resolvedLanguage,
            durationSeconds: duration,
            segments: rawResult.segments,
            text: rawResult.text
        )
    }

    private func audioDuration(url: URL) throws -> Double {
        let audioFile = try AVAudioFile(forReading: url)
        let sampleRate = audioFile.processingFormat.sampleRate
        guard sampleRate > 0 else {
            throw TranscriberError.audioDurationUnavailable
        }
        return Double(audioFile.length) / sampleRate
    }
}
