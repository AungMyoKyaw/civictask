# Product Requirements Document (PRD): CivicTask

- **Product Name:** CivicTask
- **Repository:** `projects/life/civictask`
- **Target Platforms:** macOS, iOS (including iPadOS), watchOS (Apple Watch)
- **Version / Phase:** v1.0–v2.0 Product Specification (Pre-Implementation)
- **Date:** 2026-12-08
- **Status:** Draft for Review — Documentation Only (No Code)

---

## 1. Executive Summary & Vision

CivicTask is a native **macOS, iOS, and watchOS** task management application built around three core commitments:

1. **100% Free for Personal Use and Public Good:** Individual users and public-good initiatives (open-source maintainers, educators, students, non-profits, mutual-aid groups, and civic/community organizers) receive unrestricted access to **Must-Have**, **Good-to-Have**, and **Premium** features without paywalls, list caps, or subscription fatigue.
2. **Zero-Infrastructure-Cost Local-First Sync:** Personal and public-good tasks persist locally in an offline-first database and sync across Mac, iPhone, and standalone Apple Watch via the user's own iCloud (`CloudKit`) account—eliminating recurring per-user backend hosting costs.
3. **Open Data Portability & Apple-Native Craft:** Lossless export and import in **JSON** and **Markdown** ensures zero vendor lock-in, while native Apple frameworks (`SwiftUI`, `SwiftData`/`CloudKit`, standalone `watchOS`, `WidgetKit`, `ActivityKit`, `AppIntents`, `EventKit`, and `AlarmKit`) deliver sub-second performance across every screen.

---

## 2. Problem Statement & Market Opportunity

| Market Failure in 2026 | User Impact | CivicTask Solution |
| :--- | :--- | :--- |
| **Rising Recurring SaaS Fees** (Todoist at $60/yr; TickTick at $49.99/yr) | Individuals and non-profit/volunteer groups hit paywalls on basic lists, reminders, and calendar views. | Free forever for personal use and verified public-good initiatives; funded by commercial org tiers and voluntary supporters. |
| **Expensive Multi-Platform Silos** (Things 3 at $79.97 across Mac/iPhone/iPad + proprietary Things Cloud) | Users pay separately per Apple OS and cannot share lists or export open Markdown/JSON cleanly. | Single unified Apple ecosystem experience using native iCloud sync and open JSON/Markdown portability. |
| **Weak Apple Watch Execution** (tethered sync lag in Todoist; read-only watch app in Structured) | Users cannot capture or complete tasks reliably on Apple Watch when away from their iPhone. | Independent `watchOS` app with direct CloudKit sync, dictation/Scribble capture, and 1-tap Smart Stack widgets. |
| **Apple Reminders Ceiling** | Preinstalled Reminders lacks Mac global command-palette speed, Start Date vs. Deadline separation, focus timers, and open bulk export. | Preserves deep OS integration (`AppIntents`, `EventKit`, `AlarmKit`) while adding keyboard speed and structured project workflows. |

---

## 3. Target Personas & Jobs-to-be-Done

- **Persona A — Solo Personal Builder / Knowledge Worker:** Uses MacBook, iPhone, and Apple Watch; wants <2s global capture, Start Date vs. Deadline separation, Lock Screen / Dynamic Island focus timers, and standalone watch check-offs.
- **Persona B — Public-Good Organizer / OSS Maintainer / Educator:** Coordinates volunteer shifts, community events, grants, classroom plans, or open-source releases with zero software budget; needs starter templates, native iCloud list sharing (`CKShare`), and open Markdown/JSON reporting.
- **Persona C — Commercial Organization / Supporter:** For-profit company or power supporter using team governance, org audit exports, or managed webhook/AI relays—directly subsidizing free personal and public-good access.

---

## 4. Feature Tier Matrix (Must-Have vs. Good-to-Have vs. Premium)

| Tier | Release | macOS Scope | iOS Scope | watchOS Scope |
| :--- | :--- | :--- | :--- | :--- |
| **Must-Have (Core Foundation)** | `v1.0` | Global hotkey Quick-Add HUD; full keyboard navigation (`⌘N`, `⌘K`, `Space`); *Inbox / Today / Upcoming / Logbook*; Projects, Headings & Subtasks; Start Date vs. Deadline; offline CloudKit sync; lossless JSON & Markdown export/import. | Sub-2s task composer; swipe-to-complete & reschedule; *Inbox / Today / Upcoming / Logbook*; Projects, Headings & Subtasks; local notifications with snooze; Home & Lock Screen `WidgetKit` widgets; JSON & Markdown export/import. | **Standalone CloudKit sync** (works with iPhone offline/away); *Today* + pinned list views; 1-tap task completion; voice dictation, Scribble & keypad capture; watch notifications. |
| **Good-to-Have (Speed, Habits & Public-Good Kit)** | `v1.1–v1.2` | Natural-language parser (`date`, `time`, `#project`, `@tag`, `!priority`); completion-based & calendar recurrence; custom Smart Filters; Kanban board & list toggle; Menu Bar quick popover; Public-Good starter templates. | Natural-language parser; Action Button & Control Center (`ControlConfigurationIntent`) quick capture; Smart Lists; *This Evening* split; completion-based recurrence; Public-Good starter templates. | Interactive **Smart Stack & watch-face widgets** (1-tap complete without launching app); quick reschedule chips (`Today`, `Tonight`, `Tomorrow`, `+1h`); Action Button capture donation. |
| **Premium (Time, Alarms, Intelligence & Scale)** | `v2.0+` | `EventKit` two-way Apple Reminders bridge + Calendar time-blocking overlay; synced Focus/Pomodoro timer; `AppIntents` + local CLI/MCP automation bridge; `CKShare` multi-user public-good workspaces. | **`AlarmKit` Urgent Deadline Alarms** (breaks Silent/Focus modes) + **Dynamic Island / Lock Screen / StandBy Live Activities**; `AppIntents` (`IndexedEntity` Siri AI + Spotlight); `EventKit` calendar overlay; `CKShare` shared lists. | Live Activity / Focus timer wrist controls; watch-face complication shortcuts; Siri AI & Action Button next-action donation (`CompleteCurrentTask` / `StartFocus`). |

---

## 5. Functional Requirements

### 5.1 Must-Have (`v1.0` Launch Blockers)
- **FR-001 (Task Model):** Supports `title`, `notes` (Markdown), `status` (`inbox`, `active`, `completed`, `canceled`), `startDate`, `deadline`, `isEvening`, `priority` (`none`, `low`, `medium`, `high`), `sortOrder`, `createdAt`, `completedAt`, optional `project`, optional `heading`, `subtasks`, and `tags`.
- **FR-002 (Core Smart Views):** Deterministic *Inbox*, *Today* (split into *Today* + *This Evening*), *Upcoming*, *Projects* (grouped by *Areas* with collapsible *Section Headings*), and *Logbook*.
- **FR-003 (Subtasks & Checklists):** Ordered subtasks checkable independently without completing the parent task.
- **FR-004 (Offline-First Persistence & Sync):** Immediate local SQLite write (<50ms) and automatic private CloudKit sync across macOS, iOS, and watchOS.
- **FR-005 (macOS Global Quick-Add & Keyboard Control):** System-wide hotkey floating HUD plus complete keyboard navigation (`⌘N`, `⌘K` command palette, `Space` complete, `⌘D` schedule, `⌘⇧M` move).
- **FR-006 (iOS Widgets & Notifications):** Home Screen (Small/Medium/Large) and Lock Screen (Rectangular/Circular/Inline) interactive `WidgetKit` widgets plus local deadline notifications with snooze.
- **FR-007 (Standalone Apple Watch App):** Direct Wi-Fi/Cellular CloudKit sync independent of iPhone proximity; *Today* + pinned lists; 1-tap complete; voice dictation, Scribble, and keypad capture.
- **FR-008 (Lossless JSON & Markdown Export/Import):** Full workspace or per-project export/import in versioned JSON and Markdown (`- [ ]` / `- [x]` + YAML frontmatter) with deterministic deduplication.

### 5.2 Good-to-Have (`v1.1–v1.2`)
- **FR-009 (Natural-Language Input):** Inline live token parsing for dates/times, `#Project`, `@Tag`, and `!1`–`!3` priority with one-tap/Backspace revert to literal text.
- **FR-010 (Recurrence Engine):** Calendar-based schedules and *repeat-after-completion* rules that clone subtask templates onto new occurrences.
- **FR-011 (Custom Smart Filters):** Saved boolean queries over tags, projects, priority, and date windows pinned across Mac, iOS, and Watch complications.
- **FR-012 (Kanban & List Dual View):** Toggle projects between vertical grouped list and horizontal Kanban columns mapped to Section Headings.
- **FR-013 (System Quick-Entry Surfaces):** macOS Menu Bar popover, iOS Control Center widget (`ControlConfigurationIntent`), iPhone/Watch Action Button capture, and interactive watchOS Smart Stack widgets.
- **FR-014 (Public-Good Starter Templates):** Built-in one-click templates for community, non-profit, education, and open-source workflows.

### 5.3 Premium (`v2.0+` — Free for Personal & Public Good)
- **FR-015 (`AlarmKit` Urgent Deadline Alarms):** iOS 26+ system alarms via `AlarmManager` that break through Silent/Focus modes with Dynamic Island/Lock Screen countdowns and `LiveActivityIntent` actions (*Complete*, *Snooze 10m*), falling back to `.timeSensitive` notifications on macOS/watchOS.
- **FR-016 (Focus / Pomodoro Timer & Live Activities):** Cross-device Focus timer rendered via `ActivityKit` on Lock Screen, Dynamic Island, and StandBy.
- **FR-017 (`EventKit` Calendar & Reminders Bridge):** Overlay Apple Calendar events on *Today*/*Upcoming*, write optional time blocks, and sync non-destructively with a selected Apple Reminders list.
- **FR-018 (Apple Intelligence, Siri & Spotlight via `AppIntents`):** `IndexedEntity` CoreSpotlight indexing plus dynamic Action Button next-action donations.
- **FR-019 (Local macOS CLI / MCP Bridge):** Local `AppIntents` / URL-scheme / CLI interface for developer and AI-agent automation without cloud tokens.
- **FR-020 (`CKShare` Multi-User Shared Workspaces):** Share project lists via native iCloud share sheets with read-only or read-write permissions.

---

## 6. Non-Functional Requirements

- **NFR-001 (Cold Launch):** < 400 ms on Apple Silicon macOS, < 600 ms on iOS, < 900 ms on watchOS.
- **NFR-002 (Local Commit Latency):** < 50 ms UI state update and local SQLite write.
- **NFR-003 (watchOS Power Budget):** Batched delta CloudKit sync; defers non-urgent syncs below 15% battery or in Low Power Mode.
- **NFR-004 (Accessibility):** Full VoiceOver labels/rotors, Dynamic Type up to Accessibility XXL, High Contrast, and Reduce Motion support.
- **NFR-005 (Privacy):** Zero third-party analytics, ads, or behavioral tracking.
- **NFR-006 (Portability Fidelity):** 100% lossless JSON export -> clean import round-trip.

---

## 7. Anti-Goals & Risks

- **Anti-Goals:** No Notion-style block wiki bloat; no mandatory CivicTask cloud account; no Electron/WebView wrappers.
- **Key Risks & Mitigations:**
  1. *Apple `AlarmKit` entitlement review lead time* -> Apply in Phase 1; ship `.timeSensitive` notification fallback by default.
  2. *CloudKit schema rigidity* -> Enforce UUID keys without `@Attribute(.unique)` and optional relationships with explicit inverses from day one.
  3. *`SwiftData` lack of native `CKShare`* -> Use private CloudKit DB in `v1.0–v1.2` and isolate storage behind a repository boundary for `v2.0` `CKShare` zone support.
