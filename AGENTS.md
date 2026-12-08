# CivicTask — Repository Agent Instructions

## Current Phase & Scope Boundary

- **Status:** Documentation, product specification, and architecture planning only.
- **No implementation code yet:** Do not generate Swift source files, Xcode project files (`project.yml`, `.xcodeproj`), `Package.swift`, or build scripts until product implementation is explicitly authorized.
- Keep all repository planning and specification documents self-contained in this repository (`README.md`, `docs/`, `.product-foundry/`).

## Target Engineering Standards (When Implementation Begins)

- **Platforms:** Native macOS, iOS, and watchOS (Swift 6, SwiftUI, SwiftData + CloudKit, WidgetKit, ActivityKit, AppIntents, EventKit, AlarmKit).
- **Shared Core:** Place platform-agnostic domain models, natural-language parser, recurrence engine, and JSON/Markdown serializers in a shared Swift package (`Packages/TaskCore`).
- **CloudKit Compatibility Rules:**
  - Never use `@Attribute(.unique)` or `#Unique` on CloudKit-synced SwiftData models.
  - Declare every `@Relationship` property as optional with an explicit inverse and `.nullify` or `.cascade` delete rule (never `.deny`).
  - Use an explicit App Group container (`group.com.aungmyokyaw.civictask`) so app targets, WidgetKit extensions, and AppIntents share a single store.
- **Quality Gate:** Enforce zero compiler errors, zero compiler warnings, and zero SwiftLint warnings across all targets before completion.
- **Git Conventions:** Default branch is `master`. Keep commits focused and descriptive.
