# CivicTask — Repository Agent Instructions

## Current Phase & Scope

- **Status:** Full multi-platform implementation authorized (Phases 1–3: `v1.0` Must-Have, `v1.1–v1.2` Good-to-Have, `v2.0` Premium).
- **Platforms:** Native macOS 15+, iOS 18+ (with iOS 26+ `AlarmKit` / Liquid Glass enhancements), and independent watchOS 11+ (Swift 6, SwiftUI, SwiftData + CloudKit, WidgetKit, ActivityKit, AppIntents, EventKit, AlarmKit).
- **Visual Authority:** Follow `DESIGN.md` (Soft Alabaster Light primary `#FAF9F6` / `#1C1B18`, Warm Dark parity `#111214`, OLED watchOS `#000000`, Flat Paper Ledger hairlines, `SF Pro` + `SF Mono` ledger metadata, surgical accent restraint).

## Engineering Standards

- **Shared Core:** Platform-agnostic domain models, natural-language parser, recurrence engine, filter evaluator, JSON/Markdown portability codec, public-good templates, and deep-link codec live in `Packages/TaskCore`.
- **CloudKit Compatibility Rules (Mandatory):**
  - Never use `@Attribute(.unique)` or `#Unique` on CloudKit-synced SwiftData models.
  - Declare every `@Relationship` property as optional with an explicit inverse and `.nullify` or `.cascade` delete rule (never `.deny`).
  - Provide default values for all non-optional stored properties.
  - Use an explicit App Group container (`group.com.aungmyokyaw.civictask`) so main apps, WidgetKit extensions, and AppIntents share a single store.
- **Quality Gate:** Enforce strict zero-error, zero-warning builds across `TaskCore`, `CivicTaskMac`, `CivicTaskiOS`, and `CivicTaskWatch`.
- **Build & Test Commands:**
  - `swift test --package-path Packages/TaskCore`
  - `xcodegen generate`
  - `xcodebuild build -project CivicTask.xcodeproj -scheme CivicTaskMac -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO`
  - `xcodebuild build -project CivicTask.xcodeproj -scheme CivicTaskiOS -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO`
  - `xcodebuild build -project CivicTask.xcodeproj -scheme CivicTaskWatch -destination 'generic/platform=watchOS Simulator' CODE_SIGNING_ALLOWED=NO`
- **Git Conventions:** Default branch is `master`. Keep commits focused and descriptive.
