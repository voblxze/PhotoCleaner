import Photos
import SwiftUI

@MainActor
@Observable
final class ReviewViewModel {
    var selectedIds: Set<String> = []
    var isSelecting = false
    var showDeleteConfirmation = false
    var activeTab: ReviewTab = .duplicates

    enum ReviewTab: String, CaseIterable {
        case duplicates = "Duplicates"
        case categories = "Categories"
    }

    var currentDuplicateGroups: [DuplicateGroup] = []
    var currentCategorizedGroups: [CategorizedGroup] = []
    var currentCategoryAssets: [PHAsset] = []
    var currentCategory: PhotoCategory?

    var selectedCount: Int { selectedIds.count }

    func toggleSelection(_ id: String) {
        if selectedIds.contains(id) { selectedIds.remove(id) }
        else { selectedIds.insert(id) }
    }

    func selectAll(in groups: [DuplicateGroup]) {
        selectedIds = Set(groups.flatMap { $0.assets.map(\.localIdentifier) })
    }

    func clearSelection() {
        selectedIds = []
        isSelecting = false
    }

    func confirmDelete() {
        showDeleteConfirmation = true
    }

    var idsToDelete: [String] {
        Array(selectedIds)
    }
}
