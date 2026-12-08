# CivicTask

Native **macOS**, **iOS**, and **watchOS** task manager built with Swift and SwiftUI — **100% free for personal use and public-good initiatives**.

> **Current Status:** Implemented across macOS (`CivicTaskMac`), iOS (`CivicTaskiOS`), and standalone watchOS (`CivicTaskWatch`) with shared `TaskCore` Swift 6 package, WidgetKit extensions, Focus Live Activities, AlarmKit urgent alarms, EventKit Calendar/Reminders bridge, VectorCraft App Icon, and zero-warning XcodeGen builds.

## Core Mission

CivicTask removes subscription paywalls and proprietary lock-in from personal and public-good task management while delivering first-class Apple platform craft:

- **Free for Personal Use & Public Good:** Individuals, open-source maintainers, non-profits, educators, and civic/community organizers get full access to **Must-Have**, **Good-to-Have**, and **Premium** features without subscriptions.
- **Zero-Backend-Cost Sync:** Personal and public-good tasks sync privately across Mac, iPhone, and standalone Apple Watch via the user's own iCloud (`CloudKit`) account.
- **Open Data Ownership:** One-click lossless export and import in **JSON** and **Markdown** so users always own their data.
- **System-Native Apple Integration:** Built around `SwiftData` + `CloudKit`, standalone `watchOS`, `WidgetKit`, `ActivityKit` Live Activities, `AppIntents` (Apple Intelligence, Siri, Spotlight, Action Button, Control Center), `EventKit`, and `AlarmKit`.

## Feature Tier Overview

| Tier | Capabilities | Personal & Public Good | Commercial / Supporter |
| :--- | :--- | :--- | :--- |
| **Must-Have (`v1.0`)** | Offline-first CloudKit sync across Mac/iPhone/Watch, Inbox/Today/Upcoming/Logbook, Projects & Subtasks, separate Start Date vs. Deadline, Mac global Quick-Add + keyboard navigation, iOS widgets, standalone watchOS capture & completion, JSON/Markdown export/import. | **100% Free** | Free / Supporter |
| **Good-to-Have (`v1.1–v1.2`)** | Natural-language parser (`date`, `time`, `#project`, `@tag`, `!priority`), completion-based & calendar recurrence, custom Smart Filters, Kanban/List toggle, Mac menu-bar popover, iOS Action Button & Control Center controls, watchOS Smart Stack widgets, Public-Good starter templates. | **100% Free** | Free / Supporter |
| **Premium (`v2.0+`)** | `AlarmKit` Focus-breaking deadline alarms, Dynamic Island / Lock Screen Live Activities, `EventKit` two-way Reminders & Calendar time-blocking, `AppIntents` Spotlight/Siri AI indexing & local CLI/MCP hooks, `CKShare` multi-user public-good lists. | **100% Free** | Paid Commercial / Org Tier |

## Documentation Map

1. [docs/PRD.md](docs/PRD.md) — Complete Product Requirements Document (personas, functional & non-functional requirements, data portability, anti-goals, risks).
2. [docs/MARKET-RESEARCH.md](docs/MARKET-RESEARCH.md) — 2026 Apple task-manager competitive landscape, feature gap analysis, and verified Apple SDK constraints.
3. [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — Multi-target Apple workspace architecture, SwiftData/CloudKit schema design, `CKShare` strategy, and sync conflict handling.
4. [docs/PLATFORM-SPECS.md](docs/PLATFORM-SPECS.md) — Detailed UX and system integration specifications for macOS, iOS, watchOS, and Apple Intelligence/automation.
5. [docs/PUBLIC-GOOD-MODEL.md](docs/PUBLIC-GOOD-MODEL.md) — Public-good eligibility policy, anti-abuse guardrails, commercial/supporter economics, and built-in starter templates.
6. [docs/ROADMAP-AND-ACCEPTANCE.md](docs/ROADMAP-AND-ACCEPTANCE.md) — Phased delivery roadmap (`v1.0` to `v2.0`), acceptance gates, and test plan.
