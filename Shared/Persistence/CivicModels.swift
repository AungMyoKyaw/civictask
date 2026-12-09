import Foundation
import SwiftData
import TaskCore

// MARK: - CloudKit-Compatible SwiftData Schema
// Mandatory CloudKit invariants enforced across every @Model:
// 1. No @Attribute(.unique) or #Unique constraints.
// 2. Every @Relationship is optional with explicit inverse and .cascade/.nullify delete rule (never .deny).
// 3. Every non-optional stored property has a default value.

@Model
public final class ProjectItem {
    public var id: UUID = UUID()
    public var title: String = ""
    public var notes: String = ""
    public var areaName: String?
    public var iconName: String = "folder"
    public var colorHex: String = "#1D5B9B"
    public var templateKey: String?
    public var isPublicGood: Bool = false
    public var isShared: Bool = false
    public var cloudShareRecordName: String?
    public var isArchived: Bool = false
    public var sortOrder: Double = 0
    public var updatedAt: Date = Date()

    @Relationship(deleteRule: .nullify, inverse: \TaskItem.project)
    public var tasks: [TaskItem]?

    @Relationship(deleteRule: .cascade, inverse: \SectionHeading.project)
    public var headings: [SectionHeading]?

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        areaName: String? = nil,
        iconName: String = "folder",
        colorHex: String = "#1D5B9B",
        templateKey: String? = nil,
        isPublicGood: Bool = false,
        isShared: Bool = false,
        cloudShareRecordName: String? = nil,
        isArchived: Bool = false,
        sortOrder: Double = 0,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.areaName = areaName
        self.iconName = iconName
        self.colorHex = colorHex
        self.templateKey = templateKey
        self.isPublicGood = isPublicGood
        self.isShared = isShared
        self.cloudShareRecordName = cloudShareRecordName
        self.isArchived = isArchived
        self.sortOrder = sortOrder
        self.updatedAt = updatedAt
    }

    public var sortedHeadings: [SectionHeading] {
        (headings ?? []).sorted { $0.sortOrder < $1.sortOrder }
    }

    public var openTaskCount: Int {
        (tasks ?? []).filter { !$0.status.isClosed }.count
    }

    public var completedTaskCount: Int {
        (tasks ?? []).filter { $0.status == .completed }.count
    }

    public var completionProgress: Double {
        let total = openTaskCount + completedTaskCount
        guard total > 0 else { return 0 }
        return Double(completedTaskCount) / Double(total)
    }

    public func toDTO() -> ProjectDTO {
        ProjectDTO(
            id: id,
            title: title,
            notes: notes,
            areaName: areaName,
            iconName: iconName,
            colorHex: colorHex,
            templateKey: templateKey,
            isPublicGood: isPublicGood,
            isShared: isShared,
            isArchived: isArchived,
            sortOrder: sortOrder,
            updatedAt: updatedAt,
            headings: sortedHeadings.map { $0.toDTO() }
        )
    }
}

@Model
public final class SectionHeading {
    public var id: UUID = UUID()
    public var title: String = ""
    public var sortOrder: Double = 0
    public var isCollapsed: Bool = false

    public var project: ProjectItem?

    @Relationship(deleteRule: .nullify, inverse: \TaskItem.heading)
    public var tasks: [TaskItem]?

    public init(
        id: UUID = UUID(),
        title: String,
        sortOrder: Double = 0,
        isCollapsed: Bool = false,
        project: ProjectItem? = nil
    ) {
        self.id = id
        self.title = title
        self.sortOrder = sortOrder
        self.isCollapsed = isCollapsed
        self.project = project
    }

    public func toDTO() -> SectionHeadingDTO {
        SectionHeadingDTO(id: id, title: title, sortOrder: sortOrder, isCollapsed: isCollapsed)
    }
}

@Model
public final class TagItem {
    public var id: UUID = UUID()
    public var name: String = ""
    public var colorHex: String = "#59554E"
    public var sortOrder: Double = 0

    @Relationship(deleteRule: .nullify, inverse: \TaskItem.tags)
    public var tasks: [TaskItem]?

    public init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#59554E",
        sortOrder: Double = 0
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.sortOrder = sortOrder
    }

    public func toDTO() -> TagDTO {
        TagDTO(id: id, name: name, colorHex: colorHex, sortOrder: sortOrder)
    }
}

@Model
public final class SubtaskItem {
    public var id: UUID = UUID()
    public var title: String = ""
    public var isCompleted: Bool = false
    public var sortOrder: Double = 0
    public var completedAt: Date?

    public var task: TaskItem?

    public init(
        id: UUID = UUID(),
        title: String,
        isCompleted: Bool = false,
        sortOrder: Double = 0,
        completedAt: Date? = nil,
        task: TaskItem? = nil
    ) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.sortOrder = sortOrder
        self.completedAt = completedAt
        self.task = task
    }

    public func toDTO() -> SubtaskDTO {
        SubtaskDTO(id: id, title: title, isCompleted: isCompleted, sortOrder: sortOrder, completedAt: completedAt)
    }
}

@Model
public final class AttachmentItem {
    public var id: UUID = UUID()
    public var fileName: String = ""
    public var contentType: String = "public.data"
    public var byteCount: Int = 0
    public var createdAt: Date = Date()

    @Attribute(.externalStorage)
    public var data: Data = Data()

    public var task: TaskItem?

    public init(
        id: UUID = UUID(),
        fileName: String,
        contentType: String = "public.data",
        data: Data = Data(),
        createdAt: Date = Date(),
        task: TaskItem? = nil
    ) {
        self.id = id
        self.fileName = fileName
        self.contentType = contentType
        self.data = data
        self.byteCount = data.count
        self.createdAt = createdAt
        self.task = task
    }
}

@Model
public final class TaskItem {
    public var id: UUID = UUID()
    public var title: String = ""
    public var notes: String = ""
    public var statusRaw: String = TaskStatus.inbox.rawValue
    public var startDate: Date?
    public var deadline: Date?
    public var isEvening: Bool = false
    public var isUrgentAlarm: Bool = false
    public var priorityRaw: Int = TaskPriority.none.rawValue
    public var recurrenceData: Data?
    public var estimatedMinutes: Int?
    public var sortOrder: Double = 0
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var completedAt: Date?
    public var eventKitReminderID: String?
    public var alarmKitID: String?

    public var project: ProjectItem?
    public var heading: SectionHeading?

    @Relationship(deleteRule: .cascade, inverse: \SubtaskItem.task)
    public var subtasks: [SubtaskItem]?

    @Relationship(deleteRule: .cascade, inverse: \AttachmentItem.task)
    public var attachments: [AttachmentItem]?

    public var tags: [TagItem]?

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        status: TaskStatus = .inbox,
        startDate: Date? = nil,
        deadline: Date? = nil,
        isEvening: Bool = false,
        isUrgentAlarm: Bool = false,
        priority: TaskPriority = .none,
        recurrence: RecurrenceRule? = nil,
        estimatedMinutes: Int? = nil,
        sortOrder: Double = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        completedAt: Date? = nil,
        eventKitReminderID: String? = nil,
        alarmKitID: String? = nil,
        project: ProjectItem? = nil,
        heading: SectionHeading? = nil
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.statusRaw = status.rawValue
        self.startDate = startDate
        self.deadline = deadline
        self.isEvening = isEvening
        self.isUrgentAlarm = isUrgentAlarm
        self.priorityRaw = priority.rawValue
        self.recurrenceData = recurrence?.encodedData()
        self.estimatedMinutes = estimatedMinutes
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.completedAt = completedAt
        self.eventKitReminderID = eventKitReminderID
        self.alarmKitID = alarmKitID
        self.project = project
        self.heading = heading
    }

    public var status: TaskStatus {
        get { TaskStatus(rawValue: statusRaw) ?? .inbox }
        set {
            statusRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var priority: TaskPriority {
        get { TaskPriority(rawValue: priorityRaw) ?? .none }
        set {
            priorityRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var recurrence: RecurrenceRule? {
        get { RecurrenceRule.decode(from: recurrenceData) }
        set {
            recurrenceData = newValue?.encodedData()
            updatedAt = Date()
        }
    }

    public var sortedSubtasks: [SubtaskItem] {
        (subtasks ?? []).sorted { $0.sortOrder < $1.sortOrder }
    }

    public var completedSubtaskCount: Int {
        (subtasks ?? []).filter(\.isCompleted).count
    }

    public var sortedAttachments: [AttachmentItem] {
        (attachments ?? []).sorted { $0.createdAt < $1.createdAt }
    }

    public func toDTO() -> TaskDTO {
        TaskDTO(
            id: id,
            title: title,
            notes: notes,
            status: status,
            startDate: startDate,
            deadline: deadline,
            isEvening: isEvening,
            isUrgentAlarm: isUrgentAlarm,
            priority: priority,
            recurrence: recurrence,
            estimatedMinutes: estimatedMinutes,
            sortOrder: sortOrder,
            createdAt: createdAt,
            updatedAt: updatedAt,
            completedAt: completedAt,
            eventKitReminderID: eventKitReminderID,
            projectID: project?.id,
            headingID: heading?.id,
            subtasks: sortedSubtasks.map { $0.toDTO() },
            tagNames: (tags ?? []).map(\.name).sorted()
        )
    }
}

@Model
public final class SmartFilterItem {
    public var id: UUID = UUID()
    public var name: String = ""
    public var iconName: String = "line.3.horizontal.decrease.circle"
    public var predicateData: Data = Data()
    public var sortOrder: Double = 0

    public init(
        id: UUID = UUID(),
        name: String,
        iconName: String = "line.3.horizontal.decrease.circle",
        predicate: SmartFilterPredicate = SmartFilterPredicate(),
        sortOrder: Double = 0
    ) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.predicateData = (try? JSONEncoder().encode(predicate)) ?? Data()
        self.sortOrder = sortOrder
    }

    public var predicate: SmartFilterPredicate {
        get {
            (try? JSONDecoder().decode(SmartFilterPredicate.self, from: predicateData)) ?? SmartFilterPredicate()
        }
        set {
            predicateData = (try? JSONEncoder().encode(newValue)) ?? Data()
        }
    }

    public func toDTO() -> SmartFilterDTO {
        SmartFilterDTO(id: id, name: name, iconName: iconName, predicate: predicate, sortOrder: sortOrder)
    }
}

@Model
public final class FocusSessionItem {
    public var id: UUID = UUID()
    public var taskID: UUID?
    public var taskTitle: String = ""
    public var plannedDurationSec: Int = 1500
    public var startedAt: Date = Date()
    public var endedAt: Date?
    public var stateRaw: String = FocusSessionState.running.rawValue

    public init(
        id: UUID = UUID(),
        taskID: UUID? = nil,
        taskTitle: String = "",
        plannedDurationSec: Int = 1500,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        state: FocusSessionState = .running
    ) {
        self.id = id
        self.taskID = taskID
        self.taskTitle = taskTitle
        self.plannedDurationSec = plannedDurationSec
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.stateRaw = state.rawValue
    }

    public var state: FocusSessionState {
        get { FocusSessionState(rawValue: stateRaw) ?? .idle }
        set { stateRaw = newValue.rawValue }
    }

    public func toDTO() -> FocusSessionDTO {
        FocusSessionDTO(
            id: id,
            taskID: taskID,
            plannedDurationSec: plannedDurationSec,
            startedAt: startedAt,
            endedAt: endedAt,
            state: state
        )
    }
}
