import SwiftUI

struct OnboardingView: View {
    let appViewModel: AppViewModel

    @State private var isRequesting = false

    init(appViewModel: AppViewModel) {
        self.appViewModel = appViewModel
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // MARK: - App Icon
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 80))
                .foregroundStyle(.white)
                .padding(.bottom, 16)

            // MARK: - Title
            Text("PhotoCleaner")
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .padding(.bottom, 12)

            // MARK: - Subtitle
            Text("Free up iPhone storage by finding duplicate photos, similar images, and videos you no longer need.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 32)

            Spacer()

            // MARK: - Feature Rows
            VStack(alignment: .leading, spacing: 20) {
                FeatureRow(
                    icon: "magnifyingglass",
                    text: "Smart Scan: Automatically finds duplicates, screenshots, blurry photos"
                )
                FeatureRow(
                    icon: "arrow.triangle.2.circlepath",
                    text: "Video Compression: Compress large videos right from your library"
                )
                FeatureRow(
                    icon: "trash",
                    text: "Safe Cleanup: Review before deleting, recoverable from Recently Deleted"
                )
            }
            .padding(.horizontal, 32)

            Spacer()

            // MARK: - Continue Button
            Button {
                isRequesting = true
                Task {
                    await appViewModel.requestPermission()
                    isRequesting = false
                }
            } label: {
                Text("Continue")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.teal)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        Capsule()
                            .fill(.white)
                    )
                    .padding(.horizontal, 32)
            }
            .disabled(isRequesting)
            .padding(.bottom, 48)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.teal, Color.blue]),
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
    }
}

// MARK: - FeatureRow

private struct FeatureRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 28)

            Text(text)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Preview

#Preview {
    OnboardingView(appViewModel: AppViewModel())
}
