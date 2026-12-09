import Foundation
import SwiftData
import TaskCore
#if canImport(WidgetKit)
import WidgetKit
#endif

@MainActor
public final class WorkspaceService {
    public let modelContext: ModelContext
    private let parser = NaturalLanguageParser()
    private let recurrenceEngine = RecurrenceEngine()
    private let portabilityCodec = PortabilityCodec()
    private let merger = WorkspaceMerger()

    public init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    // MARK: - Task Creation & Natural-Language Parsing

    @discardableResult
    public func createTask(
        fromNaturalLanguage input: String,
        notes: String = "",
        defaultProject: ProjectItem? = nil,
        defaultHeading: SectionHeading? = nil,
        defaultStartDate: Date? = nil,
        explicitDeadline: Date? = nil,
        explicitIsEvening: Bool? = nil,
        explicitIsUrgentAlarm: Bool? = nil,
        explicitPriority: TaskPriority? = nil,
        extraTags: [String] = [],
        ignoredTokenIDs: Set<String> = []
    ) -> TaskItem {
        let draft = parser.parse(input, ignoredTokenIDs: ignoredTokenIDs)
        let project: ProjectItem?
        if let projectName = draft.projectName {
            project = findOrCreateProject(named: projectName)
        } else {
            project = defaultProject
        }

        let resolvedStart = draft.startDate ?? defaultStartDate
        let resolvedDeadline = explicitDeadline ?? draft.deadline
        let resolvedEvening = explicitIsEvening ?? draft.isEvening
        let resolvedUrgent = explicitIsUrgentAlarm ?? draft.isUrgentAlarm
        let resolvedPriority: TaskPriority = {
            if let explicitPriority, explicitPriority != .none {
                return explicitPriority
            }
            return draft.priority
        }()
        let status: TaskStatus = (project == nil && resolvedStart == nil && resolvedDeadline == nil) ? .inbox : .active

        let item = TaskItem(
            title: draft.cleanTitle.isEmpty ? "Untitled Task" : draft.cleanTitle,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            status: status,
            startDate: resolvedStart,
            deadline: resolvedDeadline,
            isEvening: resolvedEvening,
            isUrgentAlarm: resolvedUrgent,
            priority: resolvedPriority,
            recurrence: draft.recurrence,
            sortOrder: nextSortOrder(),
            project: project,
            heading: project?.id == defaultHeading?.project?.id ? defaultHeading : nil
        )

        var mergedTagNames: [String] = []
        var seen = Set<String>()
        for raw in draft.tags + extraTags {
            let cleaned = raw.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "@#")))
            let key = cleaned.lowercased()
            if !cleaned.isEmpty && !seen.contains(key) {
                seen.insert(key)
                mergedTagNames.append(cleaned)
            }
        }
        if !mergedTagNames.isEmpty {
            item.tags = mergedTagNames.map { findOrCreateTag(named: $0) }
        }

        modelContext.insert(item)
        saveAndNotify()

        if let alertDate = item.deadline ?? item.startDate, alertDate > Date() {
            let id = item.id
            let title = item.title
            let projectTitle = item.project?.title
            let urgent = item.isUrgentAlarm
            Task {
                await NotificationAndAlarmBridge.shared.scheduleAlert(
                    taskID: id,
                    title: title,
                    projectTitle: projectTitle,
                    fireDate: alertDate,
                    isUrgentAlarm: urgent
                )
            }
        }

        return item
    }

    // MARK: - Completion & Recurrence Spawning

    public func toggleCompletion(_ task: TaskItem, now: Date = Date()) {
        let nowCompleted: Bool
        if task.status == .completed {
            task.status = task.project == nil && task.startDate == nil ? .inbox : .active
            task.completedAt = nil
            nowCompleted = false
        } else {
            task.status = .completed
            task.completedAt = now
            nowCompleted = true
            NotificationAndAlarmBridge.shared.cancelAlert(taskID: task.id)

            if let rule = task.recurrence {
                spawnNextOccurrence(from: task, rule: rule, completedAt: now)
            }
        }
        task.updatedAt = now
        saveAndNotify()

        if let reminderID = task.eventKitReminderID, CivicSettings.shared.remindersBridgeEnabled {
            Task {
                await EventKitBridge.shared.setReminderCompleted(identifier: reminderID, isCompleted: nowCompleted)
            }
        }
    }

    @discardableResult
    public func spawnNextOccurrence(from completed: TaskItem, rule: RecurrenceRule, completedAt: Date) -> TaskItem {
        let nextStart = recurrenceEngine.nextOccurrenceDate(
            rule: rule,
            scheduledDate: completed.startDate,
            completedAt: completedAt
        )
        let nextDeadline = recurrenceEngine.nextDeadlineDate(
            rule: rule,
            originalStart: completed.startDate,
            originalDeadline: completed.deadline,
            nextStart: nextStart,
            completedAt: completedAt
        )

        let nextTask = TaskItem(
            title: completed.title,
            notes: completed.notes,
            status: .active,
            startDate: nextStart,
            deadline: nextDeadline,
            isEvening: completed.isEvening,
            isUrgentAlarm: completed.isUrgentAlarm,
            priority: completed.priority,
            recurrence: rule,
            estimatedMinutes: completed.estimatedMinutes,
            sortOrder: completed.sortOrder,
            project: completed.project,
            heading: completed.heading
        )
        nextTask.tags = completed.tags
        modelContext.insert(nextTask)

        for (idx, sub) in completed.sortedSubtasks.enumerated() {
            let cloned = SubtaskItem(
                title: sub.title,
                isCompleted: false,
                sortOrder: Double(idx),
                task: nextTask
            )
            modelContext.insert(cloned)
        }
        return nextTask
    }

    // MARK: - Quick Reschedule & Subtasks

    public func reschedule(_ task: TaskItem, to preset: QuickSchedulePreset, referenceDate: Date = Date()) {
        let cal = Calendar.current
        let today = cal.startOfDay(for: referenceDate)
        switch preset {
        case .today:
            task.startDate = today
            task.isEvening = false
            task.status = .active
        case .tonight:
            task.startDate = today
            task.isEvening = true
            task.status = .active
        case .tomorrow:
            task.startDate = cal.date(byAdding: .day, value: 1, to: today)
            task.isEvening = false
            task.status = .active
        case .plusOneHour:
            task.startDate = referenceDate.addingTimeInterval(3600)
            task.status = .active
        case .nextWeek:
            task.startDate = cal.date(byAdding: .day, value: 7, to: today)
            task.isEvening = false
            task.status = .active
        case .someday:
            task.startDate = nil
            task.isEvening = false
            task.status = .someday
        case .clear:
            task.startDate = nil
            task.isEvening = false
            if task.status == .someday { task.status = task.project == nil ? .inbox : .active }
        }
        task.updatedAt = referenceDate
        saveAndNotify()
    }

    public func moveTaskToDate(_ task: TaskItem, date: Date) {
        task.startDate = Calendar.current.startOfDay(for: date)
        task.isEvening = false
        if task.status == .inbox || task.status == .someday {
            task.status = .active
        }
        task.updatedAt = Date()
        saveAndNotify()
    }

    public func moveTask(_ task: TaskItem, toProject project: ProjectItem?) {
        task.project = project
        task.heading = nil
        if project != nil && task.status == .inbox {
            task.status = .active
        } else if project == nil && task.startDate == nil && task.deadline == nil && task.status == .active {
            task.status = .inbox
        }
        task.updatedAt = Date()
        saveAndNotify()
    }

    public func moveTaskToAnytime(_ task: TaskItem) {
        task.startDate = nil
        task.isEvening = false
        task.status = .active
        task.updatedAt = Date()
        saveAndNotify()
    }

    public func moveTaskToSomeday(_ task: TaskItem) {
        task.startDate = nil
        task.isEvening = false
        task.status = .someday
        task.updatedAt = Date()
        saveAndNotify()
    }

    public func reorderTask(_ draggedID: UUID, before targetID: UUID, in orderedTasks: [TaskItem]) {
        guard draggedID != targetID else { return }
        var list = orderedTasks
        guard let fromIdx = list.firstIndex(where: { $0.id == draggedID }),
              let toIdx = list.firstIndex(where: { $0.id == targetID }) else {
            return
        }
        let item = list.remove(at: fromIdx)
        list.insert(item, at: toIdx)
        for (idx, task) in list.enumerated() {
            task.sortOrder = Double(idx)
            task.updatedAt = Date()
        }
        saveAndNotify()
    }

    public func batchComplete(_ tasks: [TaskItem], now: Date = Date()) {
        for task in tasks where task.status != .completed {
            toggleCompletion(task, now: now)
        }
    }

    public func batchReschedule(_ tasks: [TaskItem], to preset: QuickSchedulePreset) {
        for task in tasks {
            reschedule(task, to: preset)
        }
    }

    public func batchMove(_ tasks: [TaskItem], to project: ProjectItem?) {
        for task in tasks {
            moveTask(task, toProject: project)
        }
    }

    public func batchDelete(_ tasks: [TaskItem]) {
        for task in tasks {
            NotificationAndAlarmBridge.shared.cancelAlert(taskID: task.id)
            modelContext.delete(task)
        }
        saveAndNotify()
    }

    @discardableResult
    public func addAttachment(to task: TaskItem, fileName: String, contentType: String, data: Data) -> AttachmentItem {
        let attachment = AttachmentItem(
            fileName: fileName,
            contentType: contentType,
            data: data,
            task: task
        )
        modelContext.insert(attachment)
        task.updatedAt = Date()
        saveAndNotify()
        return attachment
    }

    public func deleteAttachment(_ attachment: AttachmentItem) {
        modelContext.delete(attachment)
        saveAndNotify()
    }

    @discardableResult
    public func addSubtask(to task: TaskItem, title: String) -> SubtaskItem {
        let nextOrder = Double((task.subtasks ?? []).count)
        let sub = SubtaskItem(title: title, sortOrder: nextOrder, task: task)
        modelContext.insert(sub)
        task.updatedAt = Date()
        saveAndNotify()
        return sub
    }

    public func deleteTask(_ task: TaskItem) {
        NotificationAndAlarmBridge.shared.cancelAlert(taskID: task.id)
        modelContext.delete(task)
        saveAndNotify()
    }

    // MARK: - Projects, Headings & Templates

    @discardableResult
    public func findOrCreateProject(named name: String, isPublicGood: Bool = false) -> ProjectItem {
        let all = (try? modelContext.fetch(FetchDescriptor<ProjectItem>())) ?? []
        let compactNeedle = name.replacingOccurrences(of: " ", with: "")
        if let existing = all.first(where: {
            $0.title.caseInsensitiveCompare(name) == .orderedSame
                || $0.title.replacingOccurrences(of: " ", with: "").caseInsensitiveCompare(compactNeedle) == .orderedSame
        }) {
            return existing
        }
        let project = ProjectItem(
            title: name,
            isPublicGood: isPublicGood,
            sortOrder: Double(all.count)
        )
        modelContext.insert(project)
        return project
    }

    @discardableResult
    public func createProject(
        title: String,
        notes: String = "",
        areaName: String? = nil,
        iconName: String = "folder",
        colorHex: String = "#1D5B9B",
        isPublicGood: Bool = false
    ) -> ProjectItem {
        let count = (try? modelContext.fetchCount(FetchDescriptor<ProjectItem>())) ?? 0
        let project = ProjectItem(
            title: title,
            notes: notes,
            areaName: areaName,
            iconName: iconName,
            colorHex: colorHex,
            isPublicGood: isPublicGood,
            sortOrder: Double(count)
        )
        modelContext.insert(project)
        saveAndNotify()
        return project
    }

    @discardableResult
    public func createSmartFilter(
        name: String,
        iconName: String = "line.3.horizontal.decrease.circle",
        predicate: SmartFilterPredicate
    ) -> SmartFilterItem {
        let count = (try? modelContext.fetchCount(FetchDescriptor<SmartFilterItem>())) ?? 0
        let filter = SmartFilterItem(name: name, iconName: iconName, predicate: predicate, sortOrder: Double(count))
        modelContext.insert(filter)
        saveAndNotify()
        return filter
    }

    @discardableResult
    public func findOrCreateTag(named name: String) -> TagItem {
        let all = (try? modelContext.fetch(FetchDescriptor<TagItem>())) ?? []
        if let existing = all.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            return existing
        }
        let tag = TagItem(name: name, sortOrder: Double(all.count))
        modelContext.insert(tag)
        return tag
    }

    @discardableResult
    public func addHeading(to project: ProjectItem, title: String) -> SectionHeading {
        let heading = SectionHeading(
            title: title,
            sortOrder: Double((project.headings ?? []).count),
            project: project
        )
        modelContext.insert(heading)
        project.updatedAt = Date()
        saveAndNotify()
        return heading
    }

    @discardableResult
    public func instantiateTemplate(_ template: PublicGoodTemplate) -> ProjectItem {
        let (projectDTO, taskDTOs) = template.instantiate()
        let project = ProjectItem(
            id: projectDTO.id,
            title: projectDTO.title,
            notes: projectDTO.notes,
            areaName: projectDTO.areaName,
            iconName: projectDTO.iconName,
            colorHex: projectDTO.colorHex,
            templateKey: projectDTO.templateKey,
            isPublicGood: projectDTO.isPublicGood,
            sortOrder: Double(((try? modelContext.fetch(FetchDescriptor<ProjectItem>())) ?? []).count)
        )
        modelContext.insert(project)

        var headingByID: [UUID: SectionHeading] = [:]
        for hDTO in projectDTO.headings {
            let h = SectionHeading(id: hDTO.id, title: hDTO.title, sortOrder: hDTO.sortOrder, project: project)
            modelContext.insert(h)
            headingByID[h.id] = h
        }

        for tDTO in taskDTOs {
            let task = TaskItem(
                id: tDTO.id,
                title: tDTO.title,
                notes: tDTO.notes,
                status: tDTO.status,
                startDate: tDTO.startDate,
                deadline: tDTO.deadline,
                isEvening: tDTO.isEvening,
                isUrgentAlarm: tDTO.isUrgentAlarm,
                priority: tDTO.priority,
                sortOrder: tDTO.sortOrder,
                project: project,
                heading: tDTO.headingID.flatMap { headingByID[$0] }
            )
            task.tags = tDTO.tagNames.map { findOrCreateTag(named: $0) }
            modelContext.insert(task)
            for sDTO in tDTO.subtasks {
                let sub = SubtaskItem(id: sDTO.id, title: sDTO.title, isCompleted: sDTO.isCompleted, sortOrder: sDTO.sortOrder, task: task)
                modelContext.insert(sub)
            }
        }

        saveAndNotify()
        return project
    }

    // MARK: - Lossless JSON & Markdown Portability

    public func buildSnapshot() -> WorkspaceSnapshot {
        let projects = ((try? modelContext.fetch(FetchDescriptor<ProjectItem>())) ?? []).map { $0.toDTO() }
        let tags = ((try? modelContext.fetch(FetchDescriptor<TagItem>())) ?? []).map { $0.toDTO() }
        let tasks = ((try? modelContext.fetch(FetchDescriptor<TaskItem>())) ?? []).map { $0.toDTO() }
        let filters = ((try? modelContext.fetch(FetchDescriptor<SmartFilterItem>())) ?? []).map { $0.toDTO() }
        let sessions = ((try? modelContext.fetch(FetchDescriptor<FocusSessionItem>())) ?? []).map { $0.toDTO() }

        return WorkspaceSnapshot(
            exportedAt: Date(),
            publicGoodCategory: CivicSettings.shared.publicGoodCategory,
            projects: projects,
            tags: tags,
            tasks: tasks,
            smartFilters: filters,
            focusSessions: sessions
        )
    }

    public func exportJSONData() throws -> Data {
        try portabilityCodec.encodeJSON(buildSnapshot())
    }

    public func exportMarkdownText() -> String {
        portabilityCodec.encodeMarkdown(buildSnapshot())
    }

    public func importJSONData(_ data: Data) throws -> Int {
        let incoming = try portabilityCodec.decodeJSON(data)
        return mergeIncomingSnapshot(incoming)
    }

    public func importMarkdownText(_ markdown: String) -> Int {
        let incoming = portabilityCodec.decodeMarkdown(markdown)
        return mergeIncomingSnapshot(incoming)
    }

    @discardableResult
    public func mergeIncomingSnapshot(_ incoming: WorkspaceSnapshot) -> Int {
        let merged = merger.merge(existing: buildSnapshot(), incoming: incoming)

        let existingProjects = Dictionary(uniqueKeysWithValues: (((try? modelContext.fetch(FetchDescriptor<ProjectItem>())) ?? []).map { ($0.id, $0) }))
        var projectMap = existingProjects
        var headingMap: [UUID: SectionHeading] = [:]

        for pDTO in merged.projects {
            let project: ProjectItem
            if let existing = projectMap[pDTO.id] {
                existing.title = pDTO.title
                existing.notes = pDTO.notes
                existing.isPublicGood = pDTO.isPublicGood
                existing.isShared = pDTO.isShared
                existing.updatedAt = pDTO.updatedAt
                project = existing
            } else {
                project = ProjectItem(
                    id: pDTO.id,
                    title: pDTO.title,
                    notes: pDTO.notes,
                    areaName: pDTO.areaName,
                    iconName: pDTO.iconName,
                    colorHex: pDTO.colorHex,
                    templateKey: pDTO.templateKey,
                    isPublicGood: pDTO.isPublicGood,
                    isShared: pDTO.isShared,
                    isArchived: pDTO.isArchived,
                    sortOrder: pDTO.sortOrder,
                    updatedAt: pDTO.updatedAt
                )
                modelContext.insert(project)
                projectMap[project.id] = project
            }

            let existingHeadings = Dictionary(uniqueKeysWithValues: (project.headings ?? []).map { ($0.id, $0) })
            for hDTO in pDTO.headings {
                if let existingH = existingHeadings[hDTO.id] {
                    existingH.title = hDTO.title
                    headingMap[existingH.id] = existingH
                } else {
                    let h = SectionHeading(id: hDTO.id, title: hDTO.title, sortOrder: hDTO.sortOrder, isCollapsed: hDTO.isCollapsed, project: project)
                    modelContext.insert(h)
                    headingMap[h.id] = h
                }
            }
        }

        let existingTasks = Dictionary(uniqueKeysWithValues: (((try? modelContext.fetch(FetchDescriptor<TaskItem>())) ?? []).map { ($0.id, $0) }))
        var importedCount = 0

        for tDTO in merged.tasks {
            if let existing = existingTasks[tDTO.id] {
                existing.title = tDTO.title
                existing.notes = tDTO.notes
                existing.status = tDTO.status
                existing.startDate = tDTO.startDate
                existing.deadline = tDTO.deadline
                existing.isEvening = tDTO.isEvening
                existing.isUrgentAlarm = tDTO.isUrgentAlarm
                existing.priority = tDTO.priority
                existing.recurrence = tDTO.recurrence
                existing.completedAt = tDTO.completedAt
                existing.updatedAt = tDTO.updatedAt
                existing.project = tDTO.projectID.flatMap { projectMap[$0] }
                existing.heading = tDTO.headingID.flatMap { headingMap[$0] }
                existing.tags = tDTO.tagNames.map { findOrCreateTag(named: $0) }
                let existingSubs = Dictionary(uniqueKeysWithValues: (existing.subtasks ?? []).map { ($0.id, $0) })
                for sDTO in tDTO.subtasks {
                    if let sub = existingSubs[sDTO.id] {
                        sub.title = sDTO.title
                        sub.isCompleted = sDTO.isCompleted
                        sub.completedAt = sDTO.completedAt
                    } else {
                        let sub = SubtaskItem(id: sDTO.id, title: sDTO.title, isCompleted: sDTO.isCompleted, sortOrder: sDTO.sortOrder, completedAt: sDTO.completedAt, task: existing)
                        modelContext.insert(sub)
                    }
                }
            } else {
                let task = TaskItem(
                    id: tDTO.id,
                    title: tDTO.title,
                    notes: tDTO.notes,
                    status: tDTO.status,
                    startDate: tDTO.startDate,
                    deadline: tDTO.deadline,
                    isEvening: tDTO.isEvening,
                    isUrgentAlarm: tDTO.isUrgentAlarm,
                    priority: tDTO.priority,
                    recurrence: tDTO.recurrence,
                    estimatedMinutes: tDTO.estimatedMinutes,
                    sortOrder: tDTO.sortOrder,
                    createdAt: tDTO.createdAt,
                    updatedAt: tDTO.updatedAt,
                    completedAt: tDTO.completedAt,
                    eventKitReminderID: tDTO.eventKitReminderID,
                    project: tDTO.projectID.flatMap { projectMap[$0] },
                    heading: tDTO.headingID.flatMap { headingMap[$0] }
                )
                task.tags = tDTO.tagNames.map { findOrCreateTag(named: $0) }
                modelContext.insert(task)
                for sDTO in tDTO.subtasks {
                    let sub = SubtaskItem(id: sDTO.id, title: sDTO.title, isCompleted: sDTO.isCompleted, sortOrder: sDTO.sortOrder, completedAt: sDTO.completedAt, task: task)
                    modelContext.insert(sub)
                }
                importedCount += 1
            }
        }

        let existingFilters = Dictionary(uniqueKeysWithValues: (((try? modelContext.fetch(FetchDescriptor<SmartFilterItem>())) ?? []).map { ($0.id, $0) }))
        for fDTO in merged.smartFilters {
            if let existingF = existingFilters[fDTO.id] {
                existingF.name = fDTO.name
                existingF.iconName = fDTO.iconName
                existingF.predicate = fDTO.predicate
                existingF.sortOrder = fDTO.sortOrder
            } else {
                let filter = SmartFilterItem(
                    id: fDTO.id,
                    name: fDTO.name,
                    iconName: fDTO.iconName,
                    predicate: fDTO.predicate,
                    sortOrder: fDTO.sortOrder
                )
                modelContext.insert(filter)
            }
        }

        let existingSessions = Set((((try? modelContext.fetch(FetchDescriptor<FocusSessionItem>())) ?? []).map { $0.id }))
        for sDTO in merged.focusSessions where !existingSessions.contains(sDTO.id) {
            let session = FocusSessionItem(
                id: sDTO.id,
                taskID: sDTO.taskID,
                plannedDurationSec: sDTO.plannedDurationSec,
                startedAt: sDTO.startedAt,
                endedAt: sDTO.endedAt,
                state: sDTO.state
            )
            modelContext.insert(session)
        }

        saveAndNotify()
        return importedCount
    }

    // MARK: - Apple Reminders Bridge Sync (v2.0)

    public func syncWithAppleReminders() async -> Int {
        let listName = CivicSettings.shared.remindersBridgeListName
        let allReminders = await EventKitBridge.shared.fetchAllReminders(listName: listName)
        let existingTasks = (try? modelContext.fetch(FetchDescriptor<TaskItem>())) ?? []
        let taskByEKID = Dictionary(
            existingTasks.compactMap { t in t.eventKitReminderID.map { ($0, t) } },
            uniquingKeysWith: { first, _ in first }
        )

        var changed = 0
        for rem in allReminders {
            if let linked = taskByEKID[rem.identifier] {
                if rem.isCompleted && !linked.status.isClosed {
                    linked.status = .completed
                    linked.completedAt = Date()
                    linked.updatedAt = Date()
                    changed += 1
                } else if !rem.isCompleted && linked.status == .completed {
                    await EventKitBridge.shared.setReminderCompleted(identifier: rem.identifier, isCompleted: true)
                }
            } else if !rem.isCompleted {
                let task = TaskItem(
                    title: rem.title,
                    notes: rem.notes,
                    status: rem.dueDate == nil ? .inbox : .active,
                    startDate: rem.dueDate,
                    priority: rem.priority == 1 ? .high : (rem.priority == 5 ? .medium : .none),
                    sortOrder: nextSortOrder(),
                    eventKitReminderID: rem.identifier
                )
                modelContext.insert(task)
                changed += 1
            }
        }

        // Push open tasks with dates that aren't linked to Apple Reminders yet
        for task in existingTasks where !task.status.isClosed && task.status != .someday && task.eventKitReminderID == nil && (task.deadline != nil || task.startDate != nil) {
            if let ekID = await EventKitBridge.shared.pushTaskToAppleReminders(
                title: task.title,
                notes: task.notes,
                dueDate: task.deadline ?? task.startDate,
                listName: listName
            ) {
                task.eventKitReminderID = ekID
                changed += 1
            }
        }

        if changed > 0 {
            saveAndNotify()
        } else {
            try? modelContext.save()
        }
        return changed
    }

    // MARK: - Seed Clean Starter Workspace on First Launch

    public func seedInitialWorkspaceIfEmpty() {
        let taskCount = (try? modelContext.fetchCount(FetchDescriptor<TaskItem>())) ?? 0
        let projectCount = (try? modelContext.fetchCount(FetchDescriptor<ProjectItem>())) ?? 0
        guard taskCount == 0 && projectCount == 0 else { return }

        let cal = Calendar.current
        let now = Date()
        let today = cal.startOfDay(for: now)
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today)

        let personal = ProjectItem(
            title: "Personal",
            notes: "Everyday errands, reading, and personal goals.",
            areaName: "Life",
            iconName: "house",
            colorHex: "#1D5B9B",
            sortOrder: 0
        )
        let work = ProjectItem(
            title: "Work",
            notes: "Deep work, shipping milestones, and weekly reviews.",
            areaName: "Work",
            iconName: "briefcase",
            colorHex: "#1F7A4C",
            sortOrder: 1
        )
        [personal, work].forEach { modelContext.insert($0) }

        let hFocus = SectionHeading(title: "In Progress", sortOrder: 0, project: work)
        let hNext = SectionHeading(title: "Up Next", sortOrder: 1, project: work)
        [hFocus, hNext].forEach { modelContext.insert($0) }

        let tagFocus = TagItem(name: "focus", colorHex: "#1D5B9B", sortOrder: 0)
        let tagQuick = TagItem(name: "quick", colorHex: "#1F7A4C", sortOrder: 1)
        [tagFocus, tagQuick].forEach { modelContext.insert($0) }

        let t1 = TaskItem(
            title: "Try natural-language capture (e.g. Call dentist tomorrow 3pm #Personal !1)",
            notes: "Press ⌘N to add inline, ⌃⌥Space from anywhere on Mac, or ⌘K for the Command Palette.",
            status: .active,
            startDate: today,
            priority: .medium,
            estimatedMinutes: 15,
            sortOrder: 0,
            project: work,
            heading: hFocus
        )
        t1.tags = [tagFocus]

        let t2 = TaskItem(
            title: "Drag this task onto a sidebar project or Day Timeline slot",
            notes: "Reorder tasks by dragging, or click the checklist pill to expand subtasks inline.",
            status: .active,
            startDate: today,
            sortOrder: 1,
            project: personal
        )
        t2.tags = [tagQuick]

        let t3 = TaskItem(
            title: "Plan next week in Upcoming",
            status: .active,
            startDate: tomorrow,
            recurrence: RecurrenceRule(mode: .calendar, unit: .week, interval: 1),
            sortOrder: 2,
            project: work,
            heading: hNext
        )

        let t4 = TaskItem(
            title: "Drop quick thoughts into Inbox and triage later",
            status: .inbox,
            sortOrder: 3
        )

        [t1, t2, t3, t4].forEach { modelContext.insert($0) }

        let subs = [
            SubtaskItem(title: "Press ⌘K to jump anywhere", isCompleted: false, sortOrder: 0, task: t1),
            SubtaskItem(title: "Press ⌘S to quick-schedule a task", isCompleted: false, sortOrder: 1, task: t1),
            SubtaskItem(title: "Toggle Day Timeline (⇧⌘T) to time-block", isCompleted: false, sortOrder: 2, task: t1),
        ]
        subs.forEach { modelContext.insert($0) }

        let urgentFilter = SmartFilterItem(
            name: "Deadlines",
            iconName: "flag",
            predicate: SmartFilterPredicate(requireDeadline: true),
            sortOrder: 0
        )
        let highFilter = SmartFilterItem(
            name: "High Priority",
            iconName: "exclamationmark.circle",
            predicate: SmartFilterPredicate(minPriority: .high),
            sortOrder: 1
        )
        modelContext.insert(urgentFilter)
        modelContext.insert(highFilter)

        saveAndNotify()
    }

    // MARK: - Helpers

    private func nextSortOrder() -> Double {
        let count = (try? modelContext.fetchCount(FetchDescriptor<TaskItem>())) ?? 0
        return Double(count)
    }

    public func saveAndNotify() {
        try? modelContext.save()
        let tasks = (try? modelContext.fetch(FetchDescriptor<TaskItem>())) ?? []
        SpotlightIndexer.reindex(tasks)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}

public enum QuickSchedulePreset: String, CaseIterable, Identifiable, Sendable {
    case today
    case tonight
    case tomorrow
    case plusOneHour
    case nextWeek
    case someday
    case clear

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .today: return "Today"
        case .tonight: return "Tonight"
        case .tomorrow: return "Tomorrow"
        case .plusOneHour: return "+1 Hour"
        case .nextWeek: return "+1 Week"
        case .someday: return "Someday"
        case .clear: return "Clear Date"
        }
    }
}
