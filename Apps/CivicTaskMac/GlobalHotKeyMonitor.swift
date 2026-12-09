import AppKit
import Carbon.HIToolbox
import SwiftData
import SwiftUI

@MainActor
final class GlobalHotKeyMonitor {
    static let shared = GlobalHotKeyMonitor()

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var hudPanel: NSPanel?

    private init() {}

    func registerDefaultHotKey() {
        guard hotKeyRef == nil else { return }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let callback: EventHandlerUPP = { _, _, _ in
            Task { @MainActor in
                GlobalHotKeyMonitor.shared.toggleQuickCaptureHUD()
            }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            nil,
            &eventHandlerRef
        )

        let hotKeyID = EventHotKeyID(signature: 0x4356544B, id: 1) // 'CVTK'
        let modifiers = UInt32(controlKey | optionKey)
        RegisterEventHotKey(
            UInt32(kVK_Space),
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    func toggleQuickCaptureHUD() {
        if let panel = hudPanel, panel.isVisible {
            panel.orderOut(nil)
            return
        }

        let autofill = captureFrontmostBrowserContext()
        let panel = hudPanel ?? makeHUDPanel(autofill: autofill)
        hudPanel = panel
        let root = QuickAddView(autofillContext: autofill) { _ in
            panel.orderOut(nil)
        }
        .modelContainer(CivicModelContainer.shared)
        .preferredColorScheme(CivicSettings.shared.appearance.colorScheme)
        .frame(width: 560)
        panel.contentView = NSHostingView(rootView: root)

        panel.center()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private func makeHUDPanel(autofill: AutofillContext?) -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 260),
            styleMask: [.titled, .closable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true

        let root = QuickAddView(autofillContext: autofill) { _ in
            panel.orderOut(nil)
        }
        .modelContainer(CivicModelContainer.shared)
        .preferredColorScheme(CivicSettings.shared.appearance.colorScheme)
        .frame(width: 560)

        panel.contentView = NSHostingView(rootView: root)
        return panel
    }

    /// Lightweight Things-style Autofill: reads frontmost browser tab title & URL if permitted.
    private func captureFrontmostBrowserContext() -> AutofillContext? {
        guard let frontApp = NSWorkspace.shared.frontmostApplication,
              let bundleID = frontApp.bundleIdentifier else {
            return nil
        }

        let scriptSource: String?
        let appName = frontApp.localizedName ?? "Browser"
        switch bundleID {
        case "com.apple.Safari":
            scriptSource = #"tell application "Safari" to if (count of windows) > 0 then return (name of current tab of front window) & "|||" & (URL of current tab of front window)"#
        case "com.google.Chrome":
            scriptSource = #"tell application "Google Chrome" to if (count of windows) > 0 then return (title of active tab of front window) & "|||" & (URL of active tab of front window)"#
        case "company.thebrowser.Browser":
            scriptSource = #"tell application "Arc" to if (count of windows) > 0 then return (title of active tab of front window) & "|||" & (URL of active tab of front window)"#
        case "com.brave.Browser":
            scriptSource = #"tell application "Brave Browser" to if (count of windows) > 0 then return (title of active tab of front window) & "|||" & (URL of active tab of front window)"#
        default:
            scriptSource = nil
        }

        guard let source = scriptSource, let script = NSAppleScript(source: source) else {
            return nil
        }
        var err: NSDictionary?
        let output = script.executeAndReturnError(&err).stringValue
        guard err == nil, let raw = output, raw.contains("|||") else { return nil }
        let parts = raw.components(separatedBy: "|||")
        guard parts.count == 2 else { return nil }
        let title = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
        let urlStr = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !urlStr.isEmpty else { return nil }
        return AutofillContext(title: title.isEmpty ? urlStr : title, urlString: urlStr, sourceApp: appName)
    }
}
