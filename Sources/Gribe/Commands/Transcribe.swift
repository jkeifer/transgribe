import ArgumentParser
import Foundation
import TransgribeCore

struct TranscribeCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "transcribe",
        abstract: "Transcribe an audio file."
    )

    @Argument(help: "Path to the audio file to transcribe.")
    var file: String

    @Option(name: .long, help: "Model to use (default: highest quality downloaded model).")
    var model: String?

    @Option(name: .long, help: "Output format: json, text (default: text or configured default-format).")
    var format: String?

    @Option(name: .long, help: "Language hint (default: auto, or configured default-language).")
    var language: String?

    @Flag(name: .shortAndLong, help: "Increase output verbosity (-v for status, -vv for extra detail).")
    var verbose: Int

    @Flag(inversion: .prefixedNo, help: "Show progress bar on stderr during transcription.")
    var progress: Bool = true

    @Flag(inversion: .prefixedNo, help: "Include model markup in output (e.g. [MUSIC], [BLANK_AUDIO]).")
    var includeMarkup: Bool?

    func run() async throws {
        let logger = Logger(level: verbose, showProgress: progress)
        let config = (try? Config.load()) ?? Config()

        let resolvedFormat = Config.resolveFormat(flag: format, config: config.defaultFormat)
        let outputFormat = try resolveOutputFormat(resolvedFormat)
        let resolvedLanguage = Config.resolveLanguage(flag: language, config: config.defaultLanguage)
        let stripMarkup = !Config.resolveIncludeMarkup(flag: includeMarkup, config: config.defaultIncludeMarkup)

        let fileURL = try resolveFileURL()
        let modelId = try resolveModelId(config: config, logger: logger)
        let modelInfo = ModelRegistry.model(forId: modelId)!

        let source = FileAudioSource(url: fileURL)
        let backend = makeBackend(for: modelInfo, logger: logger, stripMarkup: stripMarkup, language: resolvedLanguage)
        let transcriber = Transcriber(backend: backend)

        let result = try await runTranscription(
            transcriber: transcriber,
            source: source,
            modelId: modelId,
            fileURL: fileURL,
            logger: logger,
            language: resolvedLanguage
        )

        if result.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            logger.info("[gribe] warning: transcription produced no text — the audio may be silent or unrecognizable\n")
        }

        let formatter = OutputFormatter()
        try print(formatter.format(result, as: outputFormat))
    }

    private func resolveOutputFormat(_ format: String) throws -> OutputFormat {
        guard let outputFormat = OutputFormat(rawValue: format) else {
            throw ValidationError(
                "Unknown format '\(format)'. Available: "
                    + OutputFormat.allCases.map(\.rawValue).joined(separator: ", ")
            )
        }
        return outputFormat
    }

    private func resolveFileURL() throws -> URL {
        let filePath: String = if file.hasPrefix("/") || file.hasPrefix("~") {
            NSString(string: file).expandingTildeInPath
        } else {
            FileManager.default.currentDirectoryPath + "/" + file
        }

        let fileURL = URL(fileURLWithPath: filePath)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw ValidationError("File not found: \(filePath)")
        }

        let ext = fileURL.pathExtension.lowercased()
        guard AudioFormat.from(extension: ext) != nil else {
            throw ValidationError(
                "Unsupported audio format: .\(ext). Supported: "
                    + AudioFormat.supportedExtensions.joined(separator: ", ")
            )
        }

        return fileURL
    }

    private func resolveModelId(config: Config, logger: Logger) throws -> String {
        if let specified = model {
            guard ModelRegistry.model(forId: specified) != nil else {
                let available = ModelRegistry.availableModels.map(\.id).joined(separator: ", ")
                throw ValidationError("Unknown model '\(specified)'. Available: \(available)")
            }
            return specified
        }

        // Warn if a configured default-model is set but not downloaded.
        if let configured = config.defaultModel, let configuredModel = ModelRegistry.model(forId: configured) {
            if ModelRegistry.status(of: configuredModel) != .downloaded {
                logger.info("[gribe] configured default-model '\(configured)' is not downloaded — falling back\n")
            }
        }

        guard let selected = ModelRegistry.effectiveDefaultModel(configuredId: config.defaultModel) else {
            throw ValidationError(
                "No models downloaded. Run 'gribe models download <model-id>' first.\n"
                    + "Available models: \(ModelRegistry.availableModels.map(\.id).joined(separator: ", "))"
            )
        }
        logger.info("[gribe] using model: \(selected.id)\n")
        return selected.id
    }

    // swiftlint:disable:next function_parameter_count
    private func runTranscription(
        transcriber: Transcriber,
        source: FileAudioSource,
        modelId: String,
        fileURL: URL,
        logger: Logger,
        language: String
    ) async throws -> TranscriptionResult {
        let isTTY = logger.isTTY
        do {
            return try await transcriber.transcribe(
                source: source,
                modelId: modelId,
                language: language,
                originalFile: fileURL.lastPathComponent,
                transcriptionProgress: { fraction in
                    if isTTY {
                        let percent = Int(fraction * 100)
                        let bar = String(repeating: "=", count: percent / 2)
                            + String(repeating: " ", count: 50 - percent / 2)
                        logger.progress("[gribe] transcribing [\(bar)] \(percent)%")
                    } else {
                        logger.progress("[gribe] transcribing \(Int(fraction * 100))%")
                    }
                }
            )
        } catch let error as WhisperKitBackend.BackendError {
            logger.progressDone()
            throw ValidationError("Transcription error: \(error.localizedDescription)")
        } catch let error as NemotronBackend.BackendError {
            logger.progressDone()
            throw ValidationError("Transcription error: \(error.localizedDescription)")
        } catch let error as AudioSourceError {
            logger.progressDone()
            throw ValidationError("Audio error: \(error.localizedDescription)")
        } catch let error as Transcriber.TranscriberError {
            logger.progressDone()
            throw ValidationError("\(error.localizedDescription)")
        }
    }
}
