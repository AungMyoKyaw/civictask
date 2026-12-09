import CloudKit
import Foundation
import SwiftData
import TaskCore

/// Phase 3 (v2.0) CKShare boundary for multi-user public-good project lists.
/// Keeps personal private data in SwiftData private CloudKit DB while replicating
/// shared project records and child tasks inside a dedicated CKRecordZone.
@MainActor
@Observable
public final class SharedWorkspaceCoordinator {
    public static let shared = SharedWorkspaceCoordinator()

    public struct ShareStatus: Equatable, Sendable {
        public let projectID: UUID
        public let isShared: Bool
        public let shareURL: URL?
        public let participantSummary: String
    }

    public private(set) var lastShareMessage: String = ""
    public private(set) var lastShareURL: URL?
    public private(set) var isWorking: Bool = false

    public init() {}

    public func prepareShare(for project: ProjectItem) async -> ShareStatus {
        isWorking = true
        defer { isWorking = false }

        guard FileManager.default.ubiquityIdentityToken != nil else {
            lastShareMessage = "Sign in to iCloud with a signed Release build to generate live CKShare links. Project marked ready for public-good sharing."
            project.isShared = true
            project.isPublicGood = true
            project.updatedAt = Date()
            return ShareStatus(
                projectID: project.id,
                isShared: true,
                shareURL: nil,
                participantSummary: "Ready for iCloud CKShare"
            )
        }

        let container = CKContainer(identifier: CivicConstants.cloudKitContainerID)
        do {
            let status = try await container.accountStatus()
            guard status == .available else {
                lastShareMessage = "iCloud account unavailable (status: \(status.rawValue))."
                return ShareStatus(projectID: project.id, isShared: project.isShared, shareURL: nil, participantSummary: "iCloud unavailable")
            }

            let zoneID = CKRecordZone.ID(zoneName: "CivicTaskSharedZone", ownerName: CKCurrentUserDefaultName)
            let zone = CKRecordZone(zoneID: zoneID)
            _ = try await container.privateCloudDatabase.save(zone)

            let rootRecordID = CKRecord.ID(recordName: "project-\(project.id.uuidString)", zoneID: zoneID)
            let rootRecord = CKRecord(recordType: "CivicSharedProject", recordID: rootRecordID)
            rootRecord["title"] = project.title as CKRecordValue
            rootRecord["notes"] = project.notes as CKRecordValue
            rootRecord["isPublicGood"] = (project.isPublicGood ? 1 : 0) as CKRecordValue
            rootRecord["updatedAt"] = Date() as CKRecordValue

            var recordsToSave: [CKRecord] = [rootRecord]

            // Replicate child tasks parented to rootRecord so CKShare covers the entire project graph
            for task in (project.tasks ?? []) {
                let taskRecordID = CKRecord.ID(recordName: "task-\(task.id.uuidString)", zoneID: zoneID)
                let taskRecord = CKRecord(recordType: "CivicSharedTask", recordID: taskRecordID)
                taskRecord.parent = CKRecord.Reference(recordID: rootRecordID, action: .none)
                taskRecord["projectID"] = project.id.uuidString as CKRecordValue
                taskRecord["title"] = task.title as CKRecordValue
                taskRecord["notes"] = task.notes as CKRecordValue
                taskRecord["statusRaw"] = task.statusRaw as CKRecordValue
                taskRecord["priorityRaw"] = task.priorityRaw as CKRecordValue
                taskRecord["updatedAt"] = task.updatedAt as CKRecordValue
                if let start = task.startDate { taskRecord["startDate"] = start as CKRecordValue }
                if let deadline = task.deadline { taskRecord["deadline"] = deadline as CKRecordValue }
                recordsToSave.append(taskRecord)
            }

            let share = CKShare(rootRecord: rootRecord)
            share[CKShare.SystemFieldKey.title] = "CivicTask · \(project.title)" as CKRecordValue
            share.publicPermission = .readWrite
            recordsToSave.append(share)

            _ = try await container.privateCloudDatabase.modifyRecords(saving: recordsToSave, deleting: [])

            project.isShared = true
            project.isPublicGood = true
            project.cloudShareRecordName = share.recordID.recordName
            project.updatedAt = Date()
            lastShareURL = share.url
            lastShareMessage = "Synced \((project.tasks ?? []).count) tasks to iCloud CKShare zone for \(project.title)."

            return ShareStatus(
                projectID: project.id,
                isShared: true,
                shareURL: share.url,
                participantSummary: "Shared via iCloud CKShare (\((project.tasks ?? []).count) tasks)"
            )
        } catch {
            lastShareMessage = "CKShare setup deferred: \(error.localizedDescription)"
            project.isShared = true
            project.isPublicGood = true
            return ShareStatus(
                projectID: project.id,
                isShared: true,
                shareURL: nil,
                participantSummary: "Marked Shared (Pending iCloud)"
            )
        }
    }

    public func pullSharedChanges(for project: ProjectItem, into modelContext: ModelContext) async -> Int {
        guard FileManager.default.ubiquityIdentityToken != nil else {
            lastShareMessage = "Sign in to iCloud to pull shared changes."
            return 0
        }
        isWorking = true
        defer { isWorking = false }

        let container = CKContainer(identifier: CivicConstants.cloudKitContainerID)
        let zoneID = CKRecordZone.ID(zoneName: "CivicTaskSharedZone", ownerName: CKCurrentUserDefaultName)
        let predicate = NSPredicate(format: "projectID == %@", project.id.uuidString)
        let query = CKQuery(recordType: "CivicSharedTask", predicate: predicate)

        do {
            let (matchResults, _) = try await container.privateCloudDatabase.records(matching: query, inZoneWith: zoneID)
            let existingTasks = Dictionary(uniqueKeysWithValues: (project.tasks ?? []).map { ($0.id, $0) })
            var updatedCount = 0

            for (_, result) in matchResults {
                guard case .success(let record) = result else { continue }
                let rawID = record.recordID.recordName.replacingOccurrences(of: "task-", with: "")
                guard let taskUUID = UUID(uuidString: rawID) else { continue }
                let title = (record["title"] as? String) ?? "Untitled Task"
                let notes = (record["notes"] as? String) ?? ""
                let statusRaw = (record["statusRaw"] as? String) ?? TaskStatus.active.rawValue
                let priorityRaw = (record["priorityRaw"] as? Int) ?? TaskPriority.none.rawValue
                let remoteUpdated = (record["updatedAt"] as? Date) ?? Date()
                let startDate = record["startDate"] as? Date
                let deadline = record["deadline"] as? Date

                if let local = existingTasks[taskUUID] {
                    if remoteUpdated > local.updatedAt {
                        local.title = title
                        local.notes = notes
                        local.statusRaw = statusRaw
                        local.priorityRaw = priorityRaw
                        local.startDate = startDate
                        local.deadline = deadline
                        local.updatedAt = remoteUpdated
                        updatedCount += 1
                    }
                } else {
                    let task = TaskItem(
                        id: taskUUID,
                        title: title,
                        notes: notes,
                        status: TaskStatus(rawValue: statusRaw) ?? .active,
                        startDate: startDate,
                        deadline: deadline,
                        priority: TaskPriority(rawValue: priorityRaw) ?? .none,
                        updatedAt: remoteUpdated,
                        project: project
                    )
                    modelContext.insert(task)
                    updatedCount += 1
                }
            }

            if updatedCount > 0 {
                WorkspaceService(modelContext: modelContext).saveAndNotify()
            }
            lastShareMessage = updatedCount > 0
                ? "Pulled \(updatedCount) shared update(s) for \(project.title)."
                : "Shared project \(project.title) is up to date."
            return updatedCount
        } catch {
            lastShareMessage = "Shared sync skipped: \(error.localizedDescription)"
            return 0
        }
    }

    public func stopSharing(project: ProjectItem) {
        project.isShared = false
        project.cloudShareRecordName = nil
        project.updatedAt = Date()
        lastShareURL = nil
        lastShareMessage = "Stopped sharing \(project.title)."
    }
}
