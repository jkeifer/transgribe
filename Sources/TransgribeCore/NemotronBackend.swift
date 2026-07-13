@preconcurrency import AVFoundation
import FluidAudio
import Foundation

/// Nemotron 3.5 ASR backend using FluidAudio's streaming CoreML manager,
/// driven in batch (feed the whole file, then finalize).
public actor NemotronBackend: TranscriptionBackend {
    private var manager: StreamingNemotronMultilingualAsrManager?
    private var loadedModelId: String?
    private let logger: Logger
    private let language: String

    public init(logger: Logger = Logger(), language: String = "auto") {
        self.logger = logger
        self.language = language
    }

    public nonisolated var name: String {
        "Nemotron"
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
            case let .transcriptionFailed(msg): "Transcription failed: \(msg)"
            }
        }
    }

    public func loadModel(modelId: String, progress: (@Sendable (Double) -> Void)?) async throws {
        guard let modelInfo = ModelRegistry.model(forId: modelId), case .nemotron = modelInfo.engine else {
            throw BackendError.transcriptionFailed("Unknown or non-Nemotron model: \(modelId)")
        }
        if loadedModelId == modelId, manager != nil { return }

        logger.info("[nemotron] loading model...\n")

        // Idempotent: downloads if missing, otherwise returns the cached variant dir.
        let downloader = ModelDownloader()
        let variantDir = try await downloader.download(model: modelInfo) { fraction, status in
            self.logger.progress("[nemotron] downloading: \(status)")
            progress?(fraction)
        }
        logger.progressDone()

        let mgr = StreamingNemotronMultilingualAsrManager()
        try await mgr.loadModels(from: variantDir)
        await mgr.setLanguage(language)
        manager = mgr
        loadedModelId = modelId
        logger.info("[nemotron] model ready\n")
    }

    public func transcribe(
        audioURL: URL,
        onProgress: (@Sendable (Int) -> Void)? = nil
    ) async throws -> RawTranscriptionResult {
        guard let manager else { throw BackendError.notLoaded }

        let samples = try Self.readSamples(from: audioURL)
        let start = CFAbsoluteTimeGetCurrent()

        // Feed audio in ~30s chunks so progress advances per window.
        let chunkSize = 16000 * 30
        var pos = 0
        var windowIndex = 0
        while pos < samples.count {
            let end = min(pos + chunkSize, samples.count)
            _ = try await manager.process(samples: Array(samples[pos ..< end]))
            onProgress?(windowIndex)
            windowIndex += 1
            pos = end
        }

        let (text, timings) = try await manager.finishWithTokenTimings()
        let detected = await manager.detectedLanguage() ?? ""
        await manager.cleanup()
        self.manager = nil
        loadedModelId = nil

        let elapsed = CFAbsoluteTimeGetCurrent() - start
        let duration = Double(samples.count) / 16000.0
        let tokens = timings.map { TimedToken(text: $0.token, start: $0.startTime, end: $0.endTime) }
        let segments = coalesceNemotronSegments(tokens, fullText: text, duration: duration)

        return RawTranscriptionResult(
            segments: segments,
            text: text.trimmingCharacters(in: .whitespacesAndNewlines),
            processingTime: elapsed,
            detectedLanguage: detected
        )
    }

    /// Read a 16kHz mono WAV into Float samples.
    private static func readSamples(from url: URL) throws -> [Float] {
        let file = try AVAudioFile(forReading: url)
        let format = file.processingFormat
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length)) else {
            throw BackendError.transcriptionFailed("Could not allocate audio buffer")
        }
        try file.read(into: buffer)
        guard let channel = buffer.floatChannelData?[0] else {
            throw BackendError.transcriptionFailed("Audio has no float channel data")
        }
        return Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
    }
}
