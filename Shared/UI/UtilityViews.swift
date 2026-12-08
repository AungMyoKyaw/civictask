import SwiftData
import SwiftUI
import TaskCore
import UniformTypeIdentifiers

public struct PublicGoodTemplatesView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var nav: CivicNavigationState

    public init(nav: CivicNavigationState) {
        self.nav = nav
    }

    private var palette: CivicPalette { CivicPalette.current(for: colorScheme) }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Public-Good Templates")
                        .font(CivicTypography.screenTitle)
                        .foregroundStyle(palette.inkPrimary)
                    Text("100% free starter workflows for open-source maintainers, community organizers, non-profits, educators, and calm personal reviews.")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.inkSecondary)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 14)], spacing: 14) {
                    ForEach(PublicGoodTemplates.all) { template in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Image(systemName: template.iconName)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Color(hexString: template.colorHex))
                                Spacer()
                                CivicPill(
                                    template.category.badgeText,
                                    foreground: template.category.isPublicGood ? palette.emerald : palette.inkSecondary,
                                    background: template.category.isPublicGood ? palette.emeraldSoft : palette.surfaceSubtle
                                )
                            }

                            Text(template.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(palette.inkPrimary)

                            Text(template.summary)
                                .font(.system(size: 12.5))
                                .foregroundStyle(palette.inkSecondary)
                                .lineLimit(3)

                            Text("\(template.headings.count) sections · \(template.tasks.count) starter tasks")
                                .font(CivicTypography.microBadge)
                                .foregroundStyle(palette.inkTertiary)

                            Spacer(minLength: 4)

                            Button {
                                let project = WorkspaceService(modelContext: modelContext).instantiateTemplate(template)
                                nav.selectedDestination = .project(project.id)
                                nav.showToast("Created \(project.title)")
                            } label: {
                                Label("Use Template", systemImage: "plus.circle.fill")
                                    .font(.system(size: 13, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(palette.cobalt))
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(palette.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(palette.border, lineWidth: 1)
                        )
                    }
                }
            }
            .padding(20)
        }
        .background(palette.canvas)
    }
}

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
                    Text("Open Data & Portability")
                        .font(CivicTypography.screenTitle)
                        .foregroundStyle(palette.inkPrimary)
                    Text("Zero lock-in. Export or import your entire workspace as lossless schema-v1 JSON or structured Markdown.")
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
                        Label("Share Export", systemImage: "square.and.arrow.up")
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
                    Text("LIVE EXPORT PREVIEW")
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
                    .frame(height: 220)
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
                        .frame(height: 120)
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
        Form {
            Section("Appearance") {
                Picker("Theme", selection: $settings.appearance) {
                    ForEach(AppearancePreference.allCases) { pref in
                        Text(pref.title).tag(pref)
                    }
                }
            }

            Section("Personal & Public-Good Pledge") {
                Picker("Workspace Mode", selection: $settings.publicGoodCategory) {
                    ForEach(PublicGoodCategory.allCases) { cat in
                        Text(cat.title).tag(cat)
                    }
                }
                TextField("Organization / Community Name (Optional)", text: $settings.publicGoodOrgName)
                TextField("Project or OSS URL (Optional)", text: $settings.publicGoodURL)
                Text("CivicTask is 100% free for personal use and public-good initiatives. No paywalls, no telemetry, no lock-in.")
                    .font(.caption)
                    .foregroundStyle(palette.inkSecondary)
            }

            Section("Apple Ecosystem Integrations") {
                Toggle("Show Apple Calendar Overlay in Today", isOn: $settings.showCalendarOverlay)

                Button("Request Calendar Access") {
                    Task {
                        let ok = await eventKit.requestCalendarAccess()
                        syncStatus = ok ? "Apple Calendar connected." : "Calendar access not granted."
                    }
                }

                Toggle("Apple Reminders Bridge", isOn: $settings.remindersBridgeEnabled)
                if settings.remindersBridgeEnabled {
                    TextField("Reminders List Name", text: $settings.remindersBridgeListName)
                    Button("Import Incomplete Reminders Now") {
                        Task {
                            let added = await WorkspaceService(modelContext: modelContext).syncWithAppleReminders()
                            syncStatus = "Imported \(added) reminders from \(settings.remindersBridgeListName)."
                        }
                    }
                }

                Button("Enable Notifications & AlarmKit Alerts") {
                    Task {
                        let ok = await NotificationAndAlarmBridge.shared.requestNotificationPermission()
                        syncStatus = ok ? "Notifications enabled." : "Notification permission declined."
                    }
                }
            }

            Section("Focus Timer") {
                Stepper("Default Session: \(settings.defaultFocusMinutes) min", value: $settings.defaultFocusMinutes, in: 5...120, step: 5)
            }

            Section("Sync & Storage") {
                LabeledContent("App Group", value: CivicConstants.appGroupID)
                LabeledContent("CloudKit Container", value: CivicConstants.cloudKitContainerID)
                if !syncStatus.isEmpty {
                    Text(syncStatus)
                        .font(.caption)
                        .foregroundStyle(palette.emerald)
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(palette.canvas)
    }
}
