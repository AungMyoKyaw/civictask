import SwiftUI
import TaskCore

public struct CivicPalette: Sendable {
    public let canvas: Color
    public let surface: Color
    public let surfaceElevated: Color
    public let surfaceSubtle: Color
    public let sidebarGlass: Color
    public let glassStroke: Color
    public let border: Color
    public let hairline: Color
    public let inkPrimary: Color
    public let inkSecondary: Color
    public let inkTertiary: Color
    public let cobalt: Color
    public let cobaltSoft: Color
    public let crimson: Color
    public let crimsonSoft: Color
    public let emerald: Color
    public let emeraldSoft: Color
    public let amber: Color
    public let amberSoft: Color

    /// Soft Alabaster Editorial Light Primary (DESIGN.md)
    public static let light = CivicPalette(
        canvas: Color(hex: 0xFAF9F6),
        surface: Color(hex: 0xFFFFFF),
        surfaceElevated: Color(hex: 0xFFFFFF),
        surfaceSubtle: Color(hex: 0xF1EFEA),
        sidebarGlass: Color(hex: 0xF1EFEA),
        glassStroke: Color(hex: 0xDFDCD4),
        border: Color(hex: 0xE2DFD7),
        hairline: Color(hex: 0xEAE7DF),
        inkPrimary: Color(hex: 0x1C1B18),
        inkSecondary: Color(hex: 0x59554E),
        inkTertiary: Color(hex: 0x757067),
        cobalt: Color(hex: 0x1D5B9B),
        cobaltSoft: Color(hex: 0xE8F0F8),
        crimson: Color(hex: 0xB83227),
        crimsonSoft: Color(hex: 0xFBECEB),
        emerald: Color(hex: 0x1F7A4C),
        emeraldSoft: Color(hex: 0xE8F5EE),
        amber: Color(hex: 0x9A6300),
        amberSoft: Color(hex: 0xFBF3E4)
    )

    /// Warm Charcoal Dark Parity (DESIGN.md)
    public static let dark = CivicPalette(
        canvas: Color(hex: 0x111214),
        surface: Color(hex: 0x181A1F),
        surfaceElevated: Color(hex: 0x20232A),
        surfaceSubtle: Color(hex: 0x252932),
        sidebarGlass: Color(hex: 0x1A1C22),
        glassStroke: Color(hex: 0x303542),
        border: Color(hex: 0x2A2F3B),
        hairline: Color(hex: 0x222630),
        inkPrimary: Color(hex: 0xF4F3EF),
        inkSecondary: Color(hex: 0xA3A19B),
        inkTertiary: Color(hex: 0x74726C),
        cobalt: Color(hex: 0x4D94FF),
        cobaltSoft: Color(hex: 0x16263D),
        crimson: Color(hex: 0xFF5A4E),
        crimsonSoft: Color(hex: 0x331817),
        emerald: Color(hex: 0x34C759),
        emeraldSoft: Color(hex: 0x142B1D),
        amber: Color(hex: 0xFFCC00),
        amberSoft: Color(hex: 0x2E2610)
    )

    /// Pure OLED Black watchOS Companion (DESIGN.md)
    public static let watchOLED = CivicPalette(
        canvas: Color(hex: 0x000000),
        surface: Color(hex: 0x15171D),
        surfaceElevated: Color(hex: 0x1E212A),
        surfaceSubtle: Color(hex: 0x1D2028),
        sidebarGlass: Color(hex: 0x15171D),
        glassStroke: Color(hex: 0x2A2F3C),
        border: Color(hex: 0x2A2F3C),
        hairline: Color(hex: 0x222630),
        inkPrimary: Color(hex: 0xF5F5F7),
        inkSecondary: Color(hex: 0xA1A6B3),
        inkTertiary: Color(hex: 0x6E7382),
        cobalt: Color(hex: 0x4D94FF),
        cobaltSoft: Color(hex: 0x15253B),
        crimson: Color(hex: 0xFF5A4E),
        crimsonSoft: Color(hex: 0x331716),
        emerald: Color(hex: 0x34C759),
        emeraldSoft: Color(hex: 0x13291B),
        amber: Color(hex: 0xFFCC00),
        amberSoft: Color(hex: 0x2D250F)
    )

    public static func current(for scheme: ColorScheme) -> CivicPalette {
        #if os(watchOS)
        return .watchOLED
        #else
        return scheme == .dark ? .dark : .light
        #endif
    }

    public func color(for priority: TaskPriority) -> Color {
        switch priority {
        case .high: return crimson
        case .medium: return amber
        case .low: return cobalt
        case .none: return inkTertiary
        }
    }
}

public extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }

    init(hexString: String) {
        let cleaned = hexString.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0x1D5B9B
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(hex: UInt32(value & 0xFFFFFF))
    }
}

public enum CivicTypography {
    public static let screenTitle = Font.system(size: 24, weight: .bold, design: .default)
    public static let sectionHeader = Font.system(size: 11, weight: .bold, design: .monospaced)
    public static let taskTitle = Font.system(size: 14, weight: .medium, design: .default)
    public static let noteBody = Font.system(size: 14, weight: .regular, design: .default)
    public static let ledgerMeta = Font.system(size: 11, weight: .medium, design: .monospaced)
    public static let microBadge = Font.system(size: 10, weight: .semibold, design: .monospaced)
    public static let timerHero = Font.system(size: 28, weight: .bold, design: .monospaced)
}

public struct CivicCheckbox: View {
    public let isCompleted: Bool
    public let strokeColor: Color
    public let emerald: Color
    public let size: CGFloat
    public let action: () -> Void

    public init(
        isCompleted: Bool,
        strokeColor: Color,
        emerald: Color,
        size: CGFloat = 20,
        action: @escaping () -> Void
    ) {
        self.isCompleted = isCompleted
        self.strokeColor = strokeColor
        self.emerald = emerald
        self.size = size
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            ZStack {
                if isCompleted {
                    Circle()
                        .fill(emerald)
                        .frame(width: size, height: size)
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.55, weight: .bold))
                        .foregroundStyle(.white)
                } else {
                    Circle()
                        .strokeBorder(strokeColor, lineWidth: 1.75)
                        .frame(width: size, height: size)
                }
            }
            .frame(minWidth: max(size, 28), minHeight: max(size, 28))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isCompleted ? "Mark incomplete" : "Mark complete")
    }
}

public struct CivicPill: View {
    public let text: String
    public let foreground: Color
    public let background: Color
    public let border: Color?
    public let systemImage: String?

    public init(
        _ text: String,
        foreground: Color,
        background: Color,
        border: Color? = nil,
        systemImage: String? = nil
    ) {
        self.text = text
        self.foreground = foreground
        self.background = background
        self.border = border
        self.systemImage = systemImage
    }

    public var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 9.5, weight: .semibold))
            }
            Text(text)
                .font(CivicTypography.microBadge)
                .lineLimit(1)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(
            Capsule(style: .continuous)
                .fill(background)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(border ?? .clear, lineWidth: border == nil ? 0 : 0.8)
        )
    }
}
