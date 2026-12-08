import AppKit
import SwiftData
import SwiftUI
import TaskCore

@main
struct CivicTaskMacApp: App {
    private let container: ModelContainer = CivicModelContainer.shared
    @State private var nav = CivicNavigationState()
    @State private var settings = CivicSettings.shared

    init() {
        NotificationAndAlarmBridge.shared.registerCategories()
        GlobalHotKeyMonitor.shared.registerDefaultHotKey()
    }

    var body: some Scene {
        WindowGroup("CivicTask") {
            MacMainView(nav: nav)
                .modelContainer(container)
                .preferredColorScheme(settings.appearance.colorScheme)
                .frame(minWidth: 920, minHeight: 600)
                .onAppear {
                    let context = ModelContext(container)
                    WorkspaceService(modelContext: context).seedInitialWorkspaceIfEmpty()
                    nav.consumePendingQuickCaptureIfNeeded()
                }
                .onOpenURL { url in
                    nav.handleDeepLink(url, modelContext: ModelContext(container))
                }
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("New Task") {
                    nav.openQuickAdd()
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("New Project") {
                    nav.isNewProjectSheetPresented = true
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])

                Button("Command Palette") {
                    nav.isCommandPalettePresented = true
                }
                .keyboardShortcut("k", modifiers: .command)
            }

            CommandMenu("Navigate") {
                Button("Today") { nav.selectedDestination = .today }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Inbox") { nav.selectedDestination = .inbox }
                    .keyboardShortcut("2", modifiers: .command)
                Button("Upcoming") { nav.selectedDestination = .upcoming }
                    .keyboardShortcut("3", modifiers: .command)
                Button("Logbook") { nav.selectedDestination = .logbook }
                    .keyboardShortcut("4", modifiers: .command)
                Divider()
                Button("Toggle List / Kanban") {
                    nav.projectViewMode = nav.projectViewMode == .list ? .kanban : .list
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])

                Button("Start / Pause Focus") {
                    if FocusTimerStore.shared.isActive {
                        FocusTimerStore.shared.togglePause()
                    } else {
                        FocusTimerStore.shared.start(taskID: nil, taskTitle: "Deep Focus", minutes: settings.defaultFocusMinutes)
                    }
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])

                Button("Complete Selected Task") {
                    guard let taskID = nav.selectedTaskID else { return }
                    let context = ModelContext(container)
                    let all = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
                    if let target = all.first(where: { $0.id == taskID }) {
                        WorkspaceService(modelContext: context).toggleCompletion(target)
                        if target.status == .completed {
                            nav.showUndoCompletion(for: target)
                        }
                    }
                }
                .keyboardShortcut(".", modifiers: .command)
            }
        }

        Window("Quick Capture", id: "quick-capture-hud") {
            QuickAddView()
                .modelContainer(container)
                .preferredColorScheme(settings.appearance.colorScheme)
                .frame(width: 540)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)

        MenuBarExtra("CivicTask", systemImage: "checkmark.circle") {
            MacMenuBarPopoverView(nav: nav)
                .modelContainer(container)
                .preferredColorScheme(settings.appearance.colorScheme)
        }
        .menuBarExtraStyle(.window)
    }
}
