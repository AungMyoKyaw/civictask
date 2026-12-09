import SwiftData
import SwiftUI
import TaskCore

private struct PaletteEntry: Identifiable {
    let id: String
    let section: String
    let title: String
    let icon: String
    let shortcut: String?
    let action: () -> Void
}

public struct CommandPaletteView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \ProjectItem.sortOrder) private var projects: [ProjectItem]
    @Query(sort: \TaskItem.sortOrder) private var tasks: [TaskItem]
    @Bindable public var nav: CivicNavigationState

    @State private var query: String = ""
    @State private var highlightedIndex: Int = 0
    @FocusState private var isFocused: Bool

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    private var entries: [PaletteEntry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var list: [PaletteEntry] = [
            PaletteEntry(id: "v-today", section: "Views & Actions", title: "Today", icon: "star.fill", shortcut: "⌘1") {
                nav.selectedDestination = .today; dismiss()
            },
            PaletteEntry(id: "v-inbox", section: "Views & Actions", title: "Inbox", icon: "tray", shortcut: "⌘2") {
                nav.selectedDestination = .inbox; dismiss()
            },
            PaletteEntry(id: "v-upcoming", section: "Views & Actions", title: "Upcoming", icon: "calendar", shortcut: "⌘3") {
                nav.selectedDestination = .upcoming; dismiss()
            },
            PaletteEntry(id: "v-anytime", section: "Views & Actions", title: "Anytime", icon: "square.stack.3d.up", shortcut: "⌘4") {
                nav.selectedDestination = .anytime; dismiss()
            },
            PaletteEntry(id: "v-someday", section: "Views & Actions", title: "Someday", icon: "archivebox", shortcut: "⌘5") {
                nav.selectedDestination = .someday; dismiss()
            },
            PaletteEntry(id: "v-logbook", section: "Views & Actions", title: "Logbook", icon: "checkmark.circle", shortcut: "⌘6") {
                nav.selectedDestination = .logbook; dismiss()
            },
            PaletteEntry(id: "v-tags", section: "Views & Actions", title: "Tags", icon: "tag", shortcut: "⌘7") {
                nav.selectedDestination = .tags; dismiss()
            },
            PaletteEntry(id: "a-newtask", section: "Views & Actions", title: "New Task (Quick Capture)", icon: "plus.circle", shortcut: "⌘N") {
                dismiss(); nav.openQuickAdd()
            },
            PaletteEntry(id: "a-newproj", section: "Views & Actions", title: "New Project / From Template", icon: "folder.badge.plus", shortcut: "⇧⌘N") {
                dismiss(); nav.isNewProjectSheetPresented = true
            },
            PaletteEntry(id: "a-timeline", section: "Views & Actions", title: "Toggle Day Timeline", icon: "calendar.day.timeline.left", shortcut: "⇧⌘T") {
                nav.selectedDestination = .today
                nav.showDayTimeline.toggle()
                dismiss()
            },
            PaletteEntry(id: "a-portability", section: "Views & Actions", title: "Export / Import Data (JSON & Markdown)", icon: "arrow.up.arrow.down.circle", shortcut: "⇧⌘E") {
                dismiss(); nav.isPortabilitySheetPresented = true
            },
        ]

        if !q.isEmpty {
            list = list.filter { $0.title.localizedCaseInsensitiveContains(q) }
        }

        let matchingProjects = projects.filter { !$0.isArchived && (q.isEmpty || $0.title.localizedCaseInsensitiveContains(q)) }
        for proj in matchingProjects.prefix(6) {
            list.append(PaletteEntry(id: "p-\(proj.id.uuidString)", section: "Projects", title: proj.title, icon: proj.iconName, shortcut: proj.areaName) {
                nav.selectedDestination = .project(proj.id)
                dismiss()
            })
        }

        let matchingTasks = tasks.filter { !$0.status.isClosed && (q.isEmpty || $0.title.localizedCaseInsensitiveContains(q)) }
        for task in matchingTasks.prefix(8) {
            list.append(PaletteEntry(id: "t-\(task.id.uuidString)", section: "Open Tasks", title: task.title, icon: "circle", shortcut: task.project?.title) {
                nav.selectTask(task.id, extending: false, openInspector: true)
                if let pid = task.project?.id {
                    nav.selectedDestination = .project(pid)
                }
                dismiss()
            })
        }
        return list
    }

    public var body: some View {
        let currentEntries = entries

        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(palette.cobalt)
                TextField("Jump to view, project, task, or command...", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .medium))
                    .focused($isFocused)
                    .onSubmit { executeHighlighted(in: currentEntries) }
                    .onChange(of: query) { _, _ in highlightedIndex = 0 }
                Text("↑↓ · ↩")
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.inkTertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(palette.surface)

            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if currentEntries.isEmpty {
                            Text("No matching commands, projects, or tasks.")
                                .font(.system(size: 13))
                                .foregroundStyle(palette.inkSecondary)
                                .padding(20)
                        } else {
                            ForEach(Array(currentEntries.enumerated()), id: \.element.id) { idx, entry in
                                if idx == 0 || currentEntries[idx - 1].section != entry.section {
                                    Text(entry.section.uppercased())
                                        .font(CivicTypography.microBadge)
                                        .tracking(0.6)
                                        .foregroundStyle(palette.inkTertiary)
                                        .padding(.horizontal, 16)
                                        .padding(.top, idx == 0 ? 10 : 14)
                                        .padding(.bottom, 4)
                                }

                                let isHighlighted = idx == min(highlightedIndex, max(0, currentEntries.count - 1))
                                Button(action: entry.action) {
                                    HStack(spacing: 10) {
                                        Image(systemName: entry.icon)
                                            .font(.system(size: 13))
                                            .foregroundStyle(isHighlighted ? palette.cobalt : palette.inkSecondary)
                                            .frame(width: 20)
                                        Text(entry.title)
                                            .font(.system(size: 13.5, weight: isHighlighted ? .semibold : .regular))
                                            .foregroundStyle(palette.inkPrimary)
                                            .lineLimit(1)
                                        Spacer()
                                        if let shortcut = entry.shortcut, !shortcut.isEmpty {
                                            Text(shortcut)
                                                .font(CivicTypography.microBadge)
                                                .foregroundStyle(isHighlighted ? palette.cobalt : palette.inkTertiary)
                                        }
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(isHighlighted ? palette.cobaltSoft : .clear)
                                    )
                                    .padding(.horizontal, 8)
                                }
                                .buttonStyle(.plain)
                                .id(entry.id)
                                .onHover { hovering in
                                    if hovering { highlightedIndex = idx }
                                }
                            }
                        }
                    }
                    .padding(.bottom, 10)
                }
                .onChange(of: highlightedIndex) { _, newIdx in
                    if currentEntries.indices.contains(newIdx) {
                        proxy.scrollTo(currentEntries[newIdx].id, anchor: .center)
                    }
                }
            }
        }
        .background(palette.canvas)
        .onAppear { isFocused = true }
        .onKeyPress(.downArrow) {
            guard !currentEntries.isEmpty else { return .ignored }
            highlightedIndex = (highlightedIndex + 1) % currentEntries.count
            return .handled
        }
        .onKeyPress(.upArrow) {
            guard !currentEntries.isEmpty else { return .ignored }
            highlightedIndex = (highlightedIndex - 1 + currentEntries.count) % currentEntries.count
            return .handled
        }
        .onKeyPress(.return) {
            executeHighlighted(in: currentEntries)
            return .handled
        }
        .onKeyPress(.escape) {
            dismiss()
            return .handled
        }
    }

    private func executeHighlighted(in list: [PaletteEntry]) {
        guard !list.isEmpty else { return }
        let safeIdx = min(max(0, highlightedIndex), list.count - 1)
        list[safeIdx].action()
    }
}

public struct NewProjectSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @Bindable public var nav: CivicNavigationState

    @State private var mode: Int = 0 // 0 = Blank Project, 1 = From Template
    @State private var showCommunityTemplates: Bool = false
    @State private var title: String = ""
    @State private var areaName: String = "Personal"
    @State private var notes: String = ""
    @State private var iconName: String = "folder"
    @State private var colorHex: String = "#1D5B9B"

    private let iconOptions = ["folder", "briefcase", "house", "rocket", "book", "shippingbox", "checklist", "sparkles"]
    private let colorOptions = ["#1D5B9B", "#1F7A4C", "#B83227", "#9A6300", "#59554E"]

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("New Project")
                    .font(CivicTypography.screenTitle)
                    .foregroundStyle(palette.inkPrimary)
                Spacer()
                Picker("Mode", selection: $mode) {
                    Text("Blank").tag(0)
                    Text("Template").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(width: 170)
            }

            if mode == 0 {
                TextField("Project title", text: $title)
                    .textFieldStyle(.roundedBorder)

                TextField("Area (e.g. Work, Life, Side Projects)", text: $areaName)
                    .textFieldStyle(.roundedBorder)

                TextField("Short description (optional)", text: $notes)
                    .textFieldStyle(.roundedBorder)

                HStack(spacing: 8) {
                    ForEach(iconOptions, id: \.self) { sym in
                        Button {
                            iconName = sym
                        } label: {
                            Image(systemName: sym)
                                .font(.system(size: 14))
                                .frame(width: 30, height: 30)
                                .background(RoundedRectangle(cornerRadius: 6).fill(iconName == sym ? palette.cobaltSoft : palette.surfaceSubtle))
                                .foregroundStyle(iconName == sym ? palette.cobalt : palette.inkSecondary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 10) {
                    ForEach(colorOptions, id: \.self) { hex in
                        Button {
                            colorHex = hex
                        } label: {
                            Circle()
                                .fill(Color(hexString: hex))
                                .frame(width: 22, height: 22)
                                .overlay(
                                    Circle()
                                        .strokeBorder(.white, lineWidth: colorHex == hex ? 2.5 : 0)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack {
                    Spacer()
                    Button("Cancel") { dismiss() }
                    Button("Create Project") {
                        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        let proj = WorkspaceService(modelContext: modelContext).createProject(
                            title: trimmed,
                            notes: notes,
                            areaName: areaName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : areaName,
                            iconName: iconName,
                            colorHex: colorHex,
                            isPublicGood: false
                        )
                        nav.selectedDestination = .project(proj.id)
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(ProductivityTemplates.personal) { tpl in
                            templateRow(tpl)
                        }

                        DisclosureGroup("Community & Open-Source Templates", isExpanded: $showCommunityTemplates) {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(ProductivityTemplates.community) { tpl in
                                    templateRow(tpl)
                                }
                            }
                            .padding(.top, 6)
                        }
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.top, 4)
                    }
                }
                .frame(maxHeight: 300)

                HStack {
                    Spacer()
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .padding(20)
        .background(palette.canvas)
    }

    private func templateRow(_ tpl: PublicGoodTemplate) -> some View {
        HStack(spacing: 10) {
            Image(systemName: tpl.iconName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color(hexString: tpl.colorHex))
                .frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 7).fill(palette.surfaceSubtle))

            VStack(alignment: .leading, spacing: 2) {
                Text(tpl.title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(palette.inkPrimary)
                Text(tpl.summary)
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.inkSecondary)
                    .lineLimit(2)
            }

            Spacer()

            Button("Use") {
                let project = WorkspaceService(modelContext: modelContext).instantiateTemplate(tpl)
                nav.selectedDestination = .project(project.id)
                nav.showToast("Created \(project.title)")
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 9).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(palette.hairline, lineWidth: 1))
    }
}

public struct QuickScheduleSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @Query private var allTasks: [TaskItem]
    @Bindable public var nav: CivicNavigationState
    @State private var customDate: Date = Date()

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    private var targetTasks: [TaskItem] {
        let ids = nav.effectiveSelectedTaskIDs
        return allTasks.filter { ids.contains($0.id) }
    }

    public var body: some View {
        let service = WorkspaceService(modelContext: modelContext)
        VStack(alignment: .leading, spacing: 14) {
            Text(targetTasks.count > 1 ? "Schedule \(targetTasks.count) Tasks" : "When")
                .font(CivicTypography.screenTitle)
                .foregroundStyle(palette.inkPrimary)

            FlowMetaRow(spacing: 8) {
                ForEach(QuickSchedulePreset.allCases) { preset in
                    Button(preset.label) {
                        service.batchReschedule(targetTasks, to: preset)
                        nav.showToast("Scheduled \(targetTasks.count) task(s): \(preset.label)")
                        dismiss()
                    }
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(palette.surfaceSubtle))
                    .foregroundStyle(palette.inkPrimary)
                    .buttonStyle(.plain)
                }
            }

            Divider().overlay(palette.hairline)

            HStack {
                DatePicker("Pick date", selection: $customDate, displayedComponents: [.date])
                    .font(.system(size: 13))
                Spacer()
                Button("Apply Date") {
                    for task in targetTasks {
                        service.moveTaskToDate(task, date: customDate)
                    }
                    nav.showToast("Scheduled \(targetTasks.count) task(s)")
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .background(palette.canvas)
    }
}

public struct QuickMoveProjectSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @Query private var allTasks: [TaskItem]
    @Query(sort: \ProjectItem.sortOrder) private var projects: [ProjectItem]
    @Bindable public var nav: CivicNavigationState

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    private var targetTasks: [TaskItem] {
        let ids = nav.effectiveSelectedTaskIDs
        return allTasks.filter { ids.contains($0.id) }
    }

    public var body: some View {
        let service = WorkspaceService(modelContext: modelContext)
        VStack(alignment: .leading, spacing: 12) {
            Text(targetTasks.count > 1 ? "Move \(targetTasks.count) Tasks" : "Move to Project")
                .font(CivicTypography.screenTitle)
                .foregroundStyle(palette.inkPrimary)

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Button {
                        service.batchMove(targetTasks, to: nil)
                        nav.showToast("Moved to Inbox")
                        dismiss()
                    } label: {
                        HStack {
                            Image(systemName: "tray").foregroundStyle(palette.inkSecondary)
                            Text("Inbox (No Project)").foregroundStyle(palette.inkPrimary)
                            Spacer()
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 8).fill(palette.surface))
                    }
                    .buttonStyle(.plain)

                    ForEach(projects.filter { !$0.isArchived }) { project in
                        Button {
                            service.batchMove(targetTasks, to: project)
                            nav.showToast("Moved to \(project.title)")
                            dismiss()
                        } label: {
                            HStack(spacing: 10) {
                                ProjectProgressRing(progress: project.completionProgress, tint: Color(hexString: project.colorHex), size: 15)
                                Text(project.title).foregroundStyle(palette.inkPrimary)
                                Spacer()
                                if let area = project.areaName, !area.isEmpty {
                                    Text(area)
                                        .font(CivicTypography.microBadge)
                                        .foregroundStyle(palette.inkTertiary)
                                }
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 8).fill(palette.surface))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 260)

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .background(palette.canvas)
    }
}

public struct NewSmartFilterSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @Bindable public var nav: CivicNavigationState

    @State private var name: String = ""
    @State private var requiredTag: String = ""
    @State private var minPriority: TaskPriority = .none
    @State private var requireDeadline: Bool = false
    @State private var requireUrgentAlarm: Bool = false

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("New Smart Filter")
                .font(CivicTypography.screenTitle)
                .foregroundStyle(palette.inkPrimary)

            TextField("Filter name (e.g. This Week Urgent)", text: $name)
                .textFieldStyle(.roundedBorder)

            TextField("Required tag (optional, e.g. focus)", text: $requiredTag)
                .textFieldStyle(.roundedBorder)

            Picker("Minimum Priority", selection: $minPriority) {
                ForEach(TaskPriority.allCases, id: \.self) { prio in
                    Text(prio.label).tag(prio)
                }
            }
            .pickerStyle(.segmented)

            Toggle("Must have Hard Deadline", isOn: $requireDeadline)
            Toggle("Must have Urgent Alarm", isOn: $requireUrgentAlarm)

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Save Filter") {
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    let cleanedTag = requiredTag.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "@", with: "")
                    let predicate = SmartFilterPredicate(
                        requiredTags: cleanedTag.isEmpty ? nil : [cleanedTag],
                        minPriority: minPriority == .none ? nil : minPriority,
                        requireDeadline: requireDeadline ? true : nil,
                        requireUrgentAlarm: requireUrgentAlarm ? true : nil
                    )
                    let filter = WorkspaceService(modelContext: modelContext).createSmartFilter(name: trimmed, predicate: predicate)
                    nav.selectedDestination = .smartFilter(filter.id)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .background(palette.canvas)
    }
}

public struct UndoToastBar: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable public var nav: CivicNavigationState
    public let palette: CivicPalette

    public init(nav: CivicNavigationState, palette: CivicPalette) {
        self.nav = nav
        self.palette = palette
    }

    public var body: some View {
        if let msg = nav.undoToastMessage, let taskID = nav.undoTaskID {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(palette.emerald)
                Text(msg)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.inkPrimary)
                    .lineLimit(1)
                Spacer()
                Button("Undo") {
                    let all = (try? modelContext.fetch(FetchDescriptor<TaskItem>())) ?? []
                    if let task = all.first(where: { $0.id == taskID }) {
                        WorkspaceService(modelContext: modelContext).toggleCompletion(task)
                    }
                    nav.undoTaskID = nil
                    nav.undoToastMessage = nil
                }
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(palette.cobalt)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 10).fill(palette.surfaceElevated))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(palette.border, lineWidth: 1))
            .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        } else if let toast = nav.statusToast {
            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(palette.cobalt)
                Text(toast)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.inkPrimary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Capsule().fill(palette.surfaceElevated))
            .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
            .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
            .padding(.bottom, 12)
        }
    }
}
