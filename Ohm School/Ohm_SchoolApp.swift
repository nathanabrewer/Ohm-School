//
//  Ohm_SchoolApp.swift
//  Ohm School
//
//  Created by Nathan Brewer on 12/17/25.
//

import SwiftUI
#if os(visionOS)
import RealityKit
#endif

@main
struct Ohm_SchoolApp: App {
    @State private var bleManager = BLEManager.shared

    var body: some SwiftUI.Scene {
        WindowGroup {
            ContentView()
        }
        #if os(visionOS)
        .windowStyle(.plain)
        .windowResizability(.automatic)
        .defaultSize(width: 500, height: 400)
        #endif

        #if os(visionOS)
        // Floating HUD window
        WindowGroup(id: "hud") {
            FloatingHUDView()
                .environment(bleManager)
        }
        .windowStyle(.plain)
        .windowResizability(.contentSize)
        .defaultWindowPlacement { _, _ in
            return WindowPlacement(.utilityPanel)
        }

        // Immersive space for head-locked HUD
        ImmersiveSpace(id: "headlocked") {
            HeadLockedHUDSpace()
                .environment(bleManager)
        }
        .immersionStyle(selection: .constant(.mixed), in: .mixed)
        #endif
    }
}

#if os(visionOS)
/// Floating HUD window - can be positioned anywhere in space
struct FloatingHUDView: View {
    @Environment(BLEManager.self) private var bleManager
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var recordedReadings: [MeasurementReading] = []

    var body: some View {
        VStack(spacing: 16) {
            // Title
            Text("OHM SCHOOL")
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundStyle(Color.ohmCyan)

            // Compact measurement display
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(bleManager.currentReading?.formattedValue ?? "---")
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .foregroundStyle(valueColor)
                    .contentTransition(.numericText())

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(bleManager.currentReading?.unitString ?? "")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.ohmGold)

                        if let modifier = bleManager.currentReading?.function.acModifier, !modifier.isEmpty {
                            Text(modifier)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(Color.ohmGold.opacity(0.8))
                        }
                    }

                    if let reading = bleManager.currentReading {
                        Text(reading.function.name)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.ohmGray)
                    }
                }
            }

            // Mini trend chart
            if !recordedReadings.isEmpty {
                CompactTrendChart(readings: recordedReadings, maxPoints: 30)
                    .frame(width: 200, height: 40)
            }

            // Status row
            HStack(spacing: 12) {
                Circle()
                    .fill(connectionColor)
                    .frame(width: 8, height: 8)
                    .shadow(color: connectionColor, radius: 4)

                if bleManager.isRecording {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.ohmDanger)
                            .frame(width: 6, height: 6)
                        Text("REC")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color.ohmDanger)
                    }
                }

                Spacer()

                Button {
                    dismissWindow(id: "hud")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Color.ohmGray)
                }
                .buttonStyle(.plain)
            }
            .frame(width: 220)
        }
        .padding(24)
        .glassBackgroundEffect()
        .onChange(of: bleManager.currentReading?.id) { _, _ in
            if let reading = bleManager.currentReading {
                recordedReadings.append(reading)
                if recordedReadings.count > 50 {
                    recordedReadings.removeFirst()
                }
            }
        }
        .onChange(of: bleManager.currentReading?.function) { oldFunc, newFunc in
            if oldFunc != newFunc {
                recordedReadings.removeAll()
            }
        }
    }

    private var valueColor: Color {
        guard let reading = bleManager.currentReading else { return .white }
        return reading.isOverload ? .ohmDanger : .white
    }

    private var connectionColor: Color {
        bleManager.connectedDevice?.connectionState == .ready ? .ohmGood : Color.ohmGray
    }
}

/// Head-locked HUD that follows your gaze using RealityKit attachments
struct HeadLockedHUDSpace: View {
    @Environment(BLEManager.self) private var bleManager
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    @State private var recordedReadings: [MeasurementReading] = []

    // Adjustable position (persisted)
    @AppStorage("hudOffsetX") private var offsetX: Double = 0
    @AppStorage("hudOffsetY") private var offsetY: Double = -0.12
    @AppStorage("hudDistance") private var distance: Double = 0.4

    @State private var hudEntity: Entity?

    var body: some View {
        RealityView { content, attachments in
            // Create head-tracked anchor
            let headAnchor = AnchorEntity(.head)
            content.add(headAnchor)

            // Add the SwiftUI attachment to head anchor
            if let attachment = attachments.entity(for: "hud") {
                attachment.position = SIMD3<Float>(Float(offsetX), Float(offsetY), Float(-distance))
                headAnchor.addChild(attachment)
                hudEntity = attachment
            }
        } update: { content, attachments in
            // Update position when settings change
            if let entity = hudEntity {
                entity.position = SIMD3<Float>(Float(offsetX), Float(offsetY), Float(-distance))
            }
        } attachments: {
            Attachment(id: "hud") {
                headLockedContent
            }
        }
    }

    @State private var showControls = false

    private var headLockedContent: some View {
        VStack(spacing: 8) {
            // Measurement display
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(bleManager.currentReading?.formattedValue ?? "---")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())

                VStack(alignment: .leading, spacing: 2) {
                    Text(bleManager.currentReading?.unitString ?? "")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.ohmGold)

                    if let reading = bleManager.currentReading {
                        Text(reading.function.name)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Color.ohmGray)
                    }
                }
            }

            // Mini chart
            if !recordedReadings.isEmpty {
                CompactTrendChart(readings: recordedReadings, maxPoints: 20)
                    .frame(width: 150, height: 30)
            }

            // Position controls (toggle with tap)
            if showControls {
                VStack(spacing: 6) {
                    // Up/Down
                    HStack(spacing: 16) {
                        Button { offsetY += 0.02 } label: {
                            Image(systemName: "chevron.up")
                        }
                        Text("Y: \(offsetY, specifier: "%.2f")")
                            .font(.system(size: 10, design: .monospaced))
                        Button { offsetY -= 0.02 } label: {
                            Image(systemName: "chevron.down")
                        }
                    }
                    .font(.system(size: 14))

                    // Left/Right
                    HStack(spacing: 16) {
                        Button { offsetX -= 0.02 } label: {
                            Image(systemName: "chevron.left")
                        }
                        Text("X: \(offsetX, specifier: "%.2f")")
                            .font(.system(size: 10, design: .monospaced))
                        Button { offsetX += 0.02 } label: {
                            Image(systemName: "chevron.right")
                        }
                    }
                    .font(.system(size: 14))

                    // Distance
                    HStack(spacing: 16) {
                        Button { distance = max(0.2, distance - 0.05) } label: {
                            Image(systemName: "minus.circle")
                        }
                        Text("Dist: \(distance, specifier: "%.2f")m")
                            .font(.system(size: 10, design: .monospaced))
                        Button { distance = min(1.0, distance + 0.05) } label: {
                            Image(systemName: "plus.circle")
                        }
                    }
                    .font(.system(size: 14))
                }
                .foregroundStyle(Color.ohmCyan)
                .padding(.top, 8)
            }

            // Bottom buttons
            HStack(spacing: 16) {
                Button {
                    showControls.toggle()
                } label: {
                    Image(systemName: showControls ? "gearshape.fill" : "gearshape")
                        .font(.system(size: 14))
                        .foregroundStyle(showControls ? Color.ohmCyan : Color.ohmGray)
                }
                .buttonStyle(.plain)

                Button {
                    Task {
                        bleManager.isHeadLockedActive = false
                        await dismissImmersiveSpace()
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(Color.ohmGray)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .glassBackgroundEffect()
        .onChange(of: bleManager.currentReading?.id) { _, _ in
            if let reading = bleManager.currentReading {
                recordedReadings.append(reading)
                if recordedReadings.count > 30 {
                    recordedReadings.removeFirst()
                }
            }
        }
        .onChange(of: bleManager.currentReading?.function) { oldFunc, newFunc in
            if oldFunc != newFunc {
                recordedReadings.removeAll()
            }
        }
    }
}
#endif
