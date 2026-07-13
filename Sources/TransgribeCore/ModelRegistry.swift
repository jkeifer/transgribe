import Foundation

/// The engine that runs a given model.
public enum TranscriptionEngine: Sendable, Equatable {
    case whisperKit(variant: String)
    case nemotron(languageCode: String, chunkMs: Int)
}

/// A model available for transcription.
public struct ModelInfo: Sendable {
    public let id: String
    public let engine: TranscriptionEngine
    public let sizeLabel: String
    public let estimatedBytes: Int64
    /// Higher values indicate better transcription accuracy.
    public let qualityRank: Int

    public init(id: String, engine: TranscriptionEngine, sizeLabel: String, estimatedBytes: Int64, qualityRank: Int) {
        self.id = id
        self.engine = engine
        self.sizeLabel = sizeLabel
        self.estimatedBytes = estimatedBytes
        self.qualityRank = qualityRank
    }
}

/// Download status of a model.
public enum ModelStatus: Sendable {
    case notDownloaded
    case downloaded
}

/// Registry of available transcription models with download state and path management.
public struct ModelRegistry: Sendable {
    /// All available models.
    public static let availableModels: [ModelInfo] = [
        ModelInfo(
            id: "whisper-tiny.en",
            engine: .whisperKit(variant: "tiny.en"),
            sizeLabel: "~153 MB",
            estimatedBytes: 153_000_000,
            qualityRank: 1
        ),
        ModelInfo(
            id: "whisper-small.en",
            engine: .whisperKit(variant: "small.en"),
            sizeLabel: "~250 MB",
            estimatedBytes: 250_000_000,
            qualityRank: 2
        ),
        ModelInfo(
            id: "whisper-medium.en",
            engine: .whisperKit(variant: "medium.en"),
            sizeLabel: "~1.5 GB",
            estimatedBytes: 1_500_000_000,
            qualityRank: 3
        ),
        ModelInfo(
            id: "whisper-large-v3",
            engine: .whisperKit(variant: "large-v3-v20240930_626MB"),
            sizeLabel: "~626 MB",
            estimatedBytes: 626_000_000,
            qualityRank: 4
        ),
        ModelInfo(
            id: "nemotron-3.5-asr",
            engine: .nemotron(languageCode: "auto", chunkMs: 4480),
            sizeLabel: "~600 MB",
            estimatedBytes: 612_000_000,
            qualityRank: 5
        ),
    ]

    /// Resolve the model storage directory following XDG Base Directory Specification.
    public static var modelsDirectory: URL {
        if let xdgData = ProcessInfo.processInfo.environment["XDG_DATA_HOME"], !xdgData.isEmpty {
            return URL(fileURLWithPath: xdgData)
                .appendingPathComponent("transgribe")
                .appendingPathComponent("models")
        }
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".local/share/transgribe/models")
    }

    /// Look up a model by its ID.
    public static func model(forId id: String) -> ModelInfo? {
        availableModels.first { $0.id == id }
    }

    /// HuggingFace repo folder name for the Nemotron CoreML model (last path
    /// component of `FluidInference/Nemotron-3.5-ASR-Streaming-Multilingual-0.6b-CoreML`).
    public static let nemotronRepoFolder = "Nemotron-3.5-ASR-Streaming-Multilingual-0.6b-CoreML"

    /// Engine-specific on-disk directory for a model.
    public static func modelDirectory(for model: ModelInfo) -> URL {
        switch model.engine {
        case let .whisperKit(variant):
            let fullName = "openai_whisper-\(variant)"
            return FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Documents/huggingface/models/argmaxinc/whisperkit-coreml/\(fullName)")
        case .nemotron:
            return modelsDirectory.appendingPathComponent(nemotronRepoFolder)
        }
    }

    /// Check whether a model is downloaded.
    public static func status(of model: ModelInfo) -> ModelStatus {
        FileManager.default.fileExists(atPath: modelDirectory(for: model).path) ? .downloaded : .notDownloaded
    }

    /// Delete a downloaded model's files.
    public static func removeModel(_ model: ModelInfo) throws {
        let dir = modelDirectory(for: model)
        if FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.removeItem(at: dir)
        }
    }

    /// Return the highest-quality downloaded model, or nil if none are downloaded.
    public static func bestDownloadedModel() -> ModelInfo? {
        availableModels
            .filter { status(of: $0) == .downloaded }
            .sorted { $0.qualityRank > $1.qualityRank }
            .first
    }

    /// Return all models with their download status.
    public static func modelsWithStatus() -> [(model: ModelInfo, status: ModelStatus)] {
        availableModels.map { ($0, status(of: $0)) }
    }

    /// Resolve the effective default model: the configured id if set and downloaded,
    /// otherwise the highest quality-ranked downloaded model, else nil.
    public static func effectiveDefaultModel(
        configuredId: String?,
        isDownloaded: (ModelInfo) -> Bool
    ) -> ModelInfo? {
        if let id = configuredId, let modelInfo = model(forId: id), isDownloaded(modelInfo) {
            return modelInfo
        }
        return availableModels
            .filter(isDownloaded)
            .sorted { $0.qualityRank > $1.qualityRank }
            .first
    }

    public static func effectiveDefaultModel(configuredId: String?) -> ModelInfo? {
        effectiveDefaultModel(configuredId: configuredId) { status(of: $0) == .downloaded }
    }
}
