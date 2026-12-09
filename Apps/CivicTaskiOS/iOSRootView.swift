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

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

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
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $activeTab) {
                NavigationStack {
                    TodayLedgerView(nav: nav)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button {
                                    nav.isCommandPalettePresented = true
                                } label: {
                                    Image(systemName: "magnifyingglass")
                                }
                                .accessibilityLabel("Command Palette")
                            }
                        }
                }
                .tabItem {
                    Label("Today", systemImage: "star.fill")
                }
                .tag(0)

                NavigationStack {
                    InboxLedgerView(nav: nav)
                        .navigationBarTitleDisplayMode(.inline)
                }
                .tabItem {
                    Label("Inbox", systemImage: "tray")
                }
                .tag(1)

                NavigationStack {
                    UpcomingLedgerView(nav: nav)
                        .navigationBarTitleDisplayMode(.inline)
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
                            } label: {
                                Label("Anytime", systemImage: "square.stack.3d.up")
                            }
                            NavigationLink {
                                SomedayLedgerView(nav: nav)
                            } label: {
                                Label("Someday", systemImage: "archivebox")
                            }
                            NavigationLink {
                                TagsBrowserView(nav: nav)
                            } label: {
                                Label("Tags", systemImage: "tag")
                            }
                            NavigationLink {
                                LogbookLedgerView(nav: nav)
                            } label: {
                                Label("Logbook", systemImage: "checkmark.circle")
                            }
                        }

                        Section("Smart Filters") {
                            ForEach(filters) { filter in
                                NavigationLink {
                                    SmartFilterLedgerView(filter: filter, nav: nav)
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

            VStack(alignment: .trailing, spacing: 10) {
                UndoToastBar(nav: nav, palette: palette)

                Button {
                    if activeTab == 0 || activeTab == 1 || activeTab == 2 {
                        nav.triggerNewTask()
                    } else {
                        nav.openQuickAdd()
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 56, height: 56)
                        .background(Circle().fill(palette.cobalt))
                        .shadow(color: palette.cobalt.opacity(0.32), radius: 10, y: 4)
                }
                .accessibilityLabel("Quick Capture Task")
                .padding(.trailing, 20)
                .padding(.bottom, 58)
            }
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
}

struct iOSProjectsListView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \ProjectItem.sortOrder) private var projects: [ProjectItem]
    @Bindable var nav: CivicNavigationState

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    var body: some View {
        List {
            ForEach(projects.filter { !$0.isArchived }) { project in
                NavigationLink {
                    ProjectLedgerView(project: project, nav: nav)
                } label: {
                    HStack(spacing: 10) {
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
                        Text("\(project.openTaskCount)")
                            .font(CivicTypography.ledgerMeta)
                            .foregroundStyle(palette.inkTertiary)
                    }
                }
            }
        }
        .navigationTitle("Projects")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    nav.isNewProjectSheetPresented = true
                } label: {
                    Image(systemName: "folder.badge.plus")
                }
                .accessibilityLabel("New Project")
            }
        }
    }
}
