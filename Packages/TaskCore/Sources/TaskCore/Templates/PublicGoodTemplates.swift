import Foundation

public struct PublicGoodTemplateTask: Equatable, Sendable {
    public let title: String
    public let notes: String
    public let headingTitle: String
    public let priority: TaskPriority
    public let isUrgentAlarm: Bool
    public let subtasks: [String]
    public let tags: [String]

    public init(
        title: String,
        notes: String = "",
        headingTitle: String,
        priority: TaskPriority = .none,
        isUrgentAlarm: Bool = false,
        subtasks: [String] = [],
        tags: [String] = []
    ) {
        self.title = title
        self.notes = notes
        self.headingTitle = headingTitle
        self.priority = priority
        self.isUrgentAlarm = isUrgentAlarm
        self.subtasks = subtasks
        self.tags = tags
    }
}

public struct PublicGoodTemplate: Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let summary: String
    public let category: PublicGoodCategory
    public let iconName: String
    public let colorHex: String
    public let headings: [String]
    public let tasks: [PublicGoodTemplateTask]

    public init(
        id: String,
        title: String,
        summary: String,
        category: PublicGoodCategory,
        iconName: String,
        colorHex: String,
        headings: [String],
        tasks: [PublicGoodTemplateTask]
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.category = category
        self.iconName = iconName
        self.colorHex = colorHex
        self.headings = headings
        self.tasks = tasks
    }

    public func instantiate(now: Date = Date()) -> (project: ProjectDTO, tasks: [TaskDTO]) {
        let headingDTOs = headings.enumerated().map { idx, name in
            SectionHeadingDTO(title: name, sortOrder: Double(idx))
        }
        let headingLookup = Dictionary(uniqueKeysWithValues: headingDTOs.map { ($0.title, $0.id) })

        let project = ProjectDTO(
            title: title,
            notes: summary,
            areaName: category.title,
            iconName: iconName,
            colorHex: colorHex,
            templateKey: id,
            isPublicGood: category.isPublicGood,
            isShared: false,
            sortOrder: 0,
            updatedAt: now,
            headings: headingDTOs
        )

        let taskDTOs = tasks.enumerated().map { idx, spec in
            TaskDTO(
                title: spec.title,
                notes: spec.notes,
                status: .active,
                startDate: idx == 0 ? now : nil,
                isUrgentAlarm: spec.isUrgentAlarm,
                priority: spec.priority,
                sortOrder: Double(idx),
                createdAt: now,
                updatedAt: now,
                projectID: project.id,
                headingID: headingLookup[spec.headingTitle],
                subtasks: spec.subtasks.enumerated().map { sIdx, sTitle in
                    SubtaskDTO(title: sTitle, sortOrder: Double(sIdx))
                },
                tagNames: spec.tags
            )
        }
        return (project, taskDTOs)
    }
}

public enum ProductivityTemplates {
    public static let personal: [PublicGoodTemplate] = [
        PublicGoodTemplate(
            id: "personal-weekly-review",
            title: "Weekly Review (GTD)",
            summary: "20-minute reset: clear Inbox, inspect 14-day horizon, prune stale tasks, pick 3 outcomes.",
            category: .personal,
            iconName: "sparkles",
            colorHex: "#9A6300",
            headings: ["Clear & Collect", "Review Horizon", "Choose Outcomes"],
            tasks: [
                PublicGoodTemplateTask(
                    title: "Process Inbox down to zero",
                    headingTitle: "Clear & Collect",
                    priority: .medium,
                    subtasks: ["Assign projects or Start Dates", "Move maybes to Someday", "Delete obsolete notes"],
                    tags: ["review"]
                ),
                PublicGoodTemplateTask(
                    title: "Scan Upcoming 14 days & Calendar commitments",
                    headingTitle: "Review Horizon",
                    priority: .medium,
                    subtasks: ["Check hard deadlines", "Block deep focus sessions"],
                    tags: ["planning"]
                ),
                PublicGoodTemplateTask(
                    title: "Select top 3 outcomes for the week",
                    headingTitle: "Choose Outcomes",
                    priority: .high,
                    tags: ["focus"]
                ),
            ]
        ),
        PublicGoodTemplate(
            id: "product-launch",
            title: "Product Launch Plan",
            summary: "Ship cleanly from final QA and landing page copy through launch-day checklist and post-launch follow-up.",
            category: .personal,
            iconName: "rocket",
            colorHex: "#1D5B9B",
            headings: ["Pre-Launch QA", "Launch Day", "Post-Launch"],
            tasks: [
                PublicGoodTemplateTask(
                    title: "Run end-to-end smoke test & freeze release build",
                    headingTitle: "Pre-Launch QA",
                    priority: .high,
                    subtasks: ["Verify onboarding flow", "Check crash logs", "Tag release commit"],
                    tags: ["shipping", "qa"]
                ),
                PublicGoodTemplateTask(
                    title: "Publish release notes, screenshots & announcement",
                    headingTitle: "Launch Day",
                    priority: .high,
                    isUrgentAlarm: true,
                    subtasks: ["Verify store metadata", "Post launch thread", "Monitor support inbox"],
                    tags: ["launch"]
                ),
                PublicGoodTemplateTask(
                    title: "Review first-48h metrics & triage user feedback",
                    headingTitle: "Post-Launch",
                    priority: .medium,
                    subtasks: ["Log top 3 friction points", "Schedule hotfix if needed"],
                    tags: ["feedback"]
                ),
            ]
        ),
        PublicGoodTemplate(
            id: "sprint-execution",
            title: "2-Week Sprint Board",
            summary: "Kanban-ready workflow for solo builders or small teams: Backlog, In Progress, Review, and Shipped.",
            category: .personal,
            iconName: "square.grid.2x2",
            colorHex: "#1F7A4C",
            headings: ["In Progress", "In Review", "Ready to Ship"],
            tasks: [
                PublicGoodTemplateTask(
                    title: "Define sprint goal and top 3 deliverables",
                    headingTitle: "In Progress",
                    priority: .high,
                    tags: ["sprint"]
                ),
                PublicGoodTemplateTask(
                    title: "Complete code review & automated test pass",
                    headingTitle: "In Review",
                    priority: .medium,
                    tags: ["review"]
                ),
                PublicGoodTemplateTask(
                    title: "Merge, deploy & write changelog entry",
                    headingTitle: "Ready to Ship",
                    priority: .medium,
                    tags: ["release"]
                ),
            ]
        ),
        PublicGoodTemplate(
            id: "trip-packing",
            title: "Trip & Travel Packing",
            summary: "Zero-stress travel checklist covering documents, tech gear, clothing, and pre-departure home checks.",
            category: .personal,
            iconName: "airplane",
            colorHex: "#59554E",
            headings: ["Documents & Essentials", "Tech & Gear", "Before Leaving"],
            tasks: [
                PublicGoodTemplateTask(
                    title: "Confirm passport, boarding pass & hotel bookings",
                    headingTitle: "Documents & Essentials",
                    priority: .high,
                    subtasks: ["Passport & ID", "Travel insurance PDF", "Offline maps downloaded"],
                    tags: ["travel"]
                ),
                PublicGoodTemplateTask(
                    title: "Pack chargers, power bank & travel adapter",
                    headingTitle: "Tech & Gear",
                    priority: .medium,
                    subtasks: ["USB-C cables", "Universal adapter", "Headphones charged"],
                    tags: ["travel"]
                ),
                PublicGoodTemplateTask(
                    title: "Lock up & check home before departure",
                    headingTitle: "Before Leaving",
                    priority: .medium,
                    subtasks: ["Take out trash", "Unplug appliances", "Set thermostat"],
                    tags: ["home"]
                ),
            ]
        ),
    ]

    public static var community: [PublicGoodTemplate] {
        PublicGoodTemplates.all.filter { $0.category.isPublicGood }
    }

    public static var all: [PublicGoodTemplate] {
        personal + community
    }
}

public enum PublicGoodTemplates {
    public static let all: [PublicGoodTemplate] = [
        PublicGoodTemplate(
            id: "oss-release-checklist",
            title: "Open-Source Release Checklist",
            summary: "End-to-end release governance for maintainers: security scan, changelog, CI matrix, SemVer tag, and public notes.",
            category: .openSource,
            iconName: "shippingbox",
            colorHex: "#1F7A4C",
            headings: ["Pre-Release Audit", "Build & Verification", "Publish & Announce"],
            tasks: [
                PublicGoodTemplateTask(
                    title: "Run license, dependency & secret hygiene scan",
                    notes: "Verify no credentials or proprietary assets are staged in working tree or git history.",
                    headingTitle: "Pre-Release Audit",
                    priority: .high,
                    subtasks: ["Check gitleaks / secret scan", "Verify SPDX license headers", "Update CHANGELOG.md"],
                    tags: ["oss", "security"]
                ),
                PublicGoodTemplateTask(
                    title: "Verify zero-warning CI matrix across all targets",
                    headingTitle: "Build & Verification",
                    priority: .high,
                    subtasks: ["Run unit test suite", "Compile release archive", "Verify reproducible build checksum"],
                    tags: ["ci", "qa"]
                ),
                PublicGoodTemplateTask(
                    title: "Cut signed SemVer tag & publish release notes",
                    headingTitle: "Publish & Announce",
                    priority: .medium,
                    subtasks: ["Create signed git tag", "Upload release artifacts", "Post release summary to community"],
                    tags: ["release"]
                ),
            ]
        ),
        PublicGoodTemplate(
            id: "community-event-runbook",
            title: "Community Event & Workshop Runbook",
            summary: "Accessible neighborhood event execution covering venue, speakers, day-of schedule, and post-event summary.",
            category: .communityCivic,
            iconName: "person.3",
            colorHex: "#1D5B9B",
            headings: ["Logistics & Access", "Day-Of Run of Show", "Follow-Up"],
            tasks: [
                PublicGoodTemplateTask(
                    title: "Confirm venue accessibility, power & seating layout",
                    headingTitle: "Logistics & Access",
                    priority: .high,
                    subtasks: ["Wheelchair access verified", "Audio/mic test", "Signage & wayfinding printed"],
                    tags: ["venue", "accessibility"]
                ),
                PublicGoodTemplateTask(
                    title: "Confirm volunteer check-in & speaker timeline",
                    headingTitle: "Day-Of Run of Show",
                    priority: .high,
                    isUrgentAlarm: true,
                    subtasks: ["Open doors 30m early", "Test presentation slides", "Assign timekeeper"],
                    tags: ["event", "volunteers"]
                ),
                PublicGoodTemplateTask(
                    title: "Publish open slides, photos & budget transparency log",
                    headingTitle: "Follow-Up",
                    priority: .medium,
                    subtasks: ["Export attendance count", "Share slide links", "Thank volunteers"],
                    tags: ["transparency"]
                ),
            ]
        ),
        PublicGoodTemplate(
            id: "volunteer-shift-roster",
            title: "Volunteer Shift & Mutual-Aid Coordination",
            summary: "Coordinated shift handoffs, intake triage, supplies, and safety escalation for community clinics and mutual aid.",
            category: .communityCivic,
            iconName: "hands.sparkles",
            colorHex: "#1F7A4C",
            headings: ["Preparation", "Active Shifts", "Handoff & Restock"],
            tasks: [
                PublicGoodTemplateTask(
                    title: "Confirm shift leads and emergency contact sheet",
                    headingTitle: "Preparation",
                    priority: .high,
                    subtasks: ["Morning lead confirmed", "Afternoon lead confirmed", "Backup volunteer on call"],
                    tags: ["volunteers", "safety"]
                ),
                PublicGoodTemplateTask(
                    title: "Pack essential supplies & first-aid inventory",
                    headingTitle: "Preparation",
                    priority: .medium,
                    subtasks: ["Drinking water & cups", "Masks & sanitizer", "Printed intake forms"],
                    tags: ["supplies"]
                ),
                PublicGoodTemplateTask(
                    title: "Log shift counts and restock shortages before handoff",
                    headingTitle: "Handoff & Restock",
                    priority: .medium,
                    subtasks: ["Record families served", "Note low-stock items", "Export Markdown log"],
                    tags: ["handoff"]
                ),
            ]
        ),
        PublicGoodTemplate(
            id: "nonprofit-grant-tracker",
            title: "Non-Profit Grant Application Tracker",
            summary: "Track eligibility, narrative drafts, endorsement letters, hard submission deadlines, and reporting.",
            category: .nonProfit,
            iconName: "doc.text",
            colorHex: "#B83227",
            headings: ["Eligibility & Budget", "Draft & Endorsements", "Submission & Reporting"],
            tasks: [
                PublicGoodTemplateTask(
                    title: "Verify grant criteria, ceiling & matching-fund rules",
                    headingTitle: "Eligibility & Budget",
                    priority: .high,
                    subtasks: ["Download RFP guidelines", "Draft itemized budget CSV", "Confirm fiscal sponsor"],
                    tags: ["funding", "budget"]
                ),
                PublicGoodTemplateTask(
                    title: "Collect community partner letters of support",
                    headingTitle: "Draft & Endorsements",
                    priority: .medium,
                    subtasks: ["Send draft template to partners", "Collect signed PDFs"],
                    tags: ["partners"]
                ),
                PublicGoodTemplateTask(
                    title: "Submit final application before portal cutoff",
                    notes: "Enable AlarmKit urgent alarm 2 hours before portal deadline.",
                    headingTitle: "Submission & Reporting",
                    priority: .high,
                    isUrgentAlarm: true,
                    subtasks: ["Upload narrative PDF", "Attach budget sheet", "Save submission receipt ID"],
                    tags: ["funding", "deadline"]
                ),
            ]
        ),
        PublicGoodTemplate(
            id: "educator-course-planner",
            title: "Educator & Course Module Planner",
            summary: "Organize open syllabus prep, lab assignments, office hours, grading rubrics, and end-of-term feedback.",
            category: .education,
            iconName: "book",
            colorHex: "#1D5B9B",
            headings: ["Lecture & Lab Prep", "Teaching Week", "Assessment"],
            tasks: [
                PublicGoodTemplateTask(
                    title: "Publish open lecture notes and starter lab repository",
                    headingTitle: "Lecture & Lab Prep",
                    priority: .medium,
                    subtasks: ["Upload slides PDF", "Verify starter code compiles", "Add accessibility alt-text"],
                    tags: ["teaching", "open-edu"]
                ),
                PublicGoodTemplateTask(
                    title: "Host student office hours & answer Q&A thread",
                    headingTitle: "Teaching Week",
                    priority: .medium,
                    tags: ["students"]
                ),
                PublicGoodTemplateTask(
                    title: "Grade submissions and publish anonymized rubric feedback",
                    headingTitle: "Assessment",
                    priority: .high,
                    subtasks: ["Review submissions", "Publish common mistakes guide"],
                    tags: ["grading"]
                ),
            ]
        ),
        PublicGoodTemplate(
            id: "personal-weekly-review",
            title: "Personal Weekly Review (GTD-Lite)",
            summary: "Calm 20-minute Sunday reset: clear Inbox, inspect 14-day horizon, prune stale tasks, pick 3 outcomes.",
            category: .personal,
            iconName: "sparkles",
            colorHex: "#9A6300",
            headings: ["Clear & Collect", "Review Horizon", "Choose Outcomes"],
            tasks: [
                PublicGoodTemplateTask(
                    title: "Process Inbox down to zero",
                    headingTitle: "Clear & Collect",
                    priority: .medium,
                    subtasks: ["Assign projects or Start Dates", "Delete obsolete notes"],
                    tags: ["review"]
                ),
                PublicGoodTemplateTask(
                    title: "Scan Upcoming 14 days & Apple Calendar commitments",
                    headingTitle: "Review Horizon",
                    priority: .medium,
                    subtasks: ["Check hard deadlines", "Block deep focus sessions"],
                    tags: ["planning"]
                ),
                PublicGoodTemplateTask(
                    title: "Select top 3 outcomes for the week",
                    headingTitle: "Choose Outcomes",
                    priority: .high,
                    tags: ["focus"]
                ),
            ]
        ),
    ]
}
