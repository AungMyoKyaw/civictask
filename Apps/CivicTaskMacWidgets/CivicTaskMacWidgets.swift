import AppIntents
import SwiftData
import SwiftUI
import TaskCore
import WidgetKit

struct MacLedgerEntry: TimelineEntry {
    let date: Date
    let tasks: [TaskDTO]
    let totalCount: Int
}

struct MacLedgerProvider: TimelineProvider {
    func placeholder(in context: Context) -> MacLedgerEntry {
        MacLedgerEntry(date: Date(), tasks: [], totalCount: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (MacLedgerEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MacLedgerEntry>) -> Void) {
        let entry = loadEntry()
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func loadEntry() -> MacLedgerEntry {
        let container = CivicModelContainer.makeShared(enableCloudKit: false)
        let context = ModelContext(container)
        let all = ((try? context.fetch(FetchDescriptor<TaskItem>())) ?? []).map { $0.toDTO() }
        let buckets = SmartFilterEngine().bucketToday(all)
        let combined = buckets.overdue + buckets.todayDaytime + buckets.thisEvening
        return MacLedgerEntry(date: Date(), tasks: Array(combined.prefix(6)), totalCount: buckets.totalCount)
    }
}

struct MacTodayWidgetView: View {
    let entry: MacLedgerEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    var body: some View {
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
                Text("Clear ledger")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.inkSecondary)
                Spacer()
            } else {
                let limit = family == .systemSmall ? 2 : (family == .systemMedium ? 3 : 6)
                ForEach(entry.tasks.prefix(limit)) { task in
                    HStack(spacing: 6) {
                        Button(intent: CompleteTaskIntent(taskID: task.id.uuidString)) {
                            Image(systemName: "circle")
                                .font(.system(size: 13))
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
        .padding(2)
        .containerBackground(palette.canvas, for: .widget)
    }
}

struct MacTodayWidget: Widget {
    let kind = "CivicTaskMacTodayWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MacLedgerProvider()) { entry in
            MacTodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today Ledger")
        .description("View and complete today's CivicTask items directly from the desktop.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct CivicTaskMacWidgetBundle: WidgetBundle {
    var body: some Widget {
        MacTodayWidget()
    }
}
