import Testing
@testable import TransgribeCore

@Suite("Parakeet version mapping")
struct ParakeetSupportTests {
    @Test("maps to FluidAudio versions by blankId")
    func mapping() {
        #expect(asrModelVersion(for: .v2).blankId == 1024)
        #expect(asrModelVersion(for: .v3).blankId == 8192)
    }
}
