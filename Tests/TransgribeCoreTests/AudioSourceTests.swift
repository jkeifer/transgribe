import Testing
@testable import TransgribeCore

@Suite("AudioSource")
struct AudioSourceTests {

    @Test("AudioFormat recognizes supported extensions")
    func supportedFormats() {
        #expect(AudioFormat.from(extension: "wav") == .wav)
        #expect(AudioFormat.from(extension: "mp3") == .mp3)
        #expect(AudioFormat.from(extension: "m4a") == .m4a)
        #expect(AudioFormat.from(extension: "mp4") == .mp4)
        #expect(AudioFormat.from(extension: "caf") == .caf)
        #expect(AudioFormat.from(extension: "aiff") == .aiff)
    }

    @Test("AudioFormat is case insensitive")
    func caseInsensitive() {
        #expect(AudioFormat.from(extension: "WAV") == .wav)
        #expect(AudioFormat.from(extension: "Mp3") == .mp3)
    }

    @Test("AudioFormat rejects unsupported extensions")
    func unsupportedFormats() {
        #expect(AudioFormat.from(extension: "txt") == nil)
        #expect(AudioFormat.from(extension: "pdf") == nil)
        #expect(AudioFormat.from(extension: "ogg") == nil)
    }

    @Test("supportedExtensions contains all formats")
    func allExtensions() {
        let extensions = AudioFormat.supportedExtensions
        #expect(extensions.contains("wav"))
        #expect(extensions.contains("mp3"))
        #expect(extensions.contains("m4a"))
        #expect(extensions.contains("mp4"))
        #expect(extensions.contains("caf"))
        #expect(extensions.contains("aiff"))
    }

    @Test("FileAudioSource throws for missing file")
    func missingFile() async {
        let source = FileAudioSource(path: "/nonexistent/path/audio.wav")
        do {
            _ = try await source.loadAudio()
            Issue.record("Should have thrown")
        } catch {
            #expect(error is AudioSourceError)
        }
    }
}
