import AppIntents
import Foundation
import SwiftData
import TaskCore
#if canImport(CoreSpotlight) && !os(watchOS)
import CoreSpotlight
#endif
#if canImport(WidgetKit)
import WidgetKit
#endif

// MARK: - TaskAppEntity (CoreSpotlight IndexedEntity on iOS/macOS, AppEntity on watchOS)

public struct TaskAppEntity: AppEntity, Sendable {
    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Task")
    public static let defaultQuery = TaskAppEntityQuery()

    public let id: String

    @Property(title: "Title")
    public var title: String

    @Property(title: "Notes")
    public var notes: String

    @Property(title: "Project")
    public var projectTitle: String

    @Property(title: "Completed")
    public var isCompleted: Bool

    public init(id: String, title: String, notes: String = "", projectTitle: String = "", isCompleted: Bool = false) {
        self.id = id
        self.title = title
        self.notes = notes
        self.projectTitle = projectTitle
        self.isCompleted = isCompleted
    }

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: projectTitle.isEmpty ? nil : "\(projectTitle)"
        )
    }
}

#if canImport(CoreSpotlight) && !os(watchOS)
extension TaskAppEntity: IndexedEntity {
    public var attributeSet: CSSearchableItemAttributeSet {
        let attrs = defaultAttributeSet
        attrs.title = title
        attrs.contentDescription = notes.isEmpty ? projectTitle : notes
        return attrs
    }
}
#endif

public struct TaskAppEntityQuery: EntityStringQuery, Sendable {
    public init() {}

    public func entities(for identifiers: [String]) async throws -> [TaskAppEntity] {
        let uuids = Set(identifiers.compactMap { UUID(uuidString: $0) })
        return await MainActor.run {
            let context = ModelContext(CivicModelContainer.shared)
            let items = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
            return items
                .filter { uuids.contains($0.id) }
                .map { TaskAppEntity(id: $0.id.uuidString, title: $0.title, notes: $0.notes, projectTitle: $0.project?.title ?? "", isCompleted: $0.status == .completed) }
        }
    }

    public func entities(matching string: String) async throws -> [TaskAppEntity] {
        let needle = string.trimmingCharacters(in: .whitespacesAndNewlines)
        return await MainActor.run {
            let context = ModelContext(CivicModelContainer.shared)
            let items = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
            return items
                .filter { needle.isEmpty || $0.title.localizedCaseInsensitiveContains(needle) || $0.notes.localizedCaseInsensitiveContains(needle) }
                .prefix(20)
                .map { TaskAppEntity(id: $0.id.uuidString, title: $0.title, notes: $0.notes, projectTitle: $0.project?.title ?? "", isCompleted: $0.status == .completed) }
        }
    }

    public func suggestedEntities() async throws -> [TaskAppEntity] {
        try await entities(matching: "")
    }
}

// MARK: - App Intents (Widgets, Control Center, Action Button, Siri AI, Shortcuts)

public struct CreateTaskIntent: AppIntent {
    public static let title: LocalizedStringResource = "Add Task to CivicTask"
    public static let description = IntentDescription("Creates a new task using CivicTask's natural-language parser (dates, #project, @tag, !1).")
    public static let openAppWhenRun: Bool = false

    @Parameter(title: "Task")
    public var input: String

    public init() {
        self.input = ""
    }

    public init(input: String) {
        self.input = input
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .result(dialog: "Provide a task title to add.")
        }
        let context = ModelContext(CivicModelContainer.shared)
        let service = WorkspaceService(modelContext: context)
        let created = service.createTask(fromNaturalLanguage: trimmed)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
        return .result(dialog: "Added \"\(created.title)\" to CivicTask.")
    }
}

public struct CompleteTaskIntent: AppIntent {
    public static let title: LocalizedStringResource = "Complete Task"
    public static let description = IntentDescription("Marks a CivicTask item completed and spawns the next occurrence if recurring.")
    public static let openAppWhenRun: Bool = false

    @Parameter(title: "Task ID")
    public var taskID: String

    public init() {
        self.taskID = ""
    }

    public init(taskID: String) {
        self.taskID = taskID
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let uuid = UUID(uuidString: taskID) else {
            return .result(dialog: "Invalid task identifier.")
        }
        let context = ModelContext(CivicModelContainer.shared)
        let service = WorkspaceService(modelContext: context)
        let all = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        guard let target = all.first(where: { $0.id == uuid }) else {
            return .result(dialog: "Task not found.")
        }
        service.toggleCompletion(target)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
        return .result(dialog: "Completed \"\(target.title)\".")
    }
}

public struct StartFocusSessionIntent: AppIntent {
    public static let title: LocalizedStringResource = "Start Focus Session"
    public static let description = IntentDescription("Starts a CivicTask Focus timer session and activates Live Activities on iOS.")
    public static let openAppWhenRun: Bool = true

    @Parameter(title: "Task Title", default: "Deep Focus")
    public var taskTitle: String

    @Parameter(title: "Minutes", default: 25)
    public var minutes: Int

    public init() {
        self.taskTitle = "Deep Focus"
        self.minutes = 25
    }

    public init(taskTitle: String = "Deep Focus", minutes: Int = 25) {
        self.taskTitle = taskTitle
        self.minutes = minutes
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        FocusTimerStore.shared.start(taskID: nil, taskTitle: taskTitle, minutes: max(1, minutes))
        return .result(dialog: "Started \(minutes)-minute focus session for \(taskTitle).")
    }
}

public struct OpenQuickCaptureIntent: AppIntent {
    public static let title: LocalizedStringResource = "Quick Capture Task"
    public static let description = IntentDescription("Opens CivicTask directly to the Quick Capture composer.")
    public static let openAppWhenRun: Bool = true

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        CivicConstants.sharedDefaults.set(true, forKey: "civictask.pendingQuickCapture")
        return .result()
    }
}

public struct CivicTaskShortcuts: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CreateTaskIntent(),
            phrases: [
                "Add a task in \(.applicationName)",
                "Capture a task with \(.applicationName)",
            ],
            shortTitle: "Add Task",
            systemImageName: "plus.circle"
        )
        AppShortcut(
            intent: StartFocusSessionIntent(),
            phrases: [
                "Start focus in \(.applicationName)",
                "Start a focus timer with \(.applicationName)",
            ],
            shortTitle: "Start Focus",
            systemImageName: "timer"
        )
        AppShortcut(
            intent: OpenQuickCaptureIntent(),
            phrases: [
                "Quick capture in \(.applicationName)",
            ],
            shortTitle: "Quick Capture",
            systemImageName: "bolt.fill"
        )
    }
}

public enum SpotlightIndexer {
    @MainActor
    public static func reindex(_ tasks: [TaskItem]) {
        #if canImport(CoreSpotlight) && !os(watchOS)
        let entities = tasks.filter { !$0.status.isClosed }.prefix(200).map {
            TaskAppEntity(
                id: $0.id.uuidString,
                title: $0.title,
                notes: $0.notes,
                projectTitle: $0.project?.title ?? "",
                isCompleted: $0.status == .completed
            )
        }
        Task.detached(priority: .utility) {
            let index = CSSearchableIndex(name: CivicConstants.spotlightIndexName)
            try? await index.indexAppEntities(entities)
        }
        #endif
    }
}
