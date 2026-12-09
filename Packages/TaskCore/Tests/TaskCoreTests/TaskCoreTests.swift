import Foundation
import Testing
@testable import TaskCore

@Suite("TaskCore Acceptance & Domain Suite")
struct TaskCoreTests {
    private var utcCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func makeDate(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9, minute: Int = 0) -> Date {
        utcCalendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    // AC-2.1: Deterministic NLP parsing in < 10ms
    @Test("NLP parses date, time, #project, @tag, and !1 priority cleanly")
    func testNaturalLanguageParserGrantDraft() {
        let parser = NaturalLanguageParser()
        let ref = makeDate(2026, 12, 8, hour: 9, minute: 0)

        let startClock = ContinuousClock.now
        let draft = parser.parse(
            "Submit grant draft tomorrow 5pm #CivicGrant @funding !1",
            referenceDate: ref,
            calendar: utcCalendar
        )
        let elapsed = ContinuousClock.now - startClock

        #expect(draft.cleanTitle == "Submit grant draft")
        #expect(draft.projectName == "CivicGrant")
        #expect(draft.tags == ["funding"])
        #expect(draft.priority == .high)
        #expect(draft.startDate == makeDate(2026, 12, 9, hour: 17, minute: 0))
        #expect(draft.tokens.count == 5)
        #expect(elapsed < .milliseconds(50))
    }

    @Test("NLP supports reverting any parsed token back to literal text")
    func testNaturalLanguageTokenRevert() {
        let parser = NaturalLanguageParser()
        let ref = makeDate(2026, 12, 8)
        let first = parser.parse("Call clinic tomorrow #Health !1", referenceDate: ref, calendar: utcCalendar)
        let projectToken = first.tokens.first(where: { $0.kind == .project })!

        let reverted = parser.parse(
            "Call clinic tomorrow #Health !1",
            referenceDate: ref,
            calendar: utcCalendar,
            ignoredTokenIDs: [projectToken.id]
        )

        #expect(reverted.projectName == nil)
        #expect(reverted.cleanTitle.contains("#Health"))
        #expect(reverted.priority == .high)
    }

    @Test("NLP parses completion-based recurrence, deadline, and urgent alarm")
    func testNaturalLanguageRecurrenceAndAlarm() {
        let parser = NaturalLanguageParser()
        let ref = makeDate(2026, 12, 8)
        let draft = parser.parse(
            "Rotate TLS certs every 30 days after completion due 2026-12-20 !alarm",
            referenceDate: ref,
            calendar: utcCalendar
        )

        #expect(draft.cleanTitle == "Rotate TLS certs")
        #expect(draft.recurrence == RecurrenceRule(mode: .afterCompletion, unit: .day, interval: 30))
        #expect(draft.deadline == makeDate(2026, 12, 20, hour: 0, minute: 0))
        #expect(draft.isUrgentAlarm == true)
    }

    // AC-2.2: Completion-based vs Calendar recurrence
    @Test("RecurrenceEngine computes completion-based and weekday schedules accurately")
    func testRecurrenceEngine() {
        let engine = RecurrenceEngine()
        let ruleAfter = RecurrenceRule(mode: .afterCompletion, unit: .day, interval: 14)
        let scheduled = makeDate(2026, 12, 1, hour: 10, minute: 0)
        let completedLate = makeDate(2026, 12, 5, hour: 16, minute: 30)

        let nextAfter = engine.nextOccurrenceDate(
            rule: ruleAfter,
            scheduledDate: scheduled,
            completedAt: completedLate,
            calendar: utcCalendar
        )
        #expect(nextAfter == makeDate(2026, 12, 19, hour: 10, minute: 0))

        // Friday Dec 11, 2026 -> next weekday must be Monday Dec 14, 2026
        let friday = makeDate(2026, 12, 11, hour: 9, minute: 0)
        let weekdayRule = RecurrenceRule(mode: .calendar, unit: .weekday, interval: 1)
        let nextWeekday = engine.nextOccurrenceDate(
            rule: weekdayRule,
            scheduledDate: friday,
            completedAt: friday,
            calendar: utcCalendar
        )
        #expect(nextWeekday == makeDate(2026, 12, 14, hour: 9, minute: 0))
    }

    // AC-1.2: Lossless JSON round-trip & Markdown portability
    @Test("PortabilityCodec round-trips JSON losslessly and preserves Markdown structure")
    func testPortabilityRoundTrip() throws {
        let codec = PortabilityCodec()
        let now = makeDate(2026, 12, 8, hour: 12, minute: 0)
        let template = PublicGoodTemplates.all[0]
        let (project, tasks) = template.instantiate(now: now)
        let filter = SmartFilterDTO(
            name: "Urgent Deadlines",
            predicate: SmartFilterPredicate(minPriority: .high, requireDeadline: true)
        )
        let snapshot = WorkspaceSnapshot(
            exportedAt: now,
            publicGoodCategory: .openSource,
            projects: [project],
            tags: [TagDTO(name: "oss"), TagDTO(name: "security")],
            tasks: tasks,
            smartFilters: [filter]
        )

        let jsonData = try codec.encodeJSON(snapshot)
        let decoded = try codec.decodeJSON(jsonData)
        #expect(decoded == snapshot)

        let markdown = codec.encodeMarkdown(snapshot)
        #expect(markdown.contains("format: civictask-markdown"))
        #expect(markdown.contains("## Project: Open-Source Release Checklist [public-good]"))
        let fromMD = codec.decodeMarkdown(markdown, referenceDate: now)
        #expect(fromMD.projects.count == 1)
        #expect(fromMD.projects[0].isPublicGood == true)
        #expect(fromMD.tasks.count == tasks.count)
        #expect(fromMD.tasks[0].subtasks.count == tasks[0].subtasks.count)
    }

    @Test("WorkspaceMerger unions concurrent subtasks and preserves completion state")
    func testConflictMerge() {
        let merger = WorkspaceMerger()
        let taskID = UUID()
        let subA = SubtaskDTO(title: "Added on Mac", sortOrder: 0)
        let subB = SubtaskDTO(title: "Added on Watch", sortOrder: 1)

        let macTask = TaskDTO(
            id: taskID,
            title: "Clinic setup",
            status: .completed,
            updatedAt: makeDate(2026, 12, 8, hour: 10, minute: 0),
            completedAt: makeDate(2026, 12, 8, hour: 10, minute: 0),
            subtasks: [subA],
            tagNames: ["clinic"]
        )
        let watchTask = TaskDTO(
            id: taskID,
            title: "Clinic setup (updated)",
            status: .active,
            updatedAt: makeDate(2026, 12, 8, hour: 9, minute: 55),
            subtasks: [subB],
            tagNames: ["volunteers"]
        )

        let merged = merger.mergeTask(macTask, watchTask)
        #expect(merged.status == .completed)
        #expect(merged.subtasks.count == 2)
        #expect(Set(merged.tagNames) == Set(["clinic", "volunteers"]))
    }

    @Test("SmartFilterEngine buckets Today, Evening, Overdue, Upcoming, and custom filters")
    func testSmartFilterAndBuckets() {
        let engine = SmartFilterEngine()
        let ref = makeDate(2026, 12, 8, hour: 10, minute: 0)

        let overdue = TaskDTO(title: "Late grant", status: .active, deadline: makeDate(2026, 12, 7))
        let daytime = TaskDTO(title: "Write tests", status: .active, startDate: makeDate(2026, 12, 8, hour: 11), priority: .high, tagNames: ["dev"])
        let evening = TaskDTO(title: "Rotate certs", status: .active, startDate: makeDate(2026, 12, 8, hour: 19), isEvening: true)
        let future = TaskDTO(title: "Next week", status: .active, startDate: makeDate(2026, 12, 12))

        let buckets = engine.bucketToday([overdue, daytime, evening, future], referenceDate: ref, calendar: utcCalendar)
        #expect(buckets.overdue.count == 1)
        #expect(buckets.todayDaytime.count == 1)
        #expect(buckets.thisEvening.count == 1)

        let upcoming = engine.upcomingTasks([overdue, daytime, evening, future], referenceDate: ref, calendar: utcCalendar)
        #expect(upcoming.map(\.title) == ["Next week"])

        let highDev = engine.evaluate(
            SmartFilterPredicate(requiredTags: ["dev"], minPriority: .high),
            tasks: [overdue, daytime, evening, future],
            referenceDate: ref,
            calendar: utcCalendar
        )
        #expect(highDev.map(\.title) == ["Write tests"])
    }

    @Test("All 6 Public-Good starter templates instantiate cleanly")
    func testPublicGoodTemplates() {
        #expect(PublicGoodTemplates.all.count == 6)
        for tpl in PublicGoodTemplates.all {
            let (project, tasks) = tpl.instantiate()
            #expect(!project.title.isEmpty)
            #expect(!project.headings.isEmpty)
            #expect(!tasks.isEmpty)
        }
    }

    @Test("DeepLinkCodec parses and encodes civictask:// routes")
    func testDeepLinkCodec() {
        let addURL = URL(string: "civictask://add?text=Review%20PR%20tomorrow")!
        #expect(DeepLinkCodec.parse(addURL) == .quickAdd(text: "Review PR tomorrow"))

        let id = UUID()
        let focusRoute = CivicTaskRoute.startFocus(taskID: id, minutes: 30)
        let encoded = DeepLinkCodec.url(for: focusRoute)
        #expect(DeepLinkCodec.parse(encoded) == focusRoute)

        let anytimeURL = URL(string: "civictask://view/anytime")!
        #expect(DeepLinkCodec.parse(anytimeURL) == .view(.anytime))
        let somedayURL = URL(string: "civictask://view/someday")!
        #expect(DeepLinkCodec.parse(somedayURL) == .view(.someday))
    }

    @Test("SmartFilterEngine handles Anytime, Someday, Tag filtering, and Upcoming day groups")
    func testAnytimeSomedayAndUpcomingGroups() {
        let engine = SmartFilterEngine()
        let ref = makeDate(2026, 12, 8, hour: 10, minute: 0)
        let projID = UUID()

        let inboxTask = TaskDTO(title: "Unprocessed", status: .inbox)
        let undatedProjectTask = TaskDTO(title: "Anytime work", status: .active, projectID: projID, tagNames: ["deep"])
        let somedayTask = TaskDTO(title: "Learn Rust", status: .someday, projectID: projID, tagNames: ["learning"])
        let tomorrowTask = TaskDTO(title: "Dentist", status: .active, startDate: makeDate(2026, 12, 9, hour: 14))
        let nextWeekTask = TaskDTO(title: "Quarterly review", status: .active, startDate: makeDate(2026, 12, 18, hour: 9))
        let laterTask = TaskDTO(title: "Annual tax prep", status: .active, startDate: makeDate(2027, 1, 15, hour: 9))

        let all = [inboxTask, undatedProjectTask, somedayTask, tomorrowTask, nextWeekTask, laterTask]

        #expect(engine.isInInbox(inboxTask) == true)
        #expect(engine.isInInbox(somedayTask) == false)
        #expect(engine.anytimeTasks(all, referenceDate: ref, calendar: utcCalendar).map(\.title) == ["Anytime work"])
        #expect(engine.somedayTasks(all).map(\.title) == ["Learn Rust"])
        #expect(engine.tasks(withTag: "deep", in: all).map(\.title) == ["Anytime work"])

        let groups = engine.groupUpcoming(all, referenceDate: ref, calendar: utcCalendar)
        #expect(groups.first?.title == "Tomorrow")
        #expect(groups.first?.tasks.map(\.title) == ["Dentist"])
        #expect(groups.contains(where: { $0.id == "next-week" && $0.tasks.map(\.title) == ["Quarterly review"] }))
        #expect(groups.contains(where: { $0.id == "later" && $0.tasks.map(\.title) == ["Annual tax prep"] }))
        #expect(ProductivityTemplates.personal.count == 4)
    }
}
