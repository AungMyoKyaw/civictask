import Foundation
import SwiftData
import SwiftUI
import TaskCore

public enum SidebarDestination: Hashable, Sendable {
    case today
    case inbox
    case upcoming
    case logbook
    case project(UUID)
    case smartFilter(UUID)
    case templates
    case portability
    case settings
}

@MainActor
@Observable
public final class CivicNavigationState {
    public var selectedDestination: SidebarDestination? = .today
    public var selectedTaskID: UUID?
    public var projectViewMode: ViewDisplayMode = .list
    public var searchQuery: String = ""
    public var isQuickAddPresented: Bool = false
    public var quickAddPrefill: String = ""
    public var quickAddDefaultProjectID: UUID?
    public var inlineComposerTrigger: Int = 0
    public var inlineComposerPrefill: String = ""
    public var isInspectorVisible: Bool = false
    public var isCommandPalettePresented: Bool = false
    public var isNewProjectSheetPresented: Bool = false
    public var isNewFilterSheetPresented: Bool = false
    public var statusToast: String?
    public var undoTaskID: UUID?
    public var undoToastMessage: String?

    public init() {}

    public var supportsInlineCapture: Bool {
        switch selectedDestination {
        case .today, .inbox, .upcoming, .project:
            return true
        default:
            return false
        }
    }

    public func triggerNewTask(prefill: String = "", defaultProjectID: UUID? = nil, forceSheet: Bool = false) {
        if !forceSheet && supportsInlineCapture {
            inlineComposerPrefill = prefill
            inlineComposerTrigger += 1
        } else {
            openQuickAdd(prefill: prefill, defaultProjectID: defaultProjectID)
        }
    }

    public func openQuickAdd(prefill: String = "", defaultProjectID: UUID? = nil) {
        quickAddPrefill = prefill
        quickAddDefaultProjectID = defaultProjectID
        isQuickAddPresented = true
    }

    public func consumePendingQuickCaptureIfNeeded() {
        let key = "civictask.pendingQuickCapture"
        if CivicConstants.sharedDefaults.bool(forKey: key) {
            CivicConstants.sharedDefaults.set(false, forKey: key)
            openQuickAdd()
        }
    }

    public func showToast(_ message: String) {
        statusToast = message
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if self.statusToast == message {
                self.statusToast = nil
            }
        }
    }

    public func showUndoCompletion(for task: TaskItem) {
        let id = task.id
        let msg = "Completed \"\(task.title)\""
        undoTaskID = id
        undoToastMessage = msg
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if self.undoTaskID == id {
                self.undoTaskID = nil
                self.undoToastMessage = nil
            }
        }
    }

    public func handleDeepLink(_ url: URL, modelContext: ModelContext) {
        guard let route = DeepLinkCodec.parse(url) else { return }
        switch route {
        case .view(let kind):
            switch kind {
            case .inbox: selectedDestination = .inbox
            case .today: selectedDestination = .today
            case .upcoming: selectedDestination = .upcoming
            case .logbook: selectedDestination = .logbook
            }
        case .project(let id):
            selectedDestination = .project(id)
        case .task(let id):
            selectedTaskID = id
            isInspectorVisible = true
            let all = (try? modelContext.fetch(FetchDescriptor<TaskItem>())) ?? []
            if let task = all.first(where: { $0.id == id }), let pid = task.project?.id {
                selectedDestination = .project(pid)
            }
        case .quickAdd(let text):
            openQuickAdd(prefill: text ?? "")
        case .startFocus(let taskID, let minutes):
            var title = "Deep Focus"
            var projectTitle = ""
            if let taskID {
                let all = (try? modelContext.fetch(FetchDescriptor<TaskItem>())) ?? []
                if let task = all.first(where: { $0.id == taskID }) {
                    title = task.title
                    projectTitle = task.project?.title ?? ""
                }
            }
            FocusTimerStore.shared.start(taskID: taskID, taskTitle: title, projectTitle: projectTitle, minutes: minutes)
        case .export:
            selectedDestination = .portability
        }
    }
}
