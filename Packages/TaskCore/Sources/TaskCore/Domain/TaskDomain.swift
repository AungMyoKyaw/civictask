import Foundation

public enum TaskStatus: String, Codable, CaseIterable, Sendable {
    case inbox
    case active
    case someday
    case completed
    case canceled

    public var isClosed: Bool {
        self == .completed || self == .canceled
    }
}

public enum TaskPriority: Int, Codable, CaseIterable, Comparable, Sendable {
    case none = 0
    case low = 1
    case medium = 2
    case high = 3

    public static func < (lhs: TaskPriority, rhs: TaskPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var label: String {
        switch self {
        case .none: return "None"
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        }
    }

    public var shortBadge: String? {
        switch self {
        case .none: return nil
        case .low: return "!Low"
        case .medium: return "!Med"
        case .high: return "!High"
        }
    }
}

public enum RecurrenceMode: String, Codable, CaseIterable, Sendable {
    case calendar
    case afterCompletion
}

public enum RecurrenceUnit: String, Codable, CaseIterable, Sendable {
    case day
    case weekday
    case week
    case month
    case year
}

public struct RecurrenceRule: Codable, Equatable, Hashable, Sendable {
    public var mode: RecurrenceMode
    public var unit: RecurrenceUnit
    public var interval: Int
    public var weekdays: [Int]? // 1 = Sunday ... 7 = Saturday

    public init(
        mode: RecurrenceMode = .calendar,
        unit: RecurrenceUnit = .day,
        interval: Int = 1,
        weekdays: [Int]? = nil
    ) {
        self.mode = mode
        self.unit = unit
        self.interval = max(1, interval)
        self.weekdays = weekdays
    }

    public var humanSummary: String {
        let unitWord: String
        switch unit {
        case .day: unitWord = interval == 1 ? "day" : "days"
        case .weekday: unitWord = "weekday"
        case .week: unitWord = interval == 1 ? "week" : "weeks"
        case .month: unitWord = interval == 1 ? "month" : "months"
        case .year: unitWord = interval == 1 ? "year" : "years"
        }

        let base = interval == 1 ? "Every \(unitWord)" : "Every \(interval) \(unitWord)"
        switch mode {
        case .calendar:
            return base
        case .afterCompletion:
            return "\(base) after completion"
        }
    }

    public func encodedData() -> Data? {
        try? JSONEncoder().encode(self)
    }

    public static func decode(from data: Data?) -> RecurrenceRule? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(RecurrenceRule.self, from: data)
    }
}

public enum FocusSessionState: String, Codable, CaseIterable, Sendable {
    case idle
    case running
    case paused
    case completed
}

public enum ViewDisplayMode: String, Codable, CaseIterable, Sendable {
    case list
    case kanban
}

public enum PublicGoodCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case personal
    case openSource
    case nonProfit
    case education
    case communityCivic

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .personal: return "Personal Use"
        case .openSource: return "Open Source"
        case .nonProfit: return "Non-Profit / Charity"
        case .education: return "Education & Research"
        case .communityCivic: return "Community & Civic"
        }
    }

    public var badgeText: String {
        switch self {
        case .personal: return "Personal · Free"
        case .openSource: return "Public Good · OSS"
        case .nonProfit: return "Public Good · Non-Profit"
        case .education: return "Public Good · Education"
        case .communityCivic: return "Public Good · Civic"
        }
    }

    public var isPublicGood: Bool {
        self != .personal
    }
}

public enum SmartViewKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case inbox
    case today
    case upcoming
    case anytime
    case someday
    case logbook
    case tags

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .inbox: return "Inbox"
        case .today: return "Today"
        case .upcoming: return "Upcoming"
        case .anytime: return "Anytime"
        case .someday: return "Someday"
        case .logbook: return "Logbook"
        case .tags: return "Tags"
        }
    }

    public var systemImage: String {
        switch self {
        case .inbox: return "tray"
        case .today: return "star"
        case .upcoming: return "calendar"
        case .anytime: return "square.stack.3d.up"
        case .someday: return "archivebox"
        case .logbook: return "checkmark.circle"
        case .tags: return "tag"
        }
    }
}

public struct SubtaskDTO: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var isCompleted: Bool
    public var sortOrder: Double
    public var completedAt: Date?

    public init(
        id: UUID = UUID(),
        title: String,
        isCompleted: Bool = false,
        sortOrder: Double = 0,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.sortOrder = sortOrder
        self.completedAt = completedAt
    }
}

public struct SectionHeadingDTO: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var sortOrder: Double
    public var isCollapsed: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        sortOrder: Double = 0,
        isCollapsed: Bool = false
    ) {
        self.id = id
        self.title = title
        self.sortOrder = sortOrder
        self.isCollapsed = isCollapsed
    }
}

public struct TagDTO: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var colorHex: String
    public var sortOrder: Double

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
}

public struct ProjectDTO: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var notes: String
    public var areaName: String?
    public var iconName: String
    public var colorHex: String
    public var templateKey: String?
    public var isPublicGood: Bool
    public var isShared: Bool
    public var isArchived: Bool
    public var sortOrder: Double
    public var updatedAt: Date
    public var headings: [SectionHeadingDTO]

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
        isArchived: Bool = false,
        sortOrder: Double = 0,
        updatedAt: Date = Date(),
        headings: [SectionHeadingDTO] = []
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
        self.isArchived = isArchived
        self.sortOrder = sortOrder
        self.updatedAt = updatedAt
        self.headings = headings
    }
}

public struct TaskDTO: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var notes: String
    public var status: TaskStatus
    public var startDate: Date?
    public var deadline: Date?
    public var isEvening: Bool
    public var isUrgentAlarm: Bool
    public var priority: TaskPriority
    public var recurrence: RecurrenceRule?
    public var estimatedMinutes: Int?
    public var sortOrder: Double
    public var createdAt: Date
    public var updatedAt: Date
    public var completedAt: Date?
    public var eventKitReminderID: String?
    public var projectID: UUID?
    public var headingID: UUID?
    public var subtasks: [SubtaskDTO]
    public var tagNames: [String]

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
        projectID: UUID? = nil,
        headingID: UUID? = nil,
        subtasks: [SubtaskDTO] = [],
        tagNames: [String] = []
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.status = status
        self.startDate = startDate
        self.deadline = deadline
        self.isEvening = isEvening
        self.isUrgentAlarm = isUrgentAlarm
        self.priority = priority
        self.recurrence = recurrence
        self.estimatedMinutes = estimatedMinutes
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.completedAt = completedAt
        self.eventKitReminderID = eventKitReminderID
        self.projectID = projectID
        self.headingID = headingID
        self.subtasks = subtasks
        self.tagNames = tagNames
    }
}

public struct SmartFilterPredicate: Codable, Equatable, Hashable, Sendable {
    public var projectIDs: [UUID]?
    public var requiredTags: [String]?
    public var minPriority: TaskPriority?
    public var requireDeadline: Bool?
    public var dueWithinDays: Int?
    public var requireUrgentAlarm: Bool?
    public var requireEvening: Bool?
    public var includeCompleted: Bool
    public var searchText: String?

    public init(
        projectIDs: [UUID]? = nil,
        requiredTags: [String]? = nil,
        minPriority: TaskPriority? = nil,
        requireDeadline: Bool? = nil,
        dueWithinDays: Int? = nil,
        requireUrgentAlarm: Bool? = nil,
        requireEvening: Bool? = nil,
        includeCompleted: Bool = false,
        searchText: String? = nil
    ) {
        self.projectIDs = projectIDs
        self.requiredTags = requiredTags
        self.minPriority = minPriority
        self.requireDeadline = requireDeadline
        self.dueWithinDays = dueWithinDays
        self.requireUrgentAlarm = requireUrgentAlarm
        self.requireEvening = requireEvening
        self.includeCompleted = includeCompleted
        self.searchText = searchText
    }
}

public struct SmartFilterDTO: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var iconName: String
    public var predicate: SmartFilterPredicate
    public var sortOrder: Double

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
        self.predicate = predicate
        self.sortOrder = sortOrder
    }
}

public struct FocusSessionDTO: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var taskID: UUID?
    public var plannedDurationSec: Int
    public var startedAt: Date
    public var endedAt: Date?
    public var state: FocusSessionState

    public init(
        id: UUID = UUID(),
        taskID: UUID? = nil,
        plannedDurationSec: Int = 1500,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        state: FocusSessionState = .running
    ) {
        self.id = id
        self.taskID = taskID
        self.plannedDurationSec = plannedDurationSec
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.state = state
    }
}

public struct WorkspaceSnapshot: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var exportedAt: Date
    public var publicGoodCategory: PublicGoodCategory
    public var projects: [ProjectDTO]
    public var tags: [TagDTO]
    public var tasks: [TaskDTO]
    public var smartFilters: [SmartFilterDTO]
    public var focusSessions: [FocusSessionDTO]

    public init(
        schemaVersion: Int = WorkspaceSnapshot.currentSchemaVersion,
        exportedAt: Date = Date(),
        publicGoodCategory: PublicGoodCategory = .personal,
        projects: [ProjectDTO] = [],
        tags: [TagDTO] = [],
        tasks: [TaskDTO] = [],
        smartFilters: [SmartFilterDTO] = [],
        focusSessions: [FocusSessionDTO] = []
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.publicGoodCategory = publicGoodCategory
        self.projects = projects
        self.tags = tags
        self.tasks = tasks
        self.smartFilters = smartFilters
        self.focusSessions = focusSessions
    }
}
