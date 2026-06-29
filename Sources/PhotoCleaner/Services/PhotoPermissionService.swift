import Photos
import SwiftUI

@Observable
final class PhotoPermissionService {
    var authorizationStatus: PHAuthorizationStatus = .notDetermined
    
    func checkAuthorization() async -> Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        await MainActor.run { authorizationStatus = status }
        
        switch status {
        case .authorized, .limited:
            return true
        case .notDetermined:
            return await requestAuthorization()
        default:
            return false
        }
    }
    
    func requestAuthorization() async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        await MainActor.run { authorizationStatus = status }
        return status == .authorized || status == .limited
    }
}
