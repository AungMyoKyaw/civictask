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
        Window("CivicTask", id: "main") {
            MacMainView(nav: nav)
                .modelContainer(container)
                .preferredColorScheme(settings.appearance.colorScheme)
                .frame(minWidth: 940, minHeight: 620)
                .onAppear {
                    let context = container.mainContext
                    WorkspaceService(modelContext: context).seedInitialWorkspaceIfEmpty()
                    nav.consumePendingQuickCaptureIfNeeded()
                }
                .onOpenURL { url in
                    nav.handleDeepLink(url, modelContext: container.mainContext)
                }
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Task") {
                    nav.triggerNewTask()
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("Quick Capture…") {
                    nav.openQuickAdd()
                }
                .keyboardShortcut("n", modifiers: [.command, .option])

                Button("New Project…") {
                    nav.isNewProjectSheetPresented = true
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])

                Divider()

                Button("Command Palette…") {
                    nav.isCommandPalettePresented = true
                }
                .keyboardShortcut("k", modifiers: .command)

                Divider()

                Button("Import / Export Data…") {
                    nav.isPortabilitySheetPresented = true
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            }

            CommandGroup(replacing: .undoRedo) {
                Button("Undo") {
                    if let textView = NSApp.keyWindow?.firstResponder as? NSTextView,
                       let textUndo = textView.undoManager, textUndo.canUndo {
                        textUndo.undo()
                    } else if CivicModelContainer.sharedUndoManager.canUndo {
                        CivicModelContainer.sharedUndoManager.undo()
                        try? container.mainContext.save()
                    }
                }
                .keyboardShortcut("z", modifiers: .command)

                Button("Redo") {
                    if let textView = NSApp.keyWindow?.firstResponder as? NSTextView,
                       let textUndo = textView.undoManager, textUndo.canRedo {
                        textUndo.redo()
                    } else if CivicModelContainer.sharedUndoManager.canRedo {
                        CivicModelContainer.sharedUndoManager.redo()
                        try? container.mainContext.save()
                    }
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
            }

            CommandMenu("Navigate") {
                Button("Today") { nav.selectedDestination = .today }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Inbox") { nav.selectedDestination = .inbox }
                    .keyboardShortcut("2", modifiers: .command)
                Button("Upcoming") { nav.selectedDestination = .upcoming }
                    .keyboardShortcut("3", modifiers: .command)
                Button("Anytime") { nav.selectedDestination = .anytime }
                    .keyboardShortcut("4", modifiers: .command)
                Button("Someday") { nav.selectedDestination = .someday }
                    .keyboardShortcut("5", modifiers: .command)
                Button("Logbook") { nav.selectedDestination = .logbook }
                    .keyboardShortcut("6", modifiers: .command)
                Button("Tags") { nav.selectedDestination = .tags }
                    .keyboardShortcut("7", modifiers: .command)

                Divider()

                Button("Toggle Day Timeline") {
                    nav.selectedDestination = .today
                    nav.showDayTimeline.toggle()
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Button("Toggle List / Kanban") {
                    nav.projectViewMode = nav.projectViewMode == .list ? .kanban : .list
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])

                Button("Toggle Inspector") {
                    nav.isInspectorVisible.toggle()
                }
                .keyboardShortcut("i", modifiers: [.command, .option])

                Button("Start / Pause Focus") {
                    if FocusTimerStore.shared.isActive {
                        FocusTimerStore.shared.togglePause()
                    } else {
                        FocusTimerStore.shared.start(taskID: nil, taskTitle: "Deep Focus", minutes: settings.defaultFocusMinutes)
                    }
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            }

            CommandMenu("Task") {
                Button("Complete Selected") {
                    let ids = nav.effectiveSelectedTaskIDs
                    guard !ids.isEmpty else { return }
                    let context = container.mainContext
                    let all = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
                    let targets = all.filter { ids.contains($0.id) }
                    let service = WorkspaceService(modelContext: context)
                    if targets.count == 1, let single = targets.first {
                        service.toggleCompletion(single)
                        if single.status == .completed { nav.showUndoCompletion(for: single) }
                    } else {
                        service.batchComplete(targets)
                        nav.showToast("Completed \(targets.count) tasks")
                        nav.clearSelection()
                    }
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])

                Button("When / Schedule…") {
                    guard !nav.effectiveSelectedTaskIDs.isEmpty else { return }
                    nav.isBatchScheduleSheetPresented = true
                }
                .keyboardShortcut("s", modifiers: .command)

                Button("Move to Project…") {
                    guard !nav.effectiveSelectedTaskIDs.isEmpty else { return }
                    nav.isBatchMoveSheetPresented = true
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])

                Divider()

                Button("Delete Selected") {
                    let ids = nav.effectiveSelectedTaskIDs
                    guard !ids.isEmpty else { return }
                    let context = container.mainContext
                    let all = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
                    let targets = all.filter { ids.contains($0.id) }
                    WorkspaceService(modelContext: context).batchDelete(targets)
                    nav.clearSelection()
                    nav.isInspectorVisible = false
                }
                .keyboardShortcut(.delete, modifiers: .command)
            }
        }

        Settings {
            SettingsAndIntegrationsView()
                .modelContainer(container)
                .preferredColorScheme(settings.appearance.colorScheme)
        }

        MenuBarExtra("CivicTask", systemImage: "checkmark.circle") {
            MacMenuBarPopoverView(nav: nav)
                .modelContainer(container)
                .preferredColorScheme(settings.appearance.colorScheme)
        }
        .menuBarExtraStyle(.window)
    }
}
