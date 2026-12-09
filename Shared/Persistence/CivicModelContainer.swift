import Foundation
import SwiftData

public enum CivicModelContainer {
    @MainActor
    public static let sharedUndoManager = UndoManager()

    private static let syncStatusLock = NSLock()
    nonisolated(unsafe) private static var _activeSyncStatus: String = "Initializing…"

    public static var activeSyncStatus: String {
        syncStatusLock.lock()
        defer { syncStatusLock.unlock() }
        return _activeSyncStatus
    }

    private static func setActiveSyncStatus(_ status: String) {
        syncStatusLock.lock()
        _activeSyncStatus = status
        syncStatusLock.unlock()
    }

    @MainActor
    public static let shared: ModelContainer = {
        let container = makeShared()
        container.mainContext.undoManager = sharedUndoManager
        return container
    }()

    public static var schema: Schema {
        Schema([
            ProjectItem.self,
            SectionHeading.self,
            TagItem.self,
            SubtaskItem.self,
            AttachmentItem.self,
            TaskItem.self,
            SmartFilterItem.self,
            FocusSessionItem.self,
        ])
    }

    /// Creates the shared SwiftData container backed by the App Group and private CloudKit database.
    /// Automatically degrades to local App Group storage (or local Documents store) when running
    /// unsigned in Simulator/CI without CloudKit entitlements, so builds and tests never crash.
    public static func makeShared(enableCloudKit: Bool = true) -> ModelContainer {
        ensureApplicationSupportDirectoryExists()
        let appGroupID = resolvedAppGroupID()

        if enableCloudKit, hasCloudKitEntitlement() {
            let cloudConfig = ModelConfiguration(
                "CivicTask",
                schema: schema,
                isStoredInMemoryOnly: false,
                allowsSave: true,
                groupContainer: appGroupID.map { .identifier($0) } ?? .automatic,
                cloudKitDatabase: .private(CivicConstants.cloudKitContainerID)
            )
            if let container = try? ModelContainer(for: schema, configurations: [cloudConfig]) {
                setActiveSyncStatus("iCloud Sync Active (CloudKit Private DB)")
                return container
            }
        }

        if let appGroupID {
            let groupLocalConfig = ModelConfiguration(
                "CivicTaskLocal",
                schema: schema,
                isStoredInMemoryOnly: false,
                allowsSave: true,
                groupContainer: .identifier(appGroupID),
                cloudKitDatabase: .none
            )
            if let container = try? ModelContainer(for: schema, configurations: [groupLocalConfig]) {
                setActiveSyncStatus("Local App Group (Sign Release build with Apple Team to enable iCloud)")
                return container
            }
        }

        let fallbackConfig = ModelConfiguration(
            "CivicTaskFallback",
            schema: schema,
            isStoredInMemoryOnly: false,
            allowsSave: true,
            cloudKitDatabase: .none
        )
        do {
            setActiveSyncStatus("Local Storage Only (Unsigned Debug Build)")
            return try ModelContainer(for: schema, configurations: [fallbackConfig])
        } catch {
            setActiveSyncStatus("In-Memory Fallback")
            return makeInMemory()
        }
    }

    public static func makeInMemory() -> ModelContainer {
        let config = ModelConfiguration(
            "CivicTaskMemory",
            schema: schema,
            isStoredInMemoryOnly: true,
            allowsSave: true,
            cloudKitDatabase: .none
        )
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to create in-memory CivicTask ModelContainer: \(error)")
        }
    }

    private static func ensureApplicationSupportDirectoryExists() {
        if let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            try? FileManager.default.createDirectory(at: appSupport, withIntermediateDirectories: true)
        }
    }

    private static func resolvedAppGroupID() -> String? {
        #if DEBUG && !os(macOS)
        return nil
        #else
        if let configured = Bundle.main.object(forInfoDictionaryKey: "CivicTaskAppGroupID") as? String,
           !configured.isEmpty,
           !configured.contains("$("),
           FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: configured) != nil {
            return configured
        }
        if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: CivicConstants.appGroupID) != nil {
            return CivicConstants.appGroupID
        }
        return nil
        #endif
    }

    private static func hasCloudKitEntitlement() -> Bool {
        #if DEBUG
        return false
        #else
        return FileManager.default.ubiquityIdentityToken != nil
        #endif
    }
}
