import SwiftData
import SwiftUI
import TaskCore

@main
struct CivicTaskWatchApp: App {
    private let container: ModelContainer = CivicModelContainer.shared

    init() {
        NotificationAndAlarmBridge.shared.registerCategories()
    }

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .modelContainer(container)
                .onAppear {
                    let context = ModelContext(container)
                    WorkspaceService(modelContext: context).seedInitialWorkspaceIfEmpty()
                }
        }
    }
}
