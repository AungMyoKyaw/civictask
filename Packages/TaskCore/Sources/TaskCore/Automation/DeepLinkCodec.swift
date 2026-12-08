import Foundation

public enum CivicTaskRoute: Equatable, Sendable {
    case view(SmartViewKind)
    case project(UUID)
    case task(UUID)
    case quickAdd(text: String?)
    case startFocus(taskID: UUID?, minutes: Int)
    case export(format: String)
}

public enum DeepLinkCodec {
    public static let scheme = "civictask"

    public static func parse(_ url: URL) -> CivicTaskRoute? {
        guard url.scheme?.lowercased() == scheme else { return nil }
        let host = url.host?.lowercased() ?? ""
        let pathParts = url.pathComponents.filter { $0 != "/" }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

        func query(_ name: String) -> String? {
            items.first(where: { $0.name.lowercased() == name.lowercased() })?.value
        }

        switch host {
        case "add", "quickadd":
            return .quickAdd(text: query("text") ?? query("title"))
        case "view":
            let name = pathParts.first?.lowercased() ?? query("name")?.lowercased() ?? "today"
            if let kind = SmartViewKind(rawValue: name) {
                return .view(kind)
            }
            return .view(.today)
        case "task":
            if let raw = pathParts.first ?? query("id"), let uuid = UUID(uuidString: raw) {
                return .task(uuid)
            }
            return nil
        case "project":
            if let raw = pathParts.first ?? query("id"), let uuid = UUID(uuidString: raw) {
                return .project(uuid)
            }
            return nil
        case "focus":
            let taskID = (query("task") ?? pathParts.first).flatMap { UUID(uuidString: $0) }
            let minutes = query("minutes").flatMap { Int($0) } ?? 25
            return .startFocus(taskID: taskID, minutes: max(1, minutes))
        case "export":
            return .export(format: query("format")?.lowercased() ?? "markdown")
        default:
            return nil
        }
    }

    public static func url(for route: CivicTaskRoute) -> URL {
        var comps = URLComponents()
        comps.scheme = scheme
        switch route {
        case .view(let kind):
            comps.host = "view"
            comps.path = "/\(kind.rawValue)"
        case .project(let id):
            comps.host = "project"
            comps.path = "/\(id.uuidString)"
        case .task(let id):
            comps.host = "task"
            comps.path = "/\(id.uuidString)"
        case .quickAdd(let text):
            comps.host = "add"
            if let text, !text.isEmpty {
                comps.queryItems = [URLQueryItem(name: "text", value: text)]
            }
        case .startFocus(let taskID, let minutes):
            comps.host = "focus"
            var queryItems = [URLQueryItem(name: "minutes", value: String(minutes))]
            if let taskID {
                queryItems.append(URLQueryItem(name: "task", value: taskID.uuidString))
            }
            comps.queryItems = queryItems
        case .export(let format):
            comps.host = "export"
            comps.queryItems = [URLQueryItem(name: "format", value: format)]
        }
        return comps.url ?? URL(string: "civictask://view/today")!
    }
}
