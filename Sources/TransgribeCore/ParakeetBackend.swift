@preconcurrency import AVFoundation
import FluidAudio
import Foundation

/// Parakeet TDT backend using FluidAudio's batch CoreML ASR.
public actor ParakeetBackend: TranscriptionBackend {
    private var manager: AsrManager?
    private var loadedModelId: String?
    private let logger: Logger
    private let language: String

    public init(logger: Logger = Logger(), language: String = "auto") {
        self.logger = logger
        self.language = language
    }

    public nonisolated var name: String {
        "Parakeet"
    }

    public var isModelLoaded: Bool {
        manager != nil
    }

    public enum BackendError: Error, LocalizedError {
        case notLoaded
        case transcriptionFailed(String)

        public var errorDescription: String? {
            switch self {
            case .notLoaded: "No model is loaded. Call loadModel() first."
            case let .transcriptionFailed(message): "Transcription failed: \(message)"
            }
        }
    }

    public func loadModel(modelId: String, progress: (@Sendable (Double) -> Void)?) async throws {
        guard let modelInfo = ModelRegistry.model(forId: modelId), case let .parakeet(version) = modelInfo.engine else {
            throw BackendError.transcriptionFailed("Unknown or non-Parakeet model: \(modelId)")
        }
        if loadedModelId == modelId, manager != nil { return }

        logger.info("[parakeet] loading model...\n")
        let downloader = ModelDownloader()
        let modelDir = try await downloader.download(model: modelInfo) { fraction, status in
            self.logger.progress("[parakeet] downloading: \(status)")
            progress?(fraction)
        }
        logger.progressDone()

        let models = try await AsrModels.load(from: modelDir, version: asrModelVersion(for: version))
        let asrManager = AsrManager()
        try await asrManager.loadModels(models)
        manager = asrManager
        loadedModelId = modelId
        logger.info("[parakeet] model ready\n")
    }

    public func transcribe(
        audioURL: URL,
        onProgress _: (@Sendable (Int) -> Void)? = nil
    ) async throws -> RawTranscriptionResult {
        guard let manager else { throw BackendError.notLoaded }

        let start = CFAbsoluteTimeGetCurrent()
        var decoderState = try TdtDecoderState()
        let result = try await manager.transcribe(
            audioURL,
            decoderState: &decoderState,
            language: Language(rawValue: language)
        )
        await manager.cleanup()
        self.manager = nil
        loadedModelId = nil

        let elapsed = CFAbsoluteTimeGetCurrent() - start
        let tokens = (result.tokenTimings ?? []).map {
            TimedToken(text: $0.token, start: $0.startTime, end: $0.endTime)
        }
        let segments = coalesceSegments(tokens, fullText: result.text, duration: result.duration)

        return RawTranscriptionResult(
            segments: segments,
            text: result.text.trimmingCharacters(in: .whitespacesAndNewlines),
            processingTime: elapsed,
            detectedLanguage: nil
        )
    }
}
