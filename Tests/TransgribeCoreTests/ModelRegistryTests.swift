import Foundation
import Testing
@testable import TransgribeCore

@Suite("ModelRegistry")
struct ModelRegistryTests {
    @Test("all models have unique IDs")
    func uniqueIds() {
        let ids = ModelRegistry.availableModels.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test("all models have a transcription engine with non-empty config")
    func engines() {
        for model in ModelRegistry.availableModels {
            switch model.engine {
            case let .whisperKit(variant):
                #expect(!variant.isEmpty)
            case let .nemotron(languageCode, chunkMs):
                #expect(!languageCode.isEmpty)
                #expect(chunkMs > 0)
            case let .parakeet(version):
                #expect(!version.rawValue.isEmpty)
            }
        }
    }

    @Test("all models have size labels")
    func sizeLabels() {
        for model in ModelRegistry.availableModels {
            #expect(!model.sizeLabel.isEmpty)
            #expect(model.sizeLabel.contains("MB") || model.sizeLabel.contains("GB"))
        }
    }

    @Test("all models have positive estimated bytes")
    func estimatedBytes() {
        for model in ModelRegistry.availableModels {
            #expect(model.estimatedBytes > 0)
        }
    }

    @Test("model lookup by ID returns the expected engine")
    func lookupById() {
        let model = ModelRegistry.model(forId: "whisper-tiny.en")
        #expect(model != nil)
        #expect(model?.engine == .whisperKit(variant: "tiny.en"))
    }

    @Test("model lookup with unknown ID returns nil")
    func lookupUnknown() {
        let model = ModelRegistry.model(forId: "nonexistent-model")
        #expect(model == nil)
    }

    @Test("modelsWithStatus returns all models")
    func modelsWithStatus() {
        let results = ModelRegistry.modelsWithStatus()
        #expect(results.count == ModelRegistry.availableModels.count)
    }

    @Test("models directory follows XDG spec")
    func modelsDirectory() {
        let path = ModelRegistry.modelsDirectory.path
        #expect(path.contains("transgribe/models"))
    }

    @Test("expected models are available")
    func expectedModels() {
        let ids = Set(ModelRegistry.availableModels.map(\.id))
        #expect(ids.contains("whisper-tiny.en"))
        #expect(ids.contains("whisper-small.en"))
        #expect(ids.contains("whisper-medium.en"))
        #expect(ids.contains("whisper-large-v3"))
    }

    @Test("nemotron model is present")
    func nemotronRegistered() {
        let ids = Set(ModelRegistry.availableModels.map(\.id))
        #expect(ids.contains("nemotron-3.5-asr"))
    }

    @Test("nemotron model directory is under the XDG models dir")
    func nemotronDirectory() throws {
        let model = try #require(ModelRegistry.model(forId: "nemotron-3.5-asr"))
        let path = ModelRegistry.modelDirectory(for: model).path
        #expect(path.contains("transgribe/models"))
        #expect(path.hasSuffix("nemotron-multilingual"))
    }

    @Test("every model has a non-empty description")
    func descriptions() {
        for model in ModelRegistry.availableModels {
            #expect(!model.description.isEmpty)
        }
    }

    @Test("parakeet models are registered under the XDG models dir")
    func parakeetModels() throws {
        let expectedSuffixes = [
            "parakeet-v2": "parakeet-tdt-0.6b-v2-coreml",
            "parakeet-v3": "parakeet-tdt-0.6b-v3-coreml",
        ]
        for (id, expectedSuffix) in expectedSuffixes {
            let model = ModelRegistry.model(forId: id)
            #expect(model != nil)
            let path = try ModelRegistry.modelDirectory(for: #require(model)).path
            #expect(path.contains("transgribe/models"))
            #expect(path.hasSuffix(expectedSuffix))
        }
    }

    @Test("engineLabel is non-empty for every model")
    func engineLabels() {
        for model in ModelRegistry.availableModels {
            #expect(!model.engineLabel.isEmpty)
        }
    }

    @Test("models directory resolution order: env > config > XDG > default")
    func modelsDirectoryResolution() {
        let home = URL(fileURLWithPath: "/Users/test")
        let resolve = { (env: [String: String], configured: String?) in
            ModelRegistry.resolveModelsDirectory(environment: env, configured: configured, home: home).path
        }
        #expect(resolve([:], nil) == "/Users/test/.local/share/transgribe/models")
        #expect(resolve(["XDG_DATA_HOME": "/data"], nil) == "/data/transgribe/models")
        #expect(resolve(["XDG_DATA_HOME": "/data"], "~/.config/transgribe/models")
            == "/Users/test/.config/transgribe/models")
        #expect(resolve(["XDG_DATA_HOME": "/data", "TRANSGRIBE_MODELS_DIR": "/override"], "/cfg") == "/override")
        #expect(resolve(["TRANSGRIBE_MODELS_DIR": ""], "") == "/Users/test/.local/share/transgribe/models")
    }

    @Test("whisper model directory is under the models dir")
    func whisperDirectory() throws {
        let model = try #require(ModelRegistry.model(forId: "whisper-tiny.en"))
        let base = URL(fileURLWithPath: "/models")
        let path = ModelRegistry.modelDirectory(for: model, in: base).path
        #expect(path == "/models/whisperkit/models/argmaxinc/whisperkit-coreml/openai_whisper-tiny.en")
    }
}
