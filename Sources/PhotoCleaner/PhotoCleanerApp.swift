import SwiftUI

@main
struct PhotoCleanerApp: App {
    @State private var appViewModel = AppViewModel()

    var body: some Scene {
        WindowGroup {
            Group {
                if appViewModel.showOnboarding {
                    OnboardingView(appViewModel: appViewModel)
                } else {
                    DashboardView(appViewModel: appViewModel)
                }
            }
            .task {
                await appViewModel.startOnboarding()
            }
        }
    }
}
