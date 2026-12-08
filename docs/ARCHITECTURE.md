# Architecture Specification: CivicTask (macOS, iOS, watchOS)

- **Status:** Architecture Blueprint — Documentation Only (No Source Code Generated)
- **Date:** 2026-12-08
- **Target Stack:** Swift 6, SwiftUI, SwiftData + CloudKit (with `v2.0` `CKShare` shared-zone boundary), WidgetKit, ActivityKit, AppIntents, EventKit, AlarmKit

---

## 1. Planned Repository & Target Layout

When implementation is authorized, CivicTask follows a single-repo multi-platform XcodeGen layout mirroring proven native Apple repos:

```text
civictask/
├── docs/                           # Product, architecture, platform & roadmap specs
├── design/                         # Visual & icon masters (when design phase begins)
├── Packages/
│   └── TaskCore/                   # Platform-agnostic Swift 6 package (zero UI deps)
│       ├── Domain/                 # Value types, recurrence rules, filter AST, validation
│       ├── Parser/                 # Deterministic natural-language input parser
│       ├── Portability/            # Lossless JSON (v1 schema) & Markdown codec
│       └── Templates/              # Public-Good starter template definitions
├── Shared/
│   ├── Persistence/                # SwiftData @Model schema, ModelContainer factory, repositories
│   ├── Sync/                       # CloudKit private DB coordinator + v2.0 CKShare adapter
│   ├── Intents/                    # AppIntents, IndexedEntity (Spotlight), AppShortcutsProvider
│   ├── Bridges/                    # EventKit (Calendar/Reminders) & AlarmKit / Notification scheduler
│   └── UI/                         # Shared SwiftUI views, tokens, accessibility modifiers
└── Apps/
    ├── CivicTaskMac/               # macOS app + Global Quick-Add HUD + Menu Bar + Widgets
    ├── CivicTaskiOS/               # iOS/iPadOS app + Widgets + Control Center + Live Activities
    └── CivicTaskWatch/             # Independent watchOS app + Smart Stack Widgets + Complications
```

---

## 2. Persistence & CloudKit Sync Design

### 2.1 Shared App Group & Container Strategy
- **App Group ID:** `group.com.aungmyokyaw.civictask`
- **iCloud Container ID:** `iCloud.com.aungmyokyaw.civictask`
- Every target (main apps, `WidgetKit` extensions, `ActivityKit` extensions, `AppIntents`, and standalone `watchOS` app) builds its `ModelContainer` from a single shared factory using:
  `ModelConfiguration("CivicTask", schema: schema, groupContainer: .identifier(appGroupID), cloudKitDatabase: .private(cloudKitID))`
- **Why:** Widgets and App Intents read/write the same SQLite store directly without cross-process IPC lag, while watchOS syncs over Wi-Fi/cellular directly with iCloud even when the iPhone is offline or out of Bluetooth range.

### 2.2 Mandatory CloudKit Schema Invariants
All persisted `@Model` classes must obey Apple's CloudKit sync constraints from day one:
1. **No `@Attribute(.unique)` or `#Unique`:** Deduplication is handled deterministically via client-generated `UUID` primary identifiers and import-merge logic.
2. **All Relationships Optional with Explicit Inverses:** Every `@Relationship` (e.g., `project: Project?`, `subtasks: [SubtaskItem]?`, `tags: [TagItem]?`) is optional and declares its inverse explicitly because CloudKit delivers record graphs in indeterminate order.
3. **Allowed Delete Rules Only:** Use `.cascade` (e.g., deleting a task deletes its subtasks) or `.nullify` (e.g., deleting a project unassigns tasks or moves them to archive); never use `.deny`.
4. **Default Values on All Non-Optional Attributes:** Every stored primitive carries a sensible default value to support lightweight schema evolution and partial CloudKit record hydration.

### 2.3 Core Persisted Entities

| Entity | Key Attributes | Relationships (All Optional) |
| :--- | :--- | :--- |
| **`TaskItem`** | `id: UUID`, `title: String`, `notes: String`, `statusRaw: String`, `startDate: Date?`, `deadline: Date?`, `isEvening: Bool`, `isUrgentAlarm: Bool`, `priority: Int`, `recurrenceData: Data?`, `estimatedMinutes: Int?`, `sortOrder: Double`, `createdAt: Date`, `updatedAt: Date`, `completedAt: Date?`, `eventKitReminderID: String?` | `project: Project?`, `heading: SectionHeading?`, `subtasks: [SubtaskItem]?`, `tags: [TagItem]?` |
| **`SubtaskItem`** | `id: UUID`, `title: String`, `isCompleted: Bool`, `sortOrder: Double`, `completedAt: Date?` | `task: TaskItem?` |
| **`Project`** | `id: UUID`, `title: String`, `notes: String`, `areaName: String?`, `iconName: String`, `colorHex: String`, `templateKey: String?`, `isArchived: Bool`, `sortOrder: Double`, `updatedAt: Date` | `tasks: [TaskItem]?`, `headings: [SectionHeading]?` |
| **`SectionHeading`** | `id: UUID`, `title: String`, `sortOrder: Double`, `isCollapsed: Bool` | `project: Project?`, `tasks: [TaskItem]?` |
| **`TagItem`** | `id: UUID`, `name: String`, `colorHex: String`, `sortOrder: Double` | `tasks: [TaskItem]?` |
| **`SmartFilter`** | `id: UUID`, `name: String`, `iconName: String`, `predicateJSON: Data`, `sortOrder: Double` | None |
| **`FocusSession`** | `id: UUID`, `taskID: UUID?`, `plannedDurationSec: Int`, `startedAt: Date`, `endedAt: Date?`, `stateRaw: String` | None |

---

## 3. `v2.0` Multi-User Sharing (`CKShare`) Strategy

Because `SwiftData` does not natively wrap `CKShare` shared databases:
- **`v1.0–v1.2`:** UI and domain services depend on a `TaskRepository` protocol backed by `SwiftData` + CloudKit private database ($0 server cost).
- **`v2.0`:** Shared public-good projects run in dedicated custom CloudKit zones managed through a `SharedWorkspaceSyncEngine` adapter (`CKSyncEngine` / `NSPersistentCloudKitContainer` shared store + `CKSharingSupported = true`), keeping personal data untouched while enabling zero-server-cost collaboration via Apple's native share sheets.

---

## 4. Conflict Resolution & Concurrency

- **Swift 6 Strict Concurrency:** UI state isolated to `@MainActor`; natural-language parsing, JSON/Markdown export/import, and `EventKit` reconciliation run inside dedicated `actor` / `@ModelActor` workers.
- **Sync Conflict Policy:** Field-level / record-level deterministic merge preferring latest `updatedAt`; completion state conflicts preserve `completed` if `completedAt` is newer than the competing edit, and checklist subtasks merge by `UUID` union rather than overwriting the full array.
- **Portability Schema Versioning:** JSON exports include `schemaVersion: 1`, `exportedAt`, and full entity UUIDs so re-imports are idempotent and support forward migrations.
