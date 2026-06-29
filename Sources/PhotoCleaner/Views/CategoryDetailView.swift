import Photos
import SwiftUI

struct CategoryDetailView: View {
    let category: PhotoCategory
    let appViewModel: AppViewModel

    @State private var selectedIds: Set<String> = []
    @State private var isSelecting = false
    @State private var showDeleteConfirmation = false

    private var assets: [PHAsset] {
        appViewModel.categoryService.categorized
            .first(where: { $0.category == category })?.assets ?? []
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3), spacing: 2) {
                ForEach(assets, id: \.localIdentifier) { asset in
                    AssetThumbnailView(asset: asset, size: (UIScreen.main.bounds.width - 4) / 3)
                        .overlay(alignment: .topTrailing) {
                            if isSelecting {
                                Image(systemName: selectedIds.contains(asset.localIdentifier) ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(selectedIds.contains(asset.localIdentifier) ? .blue : .white)
                                    .padding(4)
                                    .font(.title3)
                            }
                        }
                        .onTapGesture {
                            if isSelecting {
                                if selectedIds.contains(asset.localIdentifier) {
                                    selectedIds.remove(asset.localIdentifier)
                                } else {
                                    selectedIds.insert(asset.localIdentifier)
                                }
                            }
                        }
                }
            }
            .padding(.horizontal, 2)
        }
        .navigationTitle(category.rawValue)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(isSelecting ? "Done" : "Select") {
                    isSelecting.toggle()
                    if !isSelecting { selectedIds = [] }
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                if isSelecting && !selectedIds.isEmpty {
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Image(systemName: "trash")
                    }
                }
            }
        }
        .alert("Delete \(selectedIds.count) items?", isPresented: $showDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                Task {
                    await appViewModel.deleteAssets(Array(selectedIds))
                    selectedIds = []
                    isSelecting = false
                }
            }
        } message: {
            Text("These items will be removed from your library. They can be recovered from Recently Deleted for 30 days.")
        }
    }
}
