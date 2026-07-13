import Foundation
import Testing
@testable import TransgribeCore

@Suite("NemotronBackend")
struct NemotronBackendTests {
    @Test("name is Nemotron")
    func name() {
        let backend = NemotronBackend(logger: Logger(), language: "auto")
        #expect(backend.name == "Nemotron")
    }

    @Test("transcribe before load throws notLoaded")
    func notLoaded() async {
        let backend = NemotronBackend(logger: Logger(), language: "auto")
        await #expect(throws: NemotronBackend.BackendError.self) {
            _ = try await backend.transcribe(audioURL: URL(fileURLWithPath: "/tmp/none.wav"), onProgress: nil)
        }
    }
}
