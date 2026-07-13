import Testing
@testable import TransgribeCore

@Suite("WhisperKit language mapping")
struct WhisperLanguageTests {
    @Test("auto maps to nil, explicit passes through")
    func mapping() {
        #expect(WhisperKitBackend.whisperLanguage(from: "auto") == nil)
        #expect(WhisperKitBackend.whisperLanguage(from: "en") == "en")
        #expect(WhisperKitBackend.whisperLanguage(from: "de") == "de")
    }
}
