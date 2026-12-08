import Foundation
import SwiftData
import SwiftUI
import TaskCore

#if canImport(ActivityKit) && os(iOS)
import ActivityKit

public struct CivicFocusAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var remainingSeconds: Int
        public var totalSeconds: Int
        public var isPaused: Bool
        public var endDate: Date

        public init(remainingSeconds: Int, totalSeconds: Int, isPaused: Bool, endDate: Date) {
            self.remainingSeconds = remainingSeconds
            self.totalSeconds = totalSeconds
            self.isPaused = isPaused
            self.endDate = endDate
        }
    }

    public var taskID: String
    public var taskTitle: String
    public var projectTitle: String

    public init(taskID: String, taskTitle: String, projectTitle: String) {
        self.taskID = taskID
        self.taskTitle = taskTitle
        self.projectTitle = projectTitle
    }
}
#endif

@MainActor
@Observable
public final class FocusTimerStore {
    public static let shared = FocusTimerStore()

    public private(set) var activeSessionID: UUID?
    public private(set) var activeTaskID: UUID?
    public private(set) var activeTaskTitle: String = ""
    public private(set) var activeProjectTitle: String = ""
    public private(set) var totalSeconds: Int = 1500
    public private(set) var remainingSeconds: Int = 1500
    public private(set) var state: FocusSessionState = .idle
    public private(set) var startedAt: Date?

    private var timerTask: Task<Void, Never>?

    #if canImport(ActivityKit) && os(iOS)
    private var liveActivityID: String?
    #endif

    public init() {}

    public var isActive: Bool {
        state == .running || state == .paused
    }

    public var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return min(1.0, max(0.0, Double(totalSeconds - remainingSeconds) / Double(totalSeconds)))
    }

    public var formattedRemaining: String {
        let mins = remainingSeconds / 60
        let secs = remainingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    public func start(taskID: UUID?, taskTitle: String, projectTitle: String = "", minutes: Int = 25) {
        stop()
        let duration = max(60, minutes * 60)
        let sessionID = UUID()
        let now = Date()
        self.activeSessionID = sessionID
        self.activeTaskID = taskID
        self.activeTaskTitle = taskTitle.isEmpty ? "Focus Session" : taskTitle
        self.activeProjectTitle = projectTitle
        self.totalSeconds = duration
        self.remainingSeconds = duration
        self.startedAt = now
        self.state = .running

        persistSessionStart(sessionID: sessionID, taskID: taskID, title: activeTaskTitle, durationSec: duration, startedAt: now)
        startLiveActivityIfAvailable()
        startTicker()
    }

    public func pause() {
        guard state == .running else { return }
        state = .paused
        timerTask?.cancel()
        timerTask = nil
        persistSessionState(.paused, endedAt: nil)
        updateLiveActivityIfAvailable()
    }

    public func resume() {
        guard state == .paused else { return }
        state = .running
        persistSessionState(.running, endedAt: nil)
        updateLiveActivityIfAvailable()
        startTicker()
    }

    public func togglePause() {
        if state == .running {
            pause()
        } else if state == .paused {
            resume()
        }
    }

    public func finish() {
        timerTask?.cancel()
        timerTask = nil
        state = .completed
        persistSessionState(.completed, endedAt: Date())
        endLiveActivityIfAvailable()
    }

    public func stop() {
        timerTask?.cancel()
        timerTask = nil
        if activeSessionID != nil, state == .running || state == .paused {
            persistSessionState(.idle, endedAt: Date())
        }
        state = .idle
        activeSessionID = nil
        activeTaskID = nil
        activeTaskTitle = ""
        activeProjectTitle = ""
        endLiveActivityIfAvailable()
    }

    private func persistSessionStart(sessionID: UUID, taskID: UUID?, title: String, durationSec: Int, startedAt: Date) {
        let context = ModelContext(CivicModelContainer.shared)
        let item = FocusSessionItem(
            id: sessionID,
            taskID: taskID,
            taskTitle: title,
            plannedDurationSec: durationSec,
            startedAt: startedAt,
            state: .running
        )
        context.insert(item)
        try? context.save()
    }

    private func persistSessionState(_ newState: FocusSessionState, endedAt: Date?) {
        guard let sessionID = activeSessionID else { return }
        let context = ModelContext(CivicModelContainer.shared)
        let all = (try? context.fetch(FetchDescriptor<FocusSessionItem>())) ?? []
        if let existing = all.first(where: { $0.id == sessionID }) {
            existing.state = newState
            if let endedAt {
                existing.endedAt = endedAt
            }
            try? context.save()
        }
    }

    private func startTicker() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, self.state == .running else { break }
                if self.remainingSeconds > 0 {
                    self.remainingSeconds -= 1
                    if self.remainingSeconds % 15 == 0 {
                        self.updateLiveActivityIfAvailable()
                    }
                } else {
                    self.finish()
                    break
                }
            }
        }
    }

    private func startLiveActivityIfAvailable() {
        #if canImport(ActivityKit) && os(iOS)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attrs = CivicFocusAttributes(
            taskID: activeTaskID?.uuidString ?? UUID().uuidString,
            taskTitle: activeTaskTitle,
            projectTitle: activeProjectTitle
        )
        let contentState = CivicFocusAttributes.ContentState(
            remainingSeconds: remainingSeconds,
            totalSeconds: totalSeconds,
            isPaused: false,
            endDate: Date().addingTimeInterval(TimeInterval(remainingSeconds))
        )
        let content = ActivityContent(state: contentState, staleDate: contentState.endDate)
        liveActivityID = (try? Activity.request(attributes: attrs, content: content, pushType: nil))?.id
        #endif
    }

    private func updateLiveActivityIfAvailable() {
        #if canImport(ActivityKit) && os(iOS)
        guard let targetID = liveActivityID else { return }
        let contentState = CivicFocusAttributes.ContentState(
            remainingSeconds: remainingSeconds,
            totalSeconds: totalSeconds,
            isPaused: state == .paused,
            endDate: Date().addingTimeInterval(TimeInterval(remainingSeconds))
        )
        let content = ActivityContent(state: contentState, staleDate: contentState.endDate)
        Task.detached {
            if let activity = Activity<CivicFocusAttributes>.activities.first(where: { $0.id == targetID }) {
                await activity.update(content)
            }
        }
        #endif
    }

    private func endLiveActivityIfAvailable() {
        #if canImport(ActivityKit) && os(iOS)
        guard let targetID = liveActivityID else { return }
        liveActivityID = nil
        let finalState = CivicFocusAttributes.ContentState(
            remainingSeconds: 0,
            totalSeconds: totalSeconds,
            isPaused: false,
            endDate: Date()
        )
        let content = ActivityContent(state: finalState, staleDate: nil)
        Task.detached {
            if let activity = Activity<CivicFocusAttributes>.activities.first(where: { $0.id == targetID }) {
                await activity.end(content, dismissalPolicy: .immediate)
            }
        }
        #endif
    }
}
