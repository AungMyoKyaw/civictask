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
            PaletteEntry(id: "v-logbook", section: "Views & Actions", title: "Logbook", icon: "checkmark.circle", shortcut: "⌘4") {
                nav.selectedDestination = .logbook; dismiss()
            },
            PaletteEntry(id: "a-newtask", section: "Views & Actions", title: "New Task (Quick Capture)", icon: "plus.circle", shortcut: "⌘N") {
                dismiss(); nav.openQuickAdd()
            },
            PaletteEntry(id: "a-newproj", section: "Views & Actions", title: "New Project", icon: "folder.badge.plus", shortcut: "⇧⌘N") {
                dismiss(); nav.isNewProjectSheetPresented = true
            },
            PaletteEntry(id: "v-templates", section: "Views & Actions", title: "Public-Good Templates", icon: "sparkles", shortcut: nil) {
                nav.selectedDestination = .templates; dismiss()
            },
            PaletteEntry(id: "v-portability", section: "Views & Actions", title: "Open Data Export / Import", icon: "arrow.up.arrow.down.circle", shortcut: nil) {
                nav.selectedDestination = .portability; dismiss()
            },
            PaletteEntry(id: "v-settings", section: "Views & Actions", title: "Settings & Sync", icon: "gearshape", shortcut: nil) {
                nav.selectedDestination = .settings; dismiss()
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
                nav.selectedTaskID = task.id
                nav.isInspectorVisible = true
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
