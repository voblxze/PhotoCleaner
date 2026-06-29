import Photos
import AVFoundation
import UIKit

enum VideoQuality: String, CaseIterable {
    case high = "High Quality (smaller)"
    case medium = "Medium Quality (much smaller)"
    case low = "Low Quality (maximum savings)"

    var preset: String {
        switch self {
        case .high: return AVAssetExportPresetHEVCHighestQuality
        case .medium: return AVAssetExportPreset1280x720
        case .low: return AVAssetExportPreset640x480
        }
    }

    var estimatedReduction: Double {
        switch self {
        case .high: return 0.4
        case .medium: return 0.7
        case .low: return 0.85
        }
    }
}

struct CompressionResult: Identifiable {
    let id = UUID()
    let asset: PHAsset
    let originalSize: Int64
    let compressedSize: Int64
    let savings: Int64
    let quality: VideoQuality
    let outputURL: URL

    var savingsFormatted: String {
        ByteCountFormatter.string(fromByteCount: savings, countStyle: .file)
    }

    var savingsPercentage: Int {
        guard originalSize > 0 else { return 0 }
        return Int(Double(savings) / Double(originalSize) * 100)
    }
}

@Observable
final class VideoCompressionService {
    var isProcessing = false
    var progress: Double = 0
    var results: [CompressionResult] = []
    var error: String?

    func compress(video asset: PHAsset, quality: VideoQuality) async -> CompressionResult? {
        await MainActor.run { isProcessing = true; progress = 0; error = nil }

        let resources = PHAssetResource.assetResources(for: asset)
        let originalSize = resources.first?.value(forKey: "fileSize") as? Int64 ?? 0

        let options = PHVideoRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true

        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
                guard let avAsset = avAsset else {
                    Task { @MainActor in self.error = "Failed to load video"; self.isProcessing = false }
                    continuation.resume(returning: nil)
                    return
                }

                guard let exportSession = AVAssetExportSession(asset: avAsset, presetName: quality.preset) else {
                    Task { @MainActor in self.error = "Export session failed"; self.isProcessing = false }
                    continuation.resume(returning: nil)
                    return
                }

                let outputURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString)
                    .appendingPathExtension("mp4")

                exportSession.outputURL = outputURL
                exportSession.outputFileType = .mp4
                exportSession.shouldOptimizeForNetworkUse = true

                // Track progress
                let timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { timer in
                    Task { @MainActor in self.progress = Double(exportSession.progress) }
                    if exportSession.progress >= 1.0 { timer.invalidate() }
                }

                exportSession.exportAsynchronously {
                    timer.invalidate()
                    guard exportSession.status == .completed else {
                        Task { @MainActor in
                            self.error = exportSession.error?.localizedDescription ?? "Export failed"
                            self.isProcessing = false
                        }
                        continuation.resume(returning: nil)
                        return
                    }

                    do {
                        let compressedSize = try FileManager.default.attributesOfItem(atPath: outputURL.path)[.size] as? Int64 ?? 0
                        let result = CompressionResult(
                            asset: asset,
                            originalSize: originalSize,
                            compressedSize: compressedSize,
                            savings: originalSize - compressedSize,
                            quality: quality,
                            outputURL: outputURL
                        )
                        Task { @MainActor in
                            self.results.append(result)
                            self.isProcessing = false
                            self.progress = 1.0
                        }
                        continuation.resume(returning: result)
                    } catch {
                        Task { @MainActor in self.error = error.localizedDescription; self.isProcessing = false }
                        continuation.resume(returning: nil)
                    }
                }
            }
        }
    }

    func saveToLibrary(compressedURL: URL) async -> Bool {
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: compressedURL)
            }
            return true
        } catch {
            await MainActor.run { self.error = error.localizedDescription }
            return false
        }
    }
}
