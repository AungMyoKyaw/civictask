import AppIntents
import SwiftData
import SwiftUI
import TaskCore
import WidgetKit

struct WatchLedgerEntry: TimelineEntry {
    let date: Date
    let tasks: [TaskDTO]
    let totalCount: Int
}

struct WatchLedgerProvider: TimelineProvider {
    func placeholder(in context: Context) -> WatchLedgerEntry {
        WatchLedgerEntry(date: Date(), tasks: [], totalCount: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (WatchLedgerEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WatchLedgerEntry>) -> Void) {
        let entry = loadEntry()
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func loadEntry() -> WatchLedgerEntry {
        let container = CivicModelContainer.makeShared(enableCloudKit: false)
        let context = ModelContext(container)
        let all = ((try? context.fetch(FetchDescriptor<TaskItem>())) ?? []).map { $0.toDTO() }
        let buckets = SmartFilterEngine().bucketToday(all)
        let combined = buckets.overdue + buckets.todayDaytime + buckets.thisEvening
        return WatchLedgerEntry(date: Date(), tasks: Array(combined.prefix(3)), totalCount: buckets.totalCount)
    }
}

struct WatchTodayWidgetView: View {
    let entry: WatchLedgerEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(Color(hex: 0x4D94FF))
                    Text("\(entry.totalCount)")
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                }
            }
            .containerBackground(.clear, for: .widget)

        case .accessoryCorner:
            Text("\(entry.totalCount)")
                .font(.system(size: 18, weight: .bold, design: .monospaced))
                .widgetLabel {
                    Text("Today")
                }
                .containerBackground(.clear, for: .widget)

        default:
            VStack(alignment: .leading, spacing: 3) {
                Text("TODAY · \(entry.totalCount)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(hex: 0x4D94FF))

                if entry.tasks.isEmpty {
                    Text("All clear")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(entry.tasks.prefix(2)) { task in
                        HStack(spacing: 5) {
                            Button(intent: CompleteTaskIntent(taskID: task.id.uuidString)) {
                                Image(systemName: "circle")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color(hex: 0x4D94FF))
                            }
                            .buttonStyle(.plain)
                            Text(task.title)
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                        }
                    }
                }
            }
            .containerBackground(.clear, for: .widget)
        }
    }
}

struct WatchTodaySmartStackWidget: Widget {
    let kind = "CivicTaskWatchTodayWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WatchLedgerProvider()) { entry in
            WatchTodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today Smart Stack")
        .description("1-tap task completion from your Apple Watch Smart Stack or watch face.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryCorner])
    }
}

@main
struct CivicTaskWatchWidgetBundle: WidgetBundle {
    var body: some Widget {
        WatchTodaySmartStackWidget()
    }
}
