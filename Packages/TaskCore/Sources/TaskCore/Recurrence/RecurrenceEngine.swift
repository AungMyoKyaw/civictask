import Foundation

/// Calculates next scheduled occurrences for both calendar-based and
/// completion-based recurring tasks, preserving time-of-day and DST safety.
public struct RecurrenceEngine: Sendable {
    public init() {}

    public func nextOccurrenceDate(
        rule: RecurrenceRule,
        scheduledDate: Date?,
        completedAt: Date,
        calendar: Calendar = .current
    ) -> Date {
        let anchor: Date
        switch rule.mode {
        case .calendar:
            anchor = scheduledDate ?? completedAt
        case .afterCompletion:
            anchor = completedAt
        }

        let timeComponents = calendar.dateComponents([.hour, .minute, .second], from: scheduledDate ?? anchor)
        var candidate = advance(anchor: anchor, rule: rule, calendar: calendar)

        // Ensure calendar-mode overdue tasks jump cleanly into the future relative to completedAt
        if rule.mode == .calendar {
            var guardCount = 0
            while candidate <= completedAt && guardCount < 500 {
                candidate = advance(anchor: candidate, rule: rule, calendar: calendar)
                guardCount += 1
            }
        }

        if let h = timeComponents.hour, let m = timeComponents.minute {
            return calendar.date(bySettingHour: h, minute: m, second: timeComponents.second ?? 0, of: candidate) ?? candidate
        }
        return candidate
    }

    public func nextDeadlineDate(
        rule: RecurrenceRule,
        originalStart: Date?,
        originalDeadline: Date?,
        nextStart: Date,
        completedAt: Date,
        calendar: Calendar = .current
    ) -> Date? {
        guard let originalDeadline else { return nil }
        if let originalStart {
            let offset = originalDeadline.timeIntervalSince(originalStart)
            if offset >= 0 {
                return nextStart.addingTimeInterval(offset)
            }
        }
        return nextOccurrenceDate(rule: rule, scheduledDate: originalDeadline, completedAt: completedAt, calendar: calendar)
    }

    private func advance(anchor: Date, rule: RecurrenceRule, calendar: Calendar) -> Date {
        switch rule.unit {
        case .day:
            return calendar.date(byAdding: .day, value: rule.interval, to: anchor) ?? anchor
        case .weekday:
            var date = anchor
            var added = 0
            while added < rule.interval {
                guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { break }
                date = next
                let weekday = calendar.component(.weekday, from: date)
                if weekday != 1 && weekday != 7 {
                    added += 1
                }
            }
            return date
        case .week:
            if let weekdays = rule.weekdays, !weekdays.isEmpty {
                let sorted = Array(Set(weekdays.filter { (1...7).contains($0) })).sorted()
                let currentWeekday = calendar.component(.weekday, from: anchor)
                if let laterThisWeek = sorted.first(where: { $0 > currentWeekday }) {
                    let diff = laterThisWeek - currentWeekday
                    return calendar.date(byAdding: .day, value: diff, to: anchor) ?? anchor
                }
                if let firstWeekday = sorted.first {
                    let daysToNextWeek = (7 - currentWeekday) + firstWeekday + (rule.interval - 1) * 7
                    return calendar.date(byAdding: .day, value: daysToNextWeek, to: anchor) ?? anchor
                }
            }
            return calendar.date(byAdding: .weekOfYear, value: rule.interval, to: anchor) ?? anchor
        case .month:
            return calendar.date(byAdding: .month, value: rule.interval, to: anchor) ?? anchor
        case .year:
            return calendar.date(byAdding: .year, value: rule.interval, to: anchor) ?? anchor
        }
    }
}
