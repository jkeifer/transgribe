import Foundation

/// Output format for transcription results.
public enum OutputFormat: String, Sendable, CaseIterable {
    case json
    case text
}

/// Formats transcription results for output.
public struct OutputFormatter: Sendable {

    public init() {}

    /// Format a transcription result in the specified format.
    public func format(_ result: TranscriptionResult, as format: OutputFormat) throws -> String {
        switch format {
        case .json:
            return try formatJSON(result)
        case .text:
            return formatText(result)
        }
    }

    private func formatJSON(_ result: TranscriptionResult) throws -> String {
        struct JSONOutput: Encodable {
            let file: String
            let model: String
            let language: String
            let duration_seconds: Double
            let segments: [SegmentOutput]
            let text: String

            struct SegmentOutput: Encodable {
                let start: Double
                let end: Double
                let text: String
            }
        }

        let output = JSONOutput(
            file: result.file,
            model: result.model,
            language: result.language,
            duration_seconds: result.durationSeconds,
            segments: result.segments.map {
                JSONOutput.SegmentOutput(start: $0.start, end: $0.end, text: $0.text)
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
