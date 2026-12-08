import Foundation

public enum PortabilityError: Error, LocalizedError, Equatable, Sendable {
    case unsupportedSchemaVersion(Int)
    case invalidUTF8
    case malformedArchive(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedSchemaVersion(let v):
            return "Unsupported CivicTask archive schema version \(v)."
        case .invalidUTF8:
            return "Could not decode archive text as UTF-8."
        case .malformedArchive(let detail):
            return "Malformed CivicTask archive: \(detail)"
        }
    }
}

public struct PortabilityCodec: Sendable {
    public init() {}

    // MARK: - Lossless JSON (v1 Schema)

    public func encodeJSON(_ snapshot: WorkspaceSnapshot) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(snapshot)
    }

    public func decodeJSON(_ data: Data) throws -> WorkspaceSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let snapshot = try decoder.decode(WorkspaceSnapshot.self, from: data)
        guard snapshot.schemaVersion <= WorkspaceSnapshot.currentSchemaVersion else {
            throw PortabilityError.unsupportedSchemaVersion(snapshot.schemaVersion)
        }
        return snapshot
    }

    // MARK: - Structured Markdown Export / Import

    public func encodeMarkdown(_ snapshot: WorkspaceSnapshot) -> String {
        let iso = ISO8601DateFormatter()
        var lines: [String] = []
        lines.append("---")
        lines.append("format: civictask-markdown")
        lines.append("schema_version: \(snapshot.schemaVersion)")
        lines.append("exported_at: \(iso.string(from: snapshot.exportedAt))")
        lines.append("public_good_category: \(snapshot.publicGoodCategory.rawValue)")
        lines.append("---")
        lines.append("")
        lines.append("# CivicTask Workspace Export")
        lines.append("")

        let projectsByID = Dictionary(uniqueKeysWithValues: snapshot.projects.map { ($0.id, $0) })

        // Inbox / unassigned tasks
        let unassigned = snapshot.tasks.filter { $0.projectID == nil || projectsByID[$0.projectID!] == nil }
        if !unassigned.isEmpty {
            lines.append("## Inbox")
            lines.append("")
            for task in unassigned {
                appendMarkdownTask(task, to: &lines, iso: iso)
            }
            lines.append("")
        }

        // Projects
        for project in snapshot.projects.sorted(by: { $0.sortOrder < $1.sortOrder }) {
            let suffix = project.isPublicGood ? " [public-good]" : ""
            lines.append("## Project: \(project.title)\(suffix)")
            if !project.notes.isEmpty {
                lines.append("> \(project.notes.replacingOccurrences(of: "\n", with: " "))")
            }
            lines.append("")

            let projectTasks = snapshot.tasks.filter { $0.projectID == project.id }
            let headingMap = Dictionary(uniqueKeysWithValues: project.headings.map { ($0.id, $0) })
            let unheaded = projectTasks.filter { $0.headingID == nil || headingMap[$0.headingID!] == nil }
            for task in unheaded {
                appendMarkdownTask(task, to: &lines, iso: iso)
            }

            for heading in project.headings.sorted(by: { $0.sortOrder < $1.sortOrder }) {
                lines.append("### \(heading.title)")
                for task in projectTasks where task.headingID == heading.id {
                    appendMarkdownTask(task, to: &lines, iso: iso)
                }
            }
            lines.append("")
        }

        return lines.joined(separator: "\n")
    }

    public func decodeMarkdown(_ markdown: String, referenceDate: Date = Date()) -> WorkspaceSnapshot {
        let iso = ISO8601DateFormatter()
        var category: PublicGoodCategory = .personal
        var projects: [ProjectDTO] = []
        var tasks: [TaskDTO] = []
        var tagSet: Set<String> = []

        var currentProjectIndex: Int?
        var currentHeadingID: UUID?
        var currentTaskIndex: Int?
        var inFrontmatter = false
        var lineIndex = 0

        let lines = markdown.components(separatedBy: .newlines)
        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if lineIndex == 0 && trimmed == "---" {
                inFrontmatter = true
                lineIndex += 1
                continue
            }
            if inFrontmatter {
                if trimmed == "---" {
                    inFrontmatter = false
                } else if trimmed.hasPrefix("public_good_category:") {
                    let val = trimmed.replacingOccurrences(of: "public_good_category:", with: "").trimmingCharacters(in: .whitespaces)
                    if let parsed = PublicGoodCategory(rawValue: val) {
                        category = parsed
                    }
                }
                lineIndex += 1
                continue
            }
            lineIndex += 1

            if trimmed.hasPrefix("## Inbox") {
                currentProjectIndex = nil
                currentHeadingID = nil
                currentTaskIndex = nil
                continue
            }

            if trimmed.hasPrefix("## Project:") {
                var title = trimmed.replacingOccurrences(of: "## Project:", with: "").trimmingCharacters(in: .whitespaces)
                var isPG = false
                if title.hasSuffix("[public-good]") {
                    isPG = true
                    title = title.replacingOccurrences(of: "[public-good]", with: "").trimmingCharacters(in: .whitespaces)
                }
                let project = ProjectDTO(
                    title: title,
                    isPublicGood: isPG,
                    sortOrder: Double(projects.count)
                )
                projects.append(project)
                currentProjectIndex = projects.count - 1
                currentHeadingID = nil
                currentTaskIndex = nil
                continue
            }

            if trimmed.hasPrefix("### "), let pIdx = currentProjectIndex {
                let headingTitle = String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespaces)
                let heading = SectionHeadingDTO(title: headingTitle, sortOrder: Double(projects[pIdx].headings.count))
                projects[pIdx].headings.append(heading)
                currentHeadingID = heading.id
                currentTaskIndex = nil
                continue
            }

            // Indented subtask: "  - [ ] ..." or "  - [x] ..."
            if (rawLine.hasPrefix("  - [ ] ") || rawLine.hasPrefix("  - [x] ") || rawLine.hasPrefix("  - [X] ")),
               let tIdx = currentTaskIndex {
                let done = rawLine.hasPrefix("  - [x] ") || rawLine.hasPrefix("  - [X] ")
                let subTitle = String(rawLine.dropFirst(8)).trimmingCharacters(in: .whitespaces)
                let subtask = SubtaskDTO(
                    title: subTitle,
                    isCompleted: done,
                    sortOrder: Double(tasks[tIdx].subtasks.count),
                    completedAt: done ? referenceDate : nil
                )
                tasks[tIdx].subtasks.append(subtask)
                continue
            }

            // Top-level task: "- [ ] ..." or "- [x] ..."
            if trimmed.hasPrefix("- [ ] ") || trimmed.hasPrefix("- [x] ") || trimmed.hasPrefix("- [X] ") {
                let done = trimmed.hasPrefix("- [x] ") || trimmed.hasPrefix("- [X] ")
                var remainder = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)

                var taskID = UUID()
                var startDate: Date?
                var deadline: Date?
                var priority: TaskPriority = .none
                var isUrgentAlarm = false
                var isEvening = false
                var taskTags: [String] = []

                // Parse optional inline metadata comment <!-- ... -->
                if let commentStart = remainder.range(of: "<!--"),
                   let commentEnd = remainder.range(of: "-->", range: commentStart.upperBound..<remainder.endIndex) {
                    let metaBlob = String(remainder[commentStart.upperBound..<commentEnd.lowerBound])
                    remainder = String(remainder[..<commentStart.lowerBound]).trimmingCharacters(in: .whitespaces)
                    for part in metaBlob.split(separator: ";") {
                        let kv = part.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                        guard kv.count == 2 else { continue }
                        switch kv[0] {
                        case "id":
                            if let uuid = UUID(uuidString: kv[1]) { taskID = uuid }
                        case "start":
                            startDate = iso.date(from: kv[1])
                        case "due":
                            deadline = iso.date(from: kv[1])
                        case "priority":
                            if let p = Int(kv[1]), let parsed = TaskPriority(rawValue: p) { priority = parsed }
                        case "alarm":
                            isUrgentAlarm = (kv[1] == "true")
                        case "evening":
                            isEvening = (kv[1] == "true")
                        case "tags":
                            taskTags = kv[1].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                        default:
                            break
                        }
                    }
                }

                for tg in taskTags { tagSet.insert(tg) }
                let projectID = currentProjectIndex.map { projects[$0].id }
                let task = TaskDTO(
                    id: taskID,
                    title: remainder,
                    status: done ? .completed : (projectID == nil && startDate == nil ? .inbox : .active),
                    startDate: startDate,
                    deadline: deadline,
                    isEvening: isEvening,
                    isUrgentAlarm: isUrgentAlarm,
                    priority: priority,
                    sortOrder: Double(tasks.count),
                    createdAt: referenceDate,
                    updatedAt: referenceDate,
                    completedAt: done ? referenceDate : nil,
                    projectID: projectID,
                    headingID: currentHeadingID,
                    subtasks: [],
                    tagNames: taskTags
                )
                tasks.append(task)
                currentTaskIndex = tasks.count - 1
                continue
            }

            // Indented note line "  > note text"
            if rawLine.hasPrefix("  > "), let tIdx = currentTaskIndex {
                let noteLine = String(rawLine.dropFirst(4))
                if tasks[tIdx].notes.isEmpty {
                    tasks[tIdx].notes = noteLine
                } else {
                    tasks[tIdx].notes += "\n" + noteLine
                }
            }
        }

        let tags = tagSet.sorted().enumerated().map { TagDTO(name: $1, sortOrder: Double($0)) }
        return WorkspaceSnapshot(
            exportedAt: referenceDate,
            publicGoodCategory: category,
            projects: projects,
            tags: tags,
            tasks: tasks
        )
    }

    private func appendMarkdownTask(_ task: TaskDTO, to lines: inout [String], iso: ISO8601DateFormatter) {
        let box = task.status == .completed ? "[x]" : "[ ]"
        var meta: [String] = ["id=\(task.id.uuidString)"]
        if let start = task.startDate { meta.append("start=\(iso.string(from: start))") }
        if let due = task.deadline { meta.append("due=\(iso.string(from: due))") }
        if task.priority != .none { meta.append("priority=\(task.priority.rawValue)") }
        if task.isUrgentAlarm { meta.append("alarm=true") }
        if task.isEvening { meta.append("evening=true") }
        if !task.tagNames.isEmpty { meta.append("tags=\(task.tagNames.joined(separator: ","))") }

        lines.append("- \(box) \(task.title) <!-- \(meta.joined(separator: "; ")) -->")
        if !task.notes.isEmpty {
            for noteLine in task.notes.components(separatedBy: .newlines) {
                lines.append("  > \(noteLine)")
            }
        }
        for sub in task.subtasks.sorted(by: { $0.sortOrder < $1.sortOrder }) {
            let subBox = sub.isCompleted ? "[x]" : "[ ]"
            lines.append("  - \(subBox) \(sub.title)")
        }
    }
}

/// Deterministic conflict-safe merger for imports and multi-device sync verification.
/// Prefers newer `updatedAt`, preserves completion if `completedAt` is newer,
/// and merges subtasks by UUID union rather than dropping concurrent additions.
public struct WorkspaceMerger: Sendable {
    public init() {}

    public func merge(existing: WorkspaceSnapshot, incoming: WorkspaceSnapshot) -> WorkspaceSnapshot {
        var projectsByID = Dictionary(uniqueKeysWithValues: existing.projects.map { ($0.id, $0) })
        for inc in incoming.projects {
            if let cur = projectsByID[inc.id] {
                projectsByID[inc.id] = inc.updatedAt >= cur.updatedAt ? inc : cur
            } else {
                projectsByID[inc.id] = inc
            }
        }

        var tagsByName = Dictionary(uniqueKeysWithValues: existing.tags.map { ($0.name.lowercased(), $0) })
        for inc in incoming.tags where tagsByName[inc.name.lowercased()] == nil {
            tagsByName[inc.name.lowercased()] = inc
        }

        var tasksByID = Dictionary(uniqueKeysWithValues: existing.tasks.map { ($0.id, $0) })
        for inc in incoming.tasks {
            if let cur = tasksByID[inc.id] {
                tasksByID[inc.id] = mergeTask(cur, inc)
            } else {
                tasksByID[inc.id] = inc
            }
        }

        var filtersByID = Dictionary(uniqueKeysWithValues: existing.smartFilters.map { ($0.id, $0) })
        for inc in incoming.smartFilters {
            filtersByID[inc.id] = inc
        }

        var sessionsByID = Dictionary(uniqueKeysWithValues: existing.focusSessions.map { ($0.id, $0) })
        for inc in incoming.focusSessions {
            sessionsByID[inc.id] = inc
        }

        return WorkspaceSnapshot(
            schemaVersion: WorkspaceSnapshot.currentSchemaVersion,
            exportedAt: max(existing.exportedAt, incoming.exportedAt),
            publicGoodCategory: incoming.publicGoodCategory != .personal ? incoming.publicGoodCategory : existing.publicGoodCategory,
            projects: Array(projectsByID.values).sorted { $0.sortOrder < $1.sortOrder },
            tags: Array(tagsByName.values).sorted { $0.sortOrder < $1.sortOrder },
            tasks: Array(tasksByID.values).sorted { $0.sortOrder < $1.sortOrder },
            smartFilters: Array(filtersByID.values).sorted { $0.sortOrder < $1.sortOrder },
            focusSessions: Array(sessionsByID.values).sorted { $0.startedAt > $1.startedAt }
        )
    }

    public func mergeTask(_ lhs: TaskDTO, _ rhs: TaskDTO) -> TaskDTO {
        var winner = rhs.updatedAt >= lhs.updatedAt ? rhs : lhs
        let loser = rhs.updatedAt >= lhs.updatedAt ? lhs : rhs

        // Preserve completion if either side has a newer completedAt timestamp
        let lhsDoneAt = lhs.status == .completed ? (lhs.completedAt ?? lhs.updatedAt) : nil
        let rhsDoneAt = rhs.status == .completed ? (rhs.completedAt ?? rhs.updatedAt) : nil
        if let lDate = lhsDoneAt, let rDate = rhsDoneAt {
            winner.status = .completed
            winner.completedAt = max(lDate, rDate)
        } else if let doneDate = lhsDoneAt ?? rhsDoneAt, doneDate >= winner.updatedAt {
            winner.status = .completed
            winner.completedAt = doneDate
        }

        // Union subtasks by UUID so concurrent additions on Mac and Watch never disappear
        var subMap = Dictionary(uniqueKeysWithValues: loser.subtasks.map { ($0.id, $0) })
        for sub in winner.subtasks {
            if let old = subMap[sub.id] {
                var mergedSub = sub
                if old.isCompleted && !sub.isCompleted {
                    let oldDone = old.completedAt ?? .distantPast
                    let newDone = sub.completedAt ?? .distantPast
                    if oldDone > newDone {
                        mergedSub.isCompleted = true
                        mergedSub.completedAt = old.completedAt
                    }
                }
                subMap[sub.id] = mergedSub
            } else {
                subMap[sub.id] = sub
            }
        }
        winner.subtasks = Array(subMap.values).sorted { $0.sortOrder < $1.sortOrder }

        // Union tags case-insensitively
        var mergedTags = winner.tagNames
        for t in loser.tagNames where !mergedTags.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) {
            mergedTags.append(t)
        }
        winner.tagNames = mergedTags

        return winner
    }
}
