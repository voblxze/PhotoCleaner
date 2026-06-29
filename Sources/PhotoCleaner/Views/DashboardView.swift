import Photos
import SwiftUI

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

extension StorageCategory {
    var displayColor: Color { Color(hex: color) }
}

struct DashboardView: View {
    let appViewModel: AppViewModel
    @State private var showStorageDetail = false

    var body: some View {
        NavigationStack(path: $appViewModel.navigationPath) {
            ScrollView {
                VStack(spacing: 20) {
                    storageOverviewCard
                    storageBreakdownSection
                    quickActionsSection
                    if appViewModel.isScanning { scanningProgress }
                    if !appViewModel.duplicateDetection.duplicateGroups.isEmpty { duplicateSummaryCard }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("PhotoCleaner")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { Task { await appViewModel.startScan() } }
                        label: { Image(systemName: "arrow.clockwise") }
                        .disabled(appViewModel.isScanning)
                }
            }
            .navigationDestination(for: AppScreen.self) { screen in
                switch screen {
                case .reviewDuplicates:
                    ReviewGridView(appViewModel: appViewModel)
                case .categoryDetail(let category):
                    CategoryDetailView(category: category, appViewModel: appViewModel)
                case .storageDetail:
                    Color.clear
                default:
                    Color.clear
                }
            }
        }
    }

    private var storageOverviewCard: some View {
        let total = appViewModel.storageAnalytics.totalSize
        let count = appViewModel.storageAnalytics.totalCount
        let usedFraction = min(Double(total) / 64_000_000_000, 1.0)
        return VStack(spacing: 12) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.3), lineWidth: 8)
                Circle().trim(from: 0, to: usedFraction)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack {
                    Text("\(Int(usedFraction * 100))%").font(.title.bold())
                    Text("used").font(.caption)
                }.foregroundColor(.white)
            }.frame(width: 100, height: 100)
            VStack(spacing: 4) {
                Text(StorageAnalyticsService.formatBytes(total)).font(.title.bold())
                Text("\(count) items").font(.subheadline)
            }
        }
        .foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 24)
        .background(LinearGradient(colors: [.teal, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var storageBreakdownSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Storage Breakdown").font(.headline)
            ForEach(appViewModel.storageAnalytics.breakdown) { item in
                HStack(spacing: 12) {
                    Circle().fill(item.category.displayColor).frame(width: 10, height: 10)
                    Text(item.category.rawValue).font(.subheadline)
                    Spacer()
                    Text("\(item.count)").font(.caption).foregroundStyle(.secondary)
                    Text(StorageAnalyticsService.formatBytes(item.totalSize)).font(.caption).foregroundStyle(.secondary)
                }
                GeometryReader { geo in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(item.category.displayColor.opacity(0.3))
                        .frame(width: geo.size.width * item.percentage / 100, height: 4)
                }.frame(height: 4)
            }
        }
        .padding().background(Color(.systemBackground)).clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var quickActionsSection: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            actionCard(title: "Find Duplicates", icon: "rectangle.on.rectangle", color: .orange) {
                appViewModel.navigationPath.append(AppScreen.reviewDuplicates)
            }
            actionCard(title: "Sort by Category", icon: "tray.full", color: .purple) {
                appViewModel.navigationPath.append(AppScreen.reviewDuplicates)
            }
            actionCard(title: "Compress Videos", icon: "video.compress", color: .red) {
                appViewModel.navigationPath.append(AppScreen.reviewDuplicates)
            }
            actionCard(title: "Live Photos", icon: "livephoto", color: .teal) {
                appViewModel.navigationPath.append(AppScreen.categoryDetail(.livePhotos))
            }
        }
    }

    private func actionCard(title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.title2).foregroundColor(color)
                Text(title).font(.caption).multilineTextAlignment(.center).foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity).padding()
            .background(Color(.systemBackground)).clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    private var scanningProgress: some View {
        VStack(spacing: 8) {
            ProgressView(appViewModel.scanPhase.rawValue, value: appViewModel.scanProgress)
                .progressViewStyle(.linear)
        }
        .padding().background(Color(.systemBackground)).clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var duplicateSummaryCard: some View {
        let groups = appViewModel.duplicateDetection.duplicateGroups
        let totalWasted = groups.reduce(0) { $0 + $1.totalWastedBytes }
        return Button {
            appViewModel.navigationPath.append(AppScreen.reviewDuplicates)
        } label: {
            HStack {
                Image(systemName: "rectangle.on.rectangle.badge.exclamationmark").foregroundColor(.orange).font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Duplicate Photos Found").font(.headline)
                    Text("\(groups.count) groups — \(ByteCountFormatter.string(fromByteCount: totalWasted, countStyle: .file)) wasted")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
            }
            .padding().background(Color(.systemBackground)).clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    DashboardView(appViewModel: AppViewModel())
}
