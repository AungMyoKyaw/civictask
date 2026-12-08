import Foundation

public enum ParsedTokenKind: String, Codable, Equatable, Sendable {
    case date
    case time
    case deadline
    case project
    case tag
    case priority
    case recurrence
    case evening
    case urgentAlarm
}

public struct ParsedToken: Equatable, Identifiable, Sendable {
    public let id: String
    public let kind: ParsedTokenKind
    public let rawText: String
    public let displayLabel: String
    public let nsRange: NSRange

    public init(
        kind: ParsedTokenKind,
        rawText: String,
        displayLabel: String,
        nsRange: NSRange
    ) {
        self.id = "\(kind.rawValue):\(nsRange.location):\(nsRange.length)"
        self.kind = kind
        self.rawText = rawText
        self.displayLabel = displayLabel
        self.nsRange = nsRange
    }
}

public struct ParsedTaskDraft: Equatable, Sendable {
    public var rawInput: String
    public var cleanTitle: String
    public var startDate: Date?
    public var deadline: Date?
    public var isEvening: Bool
    public var isUrgentAlarm: Bool
    public var projectName: String?
    public var tags: [String]
    public var priority: TaskPriority
    public var recurrence: RecurrenceRule?
    public var tokens: [ParsedToken]

    public init(
        rawInput: String,
        cleanTitle: String,
        startDate: Date? = nil,
        deadline: Date? = nil,
        isEvening: Bool = false,
        isUrgentAlarm: Bool = false,
        projectName: String? = nil,
        tags: [String] = [],
        priority: TaskPriority = .none,
        recurrence: RecurrenceRule? = nil,
        tokens: [ParsedToken] = []
    ) {
        self.rawInput = rawInput
        self.cleanTitle = cleanTitle
        self.startDate = startDate
        self.deadline = deadline
        self.isEvening = isEvening
        self.isUrgentAlarm = isUrgentAlarm
        self.projectName = projectName
        self.tags = tags
        self.priority = priority
        self.recurrence = recurrence
        self.tokens = tokens
    }
}

/// Deterministic, <10ms natural-language task parser supporting dates, times,
/// #Project, @tag, !1/!2/!3 (or p1-p3), urgent alarms, evening, and recurrence.
public struct NaturalLanguageParser: Sendable {
    public init() {}

    public func parse(
        _ input: String,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        ignoredTokenIDs: Set<String> = []
    ) -> ParsedTaskDraft {
        var tokens: [ParsedToken] = []
        var consumedRanges: [NSRange] = []

        var startDate: Date?
        var deadline: Date?
        var extractedTime: (hour: Int, minute: Int)?
        var isEvening = false
        var isUrgentAlarm = false
        var projectName: String?
        var tags: [String] = []
        var priority: TaskPriority = .none
        var recurrence: RecurrenceRule?

        let nsInput = input as NSString
        let fullRange = NSRange(location: 0, length: nsInput.length)

        func isOverlapping(_ range: NSRange) -> Bool {
            consumedRanges.contains { NSIntersectionRange($0, range).length > 0 }
        }

        func recordToken(kind: ParsedTokenKind, range: NSRange, label: String) -> Bool {
            guard !isOverlapping(range) else { return false }
            let raw = nsInput.substring(with: range)
            let token = ParsedToken(kind: kind, rawText: raw, displayLabel: label, nsRange: range)
            if ignoredTokenIDs.contains(token.id) {
                return false
            }
            tokens.append(token)
            consumedRanges.append(range)
            return true
        }

        // 1. Recurrence: "every N days/weeks/months/years after completion|done" or "every weekday|day|week|month|year"
        let recurrencePattern = #"(?i)\bevery\s+(?:(\d+)\s+)?(weekday|day|days|week|weeks|month|months|year|years)(?:\s+after\s+(?:completion|done))?\b"#
        if let regex = try? NSRegularExpression(pattern: recurrencePattern),
           let match = regex.firstMatch(in: input, range: fullRange) {
            let fullMatchRange = match.range(at: 0)
            let rawLower = nsInput.substring(with: fullMatchRange).lowercased()
            let interval: Int
            if match.range(at: 1).location != NSNotFound,
               let parsed = Int(nsInput.substring(with: match.range(at: 1))) {
                interval = max(1, parsed)
            } else {
                interval = 1
            }
            let unitToken = nsInput.substring(with: match.range(at: 2)).lowercased()
            let unit: RecurrenceUnit
            if unitToken.hasPrefix("weekday") {
                unit = .weekday
            } else if unitToken.hasPrefix("day") {
                unit = .day
            } else if unitToken.hasPrefix("week") {
                unit = .week
            } else if unitToken.hasPrefix("month") {
                unit = .month
            } else {
                unit = .year
            }
            let mode: RecurrenceMode = rawLower.contains("after ") ? .afterCompletion : .calendar
            let rule = RecurrenceRule(mode: mode, unit: unit, interval: interval)
            if recordToken(kind: .recurrence, range: fullMatchRange, label: rule.humanSummary) {
                recurrence = rule
            }
        }

        // 2. #Project (first occurrence)
        if let regex = try? NSRegularExpression(pattern: #"(?:^|\s)(#[\p{L}\p{N}_\-/]+)"#) {
            for match in regex.matches(in: input, range: fullRange) {
                let range = match.range(at: 1)
                let raw = nsInput.substring(with: range)
                if projectName == nil, recordToken(kind: .project, range: range, label: raw) {
                    projectName = String(raw.dropFirst())
                }
            }
        }

        // 3. @Tags (multiple supported)
        if let regex = try? NSRegularExpression(pattern: #"(?:^|\s)(@[\p{L}\p{N}_\-]+)"#) {
            for match in regex.matches(in: input, range: fullRange) {
                let range = match.range(at: 1)
                let raw = nsInput.substring(with: range)
                let tagName = String(raw.dropFirst())
                if recordToken(kind: .tag, range: range, label: raw) {
                    if !tags.contains(where: { $0.caseInsensitiveCompare(tagName) == .orderedSame }) {
                        tags.append(tagName)
                    }
                }
            }
        }

        // 4. Priority: !1 / !2 / !3 or p1 / p2 / p3 or !high / !med / !low
        if let regex = try? NSRegularExpression(pattern: #"(?i)(?:^|\s)(![123]|!high|!med|!low|\bp[123]\b)"#) {
            for match in regex.matches(in: input, range: fullRange) {
                let range = match.range(at: 1)
                let rawLower = nsInput.substring(with: range).lowercased()
                let parsedPriority: TaskPriority
                let label: String
                switch rawLower {
                case "!1", "p1", "!high":
                    parsedPriority = .high
                    label = "P1 · High"
                case "!2", "p2", "!med":
                    parsedPriority = .medium
                    label = "P2 · Medium"
                case "!3", "p3", "!low":
                    parsedPriority = .low
                    label = "P3 · Low"
                default:
                    parsedPriority = .none
                    label = ""
                }
                if parsedPriority != .none, priority == .none, recordToken(kind: .priority, range: range, label: label) {
                    priority = parsedPriority
                }
            }
        }

        // 5. Urgent alarm marker: !alarm or !urgent
        if let regex = try? NSRegularExpression(pattern: #"(?i)(?:^|\s)(!alarm|!urgent)"#) {
            if let match = regex.firstMatch(in: input, range: fullRange) {
                let range = match.range(at: 1)
                if recordToken(kind: .urgentAlarm, range: range, label: "AlarmKit Urgent") {
                    isUrgentAlarm = true
                }
            }
        }

        // 6. Explicit deadline: "due YYYY-MM-DD" or "due tomorrow" or "due today"
        if let regex = try? NSRegularExpression(pattern: #"(?i)\bdue\s+(\d{4}-\d{2}-\d{2}|tomorrow|today)\b"#) {
            if let match = regex.firstMatch(in: input, range: fullRange) {
                let range = match.range(at: 0)
                let targetWord = nsInput.substring(with: match.range(at: 1)).lowercased()
                if let resolved = resolveDateWord(targetWord, referenceDate: referenceDate, calendar: calendar) {
                    let label = "Due " + Self.shortDateLabel(resolved, referenceDate: referenceDate, calendar: calendar)
                    if recordToken(kind: .deadline, range: range, label: label) {
                        deadline = resolved
                    }
                }
            }
        }

        // 7. ISO date YYYY-MM-DD
        if startDate == nil,
           let regex = try? NSRegularExpression(pattern: #"\b(\d{4}-\d{2}-\d{2})\b"#),
           let match = regex.firstMatch(in: input, range: fullRange) {
            let range = match.range(at: 1)
            let iso = nsInput.substring(with: range)
            if let resolved = resolveISODate(iso, calendar: calendar) {
                if recordToken(kind: .date, range: range, label: Self.shortDateLabel(resolved, referenceDate: referenceDate, calendar: calendar)) {
                    startDate = resolved
                }
            }
        }

        // 8. Relative dates: "in N days/weeks", "tomorrow", "today", "tonight", "this evening", weekday
        if startDate == nil,
           let regex = try? NSRegularExpression(pattern: #"(?i)\bin\s+(\d+)\s+(day|days|week|weeks)\b"#),
           let match = regex.firstMatch(in: input, range: fullRange) {
            let range = match.range(at: 0)
            let count = Int(nsInput.substring(with: match.range(at: 1))) ?? 1
            let unit = nsInput.substring(with: match.range(at: 2)).lowercased()
            let component: Calendar.Component = unit.hasPrefix("week") ? .weekOfYear : .day
            if let resolved = calendar.date(byAdding: component, value: count, to: calendar.startOfDay(for: referenceDate)) {
                if recordToken(kind: .date, range: range, label: Self.shortDateLabel(resolved, referenceDate: referenceDate, calendar: calendar)) {
                    startDate = resolved
                }
            }
        }

        if startDate == nil,
           let regex = try? NSRegularExpression(pattern: #"(?i)\b(tomorrow|today|tonight|this evening)\b"#),
           let match = regex.firstMatch(in: input, range: fullRange) {
            let range = match.range(at: 1)
            let word = nsInput.substring(with: range).lowercased()
            let base = calendar.startOfDay(for: referenceDate)
            if word == "tomorrow", let resolved = calendar.date(byAdding: .day, value: 1, to: base) {
                if recordToken(kind: .date, range: range, label: "Tomorrow") {
                    startDate = resolved
                }
            } else if word == "tonight" || word == "this evening" {
                if recordToken(kind: .evening, range: range, label: "Tonight") {
                    startDate = base
                    isEvening = true
                }
            } else if word == "today" {
                if recordToken(kind: .date, range: range, label: "Today") {
                    startDate = base
                }
            }
        }

        if startDate == nil,
           let regex = try? NSRegularExpression(pattern: #"(?i)\b(?:(next)\s+)?(monday|mon|tuesday|tue|tues|wednesday|wed|thursday|thu|thur|thurs|friday|fri|saturday|sat|sunday|sun)\b"#),
           let match = regex.firstMatch(in: input, range: fullRange) {
            let range = match.range(at: 0)
            let forceNext = match.range(at: 1).location != NSNotFound
            let dayStr = nsInput.substring(with: match.range(at: 2)).lowercased()
            if let weekday = weekdayNumber(from: dayStr),
               let resolved = nextWeekday(weekday, after: referenceDate, forceNextWeek: forceNext, calendar: calendar) {
                if recordToken(kind: .date, range: range, label: Self.shortDateLabel(resolved, referenceDate: referenceDate, calendar: calendar)) {
                    startDate = resolved
                }
            }
        }

        // 9. Explicit time: "5pm", "5:30 pm", "9am", "17:00"
        if let regex = try? NSRegularExpression(pattern: #"(?i)\b(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b|\b(?:at\s+)?([01]?\d|2[0-3]):([0-5]\d)\b"#),
           let match = regex.firstMatch(in: input, range: fullRange) {
            let range = match.range(at: 0)
            var hour: Int?
            var minute = 0
            if match.range(at: 1).location != NSNotFound {
                let rawHour = Int(nsInput.substring(with: match.range(at: 1))) ?? 0
                if rawHour >= 1 && rawHour <= 12 {
                    if match.range(at: 2).location != NSNotFound {
                        minute = Int(nsInput.substring(with: match.range(at: 2))) ?? 0
                    }
                    let meridiem = nsInput.substring(with: match.range(at: 3)).lowercased()
                    if meridiem == "pm" {
                        hour = rawHour == 12 ? 12 : rawHour + 12
                    } else {
                        hour = rawHour == 12 ? 0 : rawHour
                    }
                }
            } else if match.range(at: 4).location != NSNotFound {
                hour = Int(nsInput.substring(with: match.range(at: 4)))
                minute = Int(nsInput.substring(with: match.range(at: 5))) ?? 0
            }

            if let h = hour, (0...23).contains(h), (0...59).contains(minute) {
                let label = String(format: "%02d:%02d", h, minute)
                if recordToken(kind: .time, range: range, label: label) {
                    extractedTime = (h, minute)
                }
            }
        }

        // Apply extracted time onto startDate (defaulting to today if only time was supplied)
        if let t = extractedTime {
            let base = startDate ?? calendar.startOfDay(for: referenceDate)
            if let combined = calendar.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: base) {
                startDate = combined
                if t.hour >= 18 {
                    isEvening = true
                }
            }
        }

        // Reconstruct clean title by removing consumed token ranges
        let sortedRanges = consumedRanges.sorted { $0.location > $1.location }
        let mutable = NSMutableString(string: input)
        for range in sortedRanges {
            mutable.replaceCharacters(in: range, with: " ")
        }
        let cleanTitle = (mutable as String)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let orderedTokens = tokens.sorted { $0.nsRange.location < $1.nsRange.location }
        return ParsedTaskDraft(
            rawInput: input,
            cleanTitle: cleanTitle.isEmpty ? input.trimmingCharacters(in: .whitespacesAndNewlines) : cleanTitle,
            startDate: startDate,
            deadline: deadline,
            isEvening: isEvening,
            isUrgentAlarm: isUrgentAlarm,
            projectName: projectName,
            tags: tags,
            priority: priority,
            recurrence: recurrence,
            tokens: orderedTokens
        )
    }

    private func resolveDateWord(_ word: String, referenceDate: Date, calendar: Calendar) -> Date? {
        let base = calendar.startOfDay(for: referenceDate)
        switch word {
        case "today": return base
        case "tomorrow": return calendar.date(byAdding: .day, value: 1, to: base)
        default: return resolveISODate(word, calendar: calendar)
        }
    }

    private func resolveISODate(_ iso: String, calendar: Calendar) -> Date? {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        return calendar.date(from: comps)
    }

    private func weekdayNumber(from str: String) -> Int? {
        switch str {
        case "sunday", "sun": return 1
        case "monday", "mon": return 2
        case "tuesday", "tue", "tues": return 3
        case "wednesday", "wed": return 4
        case "thursday", "thu", "thur", "thurs": return 5
        case "friday", "fri": return 6
        case "saturday", "sat": return 7
        default: return nil
        }
    }

    private func nextWeekday(_ target: Int, after date: Date, forceNextWeek: Bool, calendar: Calendar) -> Date? {
        let start = calendar.startOfDay(for: date)
        let current = calendar.component(.weekday, from: start)
        var delta = (target - current + 7) % 7
        if delta == 0 || forceNextWeek {
            delta += 7
        }
        return calendar.date(byAdding: .day, value: delta, to: start)
    }

    public static func shortDateLabel(_ date: Date, referenceDate: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: referenceDate) {
            return "Today"
        }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: referenceDate)),
           calendar.isDate(date, inSameDayAs: tomorrow) {
            return "Tomorrow"
        }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
}
