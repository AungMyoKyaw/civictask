# CivicTask — Apple Ecosystem Design System (DESIGN.md)

## 1. Overview & Visual Direction

- **Product:** CivicTask — Native macOS, iOS, and watchOS task manager, 100% free for personal use and public good.
- **Visual Referent:** *Soft Alabaster Field Ledger + Apple 2026 Liquid Glass* — calm long-reading editorial paper (`#FAF9F6` canvas, `#1C1B18` ink) paired with Swiss ledger hairline structure, `SF Mono` metadata/dates/tags, and iOS/macOS 26 floating Liquid Glass chrome.
- **Core Principle:** Quiet paper neutrals carry ~92% of every screen so multi-hour reading and scanning stay glare-free; color is applied surgically so deadlines, selection, and active focus stand out without visual noise.

## 2. Color Tokens

```yaml
colors:
  light_primary:
    canvas: "#FAF9F6"
    surface: "#FFFFFF"
    surfaceElevated: "#FFFFFF"
    surfaceSubtle: "#F1EFEA"
    sidebarGlass: "#F1EFEA"
    glassStroke: "#DFDCD4"
    border: "#E2DFD7"
    hairline: "#EAE7DF"
    inkPrimary: "#1C1B18"
    inkSecondary: "#59554E"
    inkTertiary: "#757067"
    cobalt: "#1D5B9B"
    cobaltSoft: "#E8F0F8"
    crimson: "#B83227"
    crimsonSoft: "#FBECEB"
    emerald: "#1F7A4C"
    emeraldSoft: "#E8F5EE"
    amber: "#9A6300"
    amberSoft: "#FBF3E4"
  dark_secondary:
    canvas: "#111214"
    surface: "#181A1F"
    surfaceElevated: "#20232A"
    surfaceSubtle: "#252932"
    sidebarGlass: "#1A1C22"
    glassStroke: "#303542"
    border: "#2A2F3B"
    hairline: "#222630"
    inkPrimary: "#F4F3EF"
    inkSecondary: "#A3A19B"
    inkTertiary: "#74726C"
    cobalt: "#4D94FF"
    cobaltSoft: "#16263D"
    crimson: "#FF5A4E"
    crimsonSoft: "#331817"
    emerald: "#34C759"
    emeraldSoft: "#142B1D"
    amber: "#FFCC00"
    amberSoft: "#2E2610"
  watchos_oled:
    canvas: "#000000"
    surface: "#15171D"
    elevated: "#1E212A"
    border: "#2A2F3C"
    inkPrimary: "#F5F5F7"
    inkSecondary: "#A1A6B3"
    inkTertiary: "#6E7382"
    cobalt: "#4D94FF"
    cobaltSoft: "#15253B"
    crimson: "#FF5A4E"
    crimsonSoft: "#331716"
    emerald: "#34C759"
    emeraldSoft: "#13291B"
    amber: "#FFCC00"
    amberSoft: "#2D250F"
```

### Semantic Accent Restraint Rules
- **Surgical Ink Restraint:** Neutral `#59554E` / `#757067` ink and `#F1EFEA` subtle chips handle routine project labels, subtasks, and `Start: Today` dates so rows do not turn into rainbow pill walls.
- **Cobalt (`cobalt`):** Active selection, *Today* view accent, primary action controls, and keyboard focus ring.
- **Crimson (`crimson`):** Hard Deadlines and `AlarmKit` Urgent Alarm indicators.
- **Emerald (`emerald`):** Completed checkmarks, CloudKit sync confirmation, and Public-Good shared status.
- **Amber (`amber`):** Active Focus countdowns and *This Evening* markers.

## 3. Typography & Layout Rhythm

- **Primary Sans:** SF Pro (`Helvetica Neue` in FigCraft master for deterministic cross-machine rendering) for screen titles, task titles, and readable notes (`1.45×+` line height, `62–68ch` max line measure on inspector notes).
- **Ledger / Monospace:** `SF Mono` / `Menlo` for dates, deadlines, tags (`#CivicGrant`, `@funding`), timers, and keyboard shortcut badges with tabular alignment.
- **Flat Paper Ledger:** Continuous paper canvas (`#FAF9F6`) with `1px` hairline dividers between rows rather than heavy individual card boxes; elevation is reserved for the floating sidebar, Quick-Add HUD, selected row/inspector, and modals.
- **Appearance Policy:** Light-first primary across macOS and iOS (with matched warm-charcoal Dark Mode support for system appearance switching) and pure OLED black (`#000000`) on watchOS using matching semantic ink accents.

## 4. Iconography

- Vector SVG paths in `design/civictask.figcraft` mapped 1:1 to native **SF Symbols** (`tray`, `star.fill`, `calendar`, `checkmark.circle`, `folder`, `moon.stars`, `bell.badge`, `timer`, `plus`, `magnifyingglass`, `mic`, `icloud`, `person.2`, `square.grid.2x2`, `list.bullet`, `flag.fill`).
- **Hard Constraint:** Never use Unicode emoji as UI icons.

## 5. Prototype Surfaces in `design/civictask.figcraft`

1. **`01 Design System`:** Soft Alabaster light & warm-charcoal dark palettes, contrast-verified ledger typography, flat row vs. metadata hierarchy, and SF Symbol icon grid.
2. **`02 macOS`:** Flagship Soft Alabaster Light main window + inspector, Warm Dark main window for HIG parity, Project Kanban Board (Light), and Global Quick-Add HUD (`⌃⌥Space`) + Menu Bar Popover (Light).
3. **`03 iOS`:** Flagship Soft Alabaster Light Today view, Warm Dark Today view, Quick Add & live NLP composer sheet, and AlarmKit + Focus Live Activities + Home/Lock Screen Widgets & Control Center.
4. **`04 watchOS`:** OLED-black standalone Today, Voice Capture & quick reschedule chips, Focus timer ring, and Interactive Smart Stack & watch-face complications.
