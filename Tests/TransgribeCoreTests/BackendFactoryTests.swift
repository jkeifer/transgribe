import Testing
@testable import TransgribeCore

@Suite("makeBackend")
struct BackendFactoryTests {
    @Test("whisper model yields WhisperKit backend")
    func whisper() throws {
        let model = try #require(ModelRegistry.model(forId: "whisper-tiny.en"))
        let backend = makeBackend(for: model, logger: Logger(), stripMarkup: true, language: "auto")
        #expect(backend.name == "WhisperKit")
    }

    @Test("nemotron model yields Nemotron backend")
    func nemotron() throws {
        let model = try #require(ModelRegistry.model(forId: "nemotron-3.5-asr"))
        let backend = makeBackend(for: model, logger: Logger(), stripMarkup: true, language: "auto")
        #expect(backend.name == "Nemotron")
    }

    @Test("parakeet model yields Parakeet backend")
    func parakeet() throws {
        let model = try #require(ModelRegistry.model(forId: "parakeet-v3"))
        let backend = makeBackend(for: model, logger: Logger(), stripMarkup: true, language: "auto")
        #expect(backend.name == "Parakeet")
    }
}
