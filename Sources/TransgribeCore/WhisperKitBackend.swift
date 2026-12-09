import Foundation
import WhisperKit

/// WhisperKit transcription backend using CoreML on Apple Neural Engine/GPU.
public actor WhisperKitBackend: TranscriptionBackend {
    private var whisperKit: WhisperKit?
    private var loadedModelId: String?
    private let logger: Logger
    private let stripMarkup: Bool
    private let language: String

    public init(logger: Logger = Logger(), stripMarkup: Bool = true, language: String = "auto") {
        self.logger = logger
        self.stripMarkup = stripMarkup
        self.language = language
    }

    public nonisolated var name: String {
        "WhisperKit"
    }

    /// Map a resolved language to WhisperKit's optional decode language ("auto" => detect).
    public static func whisperLanguage(from resolved: String) -> String? {
        resolved == "auto" ? nil : resolved
    }

    public var isModelLoaded: Bool {
        whisperKit != nil
    }

    public enum BackendError: Error, LocalizedError {
        case notLoaded
        case transcriptionFailed(String)

        public var errorDescription: String? {
            switch self {
            case .notLoaded:
                "No model is loaded. Call loadModel() first."
            case let .transcriptionFailed(msg):
                "Transcription failed: \(msg)"
            }
        }
    }

    public func loadModel(modelId: String, progress: (@Sendable (Double) -> Void)?) async throws {
        guard let modelInfo = ModelRegistry.model(forId: modelId),
              case let .whisperKit(variant) = modelInfo.engine
        else {
            throw BackendError.transcriptionFailed("Unknown or non-WhisperKit model: \(modelId)")
        }

        if loadedModelId == modelId, whisperKit != nil { return }

        logger.info("[whisperkit] loading model: \(variant)...\n")

        // Always pass an explicit folder: given only a variant name, WhisperKit would look in
        // (and download to) its own default location under ~/Documents.
        if ModelRegistry.status(of: modelInfo) != .downloaded {
            let downloader = ModelDownloader()
            try await downloader.download(model: modelInfo) { fraction, status in
                self.logger.progress("[whisperkit] downloading: \(status)")
                progress?(fraction)
            }
            logger.progressDone()
        }

        let config = WhisperKitConfig(
            downloadBase: ModelRegistry.whisperKitDownloadBase(),
            modelFolder: ModelRegistry.modelDirectory(for: modelInfo).path,
            computeOptions: ModelComputeOptions(
                audioEncoderCompute: .cpuAndNeuralEngine,
                textDecoderCompute: .cpuAndNeuralEngine
            )
        )

        whisperKit = try await WhisperKit(config)
        loadedModelId = modelId

        // Warmup: run silent audio to trigger CoreML compilation
        try await warmup()

        logger.info("[whisperkit] model ready: \(variant)\n")
    }

    public func transcribe(
        audioURL: URL,
        onProgress: (@Sendable (Int) -> Void)? = nil
    ) async throws -> RawTranscriptionResult {
        guard let whisperKit else { throw BackendError.notLoaded }

        var decodeOptions = DecodingOptions(skipSpecialTokens: stripMarkup)
        decodeOptions.language = Self.whisperLanguage(from: language)

        let callback: TranscriptionCallback? = if let onProgress {
            { progress in
                onProgress(progress.windowId)
                return true
            }
        } else {
            nil
        }

        let start = CFAbsoluteTimeGetCurrent()
        let results = try await whisperKit.transcribe(
            audioPath: audioURL.path,
            decodeOptions: decodeOptions,
            callback: callback
        )
        let elapsed = CFAbsoluteTimeGetCurrent() - start

        let segments = results.flatMap { result in
            result.segments.compactMap { segment in
                let cleaned = cleanSegmentText(
                    segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
                )
                guard !cleaned.isEmpty else { return nil as TranscriptionSegment? }
                return TranscriptionSegment(
                    start: Double(segment.start),
                    end: Double(segment.end),
                    text: cleaned
                )
            }
        }

        let text = segments.map(\.text).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let detectedLanguage = results.first?.language

        return RawTranscriptionResult(
            segments: segments,
            text: text,
            processingTime: elapsed,
            detectedLanguage: detectedLanguage
        )
    }

    /// Strip bracket annotations like [MUSIC], [BLANK_AUDIO], etc. when markup stripping is enabled.
    private func cleanSegmentText(_ text: String) -> String {
        guard stripMarkup else { return text }
        let stripped = text.replacingOccurrences(
            of: "\\[\\w+(?:\\s\\w+)*\\]",
            with: "",
            options: .regularExpression
        )
        return stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Run a short silent transcription to trigger CoreML compilation.
    private func warmup() async throws {
        guard let whisperKit else { return }
        let silence = [Float](repeating: 0, count: 16000)
        let start = CFAbsoluteTimeGetCurrent()
        _ = try await whisperKit.transcribe(audioArray: silence)
        let elapsed = CFAbsoluteTimeGetCurrent() - start
        logger.verbose("[whisperkit] warmup took \(String(format: "%.1f", elapsed))s\n")
    }
}
