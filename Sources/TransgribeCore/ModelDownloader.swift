import Foundation
import WhisperKit

/// Downloads WhisperKit models from HuggingFace with progress reporting.
public struct ModelDownloader: Sendable {

    public init() {}

    /// Download a model, reporting progress as a fraction from 0.0 to 1.0.
    /// Returns the URL of the downloaded model folder.
    @discardableResult
    public func download(
        model: ModelInfo,
        progress: (@Sendable (Double, String) -> Void)? = nil
    ) async throws -> URL {
        let totalText = formatBytes(model.estimatedBytes)
        progress?(0.02, "0 MB of \(totalText)")

        let modelFolder = try await WhisperKit.download(
            variant: model.whisperKitModel
        ) { downloadProgress in
            let fraction = min(max(downloadProgress.fractionCompleted, 0), 1)
            let estimatedBytes = Int64(Double(model.estimatedBytes) * fraction)
            let completedText = formatBytes(estimatedBytes)
            let throughput = downloadProgress.userInfo[.throughputKey] as? Double ?? 0
            let status: String
            if throughput > 0 {
                status = "\(completedText) of \(totalText) \u{2022} \(formatBytes(Int64(throughput)))/s"
            } else {
                status = "\(completedText) of \(totalText)"
            }
            progress?(max(fraction, 0.02), status)
        }

        progress?(1.0, "Download complete")
        return modelFolder
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let megabytes = Double(bytes) / 1_000_000
        if megabytes >= 1_000 {
            return String(format: "%.1f GB", megabytes / 1_000)
        }
        if megabytes >= 100 {
            return "\(Int(megabytes.rounded())) MB"
        }
        return String(format: "%.1f MB", megabytes)
    }
}
