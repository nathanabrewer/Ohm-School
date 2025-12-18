//
//  OhmSchoolTheme.swift
//  Ohm School
//
//  Design system for Ohm School - Futuristic HUD aesthetic
//  Glassy panels, cyan accents, gold highlights
//

import SwiftUI

// MARK: - Color Palette (Futuristic HUD)

extension Color {
    // Primary accent - cyan/teal for titles and highlights
    static let ohmCyan = Color(hex: "00D4FF")
    static let ohmCyanDark = Color(hex: "00A3CC")

    // Secondary accent - gold/amber for buttons and units
    static let ohmGold = Color(hex: "FFB81C")
    static let ohmGoldLight = Color(hex: "FFD666")

    // Neutral tones
    static let ohmWhite = Color.white
    static let ohmGray = Color(hex: "8899AA")
    static let ohmDarkGray = Color(hex: "2A3A4A")

    // Status colors - high visibility
    static let ohmGood = Color(hex: "00FF88")
    static let ohmWarning = Color(hex: "FFB81C")
    static let ohmDanger = Color(hex: "FF4466")

    // Glass panel backgrounds - more transparent
    static let glassBackground = Color.black.opacity(0.15)
    static let glassBorder = Color.white.opacity(0.15)

    // Legacy compatibility
    static let ohmNavy = Color(hex: "1E3A5F")
    static let ohmCream = Color(hex: "FDF6E3")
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
    /// Large measurement display - bold, clean
    static func measurementDisplay(size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }

    /// Title font - for "OHM SCHOOL" branding
    static func brandTitle(size: CGFloat) -> Font {
        .system(size: size, weight: .black, design: .rounded)
    }

    /// Unit labels - gold accent text
    static func unitLabel(size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }

    /// Status/secondary text
    static func statusText(size: CGFloat = 14) -> Font {
        .system(size: size, weight: .medium, design: .default)
    }
}

// MARK: - HUD Sizing

struct HUDSize {
    #if os(visionOS)
    // visionOS: Optimized for spatial display
    static let measurementFontSize: CGFloat = 96
    static let unitFontSize: CGFloat = 32
    static let titleFontSize: CGFloat = 28
    static let padding: CGFloat = 24
    static let cornerRadius: CGFloat = 20
    static let minWidth: CGFloat = 320
    #else
    // iOS: Full-screen friendly
    static let measurementFontSize: CGFloat = 80
    static let unitFontSize: CGFloat = 28
    static let titleFontSize: CGFloat = 24
    static let padding: CGFloat = 24
    static let cornerRadius: CGFloat = 24
    static let minWidth: CGFloat = 320
    #endif
}

// MARK: - Glass Panel Modifier

struct GlassPanelModifier: ViewModifier {
    var cornerRadius: CGFloat = HUDSize.cornerRadius
    var showBorder: Bool = true

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.thinMaterial)
                    .opacity(0.6)
            }
            .overlay {
                if showBorder {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.ohmCyan.opacity(0.4),
                                    Color.white.opacity(0.2),
                                    Color.ohmCyan.opacity(0.1)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
            }
            .shadow(color: Color.ohmCyan.opacity(0.1), radius: 20, x: 0, y: 10)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}

// MARK: - HUD Button Style

struct HUDButtonStyle: ButtonStyle {
    var isPrimary: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .foregroundStyle(isPrimary ? Color.black : Color.ohmGold)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background {
                if isPrimary {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.ohmGold)
                } else {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.ohmGold, lineWidth: 2)
                }
            }
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - View Extensions

extension View {
    func glassPanel(cornerRadius: CGFloat = HUDSize.cornerRadius, showBorder: Bool = true) -> some View {
        modifier(GlassPanelModifier(cornerRadius: cornerRadius, showBorder: showBorder))
    }

    func hudCard(compact: Bool = false) -> some View {
        self
            .padding(compact ? HUDSize.padding / 2 : HUDSize.padding)
            .glassPanel()
    }

    func hudButtonStyle(primary: Bool = true) -> some View {
        self.buttonStyle(HUDButtonStyle(isPrimary: primary))
    }
}
