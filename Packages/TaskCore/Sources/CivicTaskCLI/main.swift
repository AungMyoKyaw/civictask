import Foundation
import TaskCore

struct CivicTaskCLI {
    static func run(args: [String]) -> Int32 {
        let command = args.dropFirst().first ?? "help"
        let rest = Array(args.dropFirst(2))

        switch command {
        case "parse":
            let input = rest.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !input.isEmpty else {
                fputs("Usage: civictask parse <natural language task>\n", stderr)
                return 1
            }
            let draft = NaturalLanguageParser().parse(input)
            printDraftJSON(draft)
            return 0

        case "add":
            let noOpen = rest.contains("--no-open")
            let input = rest.filter { $0 != "--no-open" }.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !input.isEmpty else {
                fputs("Usage: civictask add [--no-open] <natural language task>\n", stderr)
                return 1
            }
            let draft = NaturalLanguageParser().parse(input)
            let url = DeepLinkCodec.url(for: .quickAdd(text: input))
            if !noOpen {
                openURL(url)
            }
            printDraftJSON(draft, deepLink: url.absoluteString)
            return 0

        case "view":
            let name = rest.first?.lowercased() ?? "today"
            let kind = SmartViewKind(rawValue: name) ?? .today
            let url = DeepLinkCodec.url(for: .view(kind))
            if !rest.contains("--no-open") {
                openURL(url)
            }
            print(url.absoluteString)
            return 0

        case "focus":
            var minutes = 25
            if let idx = rest.firstIndex(of: "--minutes"), idx + 1 < rest.count, let parsed = Int(rest[idx + 1]) {
                minutes = max(1, parsed)
            }
            let url = DeepLinkCodec.url(for: .startFocus(taskID: nil, minutes: minutes))
            if !rest.contains("--no-open") {
                openURL(url)
            }
            print(url.absoluteString)
            return 0

        case "templates":
            let summary = PublicGoodTemplates.all.map { tpl in
                [
                    "id": tpl.id,
                    "title": tpl.title,
                    "category": tpl.category.rawValue,
                    "sections": String(tpl.headings.count),
                    "tasks": String(tpl.tasks.count),
                ]
            }
            if let data = try? JSONSerialization.data(withJSONObject: summary, options: [.prettyPrinted, .sortedKeys]),
               let json = String(data: data, encoding: .utf8) {
                print(json)
            }
            return 0

        default:
            print("""
            CivicTask Local CLI (v1.0)
            Usage:
              civictask parse <text>                  Parse natural language into structured JSON
              civictask add [--no-open] <text>        Parse and open CivicTask quick capture
              civictask view <today|inbox|upcoming|logbook> [--no-open]
              civictask focus [--minutes 25] [--no-open]
              civictask templates                     List all 6 built-in Public-Good templates
            """)
            return 0
        }
    }

    private static func printDraftJSON(_ draft: ParsedTaskDraft, deepLink: String? = nil) {
        let iso = ISO8601DateFormatter()
        var obj: [String: Any] = [
            "rawInput": draft.rawInput,
            "cleanTitle": draft.cleanTitle,
            "priority": draft.priority.label,
            "isEvening": draft.isEvening,
            "isUrgentAlarm": draft.isUrgentAlarm,
            "tags": draft.tags,
        ]
        if let project = draft.projectName { obj["project"] = project }
        if let start = draft.startDate { obj["startDate"] = iso.string(from: start) }
        if let deadline = draft.deadline { obj["deadline"] = iso.string(from: deadline) }
        if let rec = draft.recurrence { obj["recurrence"] = rec.humanSummary }
        if let deepLink { obj["deepLink"] = deepLink }

        if let data = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]),
           let json = String(data: data, encoding: .utf8) {
            print(json)
        }
    }

    private static func openURL(_ url: URL) {
        #if os(macOS)
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        proc.arguments = [url.absoluteString]
        try? proc.run()
        #endif
    }
}

exit(CivicTaskCLI.run(args: CommandLine.arguments))
