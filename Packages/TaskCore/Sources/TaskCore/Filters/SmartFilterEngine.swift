import Foundation

public struct TodayBuckets: Equatable, Sendable {
    public var overdue: [TaskDTO]
    public var todayDaytime: [TaskDTO]
    public var thisEvening: [TaskDTO]

    public init(overdue: [TaskDTO] = [], todayDaytime: [TaskDTO] = [], thisEvening: [TaskDTO] = []) {
        self.overdue = overdue
        self.todayDaytime = todayDaytime
        self.thisEvening = thisEvening
    }

    public var totalCount: Int {
        overdue.count + todayDaytime.count + thisEvening.count
    }
}

public struct SmartFilterEngine: Sendable {
    public init() {}

    public func isInInbox(_ task: TaskDTO) -> Bool {
        guard !task.status.isClosed else { return false }
        return task.status == .inbox || (task.projectID == nil && task.startDate == nil && task.deadline == nil)
    }

    public func bucketToday(
        _ tasks: [TaskDTO],
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> TodayBuckets {
        let startOfToday = calendar.startOfDay(for: referenceDate)
        guard let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) else {
            return TodayBuckets()
        }

        var overdue: [TaskDTO] = []
        var daytime: [TaskDTO] = []
        var evening: [TaskDTO] = []

        for task in tasks where !task.status.isClosed {
            let hasPastDeadline = task.deadline.map { $0 < startOfToday } ?? false
            let hasPastStart = task.startDate.map { $0 < startOfToday } ?? false
            let startsToday = task.startDate.map { $0 >= startOfToday && $0 < startOfTomorrow } ?? false
            let dueToday = task.deadline.map { $0 >= startOfToday && $0 < startOfTomorrow } ?? false

            if hasPastDeadline || hasPastStart {
                overdue.append(task)
            } else if startsToday || dueToday {
                if task.isEvening {
                    evening.append(task)
                } else {
                    daytime.append(task)
                }
            }
        }

        return TodayBuckets(
            overdue: overdue.sorted(by: defaultSort),
            todayDaytime: daytime.sorted(by: defaultSort),
            thisEvening: evening.sorted(by: defaultSort)
        )
    }

    public func upcomingTasks(
        _ tasks: [TaskDTO],
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [TaskDTO] {
        let startOfToday = calendar.startOfDay(for: referenceDate)
        guard let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) else {
            return []
        }

        return tasks
            .filter { task in
                guard !task.status.isClosed else { return false }
                let date = task.startDate ?? task.deadline
                guard let date else { return false }
                return date >= startOfTomorrow
            }
            .sorted { lhs, rhs in
                let ld = lhs.startDate ?? lhs.deadline ?? .distantFuture
                let rd = rhs.startDate ?? rhs.deadline ?? .distantFuture
                if ld != rd { return ld < rd }
                return defaultSort(lhs, rhs)
            }
    }

    public func logbookTasks(_ tasks: [TaskDTO]) -> [TaskDTO] {
        tasks
            .filter { $0.status.isClosed }
            .sorted { ($0.completedAt ?? $0.updatedAt) > ($1.completedAt ?? $1.updatedAt) }
    }

    public func evaluate(
        _ predicate: SmartFilterPredicate,
        tasks: [TaskDTO],
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [TaskDTO] {
        let startOfToday = calendar.startOfDay(for: referenceDate)

        return tasks.filter { task in
            if !predicate.includeCompleted && task.status.isClosed {
                return false
            }
            if let projectIDs = predicate.projectIDs, !projectIDs.isEmpty {
                guard let pid = task.projectID, projectIDs.contains(pid) else { return false }
            }
            if let requiredTags = predicate.requiredTags, !requiredTags.isEmpty {
                let loweredTaskTags = Set(task.tagNames.map { $0.lowercased() })
                for req in requiredTags where !loweredTaskTags.contains(req.lowercased()) {
                    return false
                }
            }
            if let minPrio = predicate.minPriority, task.priority < minPrio {
                return false
            }
            if let requireDeadline = predicate.requireDeadline, requireDeadline && task.deadline == nil {
                return false
            }
            if let days = predicate.dueWithinDays {
                guard let effectiveDate = task.deadline ?? task.startDate,
                      let horizon = calendar.date(byAdding: .day, value: days + 1, to: startOfToday) else {
                    return false
                }
                if effectiveDate >= horizon {
                    return false
                }
            }
            if let urgent = predicate.requireUrgentAlarm, urgent && !task.isUrgentAlarm {
                return false
            }
            if let evening = predicate.requireEvening, evening && !task.isEvening {
                return false
            }
            if let search = predicate.searchText?.trimmingCharacters(in: .whitespacesAndNewlines), !search.isEmpty {
                let haystack = [task.title, task.notes, task.tagNames.joined(separator: " ")].joined(separator: " ")
                if !haystack.localizedCaseInsensitiveContains(search) {
                    return false
                }
            }
            return true
        }.sorted(by: defaultSort)
    }

    private func defaultSort(_ lhs: TaskDTO, _ rhs: TaskDTO) -> Bool {
        if lhs.isUrgentAlarm != rhs.isUrgentAlarm { return lhs.isUrgentAlarm }
        if lhs.priority != rhs.priority { return lhs.priority > rhs.priority }
        if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
        return lhs.createdAt < rhs.createdAt
    }
}
