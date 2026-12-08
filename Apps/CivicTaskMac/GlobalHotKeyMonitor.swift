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

        let panel = hudPanel ?? makeHUDPanel()
        hudPanel = panel
        panel.center()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private func makeHUDPanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 240),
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

        let root = QuickAddView { _ in
            panel.orderOut(nil)
        }
        .modelContainer(CivicModelContainer.shared)
        .preferredColorScheme(CivicSettings.shared.appearance.colorScheme)
        .frame(width: 560)

        panel.contentView = NSHostingView(rootView: root)
        return panel
    }
}
