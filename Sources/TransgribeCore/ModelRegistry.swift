import Foundation

/// Parakeet TDT model version, decoupled from FluidAudio's `AsrModelVersion`.
public enum ParakeetVersion: String, Sendable, Equatable {
    case v2 // swiftlint:disable:this identifier_name
    case v3 // swiftlint:disable:this identifier_name
}

/// The engine that runs a given model.
public enum TranscriptionEngine: Sendable, Equatable {
    case whisperKit(variant: String)
    case nemotron(languageCode: String, chunkMs: Int)
    case parakeet(version: ParakeetVersion)
}

/// A model available for transcription.
public struct ModelInfo: Sendable {
    public let id: String
    public let engine: TranscriptionEngine
    public let sizeLabel: String
    public let estimatedBytes: Int64
    /// Short human-facing description shown by `gribe models info`.
    public let description: String

    /// Human-facing engine label for `gribe models info`.
    public var engineLabel: String {
        switch engine {
        case .whisperKit: "WhisperKit (CoreML)"
        case .nemotron: "Nemotron 3.5 ASR (FluidAudio/CoreML)"
        case let .parakeet(version): "Parakeet TDT \(version.rawValue) (FluidAudio/CoreML)"
        }
    }

    public init(
        id: String,
        engine: TranscriptionEngine,
        sizeLabel: String,
        estimatedBytes: Int64,
        description: String
    ) {
        self.id = id
        self.engine = engine
        self.sizeLabel = sizeLabel
        self.estimatedBytes = estimatedBytes
        self.description = description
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
            description: "English • fastest, lowest accuracy"
        ),
        ModelInfo(
            id: "whisper-small.en",
            engine: .whisperKit(variant: "small.en"),
            sizeLabel: "~250 MB",
            estimatedBytes: 250_000_000,
            description: "English • fast, basic accuracy"
        ),
        ModelInfo(
            id: "whisper-medium.en",
            engine: .whisperKit(variant: "medium.en"),
            sizeLabel: "~1.5 GB",
            estimatedBytes: 1_500_000_000,
            description: "English • balanced speed/accuracy"
        ),
        ModelInfo(
            id: "whisper-large-v3",
            engine: .whisperKit(variant: "large-v3-v20240930_626MB"),
            sizeLabel: "~626 MB",
            estimatedBytes: 626_000_000,
            description: "Multilingual • best Whisper accuracy, slower"
        ),
        ModelInfo(
            id: "nemotron-3.5-asr",
            engine: .nemotron(languageCode: "auto", chunkMs: 4480),
            sizeLabel: "~600 MB",
            estimatedBytes: 612_000_000,
            description: "Multilingual (40 langs) • streaming FastConformer/RNN-T"
        ),
        ModelInfo(
            id: "parakeet-v2",
            engine: .parakeet(version: .v2),
            sizeLabel: "~600 MB",
            estimatedBytes: 612_000_000,
            description: "English • fast batch, highest English accuracy"
        ),
        ModelInfo(
            id: "parakeet-v3",
            engine: .parakeet(version: .v3),
            sizeLabel: "~600 MB",
            estimatedBytes: 612_000_000,
            description: "Multilingual (25 langs) • fast batch, great for files"
        ),
    ]

    /// Environment variable that overrides the model storage directory.
    public static let modelsDirEnvVar = "TRANSGRIBE_MODELS_DIR"

    /// Resolve the model storage directory: `TRANSGRIBE_MODELS_DIR` → `models-dir` config
    /// → `$XDG_DATA_HOME/transgribe/models` → `~/.local/share/transgribe/models`.
    public static var modelsDirectory: URL {
        let configured = (try? Config.load())?.modelsDir
        return resolveModelsDirectory(environment: ProcessInfo.processInfo.environment, configured: configured)
    }

    /// Pure resolution logic behind `modelsDirectory`, injectable for tests.
    public static func resolveModelsDirectory(
        environment: [String: String],
        configured: String?,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> URL {
        if let override = environment[modelsDirEnvVar], !override.isEmpty {
            return expandPath(override, home: home)
        }
        if let configured, !configured.isEmpty {
            return expandPath(configured, home: home)
        }
        if let xdgData = environment["XDG_DATA_HOME"], !xdgData.isEmpty {
            return URL(fileURLWithPath: xdgData)
                .appendingPathComponent("transgribe")
                .appendingPathComponent("models")
        }
        return home.appendingPathComponent(".local/share/transgribe/models")
    }

    /// Expand a leading `~` to the home directory.
    static func expandPath(_ path: String, home: URL) -> URL {
        if path == "~" { return home }
        if path.hasPrefix("~/") { return home.appendingPathComponent(String(path.dropFirst(2))) }
        return URL(fileURLWithPath: path)
    }

    /// Download base handed to WhisperKit; it stores repos at `<base>/models/<org>/<repo>`.
    public static func whisperKitDownloadBase(in modelsDirectory: URL = modelsDirectory) -> URL {
        modelsDirectory.appendingPathComponent("whisperkit")
    }

    /// Look up a model by its ID.
    public static func model(forId id: String) -> ModelInfo? {
        availableModels.first { $0.id == id }
    }

    /// FluidAudio's on-disk repo folder name for the Nemotron CoreML model.
    /// This is FluidAudio's internal `Repo.nemotronMultilingual.folderName`, not the
    /// HuggingFace repo id — FluidAudio downloads to
    /// `<modelsDirectory>/<nemotronRepoFolder>/<languageDir>/<chunkMs>ms`.
    public static let nemotronRepoFolder = "nemotron-multilingual"

    /// Engine-specific on-disk directory for a model.
    public static func modelDirectory(for model: ModelInfo, in modelsDirectory: URL = modelsDirectory) -> URL {
        switch model.engine {
        case let .whisperKit(variant):
            whisperKitDownloadBase(in: modelsDirectory)
                .appendingPathComponent("models/argmaxinc/whisperkit-coreml/openai_whisper-\(variant)")
        case .nemotron:
            modelsDirectory.appendingPathComponent(nemotronRepoFolder)
        case let .parakeet(version):
            modelsDirectory.appendingPathComponent("parakeet-tdt-0.6b-\(version.rawValue)-coreml")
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

    /// Return all models with their download status.
    public static func modelsWithStatus() -> [(model: ModelInfo, status: ModelStatus)] {
        availableModels.map { ($0, status(of: $0)) }
    }

    /// Resolve which model id to use: the flag if given, else the configured default, else nil.
    public static func resolveModelId(flag: String?, configuredDefault: String?) -> String? {
        flag ?? configuredDefault
    }
}
