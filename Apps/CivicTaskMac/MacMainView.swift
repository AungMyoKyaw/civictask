import SwiftData
import SwiftUI
import TaskCore

struct MacMainView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    @Query(sort: \TaskItem.sortOrder) private var tasks: [TaskItem]
    @Query(sort: \ProjectItem.sortOrder) private var projects: [ProjectItem]
    @Query(sort: \SmartFilterItem.sortOrder) private var filters: [SmartFilterItem]

    @Bindable var nav: CivicNavigationState
    @State private var targetedSidebarDest: SidebarDestination? = nil
    private let filterEngine = SmartFilterEngine()

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    private var selectedTask: TaskItem? {
        guard let id = nav.selectedTaskID else { return nil }
        return tasks.first(where: { $0.id == id })
    }

    private var todayCount: Int {
        filterEngine.bucketToday(tasks.map { $0.toDTO() }).totalCount
    }

    private var inboxCount: Int {
        tasks.filter { filterEngine.isInInbox($0.toDTO()) }.count
    }

    private var anytimeCount: Int {
        filterEngine.anytimeTasks(tasks.map { $0.toDTO() }).count
    }

    private var somedayCount: Int {
        filterEngine.somedayTasks(tasks.map { $0.toDTO() }).count
    }

    private var activeProjectsByArea: [(area: String, items: [ProjectItem])] {
        let active = projects.filter { !$0.isArchived }
        let grouped = Dictionary(grouping: active) { proj in
            let trimmed = proj.areaName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? "Projects" : trimmed
        }
        return grouped
            .map { (area: $0.key, items: $0.value.sorted { $0.sortOrder < $1.sortOrder }) }
            .sorted { $0.area.localizedCaseInsensitiveCompare($1.area) == .orderedAscending }
    }

    private var visibleOrderedTaskIDs: [UUID] {
        let dtos = tasks.map { $0.toDTO() }
        switch nav.selectedDestination ?? .today {
        case .today:
            let b = filterEngine.bucketToday(dtos)
            return (b.overdue + b.todayDaytime + b.thisEvening).map(\.id)
        case .inbox:
            return dtos.filter { filterEngine.isInInbox($0) }.map(\.id)
        case .upcoming:
            return filterEngine.upcomingTasks(dtos).map(\.id)
        case .anytime:
            return filterEngine.anytimeTasks(dtos).map(\.id)
        case .someday:
            return filterEngine.somedayTasks(dtos).map(\.id)
        case .logbook:
            return filterEngine.logbookTasks(dtos).map(\.id)
        case .tags:
            if let tag = nav.activeTagFilter {
                return filterEngine.tasks(withTag: tag, in: dtos).map(\.id)
            }
            return dtos.filter { !$0.status.isClosed && !$0.tagNames.isEmpty }.map(\.id)
        case .project(let id):
            return tasks.filter { $0.project?.id == id && !$0.status.isClosed }.map(\.id)
        case .smartFilter(let id):
            if let filter = filters.first(where: { $0.id == id }) {
                return filterEngine.evaluate(filter.predicate, tasks: dtos).map(\.id)
            }
            return []
        }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 215, ideal: 240, max: 290)
        } detail: {
            ZStack(alignment: .bottom) {
                mainDestinationView
                VStack(spacing: 6) {
                    BatchSelectionBar(nav: nav, palette: palette)
                    UndoToastBar(nav: nav, palette: palette)
                }
            }
            .focusable()
            .focusEffectDisabled()
            .onKeyPress(.downArrow) {
                nav.moveSelection(by: 1, in: visibleOrderedTaskIDs)
                return .handled
            }
            .onKeyPress(.upArrow) {
                nav.moveSelection(by: -1, in: visibleOrderedTaskIDs)
                return .handled
            }
            .onKeyPress(.return) {
                if nav.selectedTaskID != nil {
                    nav.isInspectorVisible = true
                    return .handled
                }
                return .ignored
            }
            .onKeyPress(.escape) {
                if !nav.effectiveSelectedTaskIDs.isEmpty {
                    nav.clearSelection()
                    nav.isInspectorVisible = false
                    return .handled
                }
                return .ignored
            }
            .inspector(isPresented: $nav.isInspectorVisible) {
                Group {
                    if let task = selectedTask {
                        TaskInspectorView(task: task) {
                            nav.selectedTaskID = nil
                            nav.selectedTaskIDs.remove(task.id)
                            nav.isInspectorVisible = false
                        }
                    } else {
                        VStack(spacing: 10) {
                            Image(systemName: "sidebar.right")
                                .font(.system(size: 26, weight: .light))
                                .foregroundStyle(palette.inkTertiary)
                            Text("Select a task to inspect")
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(palette.inkSecondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(palette.surface)
                    }
                }
                .inspectorColumnWidth(min: 290, ideal: 330, max: 420)
            }
        }
        .searchable(text: $nav.searchQuery, placement: .sidebar, prompt: "Filter tasks...")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    nav.triggerNewTask()
                } label: {
                    Label("New Task", systemImage: "plus")
                }
                .help("Capture a new task (⌘N)")

                Button {
                    GlobalHotKeyMonitor.shared.toggleQuickCaptureHUD()
                } label: {
                    Label("Quick HUD", systemImage: "bolt.fill")
                }
                .help("Toggle Floating Quick-Add HUD (⌃⌥Space)")

                Button {
                    nav.isCommandPalettePresented = true
                } label: {
                    Label("Command Palette", systemImage: "magnifyingglass")
                }
                .help("Command Palette (⌘K)")

                Button {
                    nav.isInspectorVisible.toggle()
                } label: {
                    Label("Toggle Inspector", systemImage: "sidebar.right")
                }
                .help("Toggle Task Inspector (⌥⌘I)")
            }
        }
        .sheet(isPresented: $nav.isQuickAddPresented) {
            QuickAddView(
                initialText: nav.quickAddPrefill,
                initialNotes: nav.quickAddNotesPrefill,
                defaultProjectID: nav.quickAddDefaultProjectID
            )
            .frame(width: 540)
        }
        .sheet(isPresented: $nav.isCommandPalettePresented) {
            CommandPaletteView(nav: nav)
                .frame(width: 520, height: 420)
        }
        .sheet(isPresented: $nav.isNewProjectSheetPresented) {
            NewProjectSheet(nav: nav)
                .frame(width: 460)
        }
        .sheet(isPresented: $nav.isNewFilterSheetPresented) {
            NewSmartFilterSheet(nav: nav)
                .frame(width: 440)
        }
        .sheet(isPresented: $nav.isBatchScheduleSheetPresented) {
            QuickScheduleSheet(nav: nav)
                .frame(width: 420)
        }
        .sheet(isPresented: $nav.isBatchMoveSheetPresented) {
            QuickMoveProjectSheet(nav: nav)
                .frame(width: 400)
        }
        .sheet(isPresented: $nav.isPortabilitySheetPresented) {
            PortabilityView()
                .frame(width: 620, height: 540)
        }
    }

    private var sidebar: some View {
        List(selection: $nav.selectedDestination) {
            Section {
                sidebarDropLink(.today, title: "Today", icon: "star.fill", tint: palette.cobalt, badge: todayCount)
                sidebarDropLink(.inbox, title: "Inbox", icon: "tray", tint: palette.inkSecondary, badge: inboxCount)
                sidebarDropLink(.upcoming, title: "Upcoming", icon: "calendar", tint: palette.crimson, badge: nil)
                sidebarDropLink(.anytime, title: "Anytime", icon: "square.stack.3d.up", tint: palette.cobalt.opacity(0.8), badge: anytimeCount)
                sidebarDropLink(.someday, title: "Someday", icon: "archivebox", tint: palette.amber, badge: somedayCount)
                sidebarDropLink(.logbook, title: "Logbook", icon: "checkmark.circle", tint: palette.emerald, badge: nil)
                sidebarLink(.tags, title: "Tags", icon: "tag", tint: palette.inkSecondary, badge: nil)
            }

            ForEach(Array(activeProjectsByArea.enumerated()), id: \.element.area) { idx, group in
                Section {
                    ForEach(group.items) { project in
                        let dest = SidebarDestination.project(project.id)
                        HStack(spacing: 8) {
                            ProjectProgressRing(
                                progress: project.completionProgress,
                                tint: Color(hexString: project.colorHex),
                                size: 15
                            )
                            Text(project.title)
                                .lineLimit(1)
                            Spacer()
                            if project.openTaskCount > 0 {
                                Text("\(project.openTaskCount)")
                                    .font(CivicTypography.microBadge)
                                    .foregroundStyle(palette.inkTertiary)
                            }
                        }
                        .padding(.vertical, 1)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(targetedSidebarDest == dest ? palette.cobaltSoft : .clear)
                        )
                        .tag(dest)
                        .dropDestination(for: String.self) { items, _ in
                            handleDrop(items, onto: dest)
                        } isTargeted: { hovering in
                            targetedSidebarDest = hovering ? dest : (targetedSidebarDest == dest ? nil : targetedSidebarDest)
                        }
                        .contextMenu {
                            Button("Archive Project") {
                                project.isArchived = true
                                project.updatedAt = Date()
                                WorkspaceService(modelContext: modelContext).saveAndNotify()
                                if nav.selectedDestination == dest {
                                    nav.selectedDestination = .today
                                }
                            }
                            Button("Delete Project", role: .destructive) {
                                if nav.selectedDestination == dest {
                                    nav.selectedDestination = .today
                                }
                                modelContext.delete(project)
                                WorkspaceService(modelContext: modelContext).saveAndNotify()
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text(group.area)
                        Spacer()
                        if idx == 0 {
                            Button {
                                nav.isNewProjectSheetPresented = true
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("New Project")
                            .help("New Project (⇧⌘N)")
                        }
                    }
                }
            }

            Section {
                ForEach(filters) { filter in
                    Label(filter.name, systemImage: filter.iconName)
                        .tag(SidebarDestination.smartFilter(filter.id))
                        .contextMenu {
                            Button("Delete Filter", role: .destructive) {
                                if nav.selectedDestination == .smartFilter(filter.id) {
                                    nav.selectedDestination = .today
                                }
                                modelContext.delete(filter)
                                WorkspaceService(modelContext: modelContext).saveAndNotify()
                            }
                        }
                }
            } header: {
                HStack {
                    Text("Smart Filters")
                    Spacer()
                    Button {
                        nav.isNewFilterSheetPresented = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("New Smart Filter")
                    .help("New Smart Filter")
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func sidebarLink(_ dest: SidebarDestination, title: String, icon: String, tint: Color, badge: Int?) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .frame(width: 18)
            Text(title)
            Spacer()
            if let badge, badge > 0 {
                Text("\(badge)")
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.inkTertiary)
            }
        }
        .tag(dest)
    }

    private func sidebarDropLink(_ dest: SidebarDestination, title: String, icon: String, tint: Color, badge: Int?) -> some View {
        sidebarLink(dest, title: title, icon: icon, tint: tint, badge: badge)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(targetedSidebarDest == dest ? palette.cobaltSoft : .clear)
            )
            .dropDestination(for: String.self) { items, _ in
                handleDrop(items, onto: dest)
            } isTargeted: { hovering in
                targetedSidebarDest = hovering ? dest : (targetedSidebarDest == dest ? nil : targetedSidebarDest)
            }
    }

    private func handleDrop(_ items: [String], onto destination: SidebarDestination) -> Bool {
        guard let raw = items.first,
              let uuid = UUID(uuidString: raw),
              let task = tasks.first(where: { $0.id == uuid }) else {
            return false
        }
        let service = WorkspaceService(modelContext: modelContext)
        switch destination {
        case .today:
            service.reschedule(task, to: .today)
            nav.showToast("Moved \"\(task.title)\" to Today")
        case .inbox:
            service.moveTask(task, toProject: nil)
            service.reschedule(task, to: .clear)
            task.status = .inbox
            service.saveAndNotify()
            nav.showToast("Moved \"\(task.title)\" to Inbox")
        case .upcoming:
            service.reschedule(task, to: .tomorrow)
            nav.showToast("Scheduled \"\(task.title)\" for Tomorrow")
        case .anytime:
            service.moveTaskToAnytime(task)
            nav.showToast("Moved \"\(task.title)\" to Anytime")
        case .someday:
            service.moveTaskToSomeday(task)
            nav.showToast("Moved \"\(task.title)\" to Someday")
        case .logbook:
            if task.status != .completed {
                service.toggleCompletion(task)
                nav.showUndoCompletion(for: task)
            }
        case .project(let pid):
            if let proj = projects.first(where: { $0.id == pid }) {
                service.moveTask(task, toProject: proj)
                nav.showToast("Moved \"\(task.title)\" to \(proj.title)")
            }
        case .tags, .smartFilter:
            return false
        }
        return true
    }

    @ViewBuilder
    private var mainDestinationView: some View {
        switch nav.selectedDestination ?? .today {
        case .today:
            TodayLedgerView(nav: nav)
        case .inbox:
            InboxLedgerView(nav: nav)
        case .upcoming:
            UpcomingLedgerView(nav: nav)
        case .anytime:
            AnytimeLedgerView(nav: nav)
        case .someday:
            SomedayLedgerView(nav: nav)
        case .logbook:
            LogbookLedgerView(nav: nav)
        case .tags:
            TagsBrowserView(nav: nav)
        case .project(let id):
            if let project = projects.first(where: { $0.id == id }) {
                ProjectLedgerView(project: project, nav: nav)
            } else {
                TodayLedgerView(nav: nav)
            }
        case .smartFilter(let id):
            if let filter = filters.first(where: { $0.id == id }) {
                SmartFilterLedgerView(filter: filter, nav: nav)
            } else {
                TodayLedgerView(nav: nav)
            }
        }
    }
}
