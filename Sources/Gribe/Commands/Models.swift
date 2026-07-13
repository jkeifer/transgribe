import ArgumentParser
import Foundation
import TransgribeCore

struct ModelsCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "models",
        abstract: "Manage transcription models.",
        subcommands: [
            ListModels.self, DownloadModel.self, RemoveModel.self, ModelPath.self,
            ModelInfoCommand.self,
        ]
    )
}

struct ListModels: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "list",
        abstract: "Show available models and their download status."
    )

    func run() throws {
        let models = ModelRegistry.modelsWithStatus()
        let config = (try? Config.load()) ?? Config()
        let defaultModelId = config.defaultModel

        print("Available models:")
        print()

        let idWidth = models.map(\.model.id.count).max() ?? 20
        for (model, status) in models {
            let statusStr = status == .downloaded ? "[downloaded]" : "[not downloaded]"
            let defaultStr = (model.id == defaultModelId) ? "  (default)" : ""
            let paddedId = model.id.padding(toLength: idWidth, withPad: " ", startingAt: 0)
            print("  \(paddedId)  \(statusStr)\(defaultStr)")
        }
        print()
        print("Run 'gribe models info <id>' for details.")
    }
}

struct DownloadModel: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "download",
        abstract: "Download a model from HuggingFace."
    )

    @Argument(help: "The model ID to download (e.g. whisper-large-v3).")
    var modelId: String

    @Flag(name: .shortAndLong, help: "Increase output verbosity.")
    var verbose: Int

    @Flag(inversion: .prefixedNo, help: "Show download progress on stderr.")
    var progress: Bool = true

    @Flag(name: .long, help: "Re-download even if the model is already present.")
    var force: Bool = false

    func run() async throws {
        let logger = Logger(level: verbose, showProgress: progress)

        guard let model = ModelRegistry.model(forId: modelId) else {
            let available = ModelRegistry.availableModels.map(\.id).joined(separator: ", ")
            throw ValidationError("Unknown model '\(modelId)'. Available: \(available)")
        }

        if ModelRegistry.status(of: model) == .downloaded, !force {
            print("Model '\(modelId)' is already downloaded. Use --force to re-download.")
            return
        }

        if force, ModelRegistry.status(of: model) == .downloaded {
            try ModelRegistry.removeModel(model)
            logger.info("[gribe] removed existing model '\(modelId)'\n")
        }

        print("Downloading \(modelId) (\(model.sizeLabel))...")

        let downloader = ModelDownloader()
        let isTTY = logger.isTTY
        try await downloader.download(model: model) { fraction, status in
            if isTTY {
                let percent = Int(fraction * 100)
                let bar = String(repeating: "=", count: percent / 2)
                    + String(repeating: " ", count: 50 - percent / 2)
                logger.progress("  [\(bar)] \(percent)%  \(status)")
            } else {
                logger.progress(status)
            }
        }
        logger.progressDone()
        print("Model '\(modelId)' downloaded successfully.")
    }
}

struct RemoveModel: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "remove",
        abstract: "Delete a downloaded model."
    )

    @Argument(help: "The model ID to remove.")
    var modelId: String

    func run() throws {
        guard let model = ModelRegistry.model(forId: modelId) else {
            let available = ModelRegistry.availableModels.map(\.id).joined(separator: ", ")
            throw ValidationError("Unknown model '\(modelId)'. Available: \(available)")
        }

        if ModelRegistry.status(of: model) == .notDownloaded {
            print("Model '\(modelId)' is not downloaded.")
            return
        }

        try ModelRegistry.removeModel(model)
        print("Model '\(modelId)' removed.")
    }
}

struct ModelPath: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "path",
        abstract: "Print the model storage directory."
    )

    func run() throws {
        print(ModelRegistry.modelsDirectory.path)
    }
}

struct ModelInfoCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "info",
        abstract: "Show details for one model."
    )

    @Argument(help: "The model ID.")
    var modelId: String

    func run() throws {
        guard let model = ModelRegistry.model(forId: modelId) else {
            let available = ModelRegistry.availableModels.map(\.id).joined(separator: ", ")
            throw ValidationError("Unknown model '\(modelId)'. Available: \(available)")
        }
        let status = ModelRegistry.status(of: model)
        let statusStr = status == .downloaded ? "[downloaded]" : "[not downloaded]"
        print("\(model.id)   \(statusStr)")
        print("  Size:        \(model.sizeLabel)")
        print("  Engine:      \(model.engineLabel)")
        print("  Description: \(model.description)")
        if status == .downloaded {
            print("  Path:        \(ModelRegistry.modelDirectory(for: model).path)")
        }
    }
}
