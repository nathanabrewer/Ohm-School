//
//  DeviceListView.swift
//  Ohm School
//
//  Device scanning and connection management
//

import SwiftUI

struct DeviceListView: View {
    @Bindable var bleManager: BLEManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                // Bluetooth status
                if !bleManager.state.canScan {
                    BluetoothStatusSection(state: bleManager.state)
                }

                // Connected device
                if let device = bleManager.connectedDevice {
                    Section("Connected") {
                        ConnectedDeviceRow(device: device) {
                            bleManager.disconnect()
                        }
                    }
                }

                // Available devices
                Section {
                    if bleManager.discoveredDevices.isEmpty && bleManager.isScanning {
                        ScanningPlaceholder()
                    } else if bleManager.discoveredDevices.isEmpty {
                        EmptyDevicesPlaceholder()
                    } else {
                        ForEach(bleManager.discoveredDevices) { device in
                            DeviceRow(device: device) {
                                bleManager.connect(to: device)
                                // Don't dismiss - wait for connection to complete
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("Available Devices")
                        Spacer()
                        if bleManager.isScanning {
                            ProgressView()
                                .scaleEffect(0.8)
                        }
                    }
                }
            }
            .navigationTitle("Devices")
            #if !os(visionOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        if bleManager.isScanning {
                            bleManager.stopScanning()
                        } else {
                            bleManager.startScanning()
                        }
                    } label: {
                        Label(
                            bleManager.isScanning ? "Stop" : "Scan",
                            systemImage: bleManager.isScanning ? "stop.fill" : "antenna.radiowaves.left.and.right"
                        )
                    }
                    .disabled(!bleManager.state.canScan)
                }
            }
            .onAppear {
                if bleManager.state.canScan && bleManager.connectedDevice == nil {
                    bleManager.startScanning()
                }
            }
            .onDisappear {
                bleManager.stopScanning()
            }
            .onChange(of: bleManager.connectedDevice?.connectionState) { _, newState in
                // Auto-dismiss when connection is ready
                if newState == .ready {
                    dismiss()
                }
            }
        }
    }
}

// MARK: - Device Row

struct DeviceRow: View {
    let device: MultimeterDevice
    let onConnect: () -> Void

    var body: some View {
        Button(action: onConnect) {
            HStack(spacing: 12) {
                // Device icon
                Image(systemName: "gauge.with.dots.needle.bottom.50percent")
                    .font(.title2)
                    .foregroundStyle(Color.ohmGold)
                    .frame(width: 40)

                // Device info
                VStack(alignment: .leading, spacing: 2) {
                    Text(device.name)
                        .font(.headline)
                        .foregroundStyle(.primary)

                    Text(device.type.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // Signal strength
                SignalStrengthIndicator(strength: device.signalStrength)

                // Connection state
                if device.connectionState == .connecting {
                    ProgressView()
                        .scaleEffect(0.8)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(device.connectionState == .connecting)
    }
}

// MARK: - Connected Device Row

struct ConnectedDeviceRow: View {
    let device: MultimeterDevice
    let onDisconnect: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "gauge.with.dots.needle.bottom.50percent")
                .font(.title2)
                .foregroundStyle(Color.ohmGood)
                .frame(width: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(.headline)

                Text(device.connectionState.displayText)
                    .font(.caption)
                    .foregroundStyle(Color.ohmGood)
            }

            Spacer()

            Button("Disconnect", role: .destructive) {
                onDisconnect()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }
}

// MARK: - Signal Strength

struct SignalStrengthIndicator: View {
    let strength: SignalStrength

    var body: some View {
        Image(systemName: strength.iconName)
            .font(.caption)
            .foregroundStyle(strengthColor)
    }

    private var strengthColor: Color {
        switch strength {
        case .excellent, .good: return .ohmGood
        case .fair: return .ohmWarning
        case .weak: return .ohmDanger
        }
    }
}

// MARK: - Placeholders

struct ScanningPlaceholder: View {
    var body: some View {
        HStack {
            Spacer()
            VStack(spacing: 12) {
                ProgressView()
                Text("Scanning for devices...")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 20)
            Spacer()
        }
        .listRowBackground(Color.clear)
    }
}

struct EmptyDevicesPlaceholder: View {
    var body: some View {
        HStack {
            Spacer()
            VStack(spacing: 12) {
                Image(systemName: "antenna.radiowaves.left.and.right.slash")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)

                Text("No devices found")
                    .font(.headline)

                Text("Make sure your multimeter is powered on and in Bluetooth mode.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.vertical, 20)
            Spacer()
        }
        .listRowBackground(Color.clear)
    }
}

// MARK: - Bluetooth Status Section

struct BluetoothStatusSection: View {
    let state: BLEManagerState

    var body: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: statusIcon)
                    .font(.title2)
                    .foregroundStyle(statusColor)

                VStack(alignment: .leading, spacing: 2) {
                    Text(statusTitle)
                        .font(.headline)

                    Text(statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 8)
        }
    }

    private var statusIcon: String {
        switch state {
        case .poweredOff: return "bluetooth"
        case .unauthorized: return "lock.shield"
        case .unsupported: return "xmark.circle"
        default: return "exclamationmark.triangle"
        }
    }

    private var statusColor: Color {
        switch state {
        case .poweredOff: return .ohmWarning
        case .unauthorized, .unsupported: return .ohmDanger
        default: return .secondary
        }
    }

    private var statusTitle: String {
        switch state {
        case .poweredOff: return "Bluetooth Off"
        case .unauthorized: return "Permission Required"
        case .unsupported: return "Bluetooth Unavailable"
        default: return "Bluetooth Issue"
        }
    }

    private var statusMessage: String {
        switch state {
        case .poweredOff: return "Turn on Bluetooth in Settings to scan for devices."
        case .unauthorized: return "Ohm School needs Bluetooth permission. Enable it in Settings."
        case .unsupported: return "This device doesn't support Bluetooth Low Energy."
        default: return "There's an issue with Bluetooth. Try restarting the app."
        }
    }
}

// MARK: - Preview

#Preview {
    DeviceListView(bleManager: BLEManager.shared)
}
