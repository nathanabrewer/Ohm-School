//
//  TrendChartView.swift
//  Ohm School
//
//  Live measurement charting - the useful chalkboard
//

import SwiftUI
import Charts

struct TrendChartView: View {
    let readings: [MeasurementReading]
    var maxPoints: Int = 100
    var showStats: Bool = true

    private var displayReadings: [MeasurementReading] {
        Array(readings.suffix(maxPoints))
    }

    private var minValue: Double {
        displayReadings.map(\.displayValue).min() ?? 0
    }

    private var maxValue: Double {
        displayReadings.map(\.displayValue).max() ?? 0
    }

    private var avgValue: Double {
        guard !displayReadings.isEmpty else { return 0 }
        return displayReadings.map(\.displayValue).reduce(0, +) / Double(displayReadings.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Chart
            Chart {
                ForEach(Array(displayReadings.enumerated()), id: \.element.id) { index, reading in
                    LineMark(
                        x: .value("Sample", index),
                        y: .value("Value", reading.displayValue)
                    )
                    .foregroundStyle(Color.ohmGold.gradient)
                    .lineStyle(StrokeStyle(lineWidth: 2))

                    AreaMark(
                        x: .value("Sample", index),
                        y: .value("Value", reading.displayValue)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.ohmGold.opacity(0.3), Color.ohmGold.opacity(0.05)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [4, 4]))
                        .foregroundStyle(Color.secondary.opacity(0.3))
                    AxisValueLabel()
                        .foregroundStyle(.secondary)
                }
            }
            .frame(height: 150)

            // Stats row
            if showStats && !displayReadings.isEmpty {
                HStack(spacing: 20) {
                    StatPill(label: "MIN", value: minValue, unit: displayReadings.first?.unitString ?? "")
                    StatPill(label: "AVG", value: avgValue, unit: displayReadings.first?.unitString ?? "")
                    StatPill(label: "MAX", value: maxValue, unit: displayReadings.first?.unitString ?? "")

                    Spacer()

                    Text("\(displayReadings.count) samples")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

// MARK: - Stat Pill

struct StatPill: View {
    let label: String
    let value: Double
    let unit: String

    private var formattedValue: String {
        if abs(value) >= 1000 {
            return String(format: "%.0f", value)
        } else if abs(value) >= 100 {
            return String(format: "%.1f", value)
        } else {
            return String(format: "%.2f", value)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(formattedValue)
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))

                Text(unit)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Compact Chart (for HUD)

struct CompactTrendChart: View {
    let readings: [MeasurementReading]
    var maxPoints: Int = 50

    private var displayReadings: [MeasurementReading] {
        Array(readings.suffix(maxPoints))
    }

    var body: some View {
        Chart {
            ForEach(Array(displayReadings.enumerated()), id: \.element.id) { index, reading in
                LineMark(
                    x: .value("Sample", index),
                    y: .value("Value", reading.displayValue)
                )
                .foregroundStyle(Color.ohmGold)
                .lineStyle(StrokeStyle(lineWidth: 1.5))
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: 40)
    }
}

// MARK: - Recording Controls

struct RecordingControlsView: View {
    @Bindable var bleManager: BLEManager
    @State private var sessionName: String = ""
    var onSessionEnded: ((MeasurementSession) -> Void)?

    var body: some View {
        HStack(spacing: 16) {
            if bleManager.isRecording {
                // Recording indicator
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.ohmDanger)
                        .frame(width: 8, height: 8)
                        .modifier(PulseAnimation())

                    Text("Recording")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let session = bleManager.currentSession {
                        Text("\(session.readingCount)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                // Stop button
                Button {
                    if let session = bleManager.stopRecording() {
                        onSessionEnded?(session)
                    }
                } label: {
                    Label("Stop", systemImage: "stop.fill")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .tint(.ohmDanger)
                .controlSize(.small)

            } else {
                // Start recording
                Button {
                    bleManager.startRecording(name: sessionName)
                    sessionName = ""
                } label: {
                    Label("Record", systemImage: "record.circle")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .tint(.ohmGold)
                .controlSize(.small)
                .disabled(bleManager.connectedDevice == nil)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
    }
}

// MARK: - Pulse Animation

struct PulseAnimation: ViewModifier {
    @State private var isPulsing = false

    func body(content: Content) -> some View {
        content
            .opacity(isPulsing ? 1 : 0.4)
            .animation(
                .easeInOut(duration: 0.8)
                .repeatForever(autoreverses: true),
                value: isPulsing
            )
            .onAppear { isPulsing = true }
    }
}

// MARK: - Previews

#Preview("Trend Chart") {
    let readings = (0..<50).map { i in
        MeasurementReading(
            function: .voltageDC,
            scale: .unit,
            rawValue: Int16(1200 + Int.random(in: -50...50) + i * 2),
            decimalPlaces: 2
        )
    }

    return TrendChartView(readings: readings)
        .padding()
}

#Preview("Compact Chart") {
    let readings = (0..<30).map { i in
        MeasurementReading(
            function: .resistance,
            scale: .kilo,
            rawValue: Int16(4700 + Int.random(in: -100...100)),
            decimalPlaces: 1
        )
    }

    return CompactTrendChart(readings: readings)
        .padding()
        .frame(width: 200)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
}
