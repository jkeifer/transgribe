import Foundation

/// Select the transcription backend for a model based on its engine.
public func makeBackend(
    for model: ModelInfo,
    logger: Logger,
    stripMarkup: Bool,
    language: String
) -> any TranscriptionBackend {
    switch model.engine {
    case .whisperKit:
        WhisperKitBackend(logger: logger, stripMarkup: stripMarkup, language: language)
    case .nemotron:
        NemotronBackend(logger: logger, language: language)
    case .parakeet:
        ParakeetBackend(logger: logger, language: language)
    }
}
