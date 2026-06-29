import Photos
import SwiftUI

// MARK: - Asset Thumbnail

struct AssetThumbnailView: View {
    let asset: PHAsset
    let size: CGFloat

    @State private var image: UIImage?

    private let manager = PHCachingImageManager()

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                ProgressView()
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .task {
            guard self.image == nil else { return }
            let options = PHImageRequestOptions()
            options.deliveryMode = .opportunistic
            options.isNetworkAccessAllowed = true
            options.resizeMode = .fast

            let target = CGSize(width: size * UIScreen.main.scale,
                                height: size * UIScreen.main.scale)
            manager.requestImage(for: asset,
                                 targetSize: target,
                                 contentMode: .aspectFill,
                                 options: options) { img, _ in
                self.image = img
            }
        }
    }
}

// MARK: - Review Grid

struct ReviewGridView: View {
    let appViewModel: AppViewModel
    @State private var reviewVM = ReviewViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // Segmented Picker: duplicates / categories
            Picker("Review", selection: $reviewVM.activeTab) {
                ForEach(ReviewViewModel.ReviewTab.allCases, id: \.self) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding()

            // Content based on tab
            switch reviewVM.activeTab {
            case .duplicates: duplicatesView
            case .categories: categoriesView
            }
        }
        .navigationTitle("Review")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(reviewVM.isSelecting ? "Done" : "Select") {
                    reviewVM.isSelecting.toggle()
                    if !reviewVM.isSelecting { reviewVM.clearSelection() }
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                if reviewVM.isSelecting {
                    Button {
                        reviewVM.confirmDelete()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .disabled(reviewVM.selectedIds.isEmpty)
                }
            }
        }
        .alert("Delete \(reviewVM.selectedCount) items?",
               isPresented: $reviewVM.showDeleteConfirmation)
        {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                Task {
                    await appViewModel.deleteAssets(reviewVM.idsToDelete)
                    reviewVM.clearSelection()
                }
            }
        } message: {
            Text("These photos will be removed from your library. "
                 + "They can be recovered from Recently Deleted for 30 days.")
        }
    }

    // MARK: - Duplicates Tab

    @ViewBuilder
    private var duplicatesView: some View {
        let groups = appViewModel.duplicateDetection.duplicateGroups
        let processing = appViewModel.duplicateDetection.isProcessing

        if processing {
            Spacer()
            ProgressView("Scanning for duplicates...")
            Spacer()
        } else if groups.isEmpty {
            Spacer()
            VStack(spacing: 12) {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 48))
                    .foregroundStyle(.green)
                Text("No duplicates found")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        } else {
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(groups) { group in
                        duplicateGroupCard(group)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 16)
            }
        }
    }

    private func duplicateGroupCard(_ group: DuplicateGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header
            HStack {
                Text(group.isExactDuplicate ? "Exact Duplicate" : "Similar (85%)")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(group.isExactDuplicate ? Color.orange : Color.blue)
                    .clipShape(Capsule())

                Spacer()

                Text(group.wastedSizeFormatted)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Thumbnails
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 8) {
                    ForEach(group.assets, id: \.localIdentifier) { asset in
                        ZStack(alignment: .topTrailing) {
                            AssetThumbnailView(asset: asset, size: 100)

                            if reviewVM.isSelecting {
                                Image(
                                    systemName: reviewVM.selectedIds.contains(asset.localIdentifier)
                                        ? "checkmark.circle.fill"
                                        : "circle"
                                )
                                .font(.title3)
                                .foregroundStyle(
                                    reviewVM.selectedIds.contains(asset.localIdentifier)
                                        ? .blue : .white.opacity(0.8)
                                )
                                .padding(4)
                                .onTapGesture {
                                    reviewVM.toggleSelection(asset.localIdentifier)
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.background)
                .shadow(color: .black.opacity(0.08), radius: 4, x: 0, y: 2)
        )
    }

    // MARK: - Categories Tab

    private var categoriesView: some View {
        let groups = appViewModel.categoryService.categorized

        if groups.isEmpty {
            Spacer()
            ProgressView("Organizing categories...")
            Spacer()
        } else {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16),
                                         count: 3),
                          spacing: 16)
                {
                    ForEach(groups) { group in
                        categoryCard(group)
                            .onTapGesture {
                                appViewModel.navigationPath
                                    .append(AppScreen.categoryDetail(group.category))
                            }
                    }
                }
                .padding()
            }
        }
    }

    private func categoryCard(_ group: CategorizedGroup) -> some View {
        VStack(spacing: 8) {
            // Color swatch with icon
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(hex: group.category.color))
                    .aspectRatio(1, contentMode: .fit)

                Image(systemName: group.category.icon)
                    .font(.title2)
                    .foregroundStyle(.white)
            }

            // Label
            Text(group.category.rawValue)
                .font(.caption)
                .fontWeight(.medium)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text("\(group.count)")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Hex Color Extension

private extension Color {
    init(hex: String) {
        let hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        var rgb: UInt64 = 0
        Scanner(string: hexSanitized).scanHexInt64(&rgb)
        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255.0,
            green: Double((rgb >> 8) & 0xFF) / 255.0,
            blue: Double(rgb & 0xFF) / 255.0
        )
    }
}
