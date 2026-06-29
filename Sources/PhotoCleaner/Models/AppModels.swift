import Photos
import SwiftUI

/// Navigation destinations
enum AppScreen: Hashable {
    case onboarding
    case dashboard
    case reviewDuplicates
    case categoryDetail(PhotoCategory)
    case storageDetail(StorageCategory)
}

/// Selection state for bulk actions
struct SelectionState {
    var selectedIds: Set<String> = []
    var isSelecting = false

    mutating func toggle(_ id: String) {
        if selectedIds.contains(id) { selectedIds.remove(id) }
        else { selectedIds.insert(id) }
    }

    mutating func selectAll(in ids: [String]) {
        selectedIds = Set(ids)
    }

    mutating func clear() {
        selectedIds = []
        isSelecting = false
    }

    var isEmpty: Bool { selectedIds.isEmpty }
}
