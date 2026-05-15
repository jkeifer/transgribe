@preconcurrency import AVFoundation
import Foundation

/// Protocol for pluggable audio sources.
/// Implementations provide audio as a 16kHz mono WAV file URL.
public protocol AudioSource: Sendable {
    /// Load the audio and return a URL to a 16kHz mono WAV file.
    func loadAudio() async throws -> URL

    /// Remove any temporary files created by `loadAudio()`.
    func cleanup()
}

/// Supported audio file formats.
public enum AudioFormat: String, CaseIterable, Sendable {
    case wav, mp3, m4a, mp4, caf, aiff

    public static func from(extension ext: String) -> AudioFormat? {
        AudioFormat(rawValue: ext.lowercased())
    }

    public static var supportedExtensions: [String] {
        allCases.map(\.rawValue)
    }
}

public enum AudioSourceError: Error, LocalizedError {
    case fileNotFound(String)
    case unsupportedFormat(String)
    case conversionFailed(String)

    public var errorDescription: String? {
        switch self {
        case let .fileNotFound(path):
            "Audio file not found: \(path)"
        case let .unsupportedFormat(ext):
            "Unsupported audio format: \(ext). Supported: \(AudioFormat.supportedExtensions.joined(separator: ", "))"
        case let .conversionFailed(msg):
            "Audio conversion failed: \(msg)"
        }
    }
}

/// Audio source that reads from a local file and converts to 16kHz mono WAV.
public final class FileAudioSource: AudioSource, @unchecked Sendable {
    public let fileURL: URL
    private var tempFileURL: URL?

    public init(path: String) {
        fileURL = URL(fileURLWithPath: path).standardizedFileURL
    }

    public init(url: URL) {
        fileURL = url.standardizedFileURL
    }

    public func loadAudio() async throws -> URL {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: fileURL.path) else {
            throw AudioSourceError.fileNotFound(fileURL.path)
        }

        let ext = fileURL.pathExtension.lowercased()
        guard AudioFormat.from(extension: ext) != nil else {
            throw AudioSourceError.unsupportedFormat(ext)
        }

        // If already a WAV, check if it's already 16kHz mono — if so, use directly
        if ext == "wav", let sourceFile = try? AVAudioFile(forReading: fileURL) {
            let format = sourceFile.processingFormat
            if format.sampleRate == 16000, format.channelCount == 1 {
                return fileURL
            }
        }

        let converted = try await convertTo16kHzMonoWAV(fileURL)
        tempFileURL = converted
        return converted
    }

    public func cleanup() {
        guard let url = tempFileURL else { return }
        try? FileManager.default.removeItem(at: url)
        tempFileURL = nil
    }

    // swiftlint:disable:next function_body_length
    private func convertTo16kHzMonoWAV(_ inputURL: URL) async throws -> URL {
        let sourceFile: AVAudioFile
        do {
            sourceFile = try AVAudioFile(forReading: inputURL)
        } catch {
            throw AudioSourceError.conversionFailed("Cannot read audio file: \(error.localizedDescription)")
        }

        let targetSampleRate: Double = 16000
        let targetChannels: AVAudioChannelCount = 1

        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: targetSampleRate,
            channels: targetChannels,
            interleaved: false
        ) else {
            throw AudioSourceError.conversionFailed("Cannot create target audio format")
        }

        guard let converter = AVAudioConverter(from: sourceFile.processingFormat, to: targetFormat) else {
            throw AudioSourceError.conversionFailed("Cannot create audio converter")
        }

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("transgribe_\(UUID().uuidString).wav")

        let frameCapacity = AVAudioFrameCount(sourceFile.length)
        guard let sourceBuffer = AVAudioPCMBuffer(
            pcmFormat: sourceFile.processingFormat,
            frameCapacity: frameCapacity
        ) else {
            throw AudioSourceError.conversionFailed("Cannot create source buffer")
        }

        do {
            try sourceFile.read(into: sourceBuffer)
        } catch {
            throw AudioSourceError.conversionFailed("Cannot read audio data: \(error.localizedDescription)")
        }

        let ratio = targetSampleRate / sourceFile.processingFormat.sampleRate
        let outputFrameCapacity = AVAudioFrameCount(Double(sourceBuffer.frameLength) * ratio)
        guard let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: targetFormat,
            frameCapacity: outputFrameCapacity
        ) else {
            throw AudioSourceError.conversionFailed("Cannot create output buffer")
        }

        var conversionError: NSError?
        converter.convert(to: outputBuffer, error: &conversionError) { _, outStatus in
            outStatus.pointee = .haveData
            return sourceBuffer
        }

        if let error = conversionError {
            throw AudioSourceError.conversionFailed("Conversion error: \(error.localizedDescription)")
        }

        do {
            let outputFile = try AVAudioFile(
                forWriting: outputURL,
                settings: targetFormat.settings,
                commonFormat: .pcmFormatFloat32,
                interleaved: false
            )
            try outputFile.write(from: outputBuffer)
        } catch {
            throw AudioSourceError.conversionFailed("Cannot write converted audio: \(error.localizedDescription)")
        }

        return outputURL
    }
}
