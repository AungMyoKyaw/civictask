import SwiftData
import SwiftUI
import TaskCore

/// Reminders-style inline ledger task composer with live NLP parsing,
/// Notes, Tags, compact Date/Deadline/Project/Priority/Alarm chips,
/// rapid Return-to-continue entry, and trailing (i) Inspector shortcut.
public struct InlineTaskComposerRow: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    @Query(sort: \ProjectItem.sortOrder) private var projects: [ProjectItem]

    @Bindable public var nav: CivicNavigationState
    public let defaultProject: ProjectItem?
    public let defaultStartDate: Date?
    public let placeholder: String
    public let hideIdleTrigger: Bool

    @State private var isComposing: Bool = false
    @State private var rawTitle: String = ""
    @State private var notesText: String = ""
    @State private var tagsText: String = ""
    @State private var ignoredTokenIDs: Set<String> = []

    @State private var selectedDatePreset: InlineDateChoice = .defaultForView
    @State private var customStartDate: Date = Date()
    @State private var showDatePickerPopover: Bool = false
    @State private var explicitDeadline: Date? = nil
    @State private var showDeadlinePickerPopover: Bool = false
    @State private var customDeadlineDate: Date = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
    @State private var selectedProjectID: UUID? = nil
    @State private var selectedPriority: TaskPriority = .none
    @State private var isUrgentAlarm: Bool = false

    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case title
        case notes
        case tags
    }

    private enum InlineDateChoice: Equatable {
        case defaultForView
        case none
        case today
        case tonight
        case tomorrow
        case nextWeek
        case custom(Date)
    }

    private let parser = NaturalLanguageParser()

    public init(
        nav: CivicNavigationState,
        defaultProject: ProjectItem? = nil,
        defaultStartDate: Date? = nil,
        placeholder: String = "New Task",
        hideIdleTrigger: Bool = false
    ) {
        self.nav = nav
        self.defaultProject = defaultProject
        self.defaultStartDate = defaultStartDate
        self.placeholder = placeholder
        self.hideIdleTrigger = hideIdleTrigger
    }

    private var palette: CivicPalette {
        CivicPalette.current(for: colorScheme)
    }

    private var draft: ParsedTaskDraft {
        parser.parse(rawTitle, ignoredTokenIDs: ignoredTokenIDs)
    }

    private var effectivePriority: TaskPriority {
        selectedPriority != .none ? selectedPriority : draft.priority
    }

    private var effectiveUrgent: Bool {
        isUrgentAlarm || draft.isUrgentAlarm
    }

    private var checkboxStrokeColor: Color {
        if effectiveUrgent || effectivePriority == .high { return palette.crimson }
        if effectivePriority == .medium { return palette.amber }
        if effectivePriority == .low { return palette.cobalt }
        return palette.inkTertiary
    }

    private var resolvedStartDateForSubmission: Date? {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        switch selectedDatePreset {
        case .defaultForView:
            return defaultStartDate
        case .none:
            return nil
        case .today, .tonight:
            return todayStart
        case .tomorrow:
            return cal.date(byAdding: .day, value: 1, to: todayStart)
        case .nextWeek:
            return cal.date(byAdding: .day, value: 7, to: todayStart)
        case .custom(let d):
            return d
        }
    }

    private var explicitEveningOverride: Bool? {
        switch selectedDatePreset {
        case .tonight: return true
        case .today, .tomorrow, .nextWeek, .none: return false
        case .defaultForView, .custom: return nil
        }
    }

    private var activeDateChipLabel: String {
        if let parsedDate = draft.startDate {
            return NaturalLanguageParser.shortDateLabel(parsedDate)
        }
        switch selectedDatePreset {
        case .defaultForView:
            if let defaultStartDate {
                return NaturalLanguageParser.shortDateLabel(defaultStartDate)
            }
            return "Add Date"
        case .none:
            return "Add Date"
        case .today:
            return "Today"
        case .tonight:
            return "Tonight"
        case .tomorrow:
            return "Tomorrow"
        case .nextWeek:
            return "Next Week"
        case .custom(let d):
            return NaturalLanguageParser.shortDateLabel(d)
        }
    }

    private var hasExplicitDate: Bool {
        if draft.startDate != nil { return true }
        switch selectedDatePreset {
        case .defaultForView: return defaultStartDate != nil
        case .none: return false
        default: return true
        }
    }

    private var activeProjectName: String? {
        if let parsed = draft.projectName { return parsed }
        let targetID = selectedProjectID ?? defaultProject?.id
        return projects.first(where: { $0.id == targetID })?.title
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isComposing {
                activeComposer
            } else if !hideIdleTrigger {
                idleTriggerRow
            }

            // Reminders-style empty space click target below the list
            if !hideIdleTrigger || isComposing {
                Color.clear
                    .frame(minHeight: isComposing ? 48 : 110)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if isComposing {
                            commitAndDismissIfEmptyOrSave()
                        } else {
                            beginComposing()
                        }
                    }
            }
        }
        .onChange(of: nav.inlineComposerTrigger) { _, _ in
            beginComposing(prefill: nav.inlineComposerPrefill)
            nav.inlineComposerPrefill = ""
        }
    }

    private var idleTriggerRow: some View {
        Button {
            beginComposing()
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .strokeBorder(palette.inkTertiary.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.5]))
                    .frame(width: 19, height: 19)
                    .frame(minWidth: 28, minHeight: 28)

                Text(placeholder)
                    .font(CivicTypography.taskTitle)
                    .foregroundStyle(palette.inkTertiary)

                Spacer()

                Text("⌘N")
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.inkTertiary.opacity(0.75))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(palette.surfaceSubtle))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add new task inline")
    }

    private var activeComposer: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                Circle()
                    .strokeBorder(checkboxStrokeColor, lineWidth: 1.75)
                    .frame(width: 19, height: 19)
                    #if os(iOS)
                    .frame(minWidth: 44, minHeight: 44)
                    #else
                    .frame(minWidth: 28, minHeight: 28)
                    #endif
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 6) {
                    TextField(placeholder, text: $rawTitle)
                        .font(CivicTypography.taskTitle)
                        .foregroundStyle(palette.inkPrimary)
                        .textFieldStyle(.plain)
                        .focused($focusedField, equals: .title)
                        .onSubmit {
                            submitInline(continueAdding: true)
                        }
                        .onChange(of: rawTitle) { _, newValue in
                            pruneIgnoredTokens(for: newValue)
                        }

                    TextField("Notes", text: $notesText, axis: .vertical)
                        .font(CivicTypography.noteBody)
                        .foregroundStyle(palette.inkSecondary)
                        .textFieldStyle(.plain)
                        .lineLimit(1...4)
                        .focused($focusedField, equals: .notes)

                    TextField("Add Tags", text: $tagsText)
                        .font(CivicTypography.ledgerMeta)
                        .foregroundStyle(palette.inkSecondary)
                        .textFieldStyle(.plain)
                        .focused($focusedField, equals: .tags)
                        .onSubmit {
                            submitInline(continueAdding: true)
                        }

                    if !draft.tokens.isEmpty {
                        FlowMetaRow(spacing: 5) {
                            ForEach(draft.tokens) { token in
                                Button {
                                    ignoredTokenIDs.insert(token.id)
                                } label: {
                                    CivicPill(
                                        token.displayLabel,
                                        foreground: tokenColor(for: token.kind),
                                        background: tokenBackground(for: token.kind),
                                        systemImage: "xmark"
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Revert \(token.displayLabel) to text")
                            }
                        }
                        .padding(.top, 1)
                    }

                    actionChipBar
                        .padding(.top, 4)
                }

                VStack(spacing: 8) {
                    Button {
                        commitAndInspect()
                    } label: {
                        Image(systemName: "info.circle")
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(palette.cobalt)
                            .frame(minWidth: 28, minHeight: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Inspect task details")
                    .help("Save & open in Inspector")

                    if !rawTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button {
                            submitInline(continueAdding: false)
                        } label: {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(palette.cobalt)
                                .frame(minWidth: 28, minHeight: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Save task")
                        .help("Save task (Return)")
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(palette.cobalt.opacity(0.35), lineWidth: 1)
            )
            .onKeyPress(.escape) {
                cancelComposing()
                return .handled
            }

            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
                .padding(.leading, 40)
                .padding(.top, 4)
        }
    }

    private var actionChipBar: some View {
        FlowMetaRow(spacing: 6) {
            // 1. Add Date chip
            Menu {
                Button("Today") { selectedDatePreset = .today }
                Button("This Evening") { selectedDatePreset = .tonight }
                Button("Tomorrow") { selectedDatePreset = .tomorrow }
                Button("Next Week") { selectedDatePreset = .nextWeek }
                Divider()
                Button("Pick Date...") { showDatePickerPopover = true }
                Button("No Date", role: .destructive) { selectedDatePreset = .none }
            } label: {
                composerChip(
                    title: activeDateChipLabel,
                    systemImage: selectedDatePreset == .tonight ? "moon.stars" : "calendar",
                    foreground: selectedDatePreset == .tonight ? palette.amber : (hasExplicitDate ? palette.cobalt : palette.inkSecondary),
                    background: selectedDatePreset == .tonight ? palette.amberSoft : (hasExplicitDate ? palette.cobaltSoft : palette.surfaceSubtle)
                )
            }
            #if os(macOS)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            #endif
            .fixedSize()
            .popover(isPresented: $showDatePickerPopover) {
                VStack(spacing: 10) {
                    DatePicker("Start Date", selection: $customStartDate, displayedComponents: [.date, .hourAndMinute])
                        .datePickerStyle(.graphical)
                    Button("Set Date") {
                        selectedDatePreset = .custom(customStartDate)
                        showDatePickerPopover = false
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(14)
                .frame(width: 280)
            }

            // 2. Project chip (#)
            Menu {
                Button("Inbox (No Project)") { selectedProjectID = nil }
                Divider()
                ForEach(projects.filter { !$0.isArchived }) { proj in
                    Button(proj.title) { selectedProjectID = proj.id }
                }
            } label: {
                composerChip(
                    title: activeProjectName.map { "#\($0)" } ?? "#",
                    systemImage: nil,
                    foreground: activeProjectName != nil ? palette.cobalt : palette.inkSecondary,
                    background: activeProjectName != nil ? palette.cobaltSoft : palette.surfaceSubtle
                )
            }
            #if os(macOS)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            #endif
            .fixedSize()
            .accessibilityLabel("Choose project")

            // 3. Priority chip (flag)
            Menu {
                Button("None") { selectedPriority = .none }
                Button("Low (!3)") { selectedPriority = .low }
                Button("Medium (!2)") { selectedPriority = .medium }
                Button("High (!1)") { selectedPriority = .high }
            } label: {
                composerChip(
                    title: effectivePriority.shortBadge ?? "",
                    systemImage: effectivePriority == .none ? "flag" : "flag.fill",
                    foreground: effectivePriority == .none ? palette.inkSecondary : palette.color(for: effectivePriority),
                    background: effectivePriority == .high ? palette.crimsonSoft : (effectivePriority == .medium ? palette.amberSoft : palette.surfaceSubtle)
                )
            }
            #if os(macOS)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            #endif
            .fixedSize()
            .accessibilityLabel("Set priority")

            // 4. Deadline chip
            Menu {
                Button("Due Today") { explicitDeadline = Calendar.current.startOfDay(for: Date()) }
                Button("Due Tomorrow") { explicitDeadline = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date())) }
                Button("Due in 7 Days") { explicitDeadline = Calendar.current.date(byAdding: .day, value: 7, to: Calendar.current.startOfDay(for: Date())) }
                Divider()
                Button("Pick Deadline...") { showDeadlinePickerPopover = true }
                if explicitDeadline != nil {
                    Button("Clear Deadline", role: .destructive) { explicitDeadline = nil }
                }
            } label: {
                let activeDL = explicitDeadline ?? draft.deadline
                composerChip(
                    title: activeDL.map { "Due " + NaturalLanguageParser.shortDateLabel($0) } ?? "",
                    systemImage: "calendar.badge.exclamationmark",
                    foreground: activeDL != nil ? palette.crimson : palette.inkSecondary,
                    background: activeDL != nil ? palette.crimsonSoft : palette.surfaceSubtle
                )
            }
            #if os(macOS)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            #endif
            .fixedSize()
            .accessibilityLabel("Set deadline")
            .popover(isPresented: $showDeadlinePickerPopover) {
                VStack(spacing: 10) {
                    DatePicker("Deadline", selection: $customDeadlineDate, displayedComponents: [.date])
                        .datePickerStyle(.graphical)
                    Button("Set Deadline") {
                        explicitDeadline = customDeadlineDate
                        showDeadlinePickerPopover = false
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(14)
                .frame(width: 280)
            }

            // 5. Urgent Alarm toggle
            Button {
                isUrgentAlarm.toggle()
            } label: {
                composerChip(
                    title: effectiveUrgent ? "Alarm" : "",
                    systemImage: effectiveUrgent ? "bell.badge.fill" : "bell.badge",
                    foreground: effectiveUrgent ? palette.crimson : palette.inkSecondary,
                    background: effectiveUrgent ? palette.crimsonSoft : palette.surfaceSubtle
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(effectiveUrgent ? "Disable urgent alarm" : "Enable urgent alarm")

            // 6. Cancel button (subtle)
            Button {
                cancelComposing()
            } label: {
                Text("Cancel")
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.inkTertiary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel new task")
        }
    }

    private func composerChip(
        title: String,
        systemImage: String?,
        foreground: Color,
        background: Color
    ) -> some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
            }
            if !title.isEmpty {
                Text(title)
                    .font(CivicTypography.microBadge)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, title.isEmpty ? 8 : 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(background))
    }

    private func beginComposing(prefill: String = "") {
        selectedProjectID = defaultProject?.id
        selectedDatePreset = .defaultForView
        if !prefill.isEmpty {
            rawTitle = prefill
        }
        withAnimation(.snappy(duration: 0.16)) {
            isComposing = true
        }
        DispatchQueue.main.async {
            focusedField = .title
        }
    }

    private func cancelComposing() {
        resetDraft()
        withAnimation(.snappy(duration: 0.14)) {
            isComposing = false
        }
        focusedField = nil
    }

    private func commitAndDismissIfEmptyOrSave() {
        if rawTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            cancelComposing()
        } else {
            submitInline(continueAdding: false)
        }
    }

    @discardableResult
    private func createTaskFromDraft() -> TaskItem? {
        let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let parsedExtraTags = tagsText
            .split(whereSeparator: { $0 == "," || $0.isWhitespace })
            .map { String($0) }

        let targetProjectID = selectedProjectID ?? defaultProject?.id
        let explicitProject = targetProjectID.flatMap { id in projects.first(where: { $0.id == id }) }

        let service = WorkspaceService(modelContext: modelContext)
        return service.createTask(
            fromNaturalLanguage: trimmed,
            notes: notesText,
            defaultProject: explicitProject,
            defaultStartDate: resolvedStartDateForSubmission,
            explicitDeadline: explicitDeadline,
            explicitIsEvening: explicitEveningOverride,
            explicitIsUrgentAlarm: isUrgentAlarm ? true : nil,
            explicitPriority: selectedPriority != .none ? selectedPriority : nil,
            extraTags: parsedExtraTags,
            ignoredTokenIDs: ignoredTokenIDs
        )
    }

    private func submitInline(continueAdding: Bool) {
        if rawTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            cancelComposing()
            return
        }
        _ = createTaskFromDraft()
        resetDraft()
        if continueAdding {
            DispatchQueue.main.async {
                focusedField = .title
            }
        } else {
            withAnimation(.snappy(duration: 0.14)) {
                isComposing = false
            }
            focusedField = nil
        }
    }

    private func commitAndInspect() {
        if let created = createTaskFromDraft() {
            resetDraft()
            isComposing = false
            focusedField = nil
            nav.selectedTaskID = created.id
            nav.isInspectorVisible = true
        } else {
            nav.isInspectorVisible = true
        }
    }

    private func resetDraft() {
        rawTitle = ""
        notesText = ""
        tagsText = ""
        ignoredTokenIDs.removeAll()
        selectedDatePreset = .defaultForView
        explicitDeadline = nil
        selectedProjectID = defaultProject?.id
        selectedPriority = .none
        isUrgentAlarm = false
    }

    private func pruneIgnoredTokens(for newValue: String) {
        let length = (newValue as NSString).length
        if length == 0 {
            ignoredTokenIDs.removeAll()
        } else {
            ignoredTokenIDs = ignoredTokenIDs.filter { tokenID in
                let parts = tokenID.split(separator: ":")
                guard parts.count == 3, let loc = Int(parts[1]), let len = Int(parts[2]) else { return false }
                return loc + len <= length
            }
        }
    }

    private func tokenColor(for kind: ParsedTokenKind) -> Color {
        switch kind {
        case .deadline, .urgentAlarm: return palette.crimson
        case .evening: return palette.amber
        case .priority, .date, .time: return palette.cobalt
        case .project, .tag, .recurrence: return palette.inkSecondary
        }
    }

    private func tokenBackground(for kind: ParsedTokenKind) -> Color {
        switch kind {
        case .deadline, .urgentAlarm: return palette.crimsonSoft
        case .evening: return palette.amberSoft
        case .priority, .date, .time: return palette.cobaltSoft
        case .project, .tag, .recurrence: return palette.surfaceSubtle
        }
    }
}
