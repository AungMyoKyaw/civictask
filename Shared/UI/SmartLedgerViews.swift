import SwiftData
import SwiftUI
import TaskCore

// MARK: - Today Ledger + Optional Day Timeline Split

public struct TodayLedgerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    @Query(sort: \TaskItem.sortOrder) private var allTasks: [TaskItem]
    @Bindable public var nav: CivicNavigationState

    @State private var eventKit = EventKitBridge.shared
    @State private var settings = CivicSettings.shared

    private let filterEngine = SmartFilterEngine()

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    private var buckets: TodayBuckets {
        let filtered = filteredTasks(allTasks, query: nav.searchQuery)
        return filterEngine.bucketToday(filtered.map { $0.toDTO() })
    }

    private var taskByID: [UUID: TaskItem] {
        Dictionary(uniqueKeysWithValues: allTasks.map { ($0.id, $0) })
    }

    public var body: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    header

                    FocusBannerBar(palette: palette)

                    if settings.showCalendarOverlay && !nav.showDayTimeline {
                        CalendarOverlayStrip(
                            events: eventKit.todayEvents,
                            palette: palette,
                            isAuthorized: eventKit.calendarAuthorized,
                            onDismiss: {
                                withAnimation(.snappy(duration: 0.18)) {
                                    settings.showCalendarOverlay = false
                                }
                            }
                        ) {
                            Task { _ = await eventKit.requestCalendarAccess() }
                        }
                    }

                    if buckets.totalCount == 0 {
                        InlineTaskComposerRow(
                            nav: nav,
                            defaultStartDate: Calendar.current.startOfDay(for: Date()),
                            placeholder: "New Task",
                            hideIdleTrigger: true
                        )
                        emptyState(
                            icon: "checkmark.seal",
                            title: "Clear Ledger for Today",
                            subtitle: "Capture a task with natural language or pull items from Inbox."
                        )
                    } else {
                        if !buckets.overdue.isEmpty {
                            LedgerSectionHeader(title: "Overdue", count: buckets.overdue.count, accent: palette.crimson, systemImage: "exclamationmark.triangle.fill", palette: palette)
                            renderRows(buckets.overdue)
                        }
                        if !buckets.todayDaytime.isEmpty {
                            LedgerSectionHeader(title: "Today", count: buckets.todayDaytime.count, accent: palette.cobalt, systemImage: "star.fill", palette: palette)
                            renderRows(buckets.todayDaytime)
                        }
                        if !buckets.thisEvening.isEmpty {
                            LedgerSectionHeader(title: "This Evening", count: buckets.thisEvening.count, accent: palette.amber, systemImage: "moon.stars.fill", palette: palette)
                            renderRows(buckets.thisEvening, hideEveningPill: true)
                        }

                        InlineTaskComposerRow(
                            nav: nav,
                            defaultStartDate: Calendar.current.startOfDay(for: Date()),
                            placeholder: "New Task"
                        )
                    }
                }
                #if os(iOS)
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 28)
                #else
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 16)
                #endif
            }
            .frame(maxWidth: .infinity)
            .background(palette.canvas)

            #if os(macOS)
            if nav.showDayTimeline {
                Divider().overlay(palette.hairline)
                DayTimelineColumn(
                    allTasks: allTasks,
                    events: eventKit.todayEvents,
                    isCalendarAuthorized: eventKit.calendarAuthorized,
                    palette: palette,
                    nav: nav
                )
                .frame(width: 270)
            }
            #endif
        }
        .task {
            await eventKit.refreshTodayEvents()
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Today")
                    .font(CivicTypography.screenTitle)
                    .foregroundStyle(palette.inkPrimary)
                Text(Date().formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                    .font(CivicTypography.ledgerMeta)
                    .foregroundStyle(palette.inkTertiary)
            }
            Spacer()
            #if os(macOS)
            Button {
                withAnimation(.snappy(duration: 0.2)) {
                    nav.showDayTimeline.toggle()
                }
            } label: {
                Label("Timeline", systemImage: "calendar.day.timeline.left")
                    .font(CivicTypography.microBadge)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background(Capsule().fill(nav.showDayTimeline ? palette.cobaltSoft : palette.surfaceSubtle))
                    .foregroundStyle(nav.showDayTimeline ? palette.cobalt : palette.inkSecondary)
            }
            .buttonStyle(.plain)
            .help("Toggle Day Time-Blocking Timeline (⇧⌘T)")
            #endif
        }
    }

    @ViewBuilder
    private func renderRows(_ dtos: [TaskDTO], hideEveningPill: Bool = false) -> some View {
        let service = WorkspaceService(modelContext: modelContext)
        let orderedTasks = dtos.compactMap { taskByID[$0.id] }
        ForEach(orderedTasks) { task in
            TaskLedgerRow(
                task: task,
                isSelected: nav.effectiveSelectedTaskIDs.contains(task.id),
                palette: palette,
                hideEveningPill: hideEveningPill,
                onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
                onSelect: { nav.selectTask(task.id, extending: false, openInspector: true) },
                onToggleMultiSelect: { nav.selectTask(task.id, extending: true, openInspector: false) },
                onReschedule: { preset in service.reschedule(task, to: preset) },
                onStartFocus: {
                    FocusTimerStore.shared.start(
                        taskID: task.id,
                        taskTitle: task.title,
                        projectTitle: task.project?.title ?? "",
                        minutes: task.estimatedMinutes ?? settings.defaultFocusMinutes
                    )
                },
                onDelete: {
                    if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                    nav.selectedTaskIDs.remove(task.id)
                    service.deleteTask(task)
                },
                onSelectTag: { nav.jumpToTag($0) }
            )
            .dropDestination(for: String.self) { items, _ in
                guard let raw = items.first, let draggedID = UUID(uuidString: raw) else { return false }
                service.reorderTask(draggedID, before: task.id, in: orderedTasks)
                return true
            }
        }
    }

    private func emptyState(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(palette.inkTertiary)
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(palette.inkPrimary)
            Text(subtitle)
                .font(.system(size: 13))
                .foregroundStyle(palette.inkSecondary)
                .multilineTextAlignment(.center)
            Button {
                nav.triggerNewTask()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .semibold))
                    Text("New Task")
                        .font(.system(size: 13, weight: .medium))
                    #if os(macOS)
                    Text("⌘N")
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.cobalt.opacity(0.75))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(palette.cobalt.opacity(0.12)))
                    #endif
                }
                .foregroundStyle(palette.cobalt)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Capsule().fill(palette.cobaltSoft))
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }
}

#if os(macOS)
private struct DayTimelineColumn: View {
    @Environment(\.modelContext) private var modelContext
    let allTasks: [TaskItem]
    let events: [CalendarOverlayEvent]
    let isCalendarAuthorized: Bool
    let palette: CivicPalette
    @Bindable var nav: CivicNavigationState

    @State private var targetedHour: Int? = nil
    private let hours = Array(7...21)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label("DAY TIMELINE", systemImage: "clock")
                    .font(CivicTypography.sectionHeader)
                    .foregroundStyle(palette.inkSecondary)
                Spacer()
                if !isCalendarAuthorized {
                    Button("Connect Calendar") {
                        Task { _ = await EventKitBridge.shared.requestCalendarAccess() }
                    }
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.cobalt)
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider().overlay(palette.hairline)

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Drag any task onto an hour to time-block it.")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.inkTertiary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)

                    ForEach(hours, id: \.self) { hour in
                        hourSlot(hour)
                    }
                }
                .padding(.bottom, 16)
            }
        }
        .background(palette.surface)
    }

    private func hourSlot(_ hour: Int) -> some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let slotEvents = events.filter { ev in
            !ev.isAllDay && cal.component(.hour, from: ev.startDate) == hour
        }
        let slotTasks = allTasks.filter { t in
            guard !t.status.isClosed, let start = t.startDate, cal.isDateInToday(start) else { return false }
            let comps = cal.dateComponents([.hour, .minute], from: start)
            return (comps.hour ?? 0) == hour && ((comps.hour ?? 0) != 0 || (comps.minute ?? 0) != 0)
        }
        let isTargeted = targetedHour == hour

        return HStack(alignment: .top, spacing: 8) {
            Text(String(format: "%02d:00", hour))
                .font(CivicTypography.microBadge)
                .foregroundStyle(isTargeted ? palette.cobalt : palette.inkTertiary)
                .frame(width: 40, alignment: .trailing)
                .padding(.top, 4)

            VStack(alignment: .leading, spacing: 4) {
                Rectangle()
                    .fill(isTargeted ? palette.cobalt : palette.hairline)
                    .frame(height: isTargeted ? 2 : 1)

                ForEach(slotEvents) { ev in
                    HStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 2).fill(palette.inkTertiary).frame(width: 3, height: 14)
                        Text(ev.title)
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.inkSecondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 5).fill(palette.surfaceSubtle))
                }

                ForEach(slotTasks) { task in
                    Button {
                        nav.selectTask(task.id, extending: false, openInspector: true)
                    } label: {
                        HStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 2).fill(palette.cobalt).frame(width: 3, height: 14)
                            Text(task.title)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(palette.cobalt)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3.5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 5).fill(palette.cobaltSoft))
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 14)
            }
            .frame(maxWidth: .infinity, minHeight: 34, alignment: .topLeading)
        }
        .padding(.horizontal, 10)
        .background(isTargeted ? palette.cobaltSoft.opacity(0.35) : .clear)
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first,
                  let uuid = UUID(uuidString: raw),
                  let task = allTasks.first(where: { $0.id == uuid }),
                  let slotDate = cal.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
                return false
            }
            task.startDate = slotDate
            task.isEvening = hour >= 18
            if task.status == .inbox || task.status == .someday {
                task.status = .active
            }
            task.updatedAt = Date()
            WorkspaceService(modelContext: modelContext).saveAndNotify()
            let title = task.title
            let duration = task.estimatedMinutes ?? 30
            Task {
                let ok = await EventKitBridge.shared.createTimeBlock(title: title, startDate: slotDate, durationMinutes: duration)
                nav.showToast(ok ? "Time-blocked \"\(title)\" at \(String(format: "%02d:00", hour))" : "Scheduled \"\(title)\" at \(String(format: "%02d:00", hour))")
            }
            return true
        } isTargeted: { hovering in
            targetedHour = hovering ? hour : (targetedHour == hour ? nil : targetedHour)
        }
    }
}
#endif

// MARK: - Inbox Ledger

public struct InboxLedgerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \TaskItem.sortOrder) private var allTasks: [TaskItem]
    @Bindable public var nav: CivicNavigationState

    private let filterEngine = SmartFilterEngine()

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    private var inboxTasks: [TaskItem] {
        filteredTasks(allTasks, query: nav.searchQuery).filter { filterEngine.isInInbox($0.toDTO()) }
    }

    public var body: some View {
        let service = WorkspaceService(modelContext: modelContext)
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Inbox")
                        .font(CivicTypography.screenTitle)
                        .foregroundStyle(palette.inkPrimary)
                    Spacer()
                    Text("\(inboxTasks.count) unprocessed")
                        .font(CivicTypography.ledgerMeta)
                        .foregroundStyle(palette.inkTertiary)
                }

                FocusBannerBar(palette: palette)

                if inboxTasks.isEmpty {
                    Text("Inbox Zero. Captured tasks without a project or start date appear here.")
                        .font(.system(size: 14))
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.top, 36)
                } else {
                    ForEach(inboxTasks) { task in
                        TaskLedgerRow(
                            task: task,
                            isSelected: nav.effectiveSelectedTaskIDs.contains(task.id),
                            palette: palette,
                            onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
                            onSelect: { nav.selectTask(task.id, extending: false, openInspector: true) },
                            onToggleMultiSelect: { nav.selectTask(task.id, extending: true, openInspector: false) },
                            onReschedule: { preset in service.reschedule(task, to: preset) },
                            onStartFocus: {
                                FocusTimerStore.shared.start(taskID: task.id, taskTitle: task.title, minutes: CivicSettings.shared.defaultFocusMinutes)
                            },
                            onDelete: {
                                if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                                nav.selectedTaskIDs.remove(task.id)
                                service.deleteTask(task)
                            },
                            onSelectTag: { nav.jumpToTag($0) }
                        )
                        .dropDestination(for: String.self) { items, _ in
                            guard let raw = items.first, let draggedID = UUID(uuidString: raw) else { return false }
                            service.reorderTask(draggedID, before: task.id, in: inboxTasks)
                            return true
                        }
                    }
                }

                InlineTaskComposerRow(
                    nav: nav,
                    defaultStartDate: nil,
                    placeholder: "New Inbox Task"
                )
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            #if os(iOS)
            .padding(.bottom, 96)
            #else
            .padding(.bottom, 16)
            #endif
        }
        .background(palette.canvas)
    }
}

// MARK: - Upcoming Day-by-Day Grouped Agenda

public struct UpcomingLedgerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \TaskItem.sortOrder) private var allTasks: [TaskItem]
    @Bindable public var nav: CivicNavigationState

    @State private var eventKit = EventKitBridge.shared
    @State private var targetedGroupID: String? = nil

    private let filterEngine = SmartFilterEngine()

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        let service = WorkspaceService(modelContext: modelContext)
        let byID = Dictionary(uniqueKeysWithValues: allTasks.map { ($0.id, $0) })
        let filteredDTOs = filteredTasks(allTasks, query: nav.searchQuery).map { $0.toDTO() }
        let groups = filterEngine.groupUpcoming(filteredDTOs)
        let totalCount = groups.reduce(0) { $0 + $1.tasks.count }

        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Upcoming")
                        .font(CivicTypography.screenTitle)
                        .foregroundStyle(palette.inkPrimary)
                    Spacer()
                    Text("\(totalCount) scheduled")
                        .font(CivicTypography.ledgerMeta)
                        .foregroundStyle(palette.inkTertiary)
                }

                FocusBannerBar(palette: palette)

                ForEach(groups) { group in
                    let dayEvents: [CalendarOverlayEvent] = {
                        guard let date = group.date, CivicSettings.shared.showCalendarOverlay else { return [] }
                        return eventKit.upcomingEventsByDay[Calendar.current.startOfDay(for: date)] ?? []
                    }()

                    VStack(alignment: .leading, spacing: 6) {
                        LedgerSectionHeader(
                            title: group.title,
                            subtitle: group.subtitle,
                            count: group.tasks.count,
                            accent: targetedGroupID == group.id ? palette.cobalt : nil,
                            palette: palette
                        )

                        if !dayEvents.isEmpty {
                            VStack(alignment: .leading, spacing: 3) {
                                ForEach(dayEvents.prefix(3)) { ev in
                                    HStack(spacing: 8) {
                                        Image(systemName: "calendar")
                                            .font(.system(size: 10))
                                            .foregroundStyle(palette.inkTertiary)
                                        Text(ev.timeLabel)
                                            .font(CivicTypography.microBadge)
                                            .foregroundStyle(palette.cobalt)
                                            .frame(width: 44, alignment: .leading)
                                        Text(ev.title)
                                            .font(.system(size: 12))
                                            .foregroundStyle(palette.inkSecondary)
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 3)
                                }
                            }
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 7).fill(palette.surfaceSubtle.opacity(0.6)))
                        }

                        if group.tasks.isEmpty && dayEvents.isEmpty {
                            Text("Drop a task here to schedule for \(group.title)")
                                .font(.system(size: 11.5))
                                .foregroundStyle(palette.inkTertiary.opacity(0.75))
                                .padding(.leading, 12)
                                .padding(.vertical, 2)
                        } else {
                            ForEach(group.tasks) { dto in
                                if let task = byID[dto.id] {
                                    TaskLedgerRow(
                                        task: task,
                                        isSelected: nav.effectiveSelectedTaskIDs.contains(task.id),
                                        palette: palette,
                                        onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
                                        onSelect: { nav.selectTask(task.id, extending: false, openInspector: true) },
                                        onToggleMultiSelect: { nav.selectTask(task.id, extending: true, openInspector: false) },
                                        onReschedule: { preset in service.reschedule(task, to: preset) },
                                        onStartFocus: {
                                            FocusTimerStore.shared.start(taskID: task.id, taskTitle: task.title, projectTitle: task.project?.title ?? "", minutes: CivicSettings.shared.defaultFocusMinutes)
                                        },
                                        onDelete: {
                                            if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                                            nav.selectedTaskIDs.remove(task.id)
                                            service.deleteTask(task)
                                        },
                                        onSelectTag: { nav.jumpToTag($0) }
                                    )
                                }
                            }
                        }
                    }
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(targetedGroupID == group.id ? palette.cobaltSoft.opacity(0.3) : .clear)
                    )
                    .dropDestination(for: String.self) { items, _ in
                        guard let targetDate = group.date,
                              let raw = items.first,
                              let uuid = UUID(uuidString: raw),
                              let task = byID[uuid] else {
                            return false
                        }
                        service.moveTaskToDate(task, date: targetDate)
                        nav.showToast("Moved \"\(task.title)\" to \(group.title)")
                        return true
                    } isTargeted: { hovering in
                        targetedGroupID = hovering ? group.id : (targetedGroupID == group.id ? nil : targetedGroupID)
                    }
                }

                InlineTaskComposerRow(
                    nav: nav,
                    defaultStartDate: Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date())),
                    placeholder: "New Upcoming Task"
                )
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            #if os(iOS)
            .padding(.bottom, 96)
            #else
            .padding(.bottom, 16)
            #endif
        }
        .background(palette.canvas)
        .task {
            await eventKit.refreshUpcomingEvents(days: 7)
        }
    }
}

// MARK: - Anytime Ledger (All Actionable Undated / Active Project Tasks)

public struct AnytimeLedgerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \TaskItem.sortOrder) private var allTasks: [TaskItem]
    @Query(sort: \ProjectItem.sortOrder) private var projects: [ProjectItem]
    @Bindable public var nav: CivicNavigationState

    private let filterEngine = SmartFilterEngine()

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        let service = WorkspaceService(modelContext: modelContext)
        let byID = Dictionary(uniqueKeysWithValues: allTasks.map { ($0.id, $0) })
        let anytimeDTOs = filterEngine.anytimeTasks(filteredTasks(allTasks, query: nav.searchQuery).map { $0.toDTO() })
        let anytimeItems = anytimeDTOs.compactMap { byID[$0.id] }
        let unprojected = anytimeItems.filter { $0.project == nil }

        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Anytime")
                        .font(CivicTypography.screenTitle)
                        .foregroundStyle(palette.inkPrimary)
                    Spacer()
                    Text("\(anytimeItems.count) actionable")
                        .font(CivicTypography.ledgerMeta)
                        .foregroundStyle(palette.inkTertiary)
                }

                FocusBannerBar(palette: palette)

                if anytimeItems.isEmpty {
                    Text("Actionable tasks with no future start date appear here.")
                        .font(.system(size: 14))
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.top, 36)
                } else {
                    if !unprojected.isEmpty {
                        ForEach(unprojected) { task in
                            anytimeRow(task, ordered: unprojected, service: service)
                        }
                    }

                    ForEach(projects.filter { !$0.isArchived }) { project in
                        let projTasks = anytimeItems.filter { $0.project?.id == project.id }
                        if !projTasks.isEmpty {
                            LedgerSectionHeader(
                                title: project.title,
                                count: projTasks.count,
                                accent: Color(hexString: project.colorHex),
                                systemImage: project.iconName,
                                palette: palette
                            )
                            ForEach(projTasks) { task in
                                anytimeRow(task, ordered: projTasks, service: service)
                            }
                        }
                    }
                }

                InlineTaskComposerRow(
                    nav: nav,
                    defaultStartDate: nil,
                    placeholder: "New Anytime Task"
                )
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            #if os(iOS)
            .padding(.bottom, 96)
            #else
            .padding(.bottom, 16)
            #endif
        }
        .background(palette.canvas)
    }

    private func anytimeRow(_ task: TaskItem, ordered: [TaskItem], service: WorkspaceService) -> some View {
        TaskLedgerRow(
            task: task,
            isSelected: nav.effectiveSelectedTaskIDs.contains(task.id),
            palette: palette,
            onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
            onSelect: { nav.selectTask(task.id, extending: false, openInspector: true) },
            onToggleMultiSelect: { nav.selectTask(task.id, extending: true, openInspector: false) },
            onReschedule: { preset in service.reschedule(task, to: preset) },
            onStartFocus: {
                FocusTimerStore.shared.start(taskID: task.id, taskTitle: task.title, projectTitle: task.project?.title ?? "", minutes: CivicSettings.shared.defaultFocusMinutes)
            },
            onDelete: {
                if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                nav.selectedTaskIDs.remove(task.id)
                service.deleteTask(task)
            },
            onSelectTag: { nav.jumpToTag($0) }
        )
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first, let draggedID = UUID(uuidString: raw) else { return false }
            service.reorderTask(draggedID, before: task.id, in: ordered)
            return true
        }
    }
}

// MARK: - Someday Ledger (Deferred / Maybe Later)

public struct SomedayLedgerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \TaskItem.sortOrder) private var allTasks: [TaskItem]
    @Bindable public var nav: CivicNavigationState

    private let filterEngine = SmartFilterEngine()

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        let service = WorkspaceService(modelContext: modelContext)
        let byID = Dictionary(uniqueKeysWithValues: allTasks.map { ($0.id, $0) })
        let somedayDTOs = filterEngine.somedayTasks(filteredTasks(allTasks, query: nav.searchQuery).map { $0.toDTO() })
        let somedayItems = somedayDTOs.compactMap { byID[$0.id] }

        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Someday")
                        .font(CivicTypography.screenTitle)
                        .foregroundStyle(palette.inkPrimary)
                    Spacer()
                    Text("\(somedayItems.count) deferred")
                        .font(CivicTypography.ledgerMeta)
                        .foregroundStyle(palette.inkTertiary)
                }

                if somedayItems.isEmpty {
                    Text("Park ideas and non-urgent tasks here until you're ready to activate them.")
                        .font(.system(size: 14))
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.top, 36)
                } else {
                    ForEach(somedayItems) { task in
                        TaskLedgerRow(
                            task: task,
                            isSelected: nav.effectiveSelectedTaskIDs.contains(task.id),
                            palette: palette,
                            onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
                            onSelect: { nav.selectTask(task.id, extending: false, openInspector: true) },
                            onToggleMultiSelect: { nav.selectTask(task.id, extending: true, openInspector: false) },
                            onReschedule: { preset in service.reschedule(task, to: preset) },
                            onStartFocus: {
                                FocusTimerStore.shared.start(taskID: task.id, taskTitle: task.title, projectTitle: task.project?.title ?? "", minutes: CivicSettings.shared.defaultFocusMinutes)
                            },
                            onDelete: {
                                if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                                nav.selectedTaskIDs.remove(task.id)
                                service.deleteTask(task)
                            },
                            onSelectTag: { nav.jumpToTag($0) }
                        )
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            #if os(iOS)
            .padding(.bottom, 96)
            #else
            .padding(.bottom, 16)
            #endif
        }
        .background(palette.canvas)
    }
}

// MARK: - Tags Browser View

public struct TagsBrowserView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \TagItem.name) private var tags: [TagItem]
    @Query(sort: \TaskItem.sortOrder) private var allTasks: [TaskItem]
    @Bindable public var nav: CivicNavigationState

    private let filterEngine = SmartFilterEngine()

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        let service = WorkspaceService(modelContext: modelContext)
        let byID = Dictionary(uniqueKeysWithValues: allTasks.map { ($0.id, $0) })
        let allDTOs = filteredTasks(allTasks, query: nav.searchQuery).map { $0.toDTO() }
        let matchedDTOs: [TaskDTO] = {
            if let activeTag = nav.activeTagFilter, !activeTag.isEmpty {
                return filterEngine.tasks(withTag: activeTag, in: allDTOs)
            }
            return allDTOs.filter { !$0.status.isClosed && !$0.tagNames.isEmpty }
        }()

        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(nav.activeTagFilter.map { "@\($0)" } ?? "Tags")
                        .font(CivicTypography.screenTitle)
                        .foregroundStyle(palette.inkPrimary)
                    Spacer()
                    if nav.activeTagFilter != nil {
                        Button("All Tags") {
                            nav.activeTagFilter = nil
                        }
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.cobalt)
                        .buttonStyle(.plain)
                    }
                }

                if tags.isEmpty {
                    Text("Add @tags in Quick Capture or the Task Inspector to organize tasks across projects.")
                        .font(.system(size: 14))
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.top, 24)
                } else {
                    FlowMetaRow(spacing: 8) {
                        ForEach(tags) { tag in
                            let count = filterEngine.tasks(withTag: tag.name, in: allDTOs).count
                            let isActive = nav.activeTagFilter?.caseInsensitiveCompare(tag.name) == .orderedSame
                            Button {
                                nav.activeTagFilter = isActive ? nil : tag.name
                            } label: {
                                CivicPill(
                                    "@\(tag.name) · \(count)",
                                    foreground: isActive ? .white : palette.inkPrimary,
                                    background: isActive ? palette.cobalt : palette.surfaceSubtle
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Divider().overlay(palette.hairline)

                    if matchedDTOs.isEmpty {
                        Text("No open tasks match this tag.")
                            .font(.system(size: 13.5))
                            .foregroundStyle(palette.inkSecondary)
                            .padding(.top, 20)
                    } else {
                        ForEach(matchedDTOs) { dto in
                            if let task = byID[dto.id] {
                                TaskLedgerRow(
                                    task: task,
                                    isSelected: nav.effectiveSelectedTaskIDs.contains(task.id),
                                    palette: palette,
                                    onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
                                    onSelect: { nav.selectTask(task.id, extending: false, openInspector: true) },
                                    onToggleMultiSelect: { nav.selectTask(task.id, extending: true, openInspector: false) },
                                    onReschedule: { preset in service.reschedule(task, to: preset) },
                                    onStartFocus: {
                                        FocusTimerStore.shared.start(taskID: task.id, taskTitle: task.title, projectTitle: task.project?.title ?? "", minutes: CivicSettings.shared.defaultFocusMinutes)
                                    },
                                    onDelete: {
                                        if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                                        nav.selectedTaskIDs.remove(task.id)
                                        service.deleteTask(task)
                                    },
                                    onSelectTag: { nav.activeTagFilter = $0 }
                                )
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .background(palette.canvas)
    }
}

// MARK: - Logbook Ledger

public struct LogbookLedgerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \TaskItem.updatedAt, order: .reverse) private var allTasks: [TaskItem]
    @Bindable public var nav: CivicNavigationState

    private let filterEngine = SmartFilterEngine()

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        let service = WorkspaceService(modelContext: modelContext)
        let byID = Dictionary(uniqueKeysWithValues: allTasks.map { ($0.id, $0) })
        let closedDTOs = filterEngine.logbookTasks(filteredTasks(allTasks, query: nav.searchQuery).map { $0.toDTO() })

        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Logbook")
                        .font(CivicTypography.screenTitle)
                        .foregroundStyle(palette.inkPrimary)
                    Spacer()
                    Text("\(closedDTOs.count) completed")
                        .font(CivicTypography.ledgerMeta)
                        .foregroundStyle(palette.emerald)
                }

                if closedDTOs.isEmpty {
                    Text("Completed tasks are archived here with completion timestamps.")
                        .font(.system(size: 14))
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.top, 36)
                } else {
                    ForEach(closedDTOs) { dto in
                        if let task = byID[dto.id] {
                            TaskLedgerRow(
                                task: task,
                                isSelected: nav.effectiveSelectedTaskIDs.contains(task.id),
                                palette: palette,
                                onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
                                onSelect: { nav.selectTask(task.id, extending: false, openInspector: true) },
                                onReschedule: { preset in service.reschedule(task, to: preset) },
                                onStartFocus: {},
                                onDelete: {
                                    if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                                    service.deleteTask(task)
                                },
                                onSelectTag: { nav.jumpToTag($0) }
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(palette.canvas)
    }
}

// MARK: - Smart Filter Ledger

public struct SmartFilterLedgerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \TaskItem.sortOrder) private var allTasks: [TaskItem]
    public let filter: SmartFilterItem
    @Bindable public var nav: CivicNavigationState

    private let engine = SmartFilterEngine()

    public init(filter: SmartFilterItem, nav: CivicNavigationState) {
        self.filter = filter
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        let service = WorkspaceService(modelContext: modelContext)
        let byID = Dictionary(uniqueKeysWithValues: allTasks.map { ($0.id, $0) })
        let matched = engine.evaluate(filter.predicate, tasks: filteredTasks(allTasks, query: nav.searchQuery).map { $0.toDTO() })

        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(filter.name, systemImage: filter.iconName)
                        .font(CivicTypography.screenTitle)
                        .foregroundStyle(palette.inkPrimary)
                    Spacer()
                    Text("\(matched.count) matches")
                        .font(CivicTypography.ledgerMeta)
                        .foregroundStyle(palette.inkTertiary)
                }

                ForEach(matched) { dto in
                    if let task = byID[dto.id] {
                        TaskLedgerRow(
                            task: task,
                            isSelected: nav.effectiveSelectedTaskIDs.contains(task.id),
                            palette: palette,
                            onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
                            onSelect: { nav.selectTask(task.id, extending: false, openInspector: true) },
                            onToggleMultiSelect: { nav.selectTask(task.id, extending: true, openInspector: false) },
                            onReschedule: { preset in service.reschedule(task, to: preset) },
                            onStartFocus: {
                                FocusTimerStore.shared.start(taskID: task.id, taskTitle: task.title, projectTitle: task.project?.title ?? "", minutes: CivicSettings.shared.defaultFocusMinutes)
                            },
                            onDelete: {
                                if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                                nav.selectedTaskIDs.remove(task.id)
                                service.deleteTask(task)
                            },
                            onSelectTag: { nav.jumpToTag($0) }
                        )
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(palette.canvas)
    }
}

// MARK: - Project Ledger (List + Kanban)

public struct ProjectLedgerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    @Bindable public var project: ProjectItem
    @Bindable public var nav: CivicNavigationState

    @State private var newHeadingTitle: String = ""
    @State private var isAddingHeading: Bool = false
    @State private var shareCoordinator = SharedWorkspaceCoordinator.shared

    public init(project: ProjectItem, nav: CivicNavigationState) {
        self.project = project
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    private var openTasks: [TaskItem] {
        filteredTasks((project.tasks ?? []).filter { !$0.status.isClosed }, query: nav.searchQuery)
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    public var body: some View {
        VStack(spacing: 0) {
            projectHeader
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 10)

            Divider().overlay(palette.hairline)

            if nav.projectViewMode == .list {
                listModeBody
            } else {
                kanbanModeBody
            }
        }
        .background(palette.canvas)
    }

    private var projectHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                ProjectProgressRing(
                    progress: project.completionProgress,
                    tint: Color(hexString: project.colorHex),
                    size: 20
                )

                Text(project.title)
                    .font(CivicTypography.screenTitle)
                    .foregroundStyle(palette.inkPrimary)

                Spacer()

                Picker("Layout", selection: $nav.projectViewMode) {
                    Image(systemName: "list.bullet")
                        .accessibilityLabel("List view")
                        .tag(ViewDisplayMode.list)
                    Image(systemName: "square.grid.2x2")
                        .accessibilityLabel("Kanban board")
                        .tag(ViewDisplayMode.kanban)
                }
                .pickerStyle(.segmented)
                .frame(width: 96)

                if project.isShared {
                    Button {
                        Task {
                            let pulled = await shareCoordinator.pullSharedChanges(for: project, into: modelContext)
                            nav.showToast(pulled > 0 ? "Synced \(pulled) shared update(s)" : shareCoordinator.lastShareMessage)
                        }
                    } label: {
                        Label("Sync", systemImage: "arrow.triangle.2.circlepath")
                            .font(CivicTypography.microBadge)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(palette.surfaceSubtle))
                            .foregroundStyle(palette.inkSecondary)
                    }
                    .buttonStyle(.plain)
                    .help("Pull latest shared updates from iCloud")
                }

                Button {
                    Task {
                        let status = await shareCoordinator.prepareShare(for: project)
                        nav.showToast(status.participantSummary)
                    }
                } label: {
                    Label(project.isShared ? "Shared" : "Share", systemImage: "person.2")
                        .font(CivicTypography.microBadge)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(project.isShared ? palette.emeraldSoft : palette.surfaceSubtle))
                        .foregroundStyle(project.isShared ? palette.emerald : palette.inkSecondary)
                }
                .buttonStyle(.plain)
            }

            if !project.notes.isEmpty {
                Text(project.notes)
                    .font(.system(size: 13))
                    .foregroundStyle(palette.inkSecondary)
            }

            HStack(spacing: 10) {
                Button {
                    if nav.projectViewMode == .list {
                        nav.triggerNewTask(prefill: "", defaultProjectID: project.id)
                    } else {
                        nav.openQuickAdd(prefill: "", defaultProjectID: project.id)
                    }
                } label: {
                    Label("Add Task", systemImage: "plus")
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.cobalt)
                }
                .buttonStyle(.plain)

                Button {
                    isAddingHeading.toggle()
                } label: {
                    Label("Add Section", systemImage: "rectangle.split.3x1")
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.inkSecondary)
                }
                .buttonStyle(.plain)

                Spacer()

                Text("\(project.openTaskCount) open · \(project.completedTaskCount) done")
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.inkTertiary)
            }

            if isAddingHeading {
                HStack {
                    TextField("Section heading title (e.g. Review)", text: $newHeadingTitle)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13))
                        .onSubmit(createHeading)
                    Button("Create", action: createHeading)
                        .disabled(newHeadingTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private var listModeBody: some View {
        let service = WorkspaceService(modelContext: modelContext)
        let unsectioned = openTasks.filter { $0.heading == nil }

        return ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                FocusBannerBar(palette: palette)

                if !unsectioned.isEmpty {
                    ForEach(unsectioned) { task in
                        row(for: task, ordered: unsectioned, service: service)
                    }
                }

                ForEach(project.sortedHeadings) { heading in
                    let headingTasks = openTasks.filter { $0.heading?.id == heading.id }
                    LedgerSectionHeader(title: heading.title, count: headingTasks.count, palette: palette)
                        .dropDestination(for: String.self) { items, _ in
                            guard let raw = items.first,
                                  let uuid = UUID(uuidString: raw),
                                  let moved = (project.tasks ?? []).first(where: { $0.id == uuid }) else { return false }
                            moved.heading = heading
                            moved.updatedAt = Date()
                            service.saveAndNotify()
                            return true
                        }
                    ForEach(headingTasks) { task in
                        row(for: task, ordered: headingTasks, service: service)
                    }
                }

                InlineTaskComposerRow(
                    nav: nav,
                    defaultProject: project,
                    defaultStartDate: nil,
                    placeholder: "New Task in \(project.title)"
                )
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            #if os(iOS)
            .padding(.bottom, 96)
            #else
            .padding(.bottom, 14)
            #endif
        }
    }

    private var kanbanModeBody: some View {
        let service = WorkspaceService(modelContext: modelContext)
        let unsectioned = openTasks.filter { $0.heading == nil }

        return ScrollView(.horizontal, showsIndicators: true) {
            HStack(alignment: .top, spacing: 14) {
                kanbanColumn(title: "Backlog", heading: nil, tasks: unsectioned, service: service)
                ForEach(project.sortedHeadings) { heading in
                    let colTasks = openTasks.filter { $0.heading?.id == heading.id }
                    kanbanColumn(title: heading.title, heading: heading, tasks: colTasks, service: service)
                }
            }
            .padding(20)
        }
    }

    private func kanbanColumn(
        title: String,
        heading: SectionHeading?,
        tasks: [TaskItem],
        service: WorkspaceService
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title.uppercased())
                    .font(CivicTypography.sectionHeader)
                    .foregroundStyle(palette.inkSecondary)
                Spacer()
                Text("\(tasks.count)")
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.inkTertiary)
            }
            .padding(.bottom, 2)

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(tasks) { task in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .top, spacing: 8) {
                                CivicCheckbox(
                                    isCompleted: task.status == .completed,
                                    strokeColor: task.isUrgentAlarm ? palette.crimson : palette.inkTertiary,
                                    emerald: palette.emerald,
                                    size: 17
                                ) {
                                    service.toggleCompletion(task)
                                }
                                Text(task.title)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(palette.inkPrimary)
                                    .lineLimit(3)
                            }
                            if let deadline = task.deadline {
                                CivicPill(
                                    "Due " + NaturalLanguageParser.shortDateLabel(deadline),
                                    foreground: palette.crimson,
                                    background: palette.crimsonSoft,
                                    systemImage: "flag.fill"
                                )
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(nav.effectiveSelectedTaskIDs.contains(task.id) ? palette.cobaltSoft : palette.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(nav.effectiveSelectedTaskIDs.contains(task.id) ? palette.cobalt : palette.border, lineWidth: 1)
                        )
                        .draggable(task.id.uuidString)
                        .onTapGesture {
                            nav.selectTask(task.id, extending: false, openInspector: true)
                        }
                        .contextMenu {
                            Menu("Move to Column") {
                                Button("Backlog") {
                                    task.heading = nil
                                    service.saveAndNotify()
                                }
                                ForEach(project.sortedHeadings) { target in
                                    Button(target.title) {
                                        task.heading = target
                                        service.saveAndNotify()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 268)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(palette.surfaceSubtle.opacity(0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: 1)
        )
        .dropDestination(for: String.self) { items, _ in
            guard let rawID = items.first,
                  let uuid = UUID(uuidString: rawID),
                  let moved = (project.tasks ?? []).first(where: { $0.id == uuid }) else {
                return false
            }
            moved.heading = heading
            moved.updatedAt = Date()
            service.saveAndNotify()
            return true
        }
    }

    private func row(for task: TaskItem, ordered: [TaskItem], service: WorkspaceService) -> some View {
        TaskLedgerRow(
            task: task,
            isSelected: nav.effectiveSelectedTaskIDs.contains(task.id),
            palette: palette,
            onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
            onSelect: { nav.selectTask(task.id, extending: false, openInspector: true) },
            onToggleMultiSelect: { nav.selectTask(task.id, extending: true, openInspector: false) },
            onReschedule: { preset in service.reschedule(task, to: preset) },
            onStartFocus: {
                FocusTimerStore.shared.start(taskID: task.id, taskTitle: task.title, projectTitle: project.title, minutes: CivicSettings.shared.defaultFocusMinutes)
            },
            onDelete: {
                if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                nav.selectedTaskIDs.remove(task.id)
                service.deleteTask(task)
            },
            onSelectTag: { nav.jumpToTag($0) }
        )
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first, let draggedID = UUID(uuidString: raw) else { return false }
            service.reorderTask(draggedID, before: task.id, in: ordered)
            return true
        }
    }

    private func createHeading() {
        let trimmed = newHeadingTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        WorkspaceService(modelContext: modelContext).addHeading(to: project, title: trimmed)
        newHeadingTitle = ""
        isAddingHeading = false
    }
}

private func filteredTasks(_ tasks: [TaskItem], query: String) -> [TaskItem] {
    let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !needle.isEmpty else { return tasks }
    return tasks.filter { task in
        task.title.localizedCaseInsensitiveContains(needle)
            || task.notes.localizedCaseInsensitiveContains(needle)
            || (task.project?.title.localizedCaseInsensitiveContains(needle) ?? false)
            || (task.tags ?? []).contains(where: { $0.name.localizedCaseInsensitiveContains(needle) })
    }
}
