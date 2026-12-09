import FluidAudio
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
        switch model.engine {
        case .whisperKit:
            try await downloadWhisperKit(model: model, progress: progress)
        case let .nemotron(languageCode, chunkMs):
            try await downloadNemotron(languageCode: languageCode, chunkMs: chunkMs, model: model, progress: progress)
        case let .parakeet(version):
            try await downloadParakeet(version: version, model: model, progress: progress)
        }
    }

    private func downloadWhisperKit(
        model: ModelInfo,
        progress: (@Sendable (Double, String) -> Void)?
    ) async throws -> URL {
        guard case let .whisperKit(variant) = model.engine else {
            throw NSError(
                domain: "ModelDownloader",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey: "downloadWhisperKit called with non-WhisperKit model: \(model.id)",
                ]
            )
        }
        let totalText = formatBytes(model.estimatedBytes)
        progress?(0.02, "0 MB of \(totalText)")

        let modelFolder = try await WhisperKit.download(
            variant: variant,
            downloadBase: ModelRegistry.whisperKitDownloadBase()
        ) { downloadProgress in
            let fraction = min(max(downloadProgress.fractionCompleted, 0), 1)
            let estimatedBytes = Int64(Double(model.estimatedBytes) * fraction)
            let completedText = formatBytes(estimatedBytes)
            let throughput = downloadProgress.userInfo[.throughputKey] as? Double ?? 0
            let status = if throughput > 0 {
                "\(completedText) of \(totalText) \u{2022} \(formatBytes(Int64(throughput)))/s"
            } else {
                "\(completedText) of \(totalText)"
            }
            progress?(max(fraction, 0.02), status)
        }

        progress?(1.0, "Download complete")
        return modelFolder
    }

    private func downloadNemotron(
        languageCode: String,
        chunkMs: Int,
        model: ModelInfo,
        progress: (@Sendable (Double, String) -> Void)?
    ) async throws -> URL {
        let totalText = formatBytes(model.estimatedBytes)
        progress?(0.02, "0 MB of \(totalText)")

        let variantDir = try await StreamingNemotronMultilingualAsrManager.downloadVariant(
            languageCode: languageCode,
            chunkMs: chunkMs,
            to: ModelRegistry.modelsDirectory
        ) { downloadProgress in
            let fraction = min(max(downloadProgress.fractionCompleted, 0), 1)
            let done = formatBytes(Int64(Double(model.estimatedBytes) * fraction))
            let status = switch downloadProgress.phase {
            case .listing:
                "listing files"
            case let .downloading(completed, total):
                "\(completed)/\(total) files • \(done) of \(totalText)"
            case let .compiling(name):
                "compiling \(name)"
            }
            progress?(max(fraction, 0.02), status)
        }

        progress?(1.0, "Download complete")
        return variantDir
    }

    private func downloadParakeet(
        version: ParakeetVersion,
        model: ModelInfo,
        progress: (@Sendable (Double, String) -> Void)?
    ) async throws -> URL {
        let totalText = formatBytes(model.estimatedBytes)
        progress?(0.02, "0 MB of \(totalText)")
        let targetDir = try await AsrModels.download(
            to: ModelRegistry.modelDirectory(for: model),
            version: asrModelVersion(for: version)
        ) { downloadProgress in
            let fraction = min(max(downloadProgress.fractionCompleted, 0), 1)
            let done = formatBytes(Int64(Double(model.estimatedBytes) * fraction))
            let status = switch downloadProgress.phase {
            case .listing:
                "listing files"
            case let .downloading(completed, total):
                "\(completed)/\(total) files • \(done) of \(totalText)"
            case let .compiling(name):
                "compiling \(name)"
            }
            progress?(max(fraction, 0.02), status)
        }
        progress?(1.0, "Download complete")
        return targetDir
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let megabytes = Double(bytes) / 1_000_000
        if megabytes >= 1000 {
            return String(format: "%.1f GB", megabytes / 1000)
        }
        if megabytes >= 100 {
            return "\(Int(megabytes.rounded())) MB"
        }
        return String(format: "%.1f MB", megabytes)
    }
}
