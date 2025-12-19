//
//  MultimeterDevice.swift
//  Ohm School
//
//  Model representing a BLE multimeter device
//

import Foundation
import CoreBluetooth

// MARK: - Supported Device Types

enum MultimeterType: String, CaseIterable, Codable {
    case owonB35 = "OWON B35"
    case owonB35Plus = "OWON B35+"
    case unknown = "Unknown"

    var displayName: String {
        rawValue
    }

    /// Known BLE advertisement name prefixes for device detection
    static func detectType(from name: String?) -> MultimeterType {
        guard let name = name?.uppercased() else { return .unknown }
        if name.contains("B35+") || name.contains("B35T+") {
            return .owonB35Plus
        } else if name.contains("B35") || name.contains("BDM") || name.contains("LILLIPUT") {
            return .owonB35
        }
        return .unknown
    }
}

// MARK: - Connection State

enum DeviceConnectionState: Equatable {
    case disconnected
    case connecting
    case connected
    case discovering
    case ready
    case error(String)

    var displayText: String {
        switch self {
        case .disconnected: return "Disconnected"
        case .connecting: return "Connecting..."
        case .connected: return "Connected"
        case .discovering: return "Setting up..."
        case .ready: return "Ready"
        case .error(let msg): return "Error: \(msg)"
        }
    }

    var isConnected: Bool {
        switch self {
        case .connected, .discovering, .ready:
            return true
        default:
            return false
        }
    }
}

// MARK: - Multimeter Device

@Observable
class MultimeterDevice: Identifiable {
    let id: UUID
    let peripheral: CBPeripheral?
    let type: MultimeterType

    var name: String
    var rssi: Int
    var connectionState: DeviceConnectionState = .disconnected
    var lastReading: MeasurementReading?
    var batteryLow: Bool = false

    // BLE Characteristics (set during discovery)
    var measurementCharacteristic: CBCharacteristic?
    var controlCharacteristic: CBCharacteristic?
    var commandCharacteristic: CBCharacteristic?

    init(peripheral: CBPeripheral, rssi: Int = 0) {
        self.id = peripheral.identifier
        self.peripheral = peripheral
        self.name = peripheral.name ?? "Unknown Device"
        self.rssi = rssi
        self.type = MultimeterType.detectType(from: peripheral.name)
    }

    /// Mock initializer for demo mode
    init(mockName: String, type: MultimeterType = .owonB35Plus) {
        self.id = UUID()
        self.peripheral = nil
        self.name = mockName
        self.rssi = -45
        self.type = type
        self.connectionState = .ready
    }

    var signalStrength: SignalStrength {
        SignalStrength.from(rssi: rssi)
    }
}

// MARK: - Signal Strength

enum SignalStrength {
    case excellent
    case good
    case fair
    case weak

    static func from(rssi: Int) -> SignalStrength {
        switch rssi {
        case -50...0: return .excellent
        case -60..<(-50): return .good
        case -70..<(-60): return .fair
        default: return .weak
        }
    }

    var iconName: String {
        switch self {
        case .excellent: return "wifi"
        case .good: return "wifi"
        case .fair: return "wifi.exclamationmark"
        case .weak: return "wifi.slash"
        }
    }
}

// MARK: - Hashable/Equatable

extension MultimeterDevice: Equatable {
    static func == (lhs: MultimeterDevice, rhs: MultimeterDevice) -> Bool {
        lhs.id == rhs.id
    }
}

extension MultimeterDevice: Hashable {
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

