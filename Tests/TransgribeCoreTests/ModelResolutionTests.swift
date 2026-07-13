import Testing
@testable import TransgribeCore

@Suite("resolveModelId")
struct ModelResolutionTests {
    @Test("flag wins over config") func flagWins() {
        #expect(ModelRegistry
            .resolveModelId(flag: "whisper-tiny.en", configuredDefault: "nemotron-3.5-asr") == "whisper-tiny.en")
    }

    @Test("config used when no flag") func configUsed() {
        #expect(ModelRegistry.resolveModelId(flag: nil, configuredDefault: "nemotron-3.5-asr") == "nemotron-3.5-asr")
    }

    @Test("nil when neither set") func neither() {
        #expect(ModelRegistry.resolveModelId(flag: nil, configuredDefault: nil) == nil)
    }
}
