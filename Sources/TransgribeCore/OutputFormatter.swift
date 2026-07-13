import Foundation

/// Output format for transcription results.
public enum OutputFormat: String, Sendable, CaseIterable {
    case json
    case text
}

private struct SegmentOutput: Encodable {
    let start: Double
    let end: Double
    let text: String
}

private struct JSONOutput: Encodable {
    let file: String
    let model: String
    let language: String?
    let durationSeconds: Double
    let segments: [SegmentOutput]
    let text: String

    enum CodingKeys: String, CodingKey {
        case file, model, language
        case durationSeconds = "duration_seconds"
        case segments, text
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(file, forKey: .file)
        try container.encode(model, forKey: .model)
        try container.encode(language, forKey: .language)
        try container.encode(durationSeconds, forKey: .durationSeconds)
        try container.encode(segments, forKey: .segments)
        try container.encode(text, forKey: .text)
    }
}

/// Formats transcription results for output.
public struct OutputFormatter: Sendable {
    public init() {}

    /// Format a transcription result in the specified format.
    public func format(_ result: TranscriptionResult, as format: OutputFormat) throws -> String {
        switch format {
        case .json:
            try formatJSON(result)
        case .text:
            formatText(result)
        }
    }

    private func formatJSON(_ result: TranscriptionResult) throws -> String {
        let output = JSONOutput(
            file: result.file,
            model: result.model,
            language: result.language,
            durationSeconds: result.durationSeconds,
            segments: result.segments.map {
                SegmentOutput(start: $0.start, end: $0.end, text: $0.text)
            },
            text: result.text
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(output)
        return String(data: data, encoding: .utf8) ?? ""
    }

    private func formatText(_ result: TranscriptionResult) -> String {
        result.text
    }
}
