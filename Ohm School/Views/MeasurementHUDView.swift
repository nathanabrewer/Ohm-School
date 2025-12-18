//
//  MeasurementHUDView.swift
//  Ohm School
//
//  Compact, glanceable measurement display optimized for visionOS HUD use
//  Design principle: Minimal footprint, maximum visibility
//

import SwiftUI

// MARK: - Main HUD View

struct MeasurementHUDView: View {
    let reading: MeasurementReading?
    var showFunctionLabel: Bool = true
    var isCompact: Bool = false

    private var fontSize: CGFloat {
        isCompact ? HUDSize.measurementFontSize * 0.6 : HUDSize.measurementFontSize
    }

    private var unitSize: CGFloat {
        isCompact ? HUDSize.unitFontSize * 0.6 : HUDSize.unitFontSize
    }

    var body: some View {
        VStack(alignment: .center, spacing: isCompact ? 4 : 8) {
            // Function label (DC Voltage, Resistance, etc.)
            if showFunctionLabel, let reading = reading {
                Text(reading.function.name)
                    .font(.statusText(size: isCompact ? 12 : 14))
                    .foregroundStyle(.secondary)
            }

            // Main reading display
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                // Value
                Text(reading?.formattedValue ?? "---")
                    .font(.measurementDisplay(size: fontSize))
                    .foregroundStyle(valueColor)
                    .contentTransition(.numericText())
                    .animation(.easeInOut(duration: 0.15), value: reading?.formattedValue)

                // Unit
                VStack(alignment: .leading, spacing: 2) {
                    Text(reading?.unitString ?? "")
                        .font(.unitLabel(size: unitSize))
                        .foregroundStyle(.primary)

                    // AC/DC indicator
                    if let modifier = reading?.function.acModifier, !modifier.isEmpty {
                        Text(modifier)
                            .font(.unitLabel(size: unitSize * 0.7))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // Status indicators
            if let reading = reading {
                StatusIndicatorRow(reading: reading, compact: isCompact)
            }
        }
        .frame(minWidth: isCompact ? HUDSize.minWidth * 0.6 : HUDSize.minWidth)
        .hudCard(compact: isCompact)
    }

    private var valueColor: Color {
        guard let reading = reading else { return .primary }

        if reading.isOverload {
            return .ohmDanger
        }
        return .primary
    }
}

// MARK: - Status Indicators

struct StatusIndicatorRow: View {
    let reading: MeasurementReading
    var compact: Bool = false

    var body: some View {
        HStack(spacing: compact ? 6 : 10) {
            if reading.isHold {
                StatusBadge(text: "HOLD", color: .ohmGold, compact: compact)
            }

            if reading.isRelative {
                StatusBadge(text: "REL", color: .ohmGold, compact: compact)
            }

            if reading.isAutoRange {
                StatusBadge(text: "AUTO", color: .secondary, compact: compact)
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
        HStack(spacing: 2) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: compact ? 8 : 10))
            }
            Text(text)
                .font(.system(size: compact ? 8 : 10, weight: .semibold))
        }
        .foregroundStyle(color)
        .padding(.horizontal, compact ? 4 : 6)
        .padding(.vertical, compact ? 2 : 3)
        .background(color.opacity(0.15))
        .clipShape(Capsule())
    }
}

// MARK: - Minimal HUD (Just the number)

struct MinimalMeasurementView: View {
    let reading: MeasurementReading?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(reading?.formattedValue ?? "---")
                .font(.measurementDisplay(size: 48))
                .foregroundStyle(reading?.isOverload == true ? Color.ohmDanger : .primary)

            Text(reading?.unitString ?? "")
                .font(.unitLabel(size: 18))
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Overload Warning

struct OverloadWarningView: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.ohmDanger)

            Text("OVERLOAD")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color.ohmDanger)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.ohmDanger.opacity(0.15))
        .clipShape(Capsule())
    }
}

// MARK: - Previews

#Preview("HUD - Full") {
    MeasurementHUDView(
        reading: MeasurementReading(
            function: .voltageDC,
            scale: .milli,
            rawValue: 1234,
            decimalPlaces: 2,
            isAutoRange: true
        )
    )
    .padding()
    .background(Color.black.opacity(0.3))
}

#Preview("HUD - Compact") {
    MeasurementHUDView(
        reading: MeasurementReading(
            function: .resistance,
            scale: .kilo,
            rawValue: 4700,
            decimalPlaces: 1
        ),
        isCompact: true
    )
    .padding()
}

#Preview("HUD - Overload") {
    MeasurementHUDView(
        reading: MeasurementReading(
            function: .resistance,
            scale: .mega,
            rawValue: Int16.max,
            decimalPlaces: 0,
            isOverload: true
        )
    )
    .padding()
}

#Preview("Minimal") {
    MinimalMeasurementView(
        reading: MeasurementReading(
            function: .voltageAC,
            scale: .unit,
            rawValue: 1203,
            decimalPlaces: 1
        )
    )
    .padding()
}
