//
//  Ohm_SchoolApp.swift
//  Ohm School
//
//  Created by Nathan Brewer on 12/17/25.
//

import SwiftUI

@main
struct Ohm_SchoolApp: App {
    @State private var bleManager = BLEManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        #if os(visionOS)
        .windowStyle(.plain)
        .windowResizability(.automatic)
        .defaultSize(width: 500, height: 400)
        #endif

        #if os(visionOS)
        // Head-locked HUD window for visionOS
        WindowGroup(id: "hud") {
            HeadLockedHUDView()
                .environment(bleManager)
        }
        .windowStyle(.plain)
        .windowResizability(.contentSize)
        .defaultWindowPlacement { _, context in
            // Place in front of user, slightly below eye level
            return WindowPlacement(.utilityPanel)
        }
        #endif
    }
}

#if os(visionOS)
/// Minimal head-locked HUD for visionOS
/// Opens as a separate window that stays in the user's field of view
struct HeadLockedHUDView: View {
    @Environment(BLEManager.self) private var bleManager
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var recordedReadings: [MeasurementReading] = []

    var body: some View {
        VStack(spacing: 12) {
            // Compact measurement display
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(bleManager.currentReading?.formattedValue ?? "---")
                    .font(.system(size: 64, weight: .bold, design: .monospaced))
                    .foregroundStyle(valueColor)
                    .contentTransition(.numericText())

                VStack(alignment: .leading, spacing: 2) {
                    Text(bleManager.currentReading?.unitString ?? "")
                        .font(.system(size: 24, weight: .semibold))

                    if let modifier = bleManager.currentReading?.function.acModifier, !modifier.isEmpty {
                        Text(modifier)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // Function label
            if let reading = bleManager.currentReading {
                Text(reading.function.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Mini trend chart when recording
            if bleManager.isRecording && !recordedReadings.isEmpty {
                CompactTrendChart(readings: recordedReadings, maxPoints: 30)
                    .frame(width: 180, height: 40)
            }

            // Status row
            HStack(spacing: 16) {
                // Connection indicator
                Circle()
                    .fill(connectionColor)
                    .frame(width: 8, height: 8)

                if bleManager.isRecording {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.ohmDanger)
                            .frame(width: 6, height: 6)
                        Text("REC")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                // Close button
                Button {
                    dismissWindow(id: "hud")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .frame(width: 200)
        }
        .padding(20)
        .glassBackgroundEffect()
        .onChange(of: bleManager.currentReading?.id) { _, _ in
            if let reading = bleManager.currentReading {
                recordedReadings.append(reading)
                if recordedReadings.count > 50 {
                    recordedReadings.removeFirst()
                }
            }
        }
    }

    private var valueColor: Color {
        guard let reading = bleManager.currentReading else { return .primary }
        return reading.isOverload ? .ohmDanger : .primary
    }

    private var connectionColor: Color {
        bleManager.connectedDevice?.connectionState == .ready ? .ohmGood : .secondary
    }
}
#endif
