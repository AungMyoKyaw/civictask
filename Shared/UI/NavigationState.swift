import Foundation
import SwiftData
import SwiftUI
import TaskCore

public struct AutofillContext: Equatable, Sendable {
    public let title: String
    public let urlString: String
    public let sourceApp: String

    public init(title: String, urlString: String, sourceApp: String) {
        self.title = title
        self.urlString = urlString
        self.sourceApp = sourceApp
    }
}

public enum SidebarDestination: Hashable, Sendable {
    case today
    case inbox
    case upcoming
    case anytime
    case someday
    case logbook
    case tags
    case project(UUID)
    case smartFilter(UUID)
}

@MainActor
@Observable
public final class CivicNavigationState {
    public var selectedDestination: SidebarDestination? = .today
    public var selectedTaskID: UUID?
    public var selectedTaskIDs: Set<UUID> = []
    public var projectViewMode: ViewDisplayMode = .list
    public var searchQuery: String = ""
    public var activeTagFilter: String? = nil
    public var showDayTimeline: Bool = false

    public var isQuickAddPresented: Bool = false
    public var quickAddPrefill: String = ""
    public var quickAddNotesPrefill: String = ""
    public var quickAddDefaultProjectID: UUID?
    public var inlineComposerTrigger: Int = 0
    public var inlineComposerPrefill: String = ""

    public var isInspectorVisible: Bool = false
    public var isCommandPalettePresented: Bool = false
    public var isNewProjectSheetPresented: Bool = false
    public var isNewFilterSheetPresented: Bool = false
    public var isBatchScheduleSheetPresented: Bool = false
    public var isBatchMoveSheetPresented: Bool = false
    public var isPortabilitySheetPresented: Bool = false

    public var statusToast: String?
    public var undoTaskID: UUID?
    public var undoToastMessage: String?

    public init() {}

    public var effectiveSelectedTaskIDs: Set<UUID> {
        var ids = selectedTaskIDs
        if let primary = selectedTaskID {
            ids.insert(primary)
        }
        return ids
    }

    public func selectTask(_ id: UUID, extending: Bool = false, openInspector: Bool = true) {
        if extending {
            if let existing = selectedTaskID {
                selectedTaskIDs.insert(existing)
            }
            if selectedTaskIDs.contains(id) {
                selectedTaskIDs.remove(id)
                if selectedTaskID == id {
                    selectedTaskID = selectedTaskIDs.first
                }
            } else {
                selectedTaskIDs.insert(id)
                selectedTaskID = id
            }
        } else {
            selectedTaskIDs = [id]
            selectedTaskID = id
            if openInspector {
                isInspectorVisible = true
            }
        }
    }

    public func clearSelection() {
        selectedTaskID = nil
        selectedTaskIDs.removeAll()
    }

    public func moveSelection(by delta: Int, in orderedIDs: [UUID]) {
        guard !orderedIDs.isEmpty else { return }
        if let current = selectedTaskID, let idx = orderedIDs.firstIndex(of: current) {
            let nextIdx = min(max(0, idx + delta), orderedIDs.count - 1)
            selectTask(orderedIDs[nextIdx], extending: false, openInspector: isInspectorVisible)
        } else {
            let target = delta >= 0 ? orderedIDs.first! : orderedIDs.last!
            selectTask(target, extending: false, openInspector: isInspectorVisible)
        }
    }

    public var supportsInlineCapture: Bool {
        switch selectedDestination {
        case .today, .inbox, .upcoming, .anytime, .someday, .project:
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

    public func openQuickAdd(prefill: String = "", notes: String = "", defaultProjectID: UUID? = nil) {
        quickAddPrefill = prefill
        quickAddNotesPrefill = notes
        quickAddDefaultProjectID = defaultProjectID
        isQuickAddPresented = true
    }

    public func jumpToTag(_ tagName: String) {
        activeTagFilter = tagName
        selectedDestination = .tags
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
            case .anytime: selectedDestination = .anytime
            case .someday: selectedDestination = .someday
            case .logbook: selectedDestination = .logbook
            case .tags: selectedDestination = .tags
            }
        case .project(let id):
            selectedDestination = .project(id)
        case .task(let id):
            selectTask(id, extending: false, openInspector: true)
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
            isPortabilitySheetPresented = true
        }
    }
}
