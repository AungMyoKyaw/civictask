import SwiftData
import SwiftUI
import TaskCore
import WatchKit

struct WatchRootView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TaskItem.sortOrder) private var tasks: [TaskItem]
    @State private var focus = FocusTimerStore.shared
    @State private var isCapturePresented: Bool = false
    @State private var selectedTask: TaskItem?
    @State private var undoTaskID: UUID?

    private let palette = CivicPalette.watchOLED
    private let filterEngine = SmartFilterEngine()

    var body: some View {
        NavigationStack {
            TabView {
                todayTab
                inboxTab
                focusTab
            }
            .tabViewStyle(.verticalPage)
            .sheet(isPresented: $isCapturePresented) {
                WatchQuickCaptureView()
            }
            .sheet(item: $selectedTask) { task in
                WatchTaskDetailView(task: task)
            }
        }
    }

    private var todayTab: some View {
        let buckets = filterEngine.bucketToday(tasks.map { $0.toDTO() })
        let byID = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        let todayDTOs = buckets.overdue + buckets.todayDaytime + buckets.thisEvening

        return List {
            if let undoID = undoTaskID {
                Button {
                    if let t = tasks.first(where: { $0.id == undoID }) {
                        WorkspaceService(modelContext: modelContext).toggleCompletion(t)
                    }
                    undoTaskID = nil
                } label: {
                    Label("Undo Complete", systemImage: "arrow.uturn.backward")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.cobalt)
                }
            }

            if todayDTOs.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.title3)
                        .foregroundStyle(palette.emerald)
                    Text("Clear Today")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            } else {
                ForEach(todayDTOs) { dto in
                    if let task = byID[dto.id] {
                        watchTaskRow(task)
                    }
                }
            }
        }
        .navigationTitle("Today (\(todayDTOs.count))")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isCapturePresented = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Quick Capture")
            }
        }
    }

    private var inboxTab: some View {
        let inboxTasks = tasks.filter { filterEngine.isInInbox($0.toDTO()) }
        return List {
            if inboxTasks.isEmpty {
                Text("Inbox Zero")
                    .foregroundStyle(palette.inkSecondary)
            } else {
                ForEach(inboxTasks) { task in
                    watchTaskRow(task)
                }
            }
        }
        .navigationTitle("Inbox")
    }

    private var focusTab: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(palette.border, lineWidth: 8)
                Circle()
                    .trim(from: 0, to: focus.isActive ? focus.progress : 0)
                    .stroke(palette.amber, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 2) {
                    Text(focus.isActive ? focus.formattedRemaining : "25:00")
                        .font(.system(size: 22, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(palette.inkPrimary)
                    Text(focus.isActive ? focus.activeTaskTitle : "Ready")
                        .font(.caption2)
                        .foregroundStyle(palette.inkSecondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
            }
            .frame(width: 112, height: 112)

            HStack(spacing: 10) {
                if focus.isActive {
                    Button(focus.state == .running ? "Pause" : "Resume") {
                        focus.togglePause()
                    }
                    .tint(palette.amber)

                    Button("Stop") {
                        focus.stop()
                    }
                    .tint(palette.crimson)
                } else {
                    Button("Start 25m") {
                        focus.start(taskID: nil, taskTitle: "Wrist Focus", minutes: 25)
                    }
                    .tint(palette.cobalt)
                }
            }
        }
        .navigationTitle("Focus")
    }

    private func watchTaskRow(_ task: TaskItem) -> some View {
        HStack(spacing: 8) {
            Button {
                WorkspaceService(modelContext: modelContext).toggleCompletion(task)
                WKInterfaceDevice.current().play(.success)
                if task.status == .completed {
                    let id = task.id
                    undoTaskID = id
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(3))
                        if undoTaskID == id { undoTaskID = nil }
                    }
                }
            } label: {
                Image(systemName: task.status == .completed ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(task.status == .completed ? palette.emerald : (task.isUrgentAlarm ? palette.crimson : palette.cobalt))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(palette.inkPrimary)
                    .lineLimit(2)
                if let deadline = task.deadline {
                    Text("Due " + NaturalLanguageParser.shortDateLabel(deadline))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(palette.crimson)
                }
            }
            .onTapGesture {
                selectedTask = task
            }
        }
        .frame(minHeight: 44)
    }
}

struct WatchQuickCaptureView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var inputText: String = ""
    @State private var selectedPreset: QuickSchedulePreset = .today

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                TextField("Dictate or type task", text: $inputText)

                HStack(spacing: 4) {
                    presetChip(.today, label: "Today")
                    presetChip(.tonight, label: "Tonight")
                }
                HStack(spacing: 4) {
                    presetChip(.tomorrow, label: "Tmrw")
                    presetChip(.plusOneHour, label: "+1h")
                }

                Button("Add Task") {
                    let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    let service = WorkspaceService(modelContext: modelContext)
                    let task = service.createTask(fromNaturalLanguage: trimmed)
                    service.reschedule(task, to: selectedPreset)
                    WKInterfaceDevice.current().play(.success)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .navigationTitle("Capture")
    }

    private func presetChip(_ preset: QuickSchedulePreset, label: String) -> some View {
        Button(label) {
            selectedPreset = preset
        }
        .font(.caption2)
        .buttonStyle(.bordered)
        .tint(selectedPreset == preset ? Color(hex: 0x4D94FF) : .secondary)
    }
}

struct WatchTaskDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let task: TaskItem

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(task.title)
                    .font(.headline)

                Text("Reschedule")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                ForEach([QuickSchedulePreset.today, .tonight, .tomorrow, .plusOneHour, .nextWeek]) { preset in
                    Button(preset.label) {
                        WorkspaceService(modelContext: modelContext).reschedule(task, to: preset)
                        WKInterfaceDevice.current().play(.click)
                        dismiss()
                    }
                }

                Button("Start 25m Focus") {
                    FocusTimerStore.shared.start(taskID: task.id, taskTitle: task.title, minutes: 25)
                    dismiss()
                }
                .tint(Color(hex: 0xFFCC00))
            }
        }
        .navigationTitle("Task")
    }
}
