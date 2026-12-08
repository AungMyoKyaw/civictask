# Delivery Roadmap, Acceptance Gates & Test Plan

- **Status:** Delivery Plan — Documentation Only (Implementation Requires Explicit Authorization)
- **Date:** 2026-12-08

---

## 1. Phase-Gate Overview

| Phase | Target Release | Focus | Primary Gate |
| :--- | :--- | :--- | :--- |
| **Phase 0** | Current | Market research, PRD, Architecture, Platform specs, Repo init | Docs complete & approved (No source code yet) |
| **Phase 1** | `v1.0` (Must-Have) | Shared `TaskCore`, SwiftData + CloudKit sync, Mac/iOS/Watch core apps, JSON/Markdown export/import | Standalone Watch -> Mac sync & zero-loss portability |
| **Phase 2** | `v1.1–v1.2` (Good-to-Have) | Natural-language parser, recurrence engine, Smart Filters, Kanban, Menu Bar / Action Button / Smart Stack, Public-Good templates | Deterministic parser benchmarks & multi-OS ergonomics |
| **Phase 3** | `v2.0` (Premium) | `AlarmKit` Urgent Alarms, `ActivityKit` Focus Live Activities, `EventKit` Calendar/Reminders bridge, `AppIntents` Spotlight/Siri AI, `CKShare` shared lists, macOS CLI/MCP bridge | Entitlement verification, shared-zone sync integrity, E2E OS tests |

---

## 2. Detailed Milestones & Acceptance Criteria

### Phase 1 — `v1.0` Core Cross-Apple MVP (Must-Have)
- **Deliverables:**
  - `Packages/TaskCore` domain models, validation, and JSON/Markdown exporter & importer.
  - `Shared/Persistence` CloudKit-compliant SwiftData schema + App Group `ModelConfiguration`.
  - `CivicTaskMac`: Sidebar + Task List, Start Date vs. Deadline, Subtasks, Global Quick-Add HUD, full keyboard shortcuts.
  - `CivicTaskiOS`: Task CRUD, swipe gestures, local notifications with snooze, Home/Lock Screen `WidgetKit` widgets.
  - `CivicTaskWatch`: Standalone CloudKit sync, *Today* + pinned lists, 1-tap completion, voice/Scribble/keypad capture.
- **Acceptance Criteria:**
  - **AC-1.1:** Creating a task on Apple Watch while the paired iPhone is in Airplane Mode syncs via Wi-Fi to macOS and appears in *Today* automatically once connected.
  - **AC-1.2:** Exporting a seeded workspace (projects, headings, tasks, subtasks, tags, dates, notes) to JSON and importing into a clean container yields byte-equivalent logical state.
  - **AC-1.3:** Cold launch meets latency budgets (< 400 ms Mac, < 600 ms iOS, < 900 ms Watch) on reference hardware.
  - **AC-1.4:** Zero compiler errors, zero compiler warnings, and zero SwiftLint warnings across all 3 platform schemes.

### Phase 2 — `v1.1–v1.2` Ergonomics & Public-Good Kit (Good-to-Have)
- **Deliverables:**
  - Real-time natural-language parser (`date`, `time`, `#project`, `@tag`, `!priority`) with live revertible chips.
  - Calendar-based and completion-based recurrence engine preserving subtasks.
  - Custom Smart Filters + Kanban/List view toggle on macOS & iPadOS/iOS.
  - macOS Menu Bar popover, iOS Control Center widget, iPhone/Watch Action Button capture, watchOS interactive Smart Stack widgets.
  - 6 built-in Public-Good starter templates + onboarding attestation flow.
- **Acceptance Criteria:**
  - **AC-2.1:** Natural-language parser resolves `"Submit grant draft tomorrow 5pm #CivicGrant @funding !1"` into all 5 structured fields deterministically in < 10 ms with full unit-test coverage across timezones and DST boundaries.
  - **AC-2.2:** Completing a completion-based recurring task (`every 14 days after completion`) schedules the next instance 14 days from actual `completedAt` with reset subtasks.
  - **AC-2.3:** Tapping a task checkbox inside the watchOS Smart Stack widget completes the task and updates macOS/iOS without opening the Watch app.

### Phase 3 — `v2.0` Alarms, Live Activities, Intelligence & Collaboration (Premium)
- **Deliverables:**
  - `AlarmKit` urgent deadline alarms (iOS 26+) with `.timeSensitive` fallback on macOS/watchOS.
  - Synchronized Focus/Pomodoro timer with `ActivityKit` Live Activities (Lock Screen, Dynamic Island, StandBy) and watchOS wrist controls.
  - `EventKit` Calendar overlay/time-blocking and non-destructive Apple Reminders two-way bridge.
  - `AppIntents` `IndexedEntity` CoreSpotlight/Apple Intelligence registration + dynamic Action Button donation.
  - `CKShare` multi-user shared project zones for public-good teams + local macOS CLI/MCP hook.
- **Acceptance Criteria:**
  - **AC-3.1:** An urgent task alarm on iOS 26+ triggers through Silent/Focus modes and tapping *Complete* on the Lock Screen updates the task state across devices.
  - **AC-3.2:** Spotlight and Siri AI locate tasks by notes content and tag keywords via `IndexedEntity`.
  - **AC-3.3:** Two separate Apple IDs edit tasks concurrently in a `CKShare` public-good project without losing subtasks or corrupting sort order.

---

## 3. Verification & Quality Policy

- **Unit Tests (`TaskCoreTests`):** Pure Swift tests covering parser edge cases, recurrence math (leap years, DST, after-completion), filter predicates, and JSON/Markdown round-trips.
- **Persistence & Migration Tests:** In-memory + on-disk SwiftData tests verifying CloudKit schema compliance (no unique constraints, optional relationships, inverse integrity) and schema migration paths.
- **Multi-Platform CI Matrix:** Automated GitHub Actions build checks across `CivicTaskMac`, `CivicTaskiOS`, and `CivicTaskWatch` targets enforcing strict zero-error and zero-warning builds.
