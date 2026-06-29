import Photos
import SwiftUI

@MainActor
@Observable
final class AppViewModel {
    let permissionService = PhotoPermissionService()
    let assetService = PhotoAssetService()
    let storageAnalytics = StorageAnalyticsService()
    let duplicateDetection = DuplicateDetectionService()
    let categoryService = PhotoCategoryService()
    let videoCompression = VideoCompressionService()
    let livePhotoConversion = LivePhotoConversionService()

    var navigationPath = NavigationPath()
    var isAuthorized = false
    var showOnboarding = true
    var isScanning = false
    var scanProgress: Double = 0
    var scanPhase: ScanPhase = .idle
    var toastMessage: String?
    var toastType: ToastType = .info

    enum ScanPhase: String {
        case idle = "Ready"
        case fetching = "Scanning Library…"
        case analyzing = "Analyzing Storage…"
        case findingDuplicates = "Finding Duplicates…"
        case categorizing = "Categorizing Photos…"
    }

    enum ToastType {
        case info, success, error
        var icon: String {
            switch self {
            case .info: return "info.circle"
            case .success: return "checkmark.circle"
            case .error: return "exclamationmark.circle"
            }
        }
    }

    func startOnboarding() async {
        let granted = await permissionService.checkAuthorization()
        isAuthorized = granted
        showOnboarding = !granted
        if granted {
            await startScan()
        }
    }

    func requestPermission() async {
        let granted = await permissionService.requestAuthorization()
        isAuthorized = granted
        showOnboarding = !granted
        if granted {
            await startScan()
        }
    }

    func startScan() async {
        guard !isScanning else { return }
        isScanning = true

        scanPhase = .fetching
        await assetService.fetchAllAssets()
        scanProgress = 0.25

        scanPhase = .analyzing
        await storageAnalytics.analyze(assetService.allAssets)
        scanProgress = 0.5

        scanPhase = .findingDuplicates
        let assets = assetService.allAssets.map(\.asset)
        await duplicateDetection.findDuplicates(in: assets)
        scanProgress = 0.75

        scanPhase = .categorizing
        await categoryService.categorize(assetService.allAssets)
        scanProgress = 1.0

        isScanning = false
        scanPhase = .idle
        showToast("Scan complete!", type: .success)
    }

    func deleteAssets(_ ids: [String]) async {
        let assetsToDelete = assetService.allAssets
            .filter { ids.contains($0.id) }
            .map(\.asset)

        guard !assetsToDelete.isEmpty else { return }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assetsToDelete as NSArray)
            }
            // Refresh
            await assetService.fetchAllAssets()
            await storageAnalytics.analyze(assetService.allAssets)
            await duplicateDetection.findDuplicates(in: self.assetService.allAssets.map(\.asset))
            await categoryService.categorize(self.assetService.allAssets)
            showToast("Deleted \(assetsToDelete.count) items", type: .success)
        } catch {
            showToast("Delete failed: \(error.localizedDescription)", type: .error)
        }
    }

    func showToast(_ message: String, type: ToastType = .info) {
        toastMessage = message
        toastType = type
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            toastMessage = nil
        }
    }
}
