import Foundation
import SwiftData
import TaskCore
import Testing

@Suite("CivicTask SwiftData Persistence & Portability Suite")
@MainActor
struct PersistenceTests {
    @Test("CloudKit-safe in-memory container seeds and fetches all models cleanly")
    func testSeedAndFetch() throws {
        let container = CivicModelContainer.makeInMemory()
        let context = ModelContext(container)
        let service = WorkspaceService(modelContext: context)

        service.seedInitialWorkspaceIfEmpty()

        let projects = try context.fetch(FetchDescriptor<ProjectItem>())
        let tasks = try context.fetch(FetchDescriptor<TaskItem>())
        let filters = try context.fetch(FetchDescriptor<SmartFilterItem>())

        #expect(projects.count == 2)
        #expect(tasks.count == 4)
        #expect(filters.count == 2)
    }

    @Test("Natural-language task creation matches space-containing project names without duplicating")
    func testProjectDeduplication() throws {
        let container = CivicModelContainer.makeInMemory()
        let context = ModelContext(container)
        let service = WorkspaceService(modelContext: context)

        let existing = service.createProject(title: "CivicGrant Q1", isPublicGood: true)
        let created = service.createTask(fromNaturalLanguage: "Upload budget CSV tomorrow 5pm #CivicGrantQ1 !1")

        let projects = try context.fetch(FetchDescriptor<ProjectItem>())
        #expect(projects.count == 1)
        #expect(created.project?.id == existing.id)
        #expect(created.priority == .high)
    }

    @Test("Completing a recurring task spawns next occurrence with reset subtasks")
    func testRecurrenceSpawning() throws {
        let container = CivicModelContainer.makeInMemory()
        let context = ModelContext(container)
        let service = WorkspaceService(modelContext: context)

        let task = service.createTask(fromNaturalLanguage: "Rotate certs every 14 days after completion")
        let sub = service.addSubtask(to: task, title: "Verify hash")
        sub.isCompleted = true
        try context.save()

        service.toggleCompletion(task)

        let allTasks = try context.fetch(FetchDescriptor<TaskItem>())
        #expect(allTasks.count == 2)
        let next = try #require(allTasks.first(where: { $0.id != task.id }))
        #expect(next.status == .active)
        #expect(next.sortedSubtasks.count == 1)
        #expect(next.sortedSubtasks[0].isCompleted == false)
    }

    @Test("AC-1.2: Full lossless JSON export -> clean container import preserves tasks, filters, and focus sessions")
    func testLosslessJSONRoundTripIntoCleanStore() throws {
        let sourceContainer = CivicModelContainer.makeInMemory()
        let sourceContext = ModelContext(sourceContainer)
        let sourceService = WorkspaceService(modelContext: sourceContext)

        sourceService.seedInitialWorkspaceIfEmpty()
        let session = FocusSessionItem(taskTitle: "Grant Writing", plannedDurationSec: 1500, state: .completed)
        sourceContext.insert(session)
        try sourceContext.save()

        let exportedData = try sourceService.exportJSONData()

        let cleanContainer = CivicModelContainer.makeInMemory()
        let cleanContext = ModelContext(cleanContainer)
        let cleanService = WorkspaceService(modelContext: cleanContext)

        let importedTasks = try cleanService.importJSONData(exportedData)
        #expect(importedTasks == 4)

        let importedProjects = try cleanContext.fetch(FetchDescriptor<ProjectItem>())
        let importedFilters = try cleanContext.fetch(FetchDescriptor<SmartFilterItem>())
        let importedSessions = try cleanContext.fetch(FetchDescriptor<FocusSessionItem>())

        #expect(importedProjects.count == 2)
        #expect(importedFilters.count == 2)
        #expect(importedSessions.count == 1)
    }

    @Test("All 6 Public-Good starter templates instantiate cleanly in SwiftData")
    func testAllPublicGoodTemplatesInstantiate() throws {
        let container = CivicModelContainer.makeInMemory()
        let context = ModelContext(container)
        let service = WorkspaceService(modelContext: context)

        for template in PublicGoodTemplates.all {
            let proj = service.instantiateTemplate(template)
            #expect(proj.title == template.title)
            #expect(!proj.sortedHeadings.isEmpty)
        }

        let projects = try context.fetch(FetchDescriptor<ProjectItem>())
        #expect(projects.count == 6)
    }

    @Test("Drag reordering, Someday status, attachments, and batch completion work cleanly")
    func testReorderSomedayAttachmentsAndBatch() throws {
        let container = CivicModelContainer.makeInMemory()
        let context = ModelContext(container)
        let service = WorkspaceService(modelContext: context)

        let t1 = service.createTask(fromNaturalLanguage: "First task")
        let t2 = service.createTask(fromNaturalLanguage: "Second task")
        let t3 = service.createTask(fromNaturalLanguage: "Third task")

        service.reorderTask(t3.id, before: t1.id, in: [t1, t2, t3])
        #expect(t3.sortOrder < t1.sortOrder)

        service.moveTaskToSomeday(t2)
        #expect(t2.status == .someday)

        let att = service.addAttachment(to: t1, fileName: "spec.pdf", contentType: "com.adobe.pdf", data: Data("hello".utf8))
        #expect(att.byteCount == 5)
        #expect(t1.sortedAttachments.count == 1)

        service.batchComplete([t1, t3])
        #expect(t1.status == .completed)
        #expect(t3.status == .completed)
    }
}
