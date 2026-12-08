import SwiftData
import SwiftUI
import TaskCore

@main
struct CivicTaskiOSApp: App {
    private let container: ModelContainer = CivicModelContainer.shared
    @State private var nav = CivicNavigationState()
    @State private var settings = CivicSettings.shared

    init() {
        NotificationAndAlarmBridge.shared.registerCategories()
    }

    var body: some Scene {
        WindowGroup {
            iOSRootView(nav: nav)
                .modelContainer(container)
                .preferredColorScheme(settings.appearance.colorScheme)
                .onAppear {
                    let context = ModelContext(container)
                    WorkspaceService(modelContext: context).seedInitialWorkspaceIfEmpty()
                    nav.consumePendingQuickCaptureIfNeeded()
                }
                .onOpenURL { url in
                    nav.handleDeepLink(url, modelContext: ModelContext(container))
                }
        }
    }
}
