import FluidAudio
import Testing
@testable import TransgribeCore

@Suite("FluidAudio link")
struct FluidAudioLinkTests {
    @Test("FluidAudio types are visible")
    func typesVisible() {
        // TokenTiming is a public FluidAudio type we rely on later.
        let timing = TokenTiming(token: "x", tokenId: 1, startTime: 0, endTime: 1, confidence: 1)
        #expect(timing.token == "x")
    }
}
