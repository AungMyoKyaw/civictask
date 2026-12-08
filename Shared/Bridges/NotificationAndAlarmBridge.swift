import Foundation
import SwiftData
import SwiftUI
import UserNotifications

#if canImport(AlarmKit) && os(iOS)
import AlarmKit
import AppIntents

@available(iOS 26.0, *)
public struct CivicTaskAlarmMetadata: AlarmMetadata, Codable, Hashable, Sendable {
    public var taskID: String
    public var projectTitle: String

    public init(taskID: String, projectTitle: String = "") {
        self.taskID = taskID
        self.projectTitle = projectTitle
    }
}

@available(iOS 26.0, *)
public struct StopTaskAlarmIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Complete Alarm Task"
    public static let description = IntentDescription("Stops the urgent CivicTask alarm and marks the task completed.")

    @Parameter(title: "Task ID")
    public var taskID: String

    public init() {
        self.taskID = ""
    }

    public init(taskID: String) {
        self.taskID = taskID
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        if let uuid = UUID(uuidString: taskID) {
            try? AlarmManager.shared.cancel(id: uuid)
            let context = ModelContext(CivicModelContainer.shared)
            let service = WorkspaceService(modelContext: context)
            let all = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
            if let task = all.first(where: { $0.id == uuid }), task.status != .completed {
                service.toggleCompletion(task)
            }
        }
        return .result()
    }
}
#endif

public final class NotificationActionDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    public static let shared = NotificationActionDelegate()

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        guard let rawID = userInfo["taskID"] as? String,
              let uuid = UUID(uuidString: rawID) else {
            return
        }

        let actionID = response.actionIdentifier
        let title = response.notification.request.content.body
        let subtitle = response.notification.request.content.subtitle

        if actionID == NotificationAndAlarmBridge.completeActionID {
            await MainActor.run {
                let context = ModelContext(CivicModelContainer.shared)
                let service = WorkspaceService(modelContext: context)
                let all = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
                if let task = all.first(where: { $0.id == uuid }), task.status != .completed {
                    service.toggleCompletion(task)
                }
            }
        } else if actionID == NotificationAndAlarmBridge.snooze10ActionID {
            await NotificationAndAlarmBridge.shared.scheduleAlert(
                taskID: uuid,
                title: title,
                projectTitle: subtitle.isEmpty ? nil : subtitle,
                fireDate: Date().addingTimeInterval(600),
                isUrgentAlarm: false
            )
        }
    }
}

@MainActor
public final class NotificationAndAlarmBridge {
    public static let shared = NotificationAndAlarmBridge()

    nonisolated public static let categoryIdentifier = "CIVICTASK_REMINDER"
    nonisolated public static let completeActionID = "CIVICTASK_COMPLETE"
    nonisolated public static let snooze10ActionID = "CIVICTASK_SNOOZE_10"

    public init() {}

    private var hasAppBundle: Bool {
        let ext = Bundle.main.bundleURL.pathExtension
        return ext == "app" || ext == "appex"
    }

    public func registerCategories() {
        guard hasAppBundle else { return }
        let complete = UNNotificationAction(
            identifier: Self.completeActionID,
            title: "Complete Task",
            options: []
        )
        let snooze = UNNotificationAction(
            identifier: Self.snooze10ActionID,
            title: "Snooze 10m",
            options: []
        )
        let category = UNNotificationCategory(
            identifier: Self.categoryIdentifier,
            actions: [complete, snooze],
            intentIdentifiers: [],
            options: []
        )
        let center = UNUserNotificationCenter.current()
        center.delegate = NotificationActionDelegate.shared
        center.setNotificationCategories([category])
    }

    public func requestNotificationPermission() async -> Bool {
        guard hasAppBundle else { return false }
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            if granted {
                registerCategories()
            }
            return granted
        } catch {
            return false
        }
    }

    public func scheduleAlert(
        taskID: UUID,
        title: String,
        projectTitle: String?,
        fireDate: Date,
        isUrgentAlarm: Bool
    ) async {
        guard fireDate > Date() else {
            cancelAlert(taskID: taskID)
            return
        }

        #if canImport(AlarmKit) && os(iOS)
        if isUrgentAlarm, #available(iOS 26.0, *) {
            let scheduledAlarmKit = await scheduleAlarmKit(
                taskID: taskID,
                title: title,
                projectTitle: projectTitle ?? "",
                fireDate: fireDate
            )
            if scheduledAlarmKit {
                return
            }
        }
        #endif

        await scheduleLocalNotification(
            taskID: taskID,
            title: title,
            projectTitle: projectTitle,
            fireDate: fireDate,
            timeSensitive: isUrgentAlarm
        )
    }

    public func cancelAlert(taskID: UUID) {
        guard hasAppBundle else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [taskID.uuidString])
        #if canImport(AlarmKit) && os(iOS)
        if #available(iOS 26.0, *) {
            try? AlarmManager.shared.cancel(id: taskID)
        }
        #endif
    }

    private func scheduleLocalNotification(
        taskID: UUID,
        title: String,
        projectTitle: String?,
        fireDate: Date,
        timeSensitive: Bool
    ) async {
        guard hasAppBundle else { return }
        let content = UNMutableNotificationContent()
        content.title = timeSensitive ? "Urgent Deadline" : "CivicTask"
        content.subtitle = projectTitle ?? ""
        content.body = title
        content.sound = .default
        content.categoryIdentifier = Self.categoryIdentifier
        content.userInfo = ["taskID": taskID.uuidString]
        if timeSensitive {
            content.interruptionLevel = .timeSensitive
        }

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: taskID.uuidString, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }

    #if canImport(AlarmKit) && os(iOS)
    @available(iOS 26.0, *)
    private func scheduleAlarmKit(
        taskID: UUID,
        title: String,
        projectTitle: String,
        fireDate: Date
    ) async -> Bool {
        let manager = AlarmManager.shared
        let authorized: Bool
        switch manager.authorizationState {
        case .authorized:
            authorized = true
        case .notDetermined:
            authorized = (try? await manager.requestAuthorization()) == .authorized
        case .denied:
            authorized = false
        @unknown default:
            authorized = false
        }
        guard authorized else { return false }

        let alertContent = AlarmPresentation.Alert(
            title: LocalizedStringResource(stringLiteral: title),
            stopButton: AlarmButton(
                text: "Complete",
                textColor: .white,
                systemImageName: "checkmark"
            ),
            secondaryButton: AlarmButton(
                text: "Snooze 10m",
                textColor: .white,
                systemImageName: "clock.arrow.circlepath"
            ),
            secondaryButtonBehavior: .countdown
        )
        let presentation = AlarmPresentation(alert: alertContent)
        let metadata = CivicTaskAlarmMetadata(taskID: taskID.uuidString, projectTitle: projectTitle)
        let attributes = AlarmAttributes<CivicTaskAlarmMetadata>(
            presentation: presentation,
            metadata: metadata,
            tintColor: Color(hex: 0xB83227)
        )
        let config = AlarmManager.AlarmConfiguration<CivicTaskAlarmMetadata>.alarm(
            schedule: .fixed(fireDate),
            attributes: attributes,
            stopIntent: StopTaskAlarmIntent(taskID: taskID.uuidString)
        )
        do {
            _ = try await manager.schedule(id: taskID, configuration: config)
            return true
        } catch {
            return false
        }
    }
    #endif
}
