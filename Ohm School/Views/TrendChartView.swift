//
//  TrendChartView.swift
//  Ohm School
//
//  Live measurement charting - cyan glow aesthetic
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
            // Header with sound wave icon like mockup
            HStack(spacing: 8) {
                Image(systemName: "waveform.path")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.ohmCyan)

                Text("Reading voltage...")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.ohmGray)

                Spacer()
            }

            // Volumetric Chart with glow effect
            ZStack {
                // Background glow layer (blurred)
                Chart {
                    ForEach(Array(displayReadings.enumerated()), id: \.element.id) { index, reading in
                        AreaMark(
                            x: .value("Sample", index),
                            y: .value("Value", reading.displayValue)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [
                                    Color.ohmCyan.opacity(0.5),
                                    Color.ohmCyan.opacity(0.2),
                                    Color.ohmCyan.opacity(0.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .blur(radius: 8)

                // Mid glow layer
                Chart {
                    ForEach(Array(displayReadings.enumerated()), id: \.element.id) { index, reading in
                        LineMark(
                            x: .value("Sample", index),
                            y: .value("Value", reading.displayValue)
                        )
                        .foregroundStyle(Color.ohmCyan.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 6, lineCap: .round))
                    }
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .blur(radius: 4)

                // Main chart layer
                Chart {
                    ForEach(Array(displayReadings.enumerated()), id: \.element.id) { index, reading in
                        // Gradient area fill
                        AreaMark(
                            x: .value("Sample", index),
                            y: .value("Value", reading.displayValue)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [
                                    Color.ohmCyan.opacity(0.3),
                                    Color.ohmCyan.opacity(0.1),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        // Main line
                        LineMark(
                            x: .value("Sample", index),
                            y: .value("Value", reading.displayValue)
                        )
                        .foregroundStyle(Color.ohmCyan)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    }
                }
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks(position: .trailing) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [4, 4]))
                            .foregroundStyle(Color.ohmCyan.opacity(0.2))
                        AxisValueLabel()
                            .foregroundStyle(Color.ohmGray)
                    }
                }
            }
            .frame(height: 150)

            // Stats row
            if showStats && !displayReadings.isEmpty {
                HStack(spacing: 16) {
                    StatPill(label: "MIN", value: minValue, unit: displayReadings.first?.unitString ?? "")
                    StatPill(label: "AVG", value: avgValue, unit: displayReadings.first?.unitString ?? "")
                    StatPill(label: "MAX", value: maxValue, unit: displayReadings.first?.unitString ?? "")

                    Spacer()

                    Text("\(displayReadings.count) samples")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Color.ohmGray)
                }
            }
        }
        .padding()
        .glassPanel(cornerRadius: 16)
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
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(Color.ohmGray)

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(formattedValue)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text(unit)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color.ohmGold)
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
        ZStack {
            // Glow layer
            Chart {
                ForEach(Array(displayReadings.enumerated()), id: \.element.id) { index, reading in
                    LineMark(
                        x: .value("Sample", index),
                        y: .value("Value", reading.displayValue)
                    )
                    .foregroundStyle(Color.ohmCyan.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 4, lineCap: .round))
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .blur(radius: 3)

            // Main line
            Chart {
                ForEach(Array(displayReadings.enumerated()), id: \.element.id) { index, reading in
                    LineMark(
                        x: .value("Sample", index),
                        y: .value("Value", reading.displayValue)
                    )
                    .foregroundStyle(Color.ohmCyan)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
        }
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
                        .frame(width: 10, height: 10)
                        .shadow(color: Color.ohmDanger.opacity(0.8), radius: 4, x: 0, y: 0)
                        .modifier(PulseAnimation())

                    Text("REC")
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundStyle(Color.ohmDanger)

                    if let session = bleManager.currentSession {
                        Text("\(session.readingCount)")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.ohmGray)
                    }
                }

                Spacer()

                // Stop button
                Button {
                    if let session = bleManager.stopRecording() {
                        onSessionEnded?(session)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 10))
                        Text("STOP")
                    }
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.ohmDanger)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

            } else {
                // Start recording button
                HUDActionButton(title: "LOG READING", icon: "square.and.pencil") {
                    bleManager.startRecording(name: sessionName)
                    sessionName = ""
                }
                .disabled(bleManager.connectedDevice == nil)
                .opacity(bleManager.connectedDevice == nil ? 0.5 : 1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassPanel(cornerRadius: 20)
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
