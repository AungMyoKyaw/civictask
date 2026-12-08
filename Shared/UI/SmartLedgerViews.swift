import SwiftData
import SwiftUI
import TaskCore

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
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                header

                FocusBannerBar(palette: palette)

                if settings.showCalendarOverlay {
                    CalendarOverlayStrip(
                        events: eventKit.todayEvents,
                        palette: palette,
                        isAuthorized: eventKit.calendarAuthorized
                    ) {
                        Task { _ = await eventKit.requestCalendarAccess() }
                    }
                }

                if buckets.totalCount == 0 {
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
                }

                InlineTaskComposerRow(
                    nav: nav,
                    defaultStartDate: Calendar.current.startOfDay(for: Date()),
                    placeholder: "New Task"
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
            if settings.publicGoodCategory.isPublicGood {
                CivicPill(
                    settings.publicGoodCategory.badgeText,
                    foreground: palette.emerald,
                    background: palette.emeraldSoft
                )
            }
        }
    }

    @ViewBuilder
    private func renderRows(_ dtos: [TaskDTO], hideEveningPill: Bool = false) -> some View {
        let service = WorkspaceService(modelContext: modelContext)
        ForEach(dtos) { dto in
            if let task = taskByID[dto.id] {
                TaskLedgerRow(
                    task: task,
                    isSelected: nav.selectedTaskID == task.id,
                    palette: palette,
                    hideEveningPill: hideEveningPill,
                    onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
                    onSelect: {
                        nav.selectedTaskID = task.id
                        nav.isInspectorVisible = true
                    },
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
                        service.deleteTask(task)
                    }
                )
            }
        }
    }

    private func emptyState(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 10) {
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
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 56)
    }
}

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
                            isSelected: nav.selectedTaskID == task.id,
                            palette: palette,
                            onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
                            onSelect: {
                                nav.selectedTaskID = task.id
                                nav.isInspectorVisible = true
                            },
                            onReschedule: { preset in service.reschedule(task, to: preset) },
                            onStartFocus: {
                                FocusTimerStore.shared.start(taskID: task.id, taskTitle: task.title, minutes: CivicSettings.shared.defaultFocusMinutes)
                            },
                            onDelete: {
                                if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                                service.deleteTask(task)
                            }
                        )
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

public struct UpcomingLedgerView: View {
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
        let upcomingDTOs = filterEngine.upcomingTasks(filteredTasks(allTasks, query: nav.searchQuery).map { $0.toDTO() })

        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Upcoming")
                        .font(CivicTypography.screenTitle)
                        .foregroundStyle(palette.inkPrimary)
                    Spacer()
                    Text("\(upcomingDTOs.count) scheduled")
                        .font(CivicTypography.ledgerMeta)
                        .foregroundStyle(palette.inkTertiary)
                }

                FocusBannerBar(palette: palette)

                if upcomingDTOs.isEmpty {
                    Text("No upcoming tasks scheduled after today.")
                        .font(.system(size: 14))
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.top, 36)
                } else {
                    ForEach(upcomingDTOs) { dto in
                        if let task = byID[dto.id] {
                            TaskLedgerRow(
                                task: task,
                                isSelected: nav.selectedTaskID == task.id,
                                palette: palette,
                                onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
                                onSelect: {
                                    nav.selectedTaskID = task.id
                                    nav.isInspectorVisible = true
                                },
                                onReschedule: { preset in service.reschedule(task, to: preset) },
                                onStartFocus: {
                                    FocusTimerStore.shared.start(taskID: task.id, taskTitle: task.title, projectTitle: task.project?.title ?? "", minutes: CivicSettings.shared.defaultFocusMinutes)
                                },
                                onDelete: {
                                    if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                                    service.deleteTask(task)
                                }
                            )
                        }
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
    }
}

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
                                isSelected: nav.selectedTaskID == task.id,
                                palette: palette,
                                onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
                                onSelect: {
                                    nav.selectedTaskID = task.id
                                    nav.isInspectorVisible = true
                                },
                                onReschedule: { preset in service.reschedule(task, to: preset) },
                                onStartFocus: {},
                                onDelete: {
                                    if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                                    service.deleteTask(task)
                                }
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
                            isSelected: nav.selectedTaskID == task.id,
                            palette: palette,
                            onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
                            onSelect: {
                                nav.selectedTaskID = task.id
                                nav.isInspectorVisible = true
                            },
                            onReschedule: { preset in service.reschedule(task, to: preset) },
                            onStartFocus: {
                                FocusTimerStore.shared.start(taskID: task.id, taskTitle: task.title, projectTitle: task.project?.title ?? "", minutes: CivicSettings.shared.defaultFocusMinutes)
                            },
                            onDelete: {
                                if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                                service.deleteTask(task)
                            }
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
                Image(systemName: project.iconName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color(hexString: project.colorHex))

                Text(project.title)
                    .font(CivicTypography.screenTitle)
                    .foregroundStyle(palette.inkPrimary)

                if project.isPublicGood {
                    CivicPill("Public Good", foreground: palette.emerald, background: palette.emeraldSoft)
                }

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
                        row(for: task, service: service)
                    }
                }

                ForEach(project.sortedHeadings) { heading in
                    let headingTasks = openTasks.filter { $0.heading?.id == heading.id }
                    LedgerSectionHeader(title: heading.title, count: headingTasks.count, palette: palette)
                    ForEach(headingTasks) { task in
                        row(for: task, service: service)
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
                                .fill(nav.selectedTaskID == task.id ? palette.cobaltSoft : palette.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(nav.selectedTaskID == task.id ? palette.cobalt : palette.border, lineWidth: 1)
                        )
                        .draggable(task.id.uuidString)
                        .onTapGesture {
                            nav.selectedTaskID = task.id
                            nav.isInspectorVisible = true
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

    private func row(for task: TaskItem, service: WorkspaceService) -> some View {
        TaskLedgerRow(
            task: task,
            isSelected: nav.selectedTaskID == task.id,
            palette: palette,
            onToggleComplete: { service.toggleCompletion(task); if task.status == .completed { nav.showUndoCompletion(for: task) } },
            onSelect: {
                nav.selectedTaskID = task.id
                nav.isInspectorVisible = true
            },
            onReschedule: { preset in service.reschedule(task, to: preset) },
            onStartFocus: {
                FocusTimerStore.shared.start(taskID: task.id, taskTitle: task.title, projectTitle: project.title, minutes: CivicSettings.shared.defaultFocusMinutes)
            },
            onDelete: {
                if nav.selectedTaskID == task.id { nav.selectedTaskID = nil }
                service.deleteTask(task)
            }
        )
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
