import AppKit
import SwiftData
import SwiftUI
import TaskCore

struct MacMenuBarPopoverView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openWindow) private var openWindow
    @Query(sort: \TaskItem.sortOrder) private var tasks: [TaskItem]

    @Bindable var nav: CivicNavigationState
    @State private var quickText: String = ""
    private let filterEngine = SmartFilterEngine()

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    var body: some View {
        let buckets = filterEngine.bucketToday(tasks.map { $0.toDTO() })
        let byID = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        let topDTOs = Array((buckets.overdue + buckets.todayDaytime + buckets.thisEvening).prefix(6))
        let service = WorkspaceService(modelContext: modelContext)

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("CivicTask · Today", systemImage: "star.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(palette.cobalt)
                Spacer()
                Text("\(buckets.totalCount) left")
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.inkTertiary)
            }

            FocusBannerBar(palette: palette)

            HStack(spacing: 6) {
                TextField("Quick capture (e.g. Review PR 5pm !1)", text: $quickText)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12.5))
                    .onSubmit(addQuickTask)
                Button(action: addQuickTask) {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(palette.cobalt)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add Quick Task")
                .disabled(quickText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            Divider().overlay(palette.hairline)

            if topDTOs.isEmpty {
                Text("All clear for today.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(palette.inkSecondary)
                    .padding(.vertical, 12)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(topDTOs) { dto in
                        if let task = byID[dto.id] {
                            HStack(spacing: 8) {
                                CivicCheckbox(
                                    isCompleted: task.status == .completed,
                                    strokeColor: task.isUrgentAlarm ? palette.crimson : palette.inkTertiary,
                                    emerald: palette.emerald,
                                    size: 16
                                ) {
                                    service.toggleCompletion(task)
                                }
                                Text(task.title)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(palette.inkPrimary)
                                    .lineLimit(1)
                                Spacer()
                                if let proj = task.project {
                                    Text("#\(proj.title)")
                                        .font(CivicTypography.microBadge)
                                        .foregroundStyle(palette.inkTertiary)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }

            Divider().overlay(palette.hairline)

            HStack {
                Button("Open App") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                .font(.system(size: 12, weight: .medium))
                Spacer()
                Button("Quit") {
                    NSApp.terminate(nil)
                }
                .font(.system(size: 12))
                .foregroundStyle(palette.inkSecondary)
            }
        }
        .padding(14)
        .frame(width: 330)
        .background(palette.canvas)
    }

    private func addQuickTask() {
        let trimmed = quickText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        WorkspaceService(modelContext: modelContext).createTask(fromNaturalLanguage: trimmed, defaultStartDate: Calendar.current.startOfDay(for: Date()))
        quickText = ""
    }
}
