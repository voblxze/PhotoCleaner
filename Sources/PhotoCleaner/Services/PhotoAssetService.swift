import Photos
import SwiftUI

struct PhotoAssetItem: Identifiable, Hashable {
    let id: String
    let asset: PHAsset
    let filename: String
    let fileSize: Int64
    let creationDate: Date?
    let isFavorite: Bool
    
    var isLivePhoto: Bool {
        asset.mediaSubtypes.contains(.photoLive)
    }
    
    var isScreenshot: Bool {
        asset.mediaSubtypes.contains(.photoScreenshot)
    }
    
    var isVideo: Bool {
        asset.mediaType == .video
    }
    
    var isPortrait: Bool {
        asset.mediaSubtypes.contains(.photoPortrait)
    }
    
    var isPanorama: Bool {
        asset.mediaSubtypes.contains(.photoPanorama)
    }
    
    var duration: TimeInterval {
        asset.duration
    }
    
    var pixelSize: CGSize {
        CGSize(width: asset.pixelWidth, height: asset.pixelHeight)
    }
    
    init(asset: PHAsset) {
        self.id = asset.localIdentifier
        self.asset = asset
        self.filename = PHAssetResource.assetResources(for: asset).first?.originalFilename ?? "Unknown"
        self.fileSize = PHAssetResource.assetResources(for: asset).first?.value(forKey: "fileSize") as? Int64 ?? 0
        self.creationDate = asset.creationDate
        self.isFavorite = asset.isFavorite
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: PhotoAssetItem, rhs: PhotoAssetItem) -> Bool {
        lhs.id == rhs.id
    }
}

@Observable
final class PhotoAssetService {
    var allAssets: [PhotoAssetItem] = []
    var isLoading = false
    var scanProgress: Double = 0
    
    private let imageManager = PHCachingImageManager()
    
    /// Fetch all assets from photo library
    func fetchAllAssets() async {
        await MainActor.run { isLoading = true; scanProgress = 0 }
        
        // Fetch all images
        let imageFetchOptions = PHFetchOptions()
        imageFetchOptions.includeHiddenAssets = false
        imageFetchOptions.includeAssetSourceTypes = [.typeUserLibrary, .typeCloudShared]
        imageFetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        
        let imageFetchResult = PHAsset.fetchAssets(with: .image, options: imageFetchOptions)
        
        // Fetch all videos
        let videoFetchResult = PHAsset.fetchAssets(with: .video, options: imageFetchOptions)
        
        let totalCount = imageFetchResult.count + videoFetchResult.count
        var processed = 0
        
        var items: [PhotoAssetItem] = []
        
        // Process images
        imageFetchResult.enumerateObjects { asset, _, _ in
            items.append(PhotoAssetItem(asset: asset))
            processed += 1
            Task { @MainActor in
                self.scanProgress = Double(processed) / Double(max(totalCount, 1))
            }
        }
        
        // Process videos
        videoFetchResult.enumerateObjects { asset, _, _ in
            items.append(PhotoAssetItem(asset: asset))
            processed += 1
            Task { @MainActor in
                self.scanProgress = Double(processed) / Double(max(totalCount, 1))
            }
        }
        
        await MainActor.run {
            allAssets = items
            isLoading = false
            scanProgress = 1.0
        }
    }
    
    /// Request image for a given asset
    func requestImage(for asset: PHAsset, targetSize: CGSize, completion: @escaping (UIImage?) -> Void) {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.isNetworkAccessAllowed = true
        options.resizeMode = .fast
        
        imageManager.requestImage(for: asset, targetSize: targetSize, contentMode: .aspectFill, options: options) { image, _ in
            completion(image)
        }
    }
    
    /// Request full-resolution image data
    func requestImageData(for asset: PHAsset, completion: @escaping (Data?) -> Void) {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false
        
        imageManager.requestImageDataAndOrientation(for: asset, options: options) { data, _, _, _ in
            completion(data)
        }
    }
}
