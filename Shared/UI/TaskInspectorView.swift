import SwiftData
import SwiftUI
import TaskCore
import UniformTypeIdentifiers

public struct TaskInspectorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    @Bindable public var task: TaskItem
    @Query(sort: \ProjectItem.sortOrder) private var projects: [ProjectItem]

    @State private var newSubtaskTitle: String = ""
    @State private var newTagName: String = ""
    @State private var hasStartDate: Bool = false
    @State private var startDateDraft: Date = Date()
    @State private var hasDeadline: Bool = false
    @State private var deadlineDraft: Date = Date()
    @State private var recurrenceEnabled: Bool = false
    @State private var recurrenceMode: RecurrenceMode = .calendar
    @State private var recurrenceUnit: RecurrenceUnit = .week
    @State private var recurrenceInterval: Int = 1
    @State private var calendarStatus: String?
    @State private var isAttachmentImporterPresented: Bool = false
    @State private var previewNotesMarkdown: Bool = false

    public let onDelete: (() -> Void)?

    public init(task: TaskItem, onDelete: (() -> Void)? = nil) {
        self.task = task
        self.onDelete = onDelete
    }

    private var palette: CivicPalette {
        CivicPalette.current(for: colorScheme)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                headerBlock
                Divider().overlay(palette.hairline)
                notesBlock
                Divider().overlay(palette.hairline)
                scheduleBlock
                Divider().overlay(palette.hairline)
                organizationBlock
                Divider().overlay(palette.hairline)
                recurrenceBlock
                Divider().overlay(palette.hairline)
                subtasksBlock
                Divider().overlay(palette.hairline)
                attachmentsBlock
                Divider().overlay(palette.hairline)
                tagsBlock
                Divider().overlay(palette.hairline)
                actionsBlock
            }
            .padding(18)
        }
        .background(palette.surface)
        .onAppear(perform: syncFromModel)
        .onChange(of: task.id) { _, _ in
            syncFromModel()
        }
        .fileImporter(
            isPresented: $isAttachmentImporterPresented,
            allowedContentTypes: [.item]
        ) { result in
            if case .success(let url) = result {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    let typeID = (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType?.identifier) ?? "public.data"
                    WorkspaceService(modelContext: modelContext).addAttachment(
                        to: task,
                        fileName: url.lastPathComponent,
                        contentType: typeID,
                        data: data
                    )
                }
            }
        }
    }

    private var headerBlock: some View {
        HStack(alignment: .top, spacing: 10) {
            CivicCheckbox(
                isCompleted: task.status == .completed,
                strokeColor: task.isUrgentAlarm ? palette.crimson : palette.cobalt,
                emerald: palette.emerald,
                size: 22
            ) {
                WorkspaceService(modelContext: modelContext).toggleCompletion(task)
            }

            TextField("Task title", text: $task.title, axis: .vertical)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(palette.inkPrimary)
                .textFieldStyle(.plain)
                .onChange(of: task.title) { _, _ in
                    touchAndSave()
                }
        }
    }

    private var detectedURLs: [URL] {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
        let ns = task.notes as NSString
        return detector.matches(in: task.notes, options: [], range: NSRange(location: 0, length: ns.length))
            .compactMap(\.url)
    }

    private var notesBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("NOTES")
                    .font(CivicTypography.sectionHeader)
                    .foregroundStyle(palette.inkTertiary)
                Spacer()
                if !task.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button(previewNotesMarkdown ? "Edit" : "Preview") {
                        previewNotesMarkdown.toggle()
                    }
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.cobalt)
                    .buttonStyle(.plain)
                }
            }

            if previewNotesMarkdown {
                let attributed = (try? AttributedString(markdown: task.notes, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(task.notes)
                Text(attributed)
                    .font(CivicTypography.noteBody)
                    .foregroundStyle(palette.inkPrimary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(palette.canvas)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(palette.hairline, lineWidth: 1)
                    )
            } else {
                TextEditor(text: $task.notes)
                    .font(CivicTypography.noteBody)
                    .foregroundStyle(palette.inkPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 84, maxHeight: 180)
                    .padding(8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(palette.canvas)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(palette.hairline, lineWidth: 1)
                    )
                    .onChange(of: task.notes) { _, _ in
                        touchAndSave()
                    }
            }

            if !detectedURLs.isEmpty {
                FlowMetaRow(spacing: 6) {
                    ForEach(detectedURLs.prefix(3), id: \.absoluteString) { url in
                        Link(destination: url) {
                            CivicPill(
                                url.host ?? url.absoluteString,
                                foreground: palette.cobalt,
                                background: palette.cobaltSoft,
                                systemImage: "link"
                            )
                        }
                    }
                }
            }
        }
    }

    private var attachmentsBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("ATTACHMENTS (\((task.attachments ?? []).count))")
                    .font(CivicTypography.sectionHeader)
                    .foregroundStyle(palette.inkTertiary)
                Spacer()
                Button {
                    isAttachmentImporterPresented = true
                } label: {
                    Label("Attach File", systemImage: "paperclip")
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.cobalt)
                }
                .buttonStyle(.plain)
            }

            if !task.sortedAttachments.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(task.sortedAttachments) { att in
                        HStack(spacing: 8) {
                            Image(systemName: "doc")
                                .font(.system(size: 12))
                                .foregroundStyle(palette.cobalt)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(att.fileName)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(palette.inkPrimary)
                                    .lineLimit(1)
                                Text(ByteCountFormatter.string(fromByteCount: Int64(att.byteCount), countStyle: .file))
                                    .font(CivicTypography.microBadge)
                                    .foregroundStyle(palette.inkTertiary)
                            }
                            Spacer()
                            #if os(macOS)
                            Button {
                                openAttachmentOnMac(att)
                            } label: {
                                Image(systemName: "arrow.up.forward.square")
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.inkSecondary)
                            }
                            .buttonStyle(.plain)
                            .help("Open attachment")
                            #endif
                            Button {
                                WorkspaceService(modelContext: modelContext).deleteAttachment(att)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10))
                                    .foregroundStyle(palette.inkTertiary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove attachment \(att.fileName)")
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 7).fill(palette.canvas))
                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(palette.hairline, lineWidth: 1))
                    }
                }
            }
        }
    }

    #if os(macOS)
    private func openAttachmentOnMac(_ att: AttachmentItem) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("CivicTaskAttachments", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let targetURL = dir.appendingPathComponent("\(att.id.uuidString)-\(att.fileName)")
        try? att.data.write(to: targetURL)
        NSWorkspace.shared.open(targetURL)
    }
    #endif

    private var scheduleBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SCHEDULE & DEADLINE")
                .font(CivicTypography.sectionHeader)
                .foregroundStyle(palette.inkTertiary)

            FlowMetaRow(spacing: 6) {
                ForEach(QuickSchedulePreset.allCases) { preset in
                    Button(preset.label) {
                        WorkspaceService(modelContext: modelContext).reschedule(task, to: preset)
                        syncFromModel()
                    }
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.inkSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(palette.surfaceSubtle))
                    .buttonStyle(.plain)
                }
            }

            Toggle("Start Date", isOn: $hasStartDate)
                .font(.system(size: 13))
                .onChange(of: hasStartDate) { _, on in
                    task.startDate = on ? startDateDraft : nil
                    if on && task.status == .inbox { task.status = .active }
                    touchAndSave()
                    rescheduleAlertIfNeeded()
                }

            if hasStartDate {
                DatePicker("Starts", selection: $startDateDraft, displayedComponents: [.date, .hourAndMinute])
                    .font(.system(size: 13))
                    .onChange(of: startDateDraft) { _, newVal in
                        task.startDate = newVal
                        touchAndSave()
                        rescheduleAlertIfNeeded()
                    }

                Toggle("This Evening", isOn: $task.isEvening)
                    .font(.system(size: 13))
                    .tint(palette.amber)
                    .onChange(of: task.isEvening) { _, _ in touchAndSave() }
            }

            Toggle("Hard Deadline", isOn: $hasDeadline)
                .font(.system(size: 13))
                .tint(palette.crimson)
                .onChange(of: hasDeadline) { _, on in
                    task.deadline = on ? deadlineDraft : nil
                    touchAndSave()
                    rescheduleAlertIfNeeded()
                }

            if hasDeadline {
                DatePicker("Deadline", selection: $deadlineDraft, displayedComponents: [.date, .hourAndMinute])
                    .font(.system(size: 13))
                    .onChange(of: deadlineDraft) { _, newVal in
                        task.deadline = newVal
                        touchAndSave()
                        rescheduleAlertIfNeeded()
                    }
            }

            Toggle(isOn: $task.isUrgentAlarm) {
                Label("Urgent Alarm (AlarmKit / Time-Sensitive)", systemImage: "bell.badge")
                    .font(.system(size: 13))
                    .foregroundStyle(task.isUrgentAlarm ? palette.crimson : palette.inkPrimary)
            }
            .tint(palette.crimson)
            .onChange(of: task.isUrgentAlarm) { _, _ in
                touchAndSave()
                rescheduleAlertIfNeeded()
            }
        }
    }

    private var organizationBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("PROJECT & PRIORITY")
                .font(CivicTypography.sectionHeader)
                .foregroundStyle(palette.inkTertiary)

            Picker("Priority", selection: Binding(
                get: { task.priority },
                set: {
                    task.priority = $0
                    touchAndSave()
                }
            )) {
                ForEach(TaskPriority.allCases, id: \.self) { prio in
                    Text(prio.label).tag(prio)
                }
            }
            .pickerStyle(.segmented)

            Picker("Project", selection: Binding<UUID?>(
                get: { task.project?.id },
                set: { newID in
                    task.project = newID.flatMap { id in projects.first(where: { $0.id == id }) }
                    task.heading = nil
                    if task.project != nil && task.status == .inbox {
                        task.status = .active
                    }
                    touchAndSave()
                }
            )) {
                Text("Inbox (No Project)").tag(Optional<UUID>.none)
                ForEach(projects.filter { !$0.isArchived }) { proj in
                    Text(proj.title).tag(Optional(proj.id))
                }
            }

            if let project = task.project, !project.sortedHeadings.isEmpty {
                Picker("Section", selection: Binding<UUID?>(
                    get: { task.heading?.id },
                    set: { newID in
                        task.heading = newID.flatMap { id in project.sortedHeadings.first(where: { $0.id == id }) }
                        touchAndSave()
                    }
                )) {
                    Text("Unsectioned").tag(Optional<UUID>.none)
                    ForEach(project.sortedHeadings) { heading in
                        Text(heading.title).tag(Optional(heading.id))
                    }
                }
            }
        }
    }

    private var recurrenceBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Repeat Task", isOn: $recurrenceEnabled)
                .font(.system(size: 13, weight: .medium))
                .onChange(of: recurrenceEnabled) { _, on in
                    applyRecurrence(enabled: on)
                }

            if recurrenceEnabled {
                Picker("Schedule Mode", selection: $recurrenceMode) {
                    Text("Fixed Calendar").tag(RecurrenceMode.calendar)
                    Text("After Completion").tag(RecurrenceMode.afterCompletion)
                }
                .pickerStyle(.segmented)
                .onChange(of: recurrenceMode) { _, _ in applyRecurrence(enabled: true) }

                HStack {
                    Stepper("Every \(recurrenceInterval)", value: $recurrenceInterval, in: 1...365)
                        .font(.system(size: 13))
                        .onChange(of: recurrenceInterval) { _, _ in applyRecurrence(enabled: true) }

                    Picker("Unit", selection: $recurrenceUnit) {
                        Text("Days").tag(RecurrenceUnit.day)
                        Text("Weekdays").tag(RecurrenceUnit.weekday)
                        Text("Weeks").tag(RecurrenceUnit.week)
                        Text("Months").tag(RecurrenceUnit.month)
                        Text("Years").tag(RecurrenceUnit.year)
                    }
                    .labelsHidden()
                    .onChange(of: recurrenceUnit) { _, _ in applyRecurrence(enabled: true) }
                }

                if let summary = task.recurrence?.humanSummary {
                    Text(summary)
                        .font(CivicTypography.ledgerMeta)
                        .foregroundStyle(palette.cobalt)
                }
            }
        }
    }

    private var subtasksBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("CHECKLIST (\(task.completedSubtaskCount)/\((task.subtasks ?? []).count))")
                .font(CivicTypography.sectionHeader)
                .foregroundStyle(palette.inkTertiary)

            ForEach(task.sortedSubtasks) { sub in
                HStack(spacing: 8) {
                    CivicCheckbox(
                        isCompleted: sub.isCompleted,
                        strokeColor: palette.inkTertiary,
                        emerald: palette.emerald,
                        size: 16
                    ) {
                        sub.isCompleted.toggle()
                        sub.completedAt = sub.isCompleted ? Date() : nil
                        touchAndSave()
                    }
                    Text(sub.title)
                        .font(.system(size: 13))
                        .strikethrough(sub.isCompleted, color: palette.inkTertiary)
                        .foregroundStyle(sub.isCompleted ? palette.inkTertiary : palette.inkPrimary)
                    Spacer()
                    Button {
                        modelContext.delete(sub)
                        touchAndSave()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10))
                            .foregroundStyle(palette.inkTertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Delete subtask \(sub.title)")
                }
            }

            HStack {
                TextField("Add checklist step...", text: $newSubtaskTitle)
                    .font(.system(size: 13))
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(addSubtask)
                Button("Add", action: addSubtask)
                    .disabled(newSubtaskTitle.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private var tagsBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("TAGS")
                .font(CivicTypography.sectionHeader)
                .foregroundStyle(palette.inkTertiary)

            FlowMetaRow(spacing: 6) {
                ForEach(task.tags ?? [], id: \.id) { tag in
                    Button {
                        task.tags?.removeAll { $0.id == tag.id }
                        touchAndSave()
                    } label: {
                        CivicPill(
                            "@\(tag.name)",
                            foreground: palette.inkSecondary,
                            background: palette.surfaceSubtle,
                            systemImage: "xmark"
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack {
                TextField("Add tag (e.g. funding)", text: $newTagName)
                    .font(.system(size: 13))
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(addTag)
                Button("Add", action: addTag)
                    .disabled(newTagName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private var actionsBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Button {
                    FocusTimerStore.shared.start(
                        taskID: task.id,
                        taskTitle: task.title,
                        projectTitle: task.project?.title ?? "",
                        minutes: task.estimatedMinutes ?? CivicSettings.shared.defaultFocusMinutes
                    )
                } label: {
                    Label("Start Focus", systemImage: "timer")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(palette.cobalt))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button {
                    Task {
                        let start = task.startDate ?? Date().addingTimeInterval(300)
                        let ok = await EventKitBridge.shared.createTimeBlock(
                            title: task.title,
                            startDate: start,
                            durationMinutes: task.estimatedMinutes ?? 30
                        )
                        calendarStatus = ok ? "Time-blocked on Apple Calendar." : EventKitBridge.shared.lastStatusMessage
                    }
                } label: {
                    Label("Time-Block", systemImage: "calendar.badge.plus")
                        .font(.system(size: 13, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(palette.surfaceSubtle))
                        .foregroundStyle(palette.inkPrimary)
                }
                .buttonStyle(.plain)
            }

            if let calendarStatus, !calendarStatus.isEmpty {
                Text(calendarStatus)
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.emerald)
            }

            Button(role: .destructive) {
                WorkspaceService(modelContext: modelContext).deleteTask(task)
                onDelete?()
            } label: {
                Label("Delete Task", systemImage: "trash")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.crimson)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }

    private func syncFromModel() {
        hasStartDate = task.startDate != nil
        startDateDraft = task.startDate ?? Date()
        hasDeadline = task.deadline != nil
        deadlineDraft = task.deadline ?? Date()
        if let rule = task.recurrence {
            recurrenceEnabled = true
            recurrenceMode = rule.mode
            recurrenceUnit = rule.unit
            recurrenceInterval = rule.interval
        } else {
            recurrenceEnabled = false
        }
    }

    private func applyRecurrence(enabled: Bool) {
        if enabled {
            task.recurrence = RecurrenceRule(mode: recurrenceMode, unit: recurrenceUnit, interval: recurrenceInterval)
        } else {
            task.recurrence = nil
        }
        touchAndSave()
    }

    private func addSubtask() {
        let trimmed = newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        WorkspaceService(modelContext: modelContext).addSubtask(to: task, title: trimmed)
        newSubtaskTitle = ""
    }

    private func addTag() {
        let cleaned = newTagName.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "@", with: "")
        guard !cleaned.isEmpty else { return }
        let service = WorkspaceService(modelContext: modelContext)
        let tag = service.findOrCreateTag(named: cleaned)
        var current = task.tags ?? []
        if !current.contains(where: { $0.id == tag.id }) {
            current.append(tag)
            task.tags = current
            touchAndSave()
        }
        newTagName = ""
    }

    private func rescheduleAlertIfNeeded() {
        if let alertDate = task.deadline ?? task.startDate, alertDate > Date() {
            let id = task.id
            let title = task.title
            let projectTitle = task.project?.title
            let urgent = task.isUrgentAlarm
            Task {
                await NotificationAndAlarmBridge.shared.scheduleAlert(
                    taskID: id,
                    title: title,
                    projectTitle: projectTitle,
                    fireDate: alertDate,
                    isUrgentAlarm: urgent
                )
            }
        } else {
            NotificationAndAlarmBridge.shared.cancelAlert(taskID: task.id)
        }
    }

    private func touchAndSave() {
        task.updatedAt = Date()
        WorkspaceService(modelContext: modelContext).saveAndNotify()
    }
}
