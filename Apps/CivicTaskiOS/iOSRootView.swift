import SwiftData
import SwiftUI
import TaskCore

struct iOSRootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    @Query(sort: \TaskItem.sortOrder) private var tasks: [TaskItem]
    @Query(sort: \ProjectItem.sortOrder) private var projects: [ProjectItem]
    @Query(sort: \SmartFilterItem.sortOrder) private var filters: [SmartFilterItem]

    @Bindable var nav: CivicNavigationState
    @State private var activeTab: Int = 0
    private let filterEngine = SmartFilterEngine()

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    private var inboxCount: Int {
        tasks.filter { filterEngine.isInInbox($0.toDTO()) }.count
    }

    private var inspectedTaskBinding: Binding<TaskItem?> {
        Binding(
            get: {
                guard let id = nav.selectedTaskID else { return nil }
                return tasks.first(where: { $0.id == id })
            },
            set: { newTask in
                nav.selectedTaskID = newTask?.id
            }
        )
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $activeTab) {
                NavigationStack {
                    TodayLedgerView(nav: nav)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ledgerToolbarItems(inlineCompose: true)
                        }
                }
                .tabItem {
                    Label("Today", systemImage: "star.fill")
                }
                .tag(0)

                NavigationStack {
                    InboxLedgerView(nav: nav)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ledgerToolbarItems(inlineCompose: true)
                        }
                }
                .tabItem {
                    Label("Inbox", systemImage: "tray")
                }
                .badge(inboxCount)
                .tag(1)

                NavigationStack {
                    UpcomingLedgerView(nav: nav)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ledgerToolbarItems(inlineCompose: false)
                        }
                }
                .tabItem {
                    Label("Upcoming", systemImage: "calendar")
                }
                .tag(2)

                NavigationStack {
                    iOSProjectsListView(nav: nav)
                }
                .tabItem {
                    Label("Projects", systemImage: "folder")
                }
                .tag(3)

                NavigationStack {
                    List {
                        Section("Views") {
                            NavigationLink {
                                AnytimeLedgerView(nav: nav)
                                    .navigationBarTitleDisplayMode(.inline)
                                    .toolbar { ledgerToolbarItems(inlineCompose: false) }
                            } label: {
                                Label("Anytime", systemImage: "square.stack.3d.up")
                            }
                            NavigationLink {
                                SomedayLedgerView(nav: nav)
                                    .navigationBarTitleDisplayMode(.inline)
                                    .toolbar { ledgerToolbarItems(inlineCompose: false) }
                            } label: {
                                Label("Someday", systemImage: "archivebox")
                            }
                            NavigationLink {
                                TagsBrowserView(nav: nav)
                                    .navigationBarTitleDisplayMode(.inline)
                            } label: {
                                Label("Tags", systemImage: "tag")
                            }
                            NavigationLink {
                                LogbookLedgerView(nav: nav)
                                    .navigationBarTitleDisplayMode(.inline)
                            } label: {
                                Label("Logbook", systemImage: "checkmark.circle")
                            }
                        }

                        Section("Smart Filters") {
                            ForEach(filters) { filter in
                                NavigationLink {
                                    SmartFilterLedgerView(filter: filter, nav: nav)
                                        .navigationBarTitleDisplayMode(.inline)
                                } label: {
                                    Label(filter.name, systemImage: filter.iconName)
                                }
                            }
                            Button {
                                nav.isNewFilterSheetPresented = true
                            } label: {
                                Label("New Smart Filter", systemImage: "plus.circle")
                                    .foregroundStyle(palette.cobalt)
                            }
                        }

                        Section("Settings & Data") {
                            NavigationLink {
                                PortabilityView()
                            } label: {
                                Label("Import & Export", systemImage: "arrow.up.arrow.down.circle")
                            }
                            NavigationLink {
                                SettingsAndIntegrationsView()
                            } label: {
                                Label("Settings & Integrations", systemImage: "gearshape")
                            }
                        }
                    }
                    .navigationTitle("Browse")
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button {
                                nav.openQuickAdd()
                            } label: {
                                Image(systemName: "plus")
                            }
                            .accessibilityLabel("New Task")
                        }
                    }
                }
                .tabItem {
                    Label("Browse", systemImage: "ellipsis.circle")
                }
                .tag(4)
            }
            .tint(palette.cobalt)
            .onChange(of: activeTab) { _, tab in
                switch tab {
                case 0: nav.selectedDestination = .today
                case 1: nav.selectedDestination = .inbox
                case 2: nav.selectedDestination = .upcoming
                default: break
                }
            }

            UndoToastBar(nav: nav, palette: palette)
                .padding(.bottom, 76)
        }
        .sheet(isPresented: $nav.isQuickAddPresented) {
            QuickAddView(
                initialText: nav.quickAddPrefill,
                initialNotes: nav.quickAddNotesPrefill,
                defaultProjectID: nav.quickAddDefaultProjectID
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(item: inspectedTaskBinding) { task in
            NavigationStack {
                TaskInspectorView(task: task) {
                    nav.selectedTaskID = nil
                }
                .navigationTitle("Task Details")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { nav.selectedTaskID = nil }
                    }
                }
            }
        }
        .sheet(isPresented: $nav.isCommandPalettePresented) {
            CommandPaletteView(nav: nav)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $nav.isNewProjectSheetPresented) {
            NewProjectSheet(nav: nav)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $nav.isNewFilterSheetPresented) {
            NewSmartFilterSheet(nav: nav)
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $nav.isBatchScheduleSheetPresented) {
            QuickScheduleSheet(nav: nav)
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $nav.isBatchMoveSheetPresented) {
            QuickMoveProjectSheet(nav: nav)
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $nav.isPortabilitySheetPresented) {
            PortabilityView()
        }
    }

    @ToolbarContentBuilder
    private func ledgerToolbarItems(inlineCompose: Bool) -> some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                nav.isCommandPalettePresented = true
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .accessibilityLabel("Search & Commands")

            Button {
                if inlineCompose {
                    nav.triggerNewTask()
                } else {
                    nav.openQuickAdd()
                }
            } label: {
                Image(systemName: "plus")
                    .fontWeight(.semibold)
            }
            .accessibilityLabel("New Task")
        }
    }
}

struct iOSProjectsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \ProjectItem.sortOrder) private var projects: [ProjectItem]
    @Bindable var nav: CivicNavigationState

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    private var activeProjects: [ProjectItem] {
        projects.filter { !$0.isArchived }
    }

    var body: some View {
        List {
            ForEach(activeProjects) { project in
                NavigationLink {
                    ProjectLedgerView(project: project, nav: nav)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button {
                                    nav.openQuickAdd(defaultProjectID: project.id)
                                } label: {
                                    Image(systemName: "plus")
                                        .fontWeight(.semibold)
                                }
                                .accessibilityLabel("New Task in \(project.title)")
                            }
                        }
                } label: {
                    HStack(spacing: 12) {
                        ProjectProgressRing(
                            progress: project.completionProgress,
                            tint: Color(hexString: project.colorHex),
                            size: 18
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(project.title)
                                .font(.system(size: 15, weight: .medium))
                            if let area = project.areaName, !area.isEmpty {
                                Text(area)
                                    .font(CivicTypography.microBadge)
                                    .foregroundStyle(palette.inkTertiary)
                            }
                        }
                        Spacer()
                        if project.openTaskCount > 0 {
                            Text("\(project.openTaskCount)")
                                .font(CivicTypography.ledgerMeta)
                                .foregroundStyle(palette.inkTertiary)
                        }
                    }
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button(role: .destructive) {
                        modelContext.delete(project)
                        WorkspaceService(modelContext: modelContext).saveAndNotify()
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    Button {
                        project.isArchived = true
                        project.updatedAt = Date()
                        WorkspaceService(modelContext: modelContext).saveAndNotify()
                    } label: {
                        Label("Archive", systemImage: "archivebox")
                    }
                    .tint(palette.amber)
                }
            }
        }
        .navigationTitle("Projects")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    nav.isNewProjectSheetPresented = true
                } label: {
                    Image(systemName: "folder.badge.plus")
                }
                .accessibilityLabel("New Project")

                Button {
                    nav.openQuickAdd()
                } label: {
                    Image(systemName: "plus")
                        .fontWeight(.semibold)
                }
                .accessibilityLabel("New Task")
            }
        }
    }
}
