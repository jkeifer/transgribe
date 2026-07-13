import Foundation
import Testing
@testable import TransgribeCore

@Suite("ParakeetBackend")
struct ParakeetBackendTests {
    @Test("name is Parakeet")
    func name() {
        #expect(ParakeetBackend(logger: Logger(), language: "auto").name == "Parakeet")
    }

    @Test("transcribe before load throws notLoaded")
    func notLoaded() async {
        let backend = ParakeetBackend(logger: Logger(), language: "auto")
        await #expect(throws: ParakeetBackend.BackendError.self) {
            _ = try await backend.transcribe(audioURL: URL(fileURLWithPath: "/tmp/none.wav"), onProgress: nil)
        }
    }
}
