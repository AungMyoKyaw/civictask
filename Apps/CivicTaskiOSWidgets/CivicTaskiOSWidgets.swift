import ActivityKit
import AppIntents
import SwiftData
import SwiftUI
import TaskCore
import WidgetKit

struct iOSLedgerEntry: TimelineEntry {
    let date: Date
    let tasks: [TaskDTO]
    let totalCount: Int
}

struct iOSLedgerProvider: TimelineProvider {
    func placeholder(in context: Context) -> iOSLedgerEntry {
        iOSLedgerEntry(date: Date(), tasks: [], totalCount: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (iOSLedgerEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<iOSLedgerEntry>) -> Void) {
        let entry = loadEntry()
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func loadEntry() -> iOSLedgerEntry {
        let container = CivicModelContainer.makeShared(enableCloudKit: false)
        let context = ModelContext(container)
        let all = ((try? context.fetch(FetchDescriptor<TaskItem>())) ?? []).map { $0.toDTO() }
        let buckets = SmartFilterEngine().bucketToday(all)
        let combined = buckets.overdue + buckets.todayDaytime + buckets.thisEvening
        return iOSLedgerEntry(date: Date(), tasks: Array(combined.prefix(6)), totalCount: buckets.totalCount)
    }
}

struct iOSTodayWidgetView: View {
    let entry: iOSLedgerEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 13, weight: .semibold))
                    Text("\(entry.totalCount)")
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                }
            }
            .containerBackground(.clear, for: .widget)

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("CIVICTASK · \(entry.totalCount) TODAY")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                if let first = entry.tasks.first {
                    Text(first.title)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(2)
                } else {
                    Text("Clear ledger")
                        .font(.system(size: 12))
                }
            }
            .containerBackground(.clear, for: .widget)

        case .accessoryInline:
            Label("\(entry.totalCount) tasks today", systemImage: "star.fill")
                .containerBackground(.clear, for: .widget)

        default:
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("Today", systemImage: "star.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(palette.cobalt)
                    Spacer()
                    Text("\(entry.totalCount)")
                        .font(CivicTypography.ledgerMeta)
                        .foregroundStyle(palette.inkTertiary)
                }

                if entry.tasks.isEmpty {
                    Spacer()
                    Text("Clear ledger for today")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.inkSecondary)
                    Spacer()
                } else {
                    let limit = family == .systemSmall ? 2 : (family == .systemMedium ? 3 : 6)
                    ForEach(entry.tasks.prefix(limit)) { task in
                        HStack(spacing: 6) {
                            Button(intent: CompleteTaskIntent(taskID: task.id.uuidString)) {
                                Image(systemName: "circle")
                                    .font(.system(size: 14))
                                    .foregroundStyle(task.isUrgentAlarm ? palette.crimson : palette.cobalt)
                            }
                            .buttonStyle(.plain)

                            Text(task.title)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.inkPrimary)
                                .lineLimit(1)
                            Spacer()
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .containerBackground(palette.canvas, for: .widget)
        }
    }
}

struct iOSTodayWidget: Widget {
    let kind = "CivicTaskiOSTodayWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: iOSLedgerProvider()) { entry in
            iOSTodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today Ledger")
        .description("Complete today's tasks directly from your Home Screen or Lock Screen.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline,
        ])
    }
}

struct FocusLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CivicFocusAttributes.self) { context in
            HStack(spacing: 12) {
                Image(systemName: "timer")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x9A6300))

                VStack(alignment: .leading, spacing: 2) {
                    Text(context.attributes.taskTitle)
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                    if !context.attributes.projectTitle.isEmpty {
                        Text("#\(context.attributes.projectTitle)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                if context.state.isPaused {
                    Text("PAUSED")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(hex: 0x9A6300))
                } else {
                    Text(timerInterval: Date()...max(Date(), context.state.endDate), countsDown: true)
                        .font(.system(size: 18, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Color(hex: 0x9A6300))
                }
            }
            .padding(14)
            .activityBackgroundTint(Color(hex: 0xFAF9F6))
            .activitySystemActionForegroundColor(Color(hex: 0x1D5B9B))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Focus", systemImage: "timer")
                        .font(.caption.bold())
                        .foregroundStyle(Color(hex: 0xFFCC00))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: Date()...max(Date(), context.state.endDate), countsDown: true)
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Color(hex: 0xFFCC00))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.attributes.taskTitle)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(Color(hex: 0xFFCC00))
            } compactTrailing: {
                Text(timerInterval: Date()...max(Date(), context.state.endDate), countsDown: true)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .frame(maxWidth: 44)
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(Color(hex: 0xFFCC00))
            }
        }
    }
}

struct QuickCaptureControlWidget: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "CivicTaskQuickCaptureControl") {
            ControlWidgetButton(action: OpenQuickCaptureIntent()) {
                Label("Quick Capture", systemImage: "plus.circle.fill")
            }
        }
        .displayName("Quick Capture")
        .description("Open CivicTask straight to the natural-language task composer.")
    }
}

@main
struct CivicTaskiOSWidgetBundle: WidgetBundle {
    var body: some Widget {
        iOSTodayWidget()
        FocusLiveActivityWidget()
        QuickCaptureControlWidget()
    }
}
