import Testing
@testable import TransgribeCore

@Suite("effectiveDefaultModel")
struct DefaultResolutionTests {
    private func model(_ id: String) -> ModelInfo {
        ModelRegistry.model(forId: id)!
    }

    @Test("configured + downloaded wins")
    func configuredDownloaded() {
        let picked = ModelRegistry
            .effectiveDefaultModel(configuredId: "whisper-small.en") {
                $0.id == "whisper-small.en" || $0.id == "whisper-tiny.en"
            }
        #expect(picked?.id == "whisper-small.en")
    }

    @Test("configured but not downloaded falls back to highest-rank downloaded")
    func configuredMissing() {
        let picked = ModelRegistry
            .effectiveDefaultModel(configuredId: "nemotron-3.5-asr") {
                $0.id == "whisper-tiny.en" || $0.id == "whisper-medium.en"
            }
        #expect(picked?.id == "whisper-medium.en")
    }

    @Test("no config picks highest-rank downloaded")
    func noConfig() {
        let picked = ModelRegistry
            .effectiveDefaultModel(configuredId: nil) { $0.id == "whisper-tiny.en" || $0.id == "nemotron-3.5-asr" }
        #expect(picked?.id == "nemotron-3.5-asr")
    }

    @Test("nothing downloaded returns nil")
    func nothingDownloaded() {
        let picked = ModelRegistry.effectiveDefaultModel(configuredId: "whisper-tiny.en") { _ in false }
        #expect(picked == nil)
    }
}
