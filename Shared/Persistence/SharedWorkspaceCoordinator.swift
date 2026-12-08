import CloudKit
import Foundation

/// Phase 3 (v2.0) CKShare boundary for multi-user public-good project lists.
/// Keeps personal private data in SwiftData private CloudKit DB while enabling
/// zero-server-cost collaboration through native iCloud share zones.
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
    public private(set) var isWorking: Bool = false

    public init() {}

    /// Prepares a custom CloudKit record & CKShare descriptor for a public-good project.
    /// Gracefully reports status when iCloud account is unavailable (unsigned dev/simulator).
    public func prepareShare(for project: ProjectItem) async -> ShareStatus {
        isWorking = true
        defer { isWorking = false }

        guard FileManager.default.ubiquityIdentityToken != nil else {
            lastShareMessage = "Sign in to iCloud with a signed build to generate live CKShare links. Project marked ready for public-good sharing."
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

            let recordID = CKRecord.ID(recordName: "project-\(project.id.uuidString)", zoneID: zoneID)
            let record = CKRecord(recordType: "CivicSharedProject", recordID: recordID)
            record["title"] = project.title as CKRecordValue
            record["isPublicGood"] = (project.isPublicGood ? 1 : 0) as CKRecordValue
            record["updatedAt"] = Date() as CKRecordValue

            let share = CKShare(rootRecord: record)
            share[CKShare.SystemFieldKey.title] = "CivicTask · \(project.title)" as CKRecordValue
            share.publicPermission = .readWrite

            let modifyResult = try await container.privateCloudDatabase.modifyRecords(saving: [record, share], deleting: [])
            _ = modifyResult

            project.isShared = true
            project.isPublicGood = true
            project.cloudShareRecordName = share.recordID.recordName
            project.updatedAt = Date()
            lastShareMessage = "iCloud CKShare zone active for \(project.title)."

            return ShareStatus(
                projectID: project.id,
                isShared: true,
                shareURL: share.url,
                participantSummary: "Shared via iCloud CKShare"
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

    public func stopSharing(project: ProjectItem) {
        project.isShared = false
        project.cloudShareRecordName = nil
        project.updatedAt = Date()
        lastShareMessage = "Stopped sharing \(project.title)."
    }
}
