import SwiftData
import SwiftUI
import TaskCore
import UniformTypeIdentifiers

public struct PortabilityView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    @State private var previewText: String = ""
    @State private var previewMode: String = "markdown"
    @State private var importInput: String = ""
    @State private var statusMessage: String = ""
    @State private var isImporterPresented: Bool = false

    public init() {}

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Import & Export")
                        .font(CivicTypography.screenTitle)
                        .foregroundStyle(palette.inkPrimary)
                    Text("Export or import your entire workspace as lossless JSON or structured Markdown.")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.inkSecondary)
                }

                HStack(spacing: 10) {
                    Picker("Format", selection: $previewMode) {
                        Text("Markdown (.md)").tag("markdown")
                        Text("Lossless JSON (.json)").tag("json")
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 320)
                    .onChange(of: previewMode) { _, _ in refreshPreview() }

                    ShareLink(item: previewText) {
                        Label("Export", systemImage: "square.and.arrow.up")
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(palette.cobalt))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)

                    Button {
                        isImporterPresented = true
                    } label: {
                        Label("Import File", systemImage: "square.and.arrow.down")
                            .font(.system(size: 13, weight: .medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(palette.surfaceSubtle))
                            .foregroundStyle(palette.inkPrimary)
                    }
                    .buttonStyle(.plain)
                }

                if !statusMessage.isEmpty {
                    Text(statusMessage)
                        .font(CivicTypography.ledgerMeta)
                        .foregroundStyle(palette.emerald)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("EXPORT PREVIEW")
                        .font(CivicTypography.sectionHeader)
                        .foregroundStyle(palette.inkTertiary)

                    ScrollView {
                        Text(previewText)
                            .font(CivicTypography.ledgerMeta)
                            .foregroundStyle(palette.inkPrimary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                    }
                    .frame(height: 200)
                    .background(RoundedRectangle(cornerRadius: 10).fill(palette.surface))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(palette.border, lineWidth: 1))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("QUICK IMPORT (PASTE MARKDOWN OR JSON)")
                        .font(CivicTypography.sectionHeader)
                        .foregroundStyle(palette.inkTertiary)

                    TextEditor(text: $importInput)
                        .font(CivicTypography.ledgerMeta)
                        .scrollContentBackground(.hidden)
                        .frame(height: 110)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 10).fill(palette.surface))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(palette.border, lineWidth: 1))

                    Button("Merge Into Workspace") {
                        importPastedText()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(importInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(20)
        }
        .background(palette.canvas)
        .onAppear(perform: refreshPreview)
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: [.json, .plainText, UTType(filenameExtension: "md") ?? .plainText]
        ) { result in
            switch result {
            case .success(let url):
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    let service = WorkspaceService(modelContext: modelContext)
                    if let count = try? service.importJSONData(data) {
                        statusMessage = "Merged \(count) new tasks from JSON."
                    } else if let md = String(data: data, encoding: .utf8) {
                        let count = service.importMarkdownText(md)
                        statusMessage = "Merged \(count) new tasks from Markdown."
                    }
                    refreshPreview()
                }
            case .failure(let error):
                statusMessage = "Import error: \(error.localizedDescription)"
            }
        }
    }

    private func refreshPreview() {
        let service = WorkspaceService(modelContext: modelContext)
        if previewMode == "json" {
            if let data = try? service.exportJSONData(), let str = String(data: data, encoding: .utf8) {
                previewText = str
            }
        } else {
            previewText = service.exportMarkdownText()
        }
    }

    private func importPastedText() {
        let service = WorkspaceService(modelContext: modelContext)
        let trimmed = importInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("{"), let data = trimmed.data(using: .utf8), let count = try? service.importJSONData(data) {
            statusMessage = "Merged \(count) new tasks from pasted JSON."
        } else {
            let count = service.importMarkdownText(trimmed)
            statusMessage = "Merged \(count) new tasks from pasted Markdown."
        }
        importInput = ""
        refreshPreview()
    }
}

public struct SettingsAndIntegrationsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    @State private var settings = CivicSettings.shared
    @State private var eventKit = EventKitBridge.shared
    @State private var syncStatus: String = ""

    public init() {}

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        #if os(macOS)
        TabView {
            generalForm
                .tabItem { Label("General", systemImage: "gearshape") }
            integrationsForm
                .tabItem { Label("Integrations", systemImage: "calendar.badge.clock") }
            PortabilityView()
                .tabItem { Label("Data & Export", systemImage: "arrow.up.arrow.down.circle") }
            aboutView
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 560, height: 460)
        #else
        Form {
            generalSections
            integrationSections
            syncSection
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(palette.canvas)
        #endif
    }

    private var generalForm: some View {
        Form {
            generalSections
            syncSection
        }
        .formStyle(.grouped)
    }

    private var integrationsForm: some View {
        Form {
            integrationSections
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private var generalSections: some View {
        Section("Appearance") {
            Picker("Theme", selection: $settings.appearance) {
                ForEach(AppearancePreference.allCases) { pref in
                    Text(pref.title).tag(pref)
                }
            }
        }

        Section("Focus Timer") {
            Stepper("Default Session: \(settings.defaultFocusMinutes) min", value: $settings.defaultFocusMinutes, in: 5...120, step: 5)
        }
    }

    @ViewBuilder
    private var integrationSections: some View {
        Section("Apple Calendar") {
            Toggle("Show Calendar Events in Today & Upcoming", isOn: $settings.showCalendarOverlay)

            Button("Connect Apple Calendar") {
                Task {
                    let ok = await eventKit.requestCalendarAccess()
                    syncStatus = ok ? "Apple Calendar connected." : "Calendar access not granted."
                }
            }
        }

        Section("Apple Reminders (Two-Way Sync)") {
            Toggle("Enable Reminders Bridge", isOn: $settings.remindersBridgeEnabled)
            if settings.remindersBridgeEnabled {
                TextField("Reminders List Name", text: $settings.remindersBridgeListName)
                Button("Sync Reminders Now") {
                    Task {
                        let changed = await WorkspaceService(modelContext: modelContext).syncWithAppleReminders()
                        syncStatus = "Synced \(changed) item(s) with Apple Reminders (\(settings.remindersBridgeListName))."
                    }
                }
            }
        }

        Section("Notifications & Alarms") {
            Button("Enable Notifications & AlarmKit Alerts") {
                Task {
                    let ok = await NotificationAndAlarmBridge.shared.requestNotificationPermission()
                    syncStatus = ok ? "Notifications enabled." : "Notification permission declined."
                }
            }
        }
    }

    @ViewBuilder
    private var syncSection: some View {
        Section("iCloud Sync & Storage") {
            LabeledContent("iCloud Status", value: FileManager.default.ubiquityIdentityToken != nil ? "Signed In" : "Local Only")
            LabeledContent("CloudKit Container", value: CivicConstants.cloudKitContainerID)
            if !syncStatus.isEmpty {
                Text(syncStatus)
                    .font(.caption)
                    .foregroundStyle(palette.emerald)
            }
        }
    }

    private var aboutView: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 40))
                .foregroundStyle(palette.cobalt)
            Text("CivicTask")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(palette.inkPrimary)
            Text("Fast, native task management for macOS, iOS, and watchOS. 100% free with private iCloud sync and open JSON/Markdown ownership — no subscriptions, no telemetry, no lock-in.")
                .font(.system(size: 13))
                .foregroundStyle(palette.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.canvas)
    }
}
