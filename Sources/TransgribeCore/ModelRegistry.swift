import Foundation

/// A model available for transcription.
public struct ModelInfo: Sendable {
    public let id: String
    public let whisperKitModel: String
    public let sizeLabel: String
    public let estimatedBytes: Int64
    /// Higher values indicate better transcription accuracy.
    public let qualityRank: Int

    public init(id: String, whisperKitModel: String, sizeLabel: String, estimatedBytes: Int64, qualityRank: Int) {
        self.id = id
        self.whisperKitModel = whisperKitModel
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
            whisperKitModel: "tiny.en",
            sizeLabel: "~153 MB",
            estimatedBytes: 153_000_000,
            qualityRank: 1
        ),
        ModelInfo(
            id: "whisper-small.en",
            whisperKitModel: "small.en",
            sizeLabel: "~250 MB",
            estimatedBytes: 250_000_000,
            qualityRank: 2
        ),
        ModelInfo(
            id: "whisper-medium.en",
            whisperKitModel: "medium.en",
            sizeLabel: "~1.5 GB",
            estimatedBytes: 1_500_000_000,
            qualityRank: 3
        ),
        ModelInfo(
            id: "whisper-large-v3",
            whisperKitModel: "large-v3-v20240930_626MB",
            sizeLabel: "~626 MB",
            estimatedBytes: 626_000_000,
            qualityRank: 4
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

    /// Check whether a model is downloaded.
    /// WhisperKit stores models under ~/Documents/huggingface/models/argmaxinc/whisperkit-coreml/.
    public static func status(of model: ModelInfo) -> ModelStatus {
        let modelDir = whisperKitModelDirectory(for: model)
        return FileManager.default.fileExists(atPath: modelDir.path) ? .downloaded : .notDownloaded
    }

    /// Get the WhisperKit model storage directory for a specific model.
    public static func whisperKitModelDirectory(for model: ModelInfo) -> URL {
        let fullName = "openai_whisper-\(model.whisperKitModel)"
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents/huggingface/models/argmaxinc/whisperkit-coreml/\(fullName)")
    }

    /// Delete a downloaded model's files.
    public static func removeModel(_ model: ModelInfo) throws {
        let modelDir = whisperKitModelDirectory(for: model)
        if FileManager.default.fileExists(atPath: modelDir.path) {
            try FileManager.default.removeItem(at: modelDir)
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
}
