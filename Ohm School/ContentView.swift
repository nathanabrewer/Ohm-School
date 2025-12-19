//
//  ContentView.swift
//  Ohm School
//
//  Main view - adaptive for iOS and visionOS
//

import SwiftUI

struct ContentView: View {
    @State private var bleManager = BLEManager.shared
    @State private var showDeviceList = false
    @State private var recordedReadings: [MeasurementReading] = []
    @State private var savedSessions: [MeasurementSession] = []

    // Track readings for live chart
    private let maxChartReadings = 100

    var body: some View {
        #if os(visionOS)
        visionOSLayout
        #else
        iOSLayout
        #endif
    }

    // MARK: - visionOS Layout (Minimal HUD)

    #if os(visionOS)
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    #endif

    @ViewBuilder
    private var visionOSLayout: some View {
        GeometryReader { geometry in
            let scaleFactor = min(geometry.size.width / 500, geometry.size.height / 400)

            VStack(spacing: 20 * scaleFactor) {
                // Main HUD content
                VStack(spacing: 16 * scaleFactor) {
                    // Cyan title
                    Text("OHM SCHOOL")
                        .font(.system(size: 24 * scaleFactor, weight: .black, design: .rounded))
                        .foregroundStyle(Color.ohmCyan)

                    // Main reading - scales to fit
                    HStack(alignment: .firstTextBaseline, spacing: 12 * scaleFactor) {
                        Text(bleManager.currentReading?.formattedValue ?? "---")
                            .font(.system(size: 96 * scaleFactor, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)

                        VStack(alignment: .leading, spacing: 4 * scaleFactor) {
                            HStack(spacing: 6 * scaleFactor) {
                                Text(bleManager.currentReading?.unitString ?? "")
                                    .font(.system(size: 36 * scaleFactor, weight: .bold, design: .rounded))
                                    .foregroundStyle(Color.ohmGold)

                                if let modifier = bleManager.currentReading?.function.acModifier, !modifier.isEmpty {
                                    Text(modifier)
                                        .font(.system(size: 28 * scaleFactor, weight: .medium))
                                        .foregroundStyle(Color.ohmGold.opacity(0.8))
                                }
                            }
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)

                            if let reading = bleManager.currentReading {
                                Text(reading.function.name)
                                    .font(.system(size: 16 * scaleFactor, weight: .medium))
                                    .foregroundStyle(Color.ohmGray)
                                    .lineLimit(1)
                            }
                        }
                    }

                    // Live trend chart - always visible, 3D effect
                    CompactTrendChart(readings: recordedReadings)
                        .frame(width: min(320 * scaleFactor, geometry.size.width - 80), height: 60 * scaleFactor)
                        .rotation3DEffect(.degrees(12), axis: (x: 1, y: 0, z: 0), perspective: 0.4)

                    // Status indicators
                    if let reading = bleManager.currentReading {
                        StatusIndicatorRow(reading: reading, compact: scaleFactor < 0.8)
                    }
                }

                // Controls row - sleek glass buttons
                HStack(spacing: 16) {
                    // Connection button
                    HUDControlButton(
                        icon: connectionIcon,
                        label: "Devices",
                        color: connectionColor
                    ) {
                        showDeviceList = true
                    }

                    // Record button
                    HUDControlButton(
                        icon: bleManager.isRecording ? "stop.fill" : "record.circle",
                        label: bleManager.isRecording ? "Stop" : "Record",
                        color: bleManager.isRecording ? .ohmDanger : .ohmGold,
                        isActive: bleManager.isRecording
                    ) {
                        toggleRecording()
                    }
                    .opacity(bleManager.connectedDevice == nil ? 0.4 : 1)
                    .disabled(bleManager.connectedDevice == nil)

                    #if os(visionOS)
                    // Floating window button
                    HUDControlButton(
                        icon: "pip.enter",
                        label: "Float",
                        color: .ohmCyan
                    ) {
                        openWindow(id: "hud")
                    }

                    // Head-locked toggle
                    HUDControlButton(
                        icon: bleManager.isHeadLockedActive ? "pin.slash" : "pin.fill",
                        label: bleManager.isHeadLockedActive ? "Unpin" : "Pin",
                        color: bleManager.isHeadLockedActive ? .ohmDanger : .ohmGold,
                        isActive: bleManager.isHeadLockedActive
                    ) {
                        Task {
                            if bleManager.isHeadLockedActive {
                                await dismissImmersiveSpace()
                                bleManager.isHeadLockedActive = false
                            } else {
                                let result = await openImmersiveSpace(id: "headlocked")
                                bleManager.isHeadLockedActive = result == .opened
                            }
                        }
                    }
                    #endif
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(40 * scaleFactor)
            #if os(visionOS)
            .glassBackgroundEffect()
            #endif
        }
        .sheet(isPresented: $showDeviceList) {
            DeviceListView(bleManager: bleManager)
        }
        .onChange(of: bleManager.currentReading?.id) { _, _ in
            if let reading = bleManager.currentReading {
                addReadingToChart(reading)
            }
        }
        .onChange(of: bleManager.currentReading?.function) { oldFunc, newFunc in
            // Clear chart when switching measurement modes
            if oldFunc != newFunc {
                recordedReadings.removeAll()
            }
        }
    }

    // MARK: - iOS Layout (Full app experience)

    @ViewBuilder
    private var iOSLayout: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Connection status bar
                    connectionStatusBar

                    // Main measurement display
                    MeasurementHUDView(reading: bleManager.currentReading)

                    // Recording controls
                    if bleManager.connectedDevice != nil {
                        RecordingControlsView(bleManager: bleManager) { session in
                            savedSessions.append(session)
                        }
                    }

                    // Live trend chart
                    if !recordedReadings.isEmpty {
                        TrendChartView(readings: recordedReadings)
                    }

                    // No device connected
                    if bleManager.connectedDevice == nil {
                        noDevicePrompt
                    }

                    Spacer(minLength: 50)
                }
                .padding()
            }
            .background {
                LinearGradient(
                    colors: [
                        Color(hex: "0A1628"),
                        Color(hex: "0F2140"),
                        Color(hex: "0A1628")
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            }
            .navigationTitle("Ohm School")
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showDeviceList = true
                    } label: {
                        Label("Devices", systemImage: connectionIcon)
                    }
                    .tint(connectionColor)
                }
            }
            .sheet(isPresented: $showDeviceList) {
                DeviceListView(bleManager: bleManager)
            }
            .onChange(of: bleManager.currentReading?.id) { _, _ in
                if let reading = bleManager.currentReading {
                    addReadingToChart(reading)
                }
            }
            .onChange(of: bleManager.currentReading?.function) { oldFunc, newFunc in
                // Clear chart when switching measurement modes
                if oldFunc != newFunc {
                    recordedReadings.removeAll()
                }
            }
        }
    }

    // MARK: - Components

    private var connectionStatusBar: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(connectionColor)
                .frame(width: 8, height: 8)
                .shadow(color: connectionColor.opacity(0.6), radius: 4)

            if let device = bleManager.connectedDevice {
                Text(device.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)

                Text(device.connectionState.displayText)
                    .font(.caption)
                    .foregroundStyle(Color.ohmGray)

                if device.batteryLow {
                    Image(systemName: "battery.25")
                        .foregroundStyle(Color.ohmWarning)
                        .font(.caption)
                }
            } else {
                Text("No device connected")
                    .font(.subheadline)
                    .foregroundStyle(Color.ohmGray)
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassPanel(cornerRadius: 20)
    }

    private var noDevicePrompt: some View {
        VStack(spacing: 16) {
            Image(systemName: "gauge.with.dots.needle.bottom.50percent")
                .font(.system(size: 48))
                .foregroundStyle(Color.ohmCyan.opacity(0.5))

            Text("Connect a Multimeter")
                .font(.headline)
                .foregroundStyle(.white)

            Text("Tap the device icon to scan for Bluetooth multimeters.")
                .font(.subheadline)
                .foregroundStyle(Color.ohmGray)
                .multilineTextAlignment(.center)

            HUDActionButton(title: "FIND DEVICES", icon: "antenna.radiowaves.left.and.right") {
                showDeviceList = true
            }
        }
        .padding(32)
        .glassPanel()
    }

    // MARK: - Helpers

    private var connectionIcon: String {
        if bleManager.connectedDevice != nil {
            return "antenna.radiowaves.left.and.right"
        } else if bleManager.isScanning {
            return "antenna.radiowaves.left.and.right.circle"
        } else {
            return "antenna.radiowaves.left.and.right.slash"
        }
    }

    private var connectionColor: Color {
        switch bleManager.connectedDevice?.connectionState {
        case .ready:
            return .ohmGood
        case .connecting, .connected, .discovering:
            return .ohmGold
        case .error:
            return .ohmDanger
        default:
            return .secondary
        }
    }

    private func addReadingToChart(_ reading: MeasurementReading) {
        recordedReadings.append(reading)
        if recordedReadings.count > maxChartReadings {
            recordedReadings.removeFirst()
        }
    }

    private func toggleRecording() {
        if bleManager.isRecording {
            if let session = bleManager.stopRecording() {
                savedSessions.append(session)
            }
        } else {
            bleManager.startRecording()
        }
    }
}

#Preview {
    ContentView()
}
