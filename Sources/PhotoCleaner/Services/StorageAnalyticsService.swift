import Photos
import SwiftUI

struct StorageBreakdown: Identifiable {
    let id = UUID()
    let category: StorageCategory
    let count: Int
    let totalSize: Int64
    let percentage: Double
}

enum StorageCategory: String, CaseIterable {
    case videos = "Videos"
    case livePhotos = "Live Photos"
    case screenshots = "Screenshots"
    case burstPhotos = "Burst Photos"
    case portraits = "Portraits"
    case panoramas = "Panoramas"
    case regularPhotos = "Photos"
    
    var icon: String {
        switch self {
        case .videos: return "video.fill"
        case .livePhotos: return "livephoto"
        case .screenshots: return "rectangle.on.rectangle"
        case .burstPhotos: return "square.stack.3d.up"
        case .portraits: return "person.crop.rectangle"
        case .panoramas: return "pano"
        case .regularPhotos: return "photo"
        }
    }
    
    var color: String {
        switch self {
        case .videos: return "FF6B6B"
        case .livePhotos: return "4ECDC4"
        case .screenshots: return "FFE66D"
        case .burstPhotos: return "A8E6CF"
        case .portraits: return "FF8C94"
        case .panoramas: return "95E1D3"
        case .regularPhotos: return "B5B5B5"
        }
    }
}

@Observable
final class StorageAnalyticsService {
    var breakdown: [StorageBreakdown] = []
    var totalSize: Int64 = 0
    var totalCount: Int = 0
    
    func analyze(_ assets: [PhotoAssetItem]) async {
        var videos: [PhotoAssetItem] = []
        var livePhotos: [PhotoAssetItem] = []
        var screenshots: [PhotoAssetItem] = []
        var burstPhotos: [PhotoAssetItem] = []
        var portraits: [PhotoAssetItem] = []
        var panoramas: [PhotoAssetItem] = []
        var regular: [PhotoAssetItem] = []
        
        for asset in assets {
            if asset.isVideo { videos.append(asset); continue }
            if asset.isLivePhoto { livePhotos.append(asset) }
            if asset.isScreenshot { screenshots.append(asset) }
            if asset.isPortrait { portraits.append(asset) }
            if asset.isPanorama { panoramas.append(asset) }
            
            // Check for burst
            if asset.asset.representsBurst { burstPhotos.append(asset) }
            
            if !asset.isLivePhoto && !asset.isScreenshot {
                regular.append(asset)
            }
        }
        
        let categories: [(StorageCategory, [PhotoAssetItem])] = [
            (.videos, videos),
            (.livePhotos, livePhotos),
            (.screenshots, screenshots),
            (.burstPhotos, burstPhotos),
            (.portraits, portraits),
            (.panoramas, panoramas),
            (.regularPhotos, regular)
        ]
        
        let total = assets.reduce(0) { $0 + $1.fileSize }
        
        var breakdowns: [StorageBreakdown] = []
        for (category, catItems) in categories where !catItems.isEmpty {
            let categorySize = catItems.reduce(0) { $0 + $1.fileSize }
            let percentage = total > 0 ? Double(categorySize) / Double(total) * 100 : 0
            breakdowns.append(StorageBreakdown(
                category: category,
                count: catItems.count,
                totalSize: categorySize,
                percentage: percentage
            ))
        }
        
        await MainActor.run {
            self.breakdown = breakdowns.sorted { $0.totalSize > $1.totalSize }
            self.totalSize = total
            self.totalCount = assets.count
        }
    }
    
    /// Format bytes to human readable
    static func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}
