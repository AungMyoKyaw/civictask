import Foundation

#if canImport(EventKit) && !os(watchOS)
import EventKit
#endif

public struct CalendarOverlayEvent: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let startDate: Date
    public let endDate: Date
    public let isAllDay: Bool
    public let calendarTitle: String

    public init(
        id: String,
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        calendarTitle: String
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.calendarTitle = calendarTitle
    }

    public var timeLabel: String {
        if isAllDay { return "All Day" }
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: startDate)
    }
}

public struct ImportedReminderItem: Equatable, Sendable {
    public let identifier: String
    public let title: String
    public let notes: String
    public let dueDate: Date?
    public let isCompleted: Bool
    public let priority: Int

    public init(
        identifier: String,
        title: String,
        notes: String,
        dueDate: Date?,
        isCompleted: Bool,
        priority: Int
    ) {
        self.identifier = identifier
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.isCompleted = isCompleted
        self.priority = priority
    }
}

@MainActor
@Observable
public final class EventKitBridge {
    public static let shared = EventKitBridge()

    public private(set) var todayEvents: [CalendarOverlayEvent] = []
    public private(set) var upcomingEventsByDay: [Date: [CalendarOverlayEvent]] = [:]
    public private(set) var calendarAuthorized: Bool = false
    public private(set) var remindersAuthorized: Bool = false
    public private(set) var lastStatusMessage: String = ""

    #if canImport(EventKit) && !os(watchOS)
    nonisolated(unsafe) private let eventStore = EKEventStore()
    #endif

    public init() {}

    public func requestCalendarAccess() async -> Bool {
        #if canImport(EventKit) && !os(watchOS)
        do {
            let granted = try await eventStore.requestFullAccessToEvents()
            calendarAuthorized = granted
            if granted {
                await refreshTodayEvents()
            }
            return granted
        } catch {
            lastStatusMessage = "Calendar access error: \(error.localizedDescription)"
            return false
        }
        #else
        return false
        #endif
    }

    public func refreshTodayEvents(referenceDate: Date = Date()) async {
        #if canImport(EventKit) && !os(watchOS)
        let status = EKEventStore.authorizationStatus(for: .event)
        guard status == .fullAccess else {
            calendarAuthorized = false
            return
        }
        calendarAuthorized = true
        let cal = Calendar.current
        let start = cal.startOfDay(for: referenceDate)
        guard let end = cal.date(byAdding: .day, value: 1, to: start) else { return }
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
        let events = eventStore.events(matching: predicate)
            .sorted { $0.startDate < $1.startDate }
            .map { ev in
                CalendarOverlayEvent(
                    id: ev.eventIdentifier ?? UUID().uuidString,
                    title: ev.title ?? "Untitled Event",
                    startDate: ev.startDate,
                    endDate: ev.endDate,
                    isAllDay: ev.isAllDay,
                    calendarTitle: ev.calendar.title
                )
            }
        self.todayEvents = events
        #endif
    }

    public func refreshUpcomingEvents(days: Int = 7, referenceDate: Date = Date()) async {
        #if canImport(EventKit) && !os(watchOS)
        let status = EKEventStore.authorizationStatus(for: .event)
        guard status == .fullAccess else {
            calendarAuthorized = false
            return
        }
        calendarAuthorized = true
        let cal = Calendar.current
        let start = cal.startOfDay(for: referenceDate)
        guard let end = cal.date(byAdding: .day, value: max(1, days) + 1, to: start) else { return }
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
        let allEvents = eventStore.events(matching: predicate).sorted { $0.startDate < $1.startDate }

        var grouped: [Date: [CalendarOverlayEvent]] = [:]
        for ev in allEvents {
            let day = cal.startOfDay(for: ev.startDate)
            let mapped = CalendarOverlayEvent(
                id: ev.eventIdentifier ?? UUID().uuidString,
                title: ev.title ?? "Untitled Event",
                startDate: ev.startDate,
                endDate: ev.endDate,
                isAllDay: ev.isAllDay,
                calendarTitle: ev.calendar.title
            )
            grouped[day, default: []].append(mapped)
        }
        self.upcomingEventsByDay = grouped
        self.todayEvents = grouped[start] ?? []
        #endif
    }

    public func createTimeBlock(title: String, startDate: Date, durationMinutes: Int) async -> Bool {
        #if canImport(EventKit) && !os(watchOS)
        if !calendarAuthorized {
            let granted = await requestCalendarAccess()
            guard granted else { return false }
        }
        guard let defaultCal = eventStore.defaultCalendarForNewEvents else { return false }
        let event = EKEvent(eventStore: eventStore)
        event.title = "CivicTask: \(title)"
        event.startDate = startDate
        event.endDate = startDate.addingTimeInterval(TimeInterval(max(15, durationMinutes) * 60))
        event.calendar = defaultCal
        do {
            try eventStore.save(event, span: .thisEvent)
            await refreshTodayEvents()
            lastStatusMessage = "Time-blocked \(title) on Apple Calendar."
            return true
        } catch {
            lastStatusMessage = "Time-block error: \(error.localizedDescription)"
            return false
        }
        #else
        return false
        #endif
    }

    public func requestRemindersAccess() async -> Bool {
        #if canImport(EventKit) && !os(watchOS)
        do {
            let granted = try await eventStore.requestFullAccessToReminders()
            remindersAuthorized = granted
            return granted
        } catch {
            lastStatusMessage = "Reminders access error: \(error.localizedDescription)"
            return false
        }
        #else
        return false
        #endif
    }

    public func fetchAppleReminders(listName: String) async -> [ImportedReminderItem] {
        #if canImport(EventKit) && !os(watchOS)
        if !remindersAuthorized {
            let granted = await requestRemindersAccess()
            guard granted else { return [] }
        }
        let allCalendars = eventStore.calendars(for: .reminder)
        let matched = allCalendars.filter { $0.title.caseInsensitiveCompare(listName) == .orderedSame }
        let calendarsToQuery = matched.isEmpty ? nil : matched
        let predicate = eventStore.predicateForIncompleteReminders(
            withDueDateStarting: nil,
            ending: nil,
            calendars: calendarsToQuery
        )

        let store = self.eventStore
        return await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                let mapped = (reminders ?? []).map { rem in
                    ImportedReminderItem(
                        identifier: rem.calendarItemIdentifier,
                        title: rem.title ?? "Untitled Reminder",
                        notes: rem.notes ?? "",
                        dueDate: rem.dueDateComponents?.date,
                        isCompleted: rem.isCompleted,
                        priority: rem.priority
                    )
                }
                continuation.resume(returning: mapped)
            }
        }
        #else
        return []
        #endif
    }

    public func pushTaskToAppleReminders(title: String, notes: String, dueDate: Date?, listName: String) async -> String? {
        #if canImport(EventKit) && !os(watchOS)
        if !remindersAuthorized {
            let granted = await requestRemindersAccess()
            guard granted else { return nil }
        }
        let reminder = EKReminder(eventStore: eventStore)
        reminder.title = title
        reminder.notes = notes
        if let dueDate {
            reminder.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: dueDate)
        }
        let targetCal = eventStore.calendars(for: .reminder)
            .first(where: { $0.title.caseInsensitiveCompare(listName) == .orderedSame })
            ?? eventStore.defaultCalendarForNewReminders()
        reminder.calendar = targetCal
        do {
            try eventStore.save(reminder, commit: true)
            return reminder.calendarItemIdentifier
        } catch {
            lastStatusMessage = "Reminders push error: \(error.localizedDescription)"
            return nil
        }
        #else
        return nil
        #endif
    }

    public func fetchAllReminders(listName: String) async -> [ImportedReminderItem] {
        #if canImport(EventKit) && !os(watchOS)
        if !remindersAuthorized {
            let granted = await requestRemindersAccess()
            guard granted else { return [] }
        }
        let allCalendars = eventStore.calendars(for: .reminder)
        let matched = allCalendars.filter { $0.title.caseInsensitiveCompare(listName) == .orderedSame }
        let calendarsToQuery = matched.isEmpty ? nil : matched
        let predicate = eventStore.predicateForReminders(in: calendarsToQuery)

        let store = self.eventStore
        return await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                let mapped = (reminders ?? []).map { rem in
                    ImportedReminderItem(
                        identifier: rem.calendarItemIdentifier,
                        title: rem.title ?? "Untitled Reminder",
                        notes: rem.notes ?? "",
                        dueDate: rem.dueDateComponents?.date,
                        isCompleted: rem.isCompleted,
                        priority: rem.priority
                    )
                }
                continuation.resume(returning: mapped)
            }
        }
        #else
        return []
        #endif
    }

    public func setReminderCompleted(identifier: String, isCompleted: Bool) async {
        #if canImport(EventKit) && !os(watchOS)
        guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return }
        guard let item = eventStore.calendarItem(withIdentifier: identifier) as? EKReminder else { return }
        item.isCompleted = isCompleted
        item.completionDate = isCompleted ? Date() : nil
        try? eventStore.save(item, commit: true)
        #endif
    }
}
