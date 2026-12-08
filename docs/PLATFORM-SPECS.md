# Platform Specifications: macOS, iOS & watchOS

- **Status:** UX & System Integration Specification — Documentation Only
- **Date:** 2026-12-08

---

## 1. macOS Specification (`CivicTaskMac`)

### 1.1 Windowing & Ergonomics
- **Navigation Layout:** Three-column / two-column adaptive `NavigationSplitView` (Sidebar: Smart Views, Areas, Projects, Smart Filters; Main Pane: Task List or Kanban Board; Optional Inspector Drawer: Notes, Subtasks, Recurrence, Calendar block).
- **Global Quick-Add HUD:** Lightweight floating `NSPanel` triggered from any application via customizable global shortcut (default `⌃⌥Space`), supporting live natural-language parsing (`tomorrow 9am #Project @tag !1`) and `Return` to commit + dismiss without stealing focus from the previous app.
- **Menu Bar Companion:** Optional menu-bar extra showing remaining *Today* count, top tasks with 1-click completion, inline quick-add field, and active Focus timer countdown.

### 1.2 Keyboard-First Shortcuts (Must-Have)
| Action | Shortcut |
| :--- | :--- |
| New Task in Current View | `⌘N` |
| Global Quick-Add HUD | `⌃⌥Space` (customizable) |
| Command Palette / Quick Switcher | `⌘K` |
| Toggle Complete Selected Task(s) | `Space` or `⌘.` |
| Set Start Date / Deadline | `⌘S` / `⌘⇧D` |
| Move to Project | `⌘⇧M` |
| Toggle Kanban / List View | `⌘⇧B` |
| Start / Pause Focus Session | `⌘⇧F` |

### 1.3 Local Developer & AI Automation (`v2.0`)
- Exposes macOS `AppIntents` actions + a documented local CLI/URL-scheme bridge (`civictask://add?...`, local helper command for querying *Today*, adding tasks, and exporting Markdown) so developers and local coding agents can integrate workflows without external cloud tokens.

---

## 2. iOS & iPadOS Specification (`CivicTaskiOS`)

### 2.1 Core Mobile Flows
- **Thumb-First Capture:** Persistent floating quick-add button in the bottom-right corner opening a half-sheet composer with live natural-language token chips and instant project/date pills.
- **Gesture Grammar:**
  - Swipe right: Complete task (haptic confirmation + 3-second undo toast).
  - Swipe left: Quick reschedule (*Today*, *Tonight*, *Tomorrow*, *Pick Date*) or move project.
  - Long-press / drag-and-drop: Reorder tasks, move across Section Headings, or drag onto iPad split-screen calendar timeline.
- **Today + This Evening Split:** Keeps daytime focus lists short by letting users defer evening errands into a collapsible *This Evening* section.

### 2.2 Widgets, Controls & Live Activities
- **Home Screen Widgets (`WidgetKit`):** Small (*Today* count + top 2 tasks), Medium (*Today* interactive checklist with 1-tap `CompleteTaskIntent`), Large (full list + quick-add deep link).
- **Lock Screen Widgets:** Circular progress ring, Rectangular next-up task, Inline count summary.
- **Control Center & Action Button:** `ControlConfigurationIntent` quick-capture control; iPhone Action Button launches instant capture or executes the donated next action during Focus sessions.
- **`AlarmKit` & `ActivityKit` (`v2.0`, iOS 26+):**
  - Tasks marked **Urgent Alarm** register with `AlarmManager.shared.schedule(id:configuration:)` using `AlarmPresentation.Alert` + `StopTaskAlarmIntent` (`LiveActivityIntent`) to break through Silent and Focus modes.
  - Active Focus/Pomodoro sessions display live countdowns on Lock Screen, Dynamic Island, and StandBy with Pause / Complete actions.

---

## 3. watchOS Specification (`CivicTaskWatch`)

### 3.1 Standalone-First Principle
- Built as an **independent watchOS app** sharing the iCloud CloudKit container directly—never gated on iPhone Bluetooth reachability.
- Local SwiftData cache guarantees instant wrist launch (< 900 ms), syncing deltas automatically over Wi-Fi or cellular.

### 3.2 Wrist UX & Information Density
- **Primary Views:** *Today* (default launch view), *Inbox*, and up to 3 user-pinned Projects or Smart Filters accessible via vertical pagination/navigation stack.
- **1-Tap Completion:** Large hit targets (minimum 44 pt height) with immediate tactile haptic feedback and undo pill.
- **Fast Wrist Capture:** Dedicated  button and complication shortcut opening straight to voice dictation (with Scribble and keypad fallback) plus 1-tap quick date chips (`Today`, `Tonight`, `Tomorrow`, `+1h`).
- **Quick Reschedule:** Swipe or tap task detail for instant deferrals without complex date pickers.

### 3.3 Smart Stack Widgets, Complications & Action Button
- **Interactive Smart Stack Widget:** Displays top 2–3 *Today* tasks with direct 1-tap completion buttons without opening the full app.
- **Watch Face Complications:** Graphic Circular (remaining count ring), Graphic Rectangular (next task + time), Graphic Corner (remaining count).
- **Apple Watch Ultra Action Button:** Configurable to trigger instant voice task capture or complete the active Focus task via donated `AppIntents`.

---

## 4. Cross-Platform Apple Intelligence & `EventKit` Integration

- **CoreSpotlight & Siri AI (`IndexedEntity`):** Tasks conform to `IndexedEntity` mapping title, notes (`\.contentDescription`), project, and tags so Spotlight and Apple Intelligence resolve natural queries like *"Show my unpaid volunteer tasks due this week."*
- **`EventKit` Calendar & Reminders Bridge (`v2.0`):**
  - Requests explicit user permission via `EKEventStore.requestAccess(to: .event)` and `requestFullAccessToReminders()`.
  - Calendar overlay displays read-only daily events above *Today* tasks and optionally writes time-blocked focus slots.
  - Reminders bridge syncs non-destructively with a user-selected Apple Reminders list so Siri/CarPlay/HomePod voice captures land directly in CivicTask's *Inbox*.
