//
//  OhmSchoolTheme.swift
//  Ohm School
//
//  Design system for Ohm School - optimized for outdoor HUD visibility
//

import SwiftUI

// MARK: - Color Palette (Varsity Classic)

extension Color {
    // Primary colors
    static let ohmNavy = Color(hex: "1E3A5F")
    static let ohmGold = Color(hex: "FFB81C")
    static let ohmCream = Color(hex: "FDF6E3")

    // Status colors - high contrast for outdoor visibility
    static let ohmGood = Color(hex: "5CB85C")
    static let ohmWarning = Color(hex: "F0AD4E")
    static let ohmDanger = Color(hex: "D9534F")

    // Background for HUD elements
    static let hudBackground = Color.black.opacity(0.7)
    static let hudBackgroundLight = Color.white.opacity(0.9)

    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Typography

extension Font {
    /// Large measurement display - chunky, LCD-inspired
    static func measurementDisplay(size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .monospaced)
    }

    /// Unit labels
    static func unitLabel(size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .rounded)
    }

    /// Status text
    static func statusText(size: CGFloat = 14) -> Font {
        .system(size: size, weight: .medium, design: .default)
    }
}

// MARK: - HUD Sizing

struct HUDSize {
    #if os(visionOS)
    // visionOS: Compact, unobtrusive
    static let measurementFontSize: CGFloat = 72
    static let unitFontSize: CGFloat = 24
    static let padding: CGFloat = 16
    static let cornerRadius: CGFloat = 16
    static let minWidth: CGFloat = 200
    #else
    // iOS: Can be larger since it's the focus
    static let measurementFontSize: CGFloat = 64
    static let unitFontSize: CGFloat = 20
    static let padding: CGFloat = 20
    static let cornerRadius: CGFloat = 20
    static let minWidth: CGFloat = 280
    #endif
}

// MARK: - View Modifiers

struct HUDCardModifier: ViewModifier {
    var isCompact: Bool = false

    func body(content: Content) -> some View {
        content
            .padding(isCompact ? HUDSize.padding / 2 : HUDSize.padding)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: HUDSize.cornerRadius))
    }
}

extension View {
    func hudCard(compact: Bool = false) -> some View {
        modifier(HUDCardModifier(isCompact: compact))
    }
}
