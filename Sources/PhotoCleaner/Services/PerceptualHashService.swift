import Photos
import UIKit

@Observable
final class PerceptualHashService {
    func computePerceptualHash(for asset: PHAsset) async -> UInt64? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .fastFormat
        options.isNetworkAccessAllowed = true
        options.resizeMode = .exact

        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: CGSize(width: 9, height: 8),
                contentMode: .aspectFill,
                options: options
            ) { image, _ in
                guard let cgImage = image?.cgImage else { continuation.resume(returning: nil); return }
                continuation.resume(returning: self.dHash(from: cgImage))
            }
        }
    }

    private func dHash(from cgImage: CGImage) -> UInt64 {
        let size = CGSize(width: 9, height: 8)
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue)
        guard let ctx = CGContext(
            data: nil, width: Int(size.width), height: Int(size.height),
            bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: bitmapInfo.rawValue
        ) else { return 0 }

        ctx.interpolationQuality = .low
        ctx.draw(cgImage, in: CGRect(origin: .zero, size: size))
        guard let pixels = ctx.data else { return 0 }

        let bytes = pixels.bindMemory(to: UInt8.self, capacity: 72)
        var hash: UInt64 = 0
        for row in 0..<8 {
            for col in 0..<8 where bytes[row * 9 + col] < bytes[row * 9 + col + 1] {
                hash |= 1 << UInt64(row * 8 + col)
            }
        }
        return hash
    }
}
