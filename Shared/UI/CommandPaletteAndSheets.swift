import SwiftData
import SwiftUI
import TaskCore

public struct CommandPaletteView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \ProjectItem.sortOrder) private var projects: [ProjectItem]
    @Query(sort: \TaskItem.sortOrder) private var tasks: [TaskItem]
    @Bindable public var nav: CivicNavigationState

    @State private var query: String = ""
    @FocusState private var isFocused: Bool

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matchingProjects = projects.filter { !$0.isArchived && (q.isEmpty || $0.title.localizedCaseInsensitiveContains(q)) }
        let matchingTasks = tasks.filter { !$0.status.isClosed && (q.isEmpty || $0.title.localizedCaseInsensitiveContains(q)) }.prefix(8)

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(palette.cobalt)
                TextField("Jump to view, project, task, or command...", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .medium))
                    .focused($isFocused)
                Button("Esc") { dismiss() }
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.inkTertiary)
                    .buttonStyle(.plain)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 8).fill(palette.surface))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text("VIEWS & ACTIONS")
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.inkTertiary)

                    paletteRow("Today", icon: "star.fill", shortcut: "⌘1") {
                        nav.selectedDestination = .today
                        dismiss()
                    }
                    paletteRow("Inbox", icon: "tray", shortcut: "⌘2") {
                        nav.selectedDestination = .inbox
                        dismiss()
                    }
                    paletteRow("Upcoming", icon: "calendar", shortcut: "⌘3") {
                        nav.selectedDestination = .upcoming
                        dismiss()
                    }
                    paletteRow("Logbook", icon: "checkmark.circle", shortcut: "⌘4") {
                        nav.selectedDestination = .logbook
                        dismiss()
                    }
                    paletteRow("New Task (Quick Capture)", icon: "plus.circle", shortcut: "⌘N") {
                        dismiss()
                        nav.openQuickAdd()
                    }
                    paletteRow("New Project", icon: "folder.badge.plus", shortcut: nil) {
                        dismiss()
                        nav.isNewProjectSheetPresented = true
                    }
                    paletteRow("Public-Good Templates", icon: "sparkles", shortcut: nil) {
                        nav.selectedDestination = .templates
                        dismiss()
                    }
                    paletteRow("Open Data Export / Import", icon: "arrow.up.arrow.down.circle", shortcut: nil) {
                        nav.selectedDestination = .portability
                        dismiss()
                    }

                    if !matchingProjects.isEmpty {
                        Text("PROJECTS")
                            .font(CivicTypography.microBadge)
                            .foregroundStyle(palette.inkTertiary)
                            .padding(.top, 8)
                        ForEach(matchingProjects.prefix(6)) { proj in
                            paletteRow(proj.title, icon: proj.iconName, shortcut: nil) {
                                nav.selectedDestination = .project(proj.id)
                                dismiss()
                            }
                        }
                    }

                    if !matchingTasks.isEmpty {
                        Text("OPEN TASKS")
                            .font(CivicTypography.microBadge)
                            .foregroundStyle(palette.inkTertiary)
                            .padding(.top, 8)
                        ForEach(Array(matchingTasks)) { task in
                            paletteRow(task.title, icon: "circle", shortcut: task.project?.title) {
                                nav.selectedTaskID = task.id
                                nav.isInspectorVisible = true
                                if let pid = task.project?.id {
                                    nav.selectedDestination = .project(pid)
                                }
                                dismiss()
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: 340)
        }
        .padding(16)
        .background(palette.canvas)
        .onAppear { isFocused = true }
    }

    private func paletteRow(_ title: String, icon: String, shortcut: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                    .foregroundStyle(palette.cobalt)
                    .frame(width: 20)
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(palette.inkPrimary)
                    .lineLimit(1)
                Spacer()
                if let shortcut {
                    Text(shortcut)
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.inkTertiary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 6).fill(palette.surface))
        }
        .buttonStyle(.plain)
    }
}

public struct NewProjectSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @Bindable public var nav: CivicNavigationState

    @State private var title: String = ""
    @State private var areaName: String = "Personal"
    @State private var notes: String = ""
    @State private var iconName: String = "folder"
    @State private var colorHex: String = "#1D5B9B"
    @State private var isPublicGood: Bool = false

    private let iconOptions = ["folder", "doc.text", "hands.sparkles", "shippingbox", "book", "person.3", "leaf", "sparkles"]
    private let colorOptions = ["#1D5B9B", "#1F7A4C", "#B83227", "#9A6300", "#59554E"]

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("New Project")
                .font(CivicTypography.screenTitle)
                .foregroundStyle(palette.inkPrimary)

            TextField("Project title", text: $title)
                .textFieldStyle(.roundedBorder)

            TextField("Area (e.g. Personal, Public Good, Open Source)", text: $areaName)
                .textFieldStyle(.roundedBorder)

            TextField("Short description (optional)", text: $notes)
                .textFieldStyle(.roundedBorder)

            Toggle("Public-Good Project (Free Shared Workspace)", isOn: $isPublicGood)
                .tint(palette.emerald)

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
                        isPublicGood: isPublicGood
                    )
                    nav.selectedDestination = .project(proj.id)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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

            TextField("Filter name (e.g. Grant Deadlines)", text: $name)
                .textFieldStyle(.roundedBorder)

            TextField("Required tag (optional, e.g. funding)", text: $requiredTag)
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
