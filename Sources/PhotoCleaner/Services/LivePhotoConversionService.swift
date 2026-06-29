import Photos
import UIKit

struct LivePhotoConversionResult: Identifiable {
    let id = UUID()
    let asset: PHAsset
    let originalSize: Int64
    let stillSize: Int64
    let savings: Int64
    let stillImage: UIImage?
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
final class LivePhotoConversionService {
    var isProcessing = false
    var progress: Double = 0
    var results: [LivePhotoConversionResult] = []
    var error: String?

    func convertToStill(_ asset: PHAsset) async -> LivePhotoConversionResult? {
        await MainActor.run { isProcessing = true; progress = 0; error = nil }

        let resources = PHAssetResource.assetResources(for: asset)
        let originalSize = resources.first?.value(forKey: "fileSize") as? Int64 ?? 0

        // Request the key photo (the still image from the Live Photo)
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.version = .current

        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: PHImageManagerMaximumSize,
                contentMode: .aspectFit,
                options: options
            ) { image, info in
                guard let image = image, let data = image.jpegData(compressionQuality: 0.95) else {
                    Task { @MainActor in self.error = "Failed to extract still image"; self.isProcessing = false }
                    continuation.resume(returning: nil)
                    return
                }

                let outputURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString)
                    .appendingPathExtension("jpg")

                do {
                    try data.write(to: outputURL)
                    let stillSize = Int64(data.count)
                    let result = LivePhotoConversionResult(
                        asset: asset,
                        originalSize: originalSize,
                        stillSize: stillSize,
                        savings: originalSize - stillSize,
                        stillImage: image,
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

    func saveStillToLibrary(imageURL: URL) async -> Bool {
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let request = PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: imageURL)
            }
            return true
        } catch {
            await MainActor.run { self.error = error.localizedDescription }
            return false
        }
    }
}
