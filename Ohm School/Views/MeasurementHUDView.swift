//
//  MeasurementHUDView.swift
//  Ohm School
//
//  Futuristic HUD display - glassy panels, cyan/gold accents
//  Inspired by sci-fi AR interfaces
//

import SwiftUI

// MARK: - Main HUD View

struct MeasurementHUDView: View {
    let reading: MeasurementReading?
    var showTitle: Bool = true
    var showFunctionLabel: Bool = true
    var isCompact: Bool = false

    private var fontSize: CGFloat {
        isCompact ? HUDSize.measurementFontSize * 0.6 : HUDSize.measurementFontSize
    }

    private var unitSize: CGFloat {
        isCompact ? HUDSize.unitFontSize * 0.7 : HUDSize.unitFontSize
    }

    var body: some View {
        VStack(alignment: .center, spacing: isCompact ? 8 : 16) {
            // Title
            if showTitle && !isCompact {
                Text("OHM SCHOOL")
                    .font(.brandTitle(size: HUDSize.titleFontSize))
                    .foregroundStyle(Color.ohmCyan)
                    .shadow(color: Color.ohmCyan.opacity(0.5), radius: 8, x: 0, y: 0)
            }

            // Main reading display
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                // Value
                Text(reading?.formattedValue ?? "---")
                    .font(.measurementDisplay(size: fontSize))
                    .foregroundStyle(valueColor)
                    .contentTransition(.numericText())
                    .animation(.easeInOut(duration: 0.15), value: reading?.formattedValue)
                    .shadow(color: valueColor.opacity(0.3), radius: 4, x: 0, y: 2)

                // Unit with AC/DC
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(reading?.unitString ?? "")
                            .font(.unitLabel(size: unitSize))
                            .foregroundStyle(Color.ohmGold)

                        // AC/DC indicator inline
                        if let modifier = reading?.function.acModifier, !modifier.isEmpty {
                            Text(modifier)
                                .font(.unitLabel(size: unitSize * 0.8))
                                .foregroundStyle(Color.ohmGold.opacity(0.8))
                        }
                    }

                    // Function label below unit
                    if showFunctionLabel, let reading = reading {
                        Text(reading.function.name)
                            .font(.statusText(size: isCompact ? 10 : 12))
                            .foregroundStyle(Color.ohmGray)
                    }
                }
            }

            // Status indicators
            if let reading = reading {
                StatusIndicatorRow(reading: reading, compact: isCompact)
            }
        }
        .padding(isCompact ? 16 : HUDSize.padding)
        .frame(minWidth: isCompact ? HUDSize.minWidth * 0.6 : HUDSize.minWidth)
        .glassPanel()
    }

    private var valueColor: Color {
        guard let reading = reading else { return .white }

        if reading.isOverload {
            return .ohmDanger
        }
        return .white
    }
}

// MARK: - Status Indicators

struct StatusIndicatorRow: View {
    let reading: MeasurementReading
    var compact: Bool = false

    var body: some View {
        HStack(spacing: compact ? 6 : 10) {
            if reading.isHold {
                StatusBadge(text: "HOLD", color: .ohmCyan, compact: compact)
            }

            if reading.isRelative {
                StatusBadge(text: "REL", color: .ohmCyan, compact: compact)
            }

            if reading.isAutoRange {
                StatusBadge(text: "AUTO", color: .ohmGray, compact: compact)
            }

            if reading.isLowBattery {
                StatusBadge(
                    icon: "battery.25",
                    text: "LOW",
                    color: .ohmWarning,
                    compact: compact
                )
            }
        }
    }
}

struct StatusBadge: View {
    var icon: String?
    let text: String
    let color: Color
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 3) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: compact ? 8 : 10))
            }
            Text(text)
                .font(.system(size: compact ? 8 : 10, weight: .bold, design: .rounded))
        }
        .foregroundStyle(color)
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, compact ? 3 : 4)
        .background {
            Capsule()
                .fill(color.opacity(0.2))
                .overlay {
                    Capsule()
                        .strokeBorder(color.opacity(0.4), lineWidth: 1)
                }
        }
    }
}

// MARK: - Secondary Reading Circle (like mockup)

struct SecondaryReadingView: View {
    let reading: MeasurementReading?
    var size: CGFloat = 80

    var body: some View {
        ZStack {
            // Background ring
            Circle()
                .strokeBorder(Color.ohmCyan.opacity(0.3), lineWidth: 3)

            // Progress arc (could show relative to range)
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(
                    Color.ohmCyan,
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .rotationEffect(.degrees(-135))

            // Value
            VStack(spacing: 0) {
                Text(reading?.formattedValue ?? "--")
                    .font(.system(size: size * 0.25, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text(reading?.unitString ?? "")
                    .font(.system(size: size * 0.12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.ohmGold)
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Minimal HUD (Just the number)

struct MinimalMeasurementView: View {
    let reading: MeasurementReading?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(reading?.formattedValue ?? "---")
                .font(.measurementDisplay(size: 48))
                .foregroundStyle(reading?.isOverload == true ? Color.ohmDanger : .white)

            VStack(alignment: .leading, spacing: 2) {
                Text(reading?.unitString ?? "")
                    .font(.unitLabel(size: 18))
                    .foregroundStyle(Color.ohmGold)

                if let modifier = reading?.function.acModifier, !modifier.isEmpty {
                    Text(modifier)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.ohmGray)
                }
            }
        }
        .padding(16)
        .glassPanel(cornerRadius: 16)
    }
}

// MARK: - Overload Warning

struct OverloadWarningView: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.ohmDanger)
                .font(.system(size: 16))

            Text("OVERLOAD")
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundStyle(Color.ohmDanger)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background {
            Capsule()
                .fill(Color.ohmDanger.opacity(0.2))
                .overlay {
                    Capsule()
                        .strokeBorder(Color.ohmDanger.opacity(0.5), lineWidth: 1)
                }
        }
    }
}

// MARK: - Action Buttons (like mockup)

struct HUDActionButton: View {
    let title: String
    var icon: String?
    var isPrimary: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .bold))
                }
                Text(title)
            }
        }
        .buttonStyle(HUDButtonStyle(isPrimary: isPrimary))
    }
}

// MARK: - Sleek Control Button (for visionOS main screen)

struct HUDControlButton: View {
    let icon: String
    let label: String
    var color: Color = .ohmCyan
    var isActive: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    // Glow background when active
                    if isActive {
                        Circle()
                            .fill(color.opacity(0.3))
                            .frame(width: 56, height: 56)
                            .blur(radius: 8)
                    }

                    // Icon circle
                    Circle()
                        .fill(isActive ? color : Color.white.opacity(0.1))
                        .frame(width: 48, height: 48)
                        .overlay {
                            Circle()
                                .strokeBorder(
                                    color.opacity(isActive ? 0.8 : 0.4),
                                    lineWidth: 1.5
                                )
                        }
                        .shadow(color: color.opacity(isActive ? 0.5 : 0.2), radius: isActive ? 8 : 4)

                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(isActive ? .black : color)
                }

                Text(label)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.ohmGray)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Previews

#Preview("HUD - Full") {
    ZStack {
        Color.black.opacity(0.8).ignoresSafeArea()

        MeasurementHUDView(
            reading: MeasurementReading(
                function: .voltageAC,
                scale: .unit,
                rawValue: 4815,
                decimalPlaces: 1,
                isAutoRange: true
            )
        )
    }
}

#Preview("HUD - Compact") {
    ZStack {
        Color.black.opacity(0.8).ignoresSafeArea()

        MeasurementHUDView(
            reading: MeasurementReading(
                function: .resistance,
                scale: .kilo,
                rawValue: 4700,
                decimalPlaces: 1
            ),
            showTitle: false,
            isCompact: true
        )
    }
}

#Preview("Secondary Reading") {
    ZStack {
        Color.black.opacity(0.8).ignoresSafeArea()

        SecondaryReadingView(
            reading: MeasurementReading(
                function: .currentAC,
                scale: .unit,
                rawValue: 153,
                decimalPlaces: 1
            ),
            size: 100
        )
    }
}

#Preview("Action Buttons") {
    ZStack {
        Color.black.opacity(0.8).ignoresSafeArea()

        HStack(spacing: 16) {
            HUDActionButton(title: "LOG READING", icon: "square.and.pencil") {}
            HUDActionButton(title: "VOICE ASSISTANT", icon: "waveform", isPrimary: false) {}
        }
    }
}
