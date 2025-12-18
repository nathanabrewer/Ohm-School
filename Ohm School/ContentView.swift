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
    #endif

    @ViewBuilder
    private var visionOSLayout: some View {
        HStack(alignment: .top, spacing: 20) {
            // Main HUD
            VStack(spacing: 16) {
                MeasurementHUDView(reading: bleManager.currentReading)

                // Mini chart when recording
                if bleManager.isRecording, !recordedReadings.isEmpty {
                    CompactTrendChart(readings: recordedReadings)
                        .frame(width: 200, height: 50)
                        .padding(8)
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }

            // Compact controls
            VStack(spacing: 12) {
                // Connection button
                Button {
                    showDeviceList = true
                } label: {
                    Image(systemName: connectionIcon)
                        .font(.title2)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.bordered)
                .tint(connectionColor)

                // Record button
                Button {
                    toggleRecording()
                } label: {
                    Image(systemName: bleManager.isRecording ? "stop.fill" : "record.circle")
                        .font(.title2)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.bordered)
                .tint(bleManager.isRecording ? .ohmDanger : .ohmGold)
                .disabled(bleManager.connectedDevice == nil)

                #if os(visionOS)
                // Open floating HUD button
                Button {
                    openWindow(id: "hud")
                } label: {
                    Image(systemName: "pip.enter")
                        .font(.title2)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.bordered)
                .tint(.ohmGold)
                .help("Open floating HUD")
                #endif
            }
        }
        .padding()
        .sheet(isPresented: $showDeviceList) {
            DeviceListView(bleManager: bleManager)
        }
        .onChange(of: bleManager.currentReading?.id) { _, _ in
            if let reading = bleManager.currentReading {
                addReadingToChart(reading)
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
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Live Trend")
                                .font(.headline)
                                .padding(.horizontal)

                            TrendChartView(readings: recordedReadings)
                        }
                    }

                    // No device connected
                    if bleManager.connectedDevice == nil {
                        noDevicePrompt
                    }

                    Spacer(minLength: 50)
                }
                .padding()
            }
            .navigationTitle("Ohm School")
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
        }
    }

    // MARK: - Components

    private var connectionStatusBar: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(connectionColor)
                .frame(width: 8, height: 8)

            if let device = bleManager.connectedDevice {
                Text(device.name)
                    .font(.subheadline.weight(.medium))

                Text(device.connectionState.displayText)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if device.batteryLow {
                    Image(systemName: "battery.25")
                        .foregroundStyle(Color.ohmWarning)
                        .font(.caption)
                }
            } else {
                Text("No device connected")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
    }

    private var noDevicePrompt: some View {
        VStack(spacing: 16) {
            Image(systemName: "gauge.with.dots.needle.bottom.50percent")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)

            Text("Connect a Multimeter")
                .font(.headline)

            Text("Tap the device icon to scan for Bluetooth multimeters.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                showDeviceList = true
            } label: {
                Label("Find Devices", systemImage: "antenna.radiowaves.left.and.right")
            }
            .buttonStyle(.borderedProminent)
            .tint(.ohmGold)
        }
        .padding(32)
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
