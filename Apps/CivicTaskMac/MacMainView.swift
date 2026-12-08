import SwiftData
import SwiftUI
import TaskCore

struct MacMainView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openWindow) private var openWindow

    @Query(sort: \TaskItem.sortOrder) private var tasks: [TaskItem]
    @Query(sort: \ProjectItem.sortOrder) private var projects: [ProjectItem]
    @Query(sort: \SmartFilterItem.sortOrder) private var filters: [SmartFilterItem]

    @Bindable var nav: CivicNavigationState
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

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 220, ideal: 245, max: 300)
        } content: {
            ZStack(alignment: .bottom) {
                mainDestinationView
                UndoToastBar(nav: nav, palette: palette)
            }
            .navigationSplitViewColumnWidth(min: 400, ideal: 560)
        } detail: {
            if let task = selectedTask {
                TaskInspectorView(task: task) {
                    nav.selectedTaskID = nil
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "sidebar.right")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(palette.inkTertiary)
                    Text("Select a task to inspect")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(palette.inkSecondary)
                    Text("Press ⌘N to capture or ⌘K for Command Palette")
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.inkTertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(palette.surface)
            }
        }
        .searchable(text: $nav.searchQuery, placement: .sidebar, prompt: "Filter tasks...")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    nav.openQuickAdd()
                } label: {
                    Label("New Task", systemImage: "plus")
                }
                .help("Capture a new task (⌘N)")

                Button {
                    openWindow(id: "quick-capture-hud")
                } label: {
                    Label("Quick HUD", systemImage: "bolt.fill")
                }
                .help("Open floating Quick-Add HUD")

                Button {
                    nav.isCommandPalettePresented = true
                } label: {
                    Label("Command Palette", systemImage: "magnifyingglass")
                }
                .help("Command Palette (⌘K)")
            }
        }
        .sheet(isPresented: $nav.isQuickAddPresented) {
            QuickAddView(
                initialText: nav.quickAddPrefill,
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
                .frame(width: 440)
        }
        .sheet(isPresented: $nav.isNewFilterSheetPresented) {
            NewSmartFilterSheet(nav: nav)
                .frame(width: 440)
        }
    }

    private var sidebar: some View {
        List(selection: $nav.selectedDestination) {
            Section("Ledger") {
                sidebarLink(.today, title: "Today", icon: "star.fill", tint: palette.cobalt, badge: todayCount)
                sidebarLink(.inbox, title: "Inbox", icon: "tray", tint: palette.inkSecondary, badge: inboxCount)
                sidebarLink(.upcoming, title: "Upcoming", icon: "calendar", tint: palette.crimson, badge: nil)
                sidebarLink(.logbook, title: "Logbook", icon: "checkmark.circle", tint: palette.emerald, badge: nil)
            }

            Section {
                ForEach(projects.filter { !$0.isArchived }) { project in
                    HStack {
                        Image(systemName: project.iconName)
                            .foregroundStyle(Color(hexString: project.colorHex))
                        Text(project.title)
                            .lineLimit(1)
                        Spacer()
                        if project.openTaskCount > 0 {
                            Text("\(project.openTaskCount)")
                                .font(CivicTypography.microBadge)
                                .foregroundStyle(palette.inkTertiary)
                        }
                    }
                    .tag(SidebarDestination.project(project.id))
                }
            } header: {
                HStack {
                    Text("Projects")
                    Spacer()
                    Button {
                        nav.isNewProjectSheetPresented = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                }
            }

            Section {
                ForEach(filters) { filter in
                    Label(filter.name, systemImage: filter.iconName)
                        .tag(SidebarDestination.smartFilter(filter.id))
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
                }
            }

            Section("CivicTask") {
                Label("Public-Good Templates", systemImage: "sparkles")
                    .tag(SidebarDestination.templates)
                Label("Open Data & Export", systemImage: "arrow.up.arrow.down.circle")
                    .tag(SidebarDestination.portability)
                Label("Settings & Sync", systemImage: "gearshape")
                    .tag(SidebarDestination.settings)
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

    @ViewBuilder
    private var mainDestinationView: some View {
        switch nav.selectedDestination ?? .today {
        case .today:
            TodayLedgerView(nav: nav)
        case .inbox:
            InboxLedgerView(nav: nav)
        case .upcoming:
            UpcomingLedgerView(nav: nav)
        case .logbook:
            LogbookLedgerView(nav: nav)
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
        case .templates:
            PublicGoodTemplatesView(nav: nav)
        case .portability:
            PortabilityView()
        case .settings:
            SettingsAndIntegrationsView()
        }
    }
}
