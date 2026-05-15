import Testing
@testable import TransgribeCore

@Suite("ModelRegistry")
struct ModelRegistryTests {

    @Test("all models have unique IDs")
    func uniqueIds() {
        let ids = ModelRegistry.availableModels.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test("all models have non-empty WhisperKit model names")
    func whisperKitModelNames() {
        for model in ModelRegistry.availableModels {
            #expect(!model.whisperKitModel.isEmpty)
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

    @Test("model lookup by ID works")
    func lookupById() {
        let model = ModelRegistry.model(forId: "whisper-tiny.en")
        #expect(model != nil)
        #expect(model?.whisperKitModel == "tiny.en")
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
}
