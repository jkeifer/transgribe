import Foundation
import Testing
@testable import TransgribeCore

@Suite("Config")
struct ConfigTests {
    private func tempDir() -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test("parse ignores blanks and comments, splits on first =")
    func parse() {
        let cfg = Config.parse("""
        # a comment
        default-model = nemotron-3.5-asr

        default-language = en-US
        """)
        #expect(cfg.defaultModel == "nemotron-3.5-asr")
        #expect(cfg.defaultLanguage == "en-US")
    }

    @Test("unknown keys are dropped on parse")
    func parseUnknown() {
        let cfg = Config.parse("bogus-key = x\ndefault-format = json\n")
        #expect(cfg.defaultFormat == "json")
        #expect(cfg.allSettings().count == 1)
    }

    @Test("serialize round-trips through parse")
    func roundTrip() {
        var cfg = Config()
        cfg.setValue("json", forKey: .defaultFormat)
        cfg.setValue("true", forKey: .defaultIncludeMarkup)
        let reparsed = Config.parse(cfg.serialize())
        #expect(reparsed == cfg)
        #expect(reparsed.defaultIncludeMarkup == true)
    }

    @Test("save then load round-trips on disk")
    func saveLoad() throws {
        let base = tempDir()
        var cfg = Config()
        cfg.setValue("whisper-small.en", forKey: .defaultModel)
        try cfg.save(base: base)
        let loaded = try Config.load(base: base)
        #expect(loaded.defaultModel == "whisper-small.en")
    }

    @Test("load returns empty config when file missing")
    func loadMissing() throws {
        let loaded = try Config.load(base: tempDir())
        #expect(loaded.allSettings().isEmpty)
    }

    @Test("removeValue clears a key")
    func remove() {
        var cfg = Config()
        cfg.setValue("json", forKey: .defaultFormat)
        cfg.removeValue(forKey: .defaultFormat)
        #expect(cfg.defaultFormat == nil)
    }

    @Test("configFileURL is <base>/transgribe/config")
    func fileURL() {
        let base = URL(fileURLWithPath: "/tmp/x")
        #expect(Config.configFileURL(base: base).path == "/tmp/x/transgribe/config")
    }

    @Test("resolvers prefer flag then config then built-in default")
    func resolvers() {
        #expect(Config.resolveLanguage(flag: "de", config: "en") == "de")
        #expect(Config.resolveLanguage(flag: nil, config: "en") == "en")
        #expect(Config.resolveLanguage(flag: nil, config: nil) == "auto")
        #expect(Config.resolveFormat(flag: nil, config: nil) == "text")
        #expect(Config.resolveIncludeMarkup(flag: nil, config: true) == true)
        #expect(Config.resolveIncludeMarkup(flag: false, config: true) == false)
        #expect(Config.resolveIncludeMarkup(flag: nil, config: nil) == false)
    }
}
