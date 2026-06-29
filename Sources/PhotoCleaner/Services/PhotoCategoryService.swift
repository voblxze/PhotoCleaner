import Photos
import UIKit

enum PhotoCategory: String, CaseIterable {
    case screenshots = "Screenshots"
    case blurry = "Blurry Photos"
    case dark = "Dark Photos"
    case selfies = "Selfies"
    case livePhotos = "Live Photos"
    case videos = "Videos"

    var icon: String {
        switch self {
        case .screenshots: return "rectangle.on.rectangle"
        case .blurry: return "circle.dotted"
        case .dark: return "moon"
        case .selfies: return "person.crop.square"
        case .livePhotos: return "livephoto"
        case .videos: return "video.fill"
        }
    }

    var color: String {
        switch self {
        case .screenshots: return "FFE66D"
        case .blurry: return "FF6B6B"
        case .dark: return "845EC2"
        case .selfies: return "FF8C94"
        case .livePhotos: return "4ECDC4"
        case .videos: return "6C5CE7"
        }
    }
}

struct CategorizedGroup: Identifiable {
    let id = UUID()
    let category: PhotoCategory
    let assets: [PHAsset]
    let count: Int
    let totalSize: Int64

    var totalSizeFormatted: String {
        ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }
}

@Observable
final class PhotoCategoryService {
    var categorized: [CategorizedGroup] = []
    var isProcessing = false
    var progress: Double = 0

    func categorize(_ items: [PhotoAssetItem]) async {
        await MainActor.run { isProcessing = true; progress = 0; categorized = [] }

        var screenshots: [PHAsset] = []
        var blurry: [PHAsset] = []
        var dark: [PHAsset] = []
        var selfies: [PHAsset] = []
        var livePhotos: [PHAsset] = []
        var videos: [PHAsset] = []

        let total = max(items.count, 1)
        for (idx, item) in items.enumerated() {
            let asset = item.asset

            if asset.mediaType == .video { videos.append(asset) }
            else if asset.mediaSubtypes.contains(.photoLive) { livePhotos.append(asset) }
            else if asset.mediaSubtypes.contains(.photoScreenshot) { screenshots.append(asset) }
            else {
                let bc = await analyzeBrightnessAndBlur(for: asset)
                if bc.isBlurry { blurry.append(asset) }
                else if bc.isDark { dark.append(asset) }
                else if asset.mediaSubtypes.contains(.photoDepthEffect) { selfies.append(asset) }
            }

            if idx % 10 == 0 { await MainActor.run { progress = Double(idx) / Double(total) } }
        }

        let all: [(PhotoCategory, [PHAsset])] = [
            (.screenshots, screenshots), (.blurry, blurry), (.dark, dark),
            (.selfies, selfies), (.livePhotos, livePhotos), (.videos, videos)
        ]

        var groups: [CategorizedGroup] = []
        for (category, assets) in all where !assets.isEmpty {
            let totalSize = assets.reduce(0) { t, a in
                t + ((PHAssetResource.assetResources(for: a).first?.value(forKey: "fileSize") as? Int64) ?? 0)
            }
            groups.append(CategorizedGroup(category: category, assets: assets, count: assets.count, totalSize: totalSize))
        }

        await MainActor.run { categorized = groups.sorted { $0.count > $1.count }; isProcessing = false; progress = 1.0 }
    }

    private func analyzeBrightnessAndBlur(for asset: PHAsset) async -> (isBlurry: Bool, isDark: Bool) {
        let options = PHImageRequestOptions()
        options.deliveryMode = .fastFormat; options.isNetworkAccessAllowed = true

        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImage(
                for: asset, targetSize: CGSize(width: 64, height: 64),
                contentMode: .aspectFill, options: options
            ) { image, _ in
                guard let cgImage = image?.cgImage else { continuation.resume(returning: (false, false)); return }
                let (brightness, variance) = self.imageStats(cgImage)
                continuation.resume(returning: (variance < 0.04, brightness < 0.15))
            }
        }
    }

    private func imageStats(_ cgImage: CGImage) -> (Double, Double) {
        let size = CGSize(width: 16, height: 16)
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue)
        guard let ctx = CGContext(
            data: nil, width: Int(size.width), height: Int(size.height),
            bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: bitmapInfo.rawValue
        ) else { return (0.5, 0.5) }

        ctx.interpolationQuality = .low
        ctx.draw(cgImage, in: CGRect(origin: .zero, size: size))
        guard let pixels = ctx.data else { return (0.5, 0.5) }

        let bytes = pixels.bindMemory(to: UInt8.self, capacity: 256)
        let mean = Double(bytes.reduce(0, +)) / 256.0
        let variance = bytes.reduce(0.0) { $0 + (Double($1) - mean) * (Double($1) - mean) } / 256.0 / (255.0 * 255.0)
        return (mean / 255.0, variance)
    }
}
