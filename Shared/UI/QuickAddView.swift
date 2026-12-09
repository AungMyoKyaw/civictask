import SwiftData
import SwiftUI
import TaskCore

public struct QuickAddView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \ProjectItem.sortOrder) private var projects: [ProjectItem]

    @State private var rawInput: String
    @State private var notesInput: String
    @State private var ignoredTokenIDs: Set<String> = []
    @State private var selectedProjectID: UUID?
    @State private var autofillAttached: Bool = false
    @FocusState private var isInputFocused: Bool

    private let parser = NaturalLanguageParser()
    private let defaultStartDate: Date?
    private let autofillContext: AutofillContext?
    private let onCreated: ((TaskItem) -> Void)?

    public init(
        initialText: String = "",
        initialNotes: String = "",
        defaultProjectID: UUID? = nil,
        defaultStartDate: Date? = nil,
        autofillContext: AutofillContext? = nil,
        onCreated: ((TaskItem) -> Void)? = nil
    ) {
        self._rawInput = State(initialValue: initialText)
        self._notesInput = State(initialValue: initialNotes)
        self._selectedProjectID = State(initialValue: defaultProjectID)
        self.defaultStartDate = defaultStartDate
        self.autofillContext = autofillContext
        self.onCreated = onCreated
    }

    private var palette: CivicPalette {
        CivicPalette.current(for: colorScheme)
    }

    private var draft: ParsedTaskDraft {
        parser.parse(rawInput, ignoredTokenIDs: ignoredTokenIDs)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("QUICK CAPTURE", systemImage: "bolt.fill")
                    .font(CivicTypography.sectionHeader)
                    .foregroundStyle(palette.cobalt)
                Spacer()
                Text("⌘↩ to add · Esc to close")
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.inkTertiary)
            }

            TextField(
                "Review PR tomorrow 5pm #Work @focus !1 !alarm",
                text: $rawInput,
                axis: .vertical
            )
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(palette.inkPrimary)
            .focused($isInputFocused)
            .lineLimit(1...4)
            .textFieldStyle(.plain)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(palette.cobalt.opacity(0.4), lineWidth: 1.2)
            )
            .onChange(of: rawInput) { _, newValue in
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
            .onSubmit(submit)

            if !draft.tokens.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("PARSED TOKENS (TAP TO REVERT TO LITERAL TEXT)")
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.inkTertiary)

                    FlowMetaRow(spacing: 6) {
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
                        }
                    }
                }
            }

            if let autofill = autofillContext {
                HStack(spacing: 8) {
                    Button {
                        if rawInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            rawInput = autofill.title
                        }
                        if !notesInput.contains(autofill.urlString) {
                            notesInput = notesInput.isEmpty ? autofill.urlString : "\(notesInput)\n\(autofill.urlString)"
                        }
                        autofillAttached = true
                    } label: {
                        CivicPill(
                            autofillAttached ? "Linked from \(autofill.sourceApp)" : "Autofill: \(autofill.title.prefix(34))",
                            foreground: autofillAttached ? palette.emerald : palette.cobalt,
                            background: autofillAttached ? palette.emeraldSoft : palette.cobaltSoft,
                            systemImage: autofillAttached ? "checkmark.circle.fill" : "link.badge.plus"
                        )
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
            }

            HStack(spacing: 8) {
                quickChip("Today", append: " today")
                quickChip("Tonight", append: " tonight")
                quickChip("Tomorrow", append: " tomorrow")
                quickChip("P1", append: " !1")
                quickChip("Alarm", append: " !alarm")
                Spacer()
            }

            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)

            HStack(spacing: 10) {
                Picker("Project", selection: $selectedProjectID) {
                    Text("Inbox / Auto #Project").tag(Optional<UUID>.none)
                    ForEach(projects.filter { !$0.isArchived }) { proj in
                        Text(proj.title).tag(Optional(proj.id))
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 200)

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Text("Cancel")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6.5)
                        .background(Capsule().fill(palette.surfaceSubtle))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)

                Button(action: submit) {
                    Label("Add Task", systemImage: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(palette.cobalt))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(rawInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(18)
        .background(palette.canvas)
        .onAppear {
            isInputFocused = true
        }
    }

    private func quickChip(_ title: String, append: String) -> some View {
        Button {
            rawInput = (rawInput.trimmingCharacters(in: .whitespaces) + append).trimmingCharacters(in: .whitespaces)
        } label: {
            Text(title)
                .font(CivicTypography.microBadge)
                .foregroundStyle(palette.inkSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule().fill(palette.surfaceSubtle))
        }
        .buttonStyle(.plain)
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

    private func submit() {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let service = WorkspaceService(modelContext: modelContext)
        let explicitProject = selectedProjectID.flatMap { id in projects.first(where: { $0.id == id }) }
        let created = service.createTask(
            fromNaturalLanguage: trimmed,
            notes: notesInput,
            defaultProject: explicitProject,
            defaultStartDate: defaultStartDate,
            ignoredTokenIDs: ignoredTokenIDs
        )
        onCreated?(created)
        dismiss()
    }
}
