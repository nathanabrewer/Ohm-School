//
//  BLEManager.swift
//  Ohm School
//
//  CoreBluetooth manager for multimeter device communication
//

import Foundation
import CoreBluetooth
import os.log

// MARK: - BLE Manager State

enum BLEManagerState: Equatable {
    case unknown
    case resetting
    case unsupported
    case unauthorized
    case poweredOff
    case poweredOn
    case scanning

    var canScan: Bool {
        self == .poweredOn || self == .scanning
    }
}

// MARK: - BLE Manager

// MARK: - Demo Mode Flag
// Set to true to enable demo mode with mock data for screenshots
#if DEBUG
let DEMO_MODE = true  // Toggle this for screenshot mode
#else
let DEMO_MODE = false
#endif

@Observable
class BLEManager: NSObject {
    // Singleton for app-wide access
    static let shared = BLEManager()

    // State
    var state: BLEManagerState = .unknown
    var discoveredDevices: [MultimeterDevice] = []
    var connectedDevice: MultimeterDevice?
    var isScanning: Bool = false

    // Current measurement (updated in real-time)
    var currentReading: MeasurementReading?

    // Session recording
    var isRecording: Bool = false
    var currentSession: MeasurementSession?

    // visionOS immersive space state (shared)
    var isHeadLockedActive: Bool = false

    // Auto-reconnect
    var autoReconnectEnabled: Bool = true
    private var lastConnectedDeviceID: UUID?
    private var reconnectAttempts: Int = 0
    private let maxReconnectAttempts: Int = 10
    private var isManualDisconnect: Bool = false

    // Demo mode
    private var demoTimer: Timer?
    private var demoReadingIndex: Int = 0

    // Private
    private var centralManager: CBCentralManager!
    private var deviceMap: [UUID: MultimeterDevice] = [:]
    private let logger = Logger(subsystem: "com.ohmschool", category: "BLE")

    override init() {
        super.init()

        if DEMO_MODE {
            startDemoMode()
        } else {
            centralManager = CBCentralManager(delegate: self, queue: .main)
        }
    }

    // MARK: - Demo Mode

    private func startDemoMode() {
        state = .poweredOn

        // Create a fake connected device
        let mockDevice = MultimeterDevice(mockName: "OWON B35T+")
        connectedDevice = mockDevice
        discoveredDevices = [mockDevice]

        // Start generating demo readings
        demoTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.generateDemoReading()
        }

        logger.info("🎬 Demo mode started")
    }

    private func generateDemoReading() {
        // Cycle through different demo readings for variety
        let demoReadings: [MeasurementReading] = [
            // DC Voltage - the classic 1.667V
            MeasurementReading(function: .voltageDC, scale: .unit, rawValue: 1667, decimalPlaces: 3),
            MeasurementReading(function: .voltageDC, scale: .unit, rawValue: 1668, decimalPlaces: 3),
            MeasurementReading(function: .voltageDC, scale: .unit, rawValue: 1666, decimalPlaces: 3),
            MeasurementReading(function: .voltageDC, scale: .unit, rawValue: 1667, decimalPlaces: 3),
            MeasurementReading(function: .voltageDC, scale: .unit, rawValue: 1669, decimalPlaces: 3),
            MeasurementReading(function: .voltageDC, scale: .unit, rawValue: 1667, decimalPlaces: 3),
        ]

        currentReading = demoReadings[demoReadingIndex % demoReadings.count]
        connectedDevice?.lastReading = currentReading
        demoReadingIndex += 1
    }

    // MARK: - Scanning

    func startScanning() {
        guard state.canScan else {
            logger.warning("Cannot scan - Bluetooth not ready: \(String(describing: self.state))")
            return
        }

        discoveredDevices.removeAll()
        deviceMap.removeAll()

        // Scan for devices with the Owon service, or all devices
        centralManager.scanForPeripherals(
            withServices: nil,  // Scan all - Owon doesn't always advertise service UUID
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )

        isScanning = true
        state = .scanning
        logger.info("Started scanning for devices")

        // Auto-stop after 30 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) { [weak self] in
            if self?.isScanning == true {
                self?.stopScanning()
            }
        }
    }

    func stopScanning() {
        centralManager.stopScan()
        isScanning = false
        if state == .scanning {
            state = .poweredOn
        }
        logger.info("Stopped scanning")
    }

    // MARK: - Connection

    private var connectionTimeoutWork: DispatchWorkItem?

    func connect(to device: MultimeterDevice) {
        guard state.canScan else {
            logger.warning("Cannot connect - state is \(String(describing: self.state))")
            return
        }

        guard let peripheral = device.peripheral else {
            logger.warning("Cannot connect - device has no peripheral (mock device?)")
            return
        }

        stopScanning()
        reconnectAttempts = 0
        isManualDisconnect = false
        lastConnectedDeviceID = peripheral.identifier  // Remember for reconnect
        device.connectionState = .connecting

        // Make sure device is in our map
        deviceMap[peripheral.identifier] = device

        // Cancel any existing timeout
        connectionTimeoutWork?.cancel()

        // Set connection timeout (20 seconds - BLE can be slow)
        let timeoutWork = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            if device.connectionState == .connecting {
                self.logger.error("Connection timeout for \(device.name)")
                device.connectionState = .error("Connection timeout - is device connected elsewhere?")
                self.centralManager.cancelPeripheralConnection(peripheral)
                // Try to reconnect
                self.scheduleReconnect(delay: 2.0)
            }
        }
        connectionTimeoutWork = timeoutWork
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: timeoutWork)

        logger.info("Connecting to \(device.name) (peripheral state: \(peripheral.state.rawValue))")
        centralManager.connect(peripheral, options: [
            CBConnectPeripheralOptionNotifyOnConnectionKey: true,
            CBConnectPeripheralOptionNotifyOnDisconnectionKey: true
        ])
    }

    func disconnect() {
        guard let device = connectedDevice else { return }

        // Mark as manual disconnect so we don't auto-reconnect
        isManualDisconnect = true
        lastConnectedDeviceID = nil
        reconnectAttempts = 0

        if let peripheral = device.peripheral {
            centralManager.cancelPeripheralConnection(peripheral)
        }
        device.connectionState = .disconnected
        connectedDevice = nil
        currentReading = nil
        logger.info("Manual disconnect from \(device.name)")
    }

    // MARK: - Auto-Reconnect

    private func attemptReconnect() {
        guard autoReconnectEnabled,
              let lastID = lastConnectedDeviceID,
              reconnectAttempts < maxReconnectAttempts,
              state.canScan else {
            if reconnectAttempts >= maxReconnectAttempts {
                logger.warning("Max reconnect attempts reached - giving up")
                reconnectAttempts = 0
            }
            return
        }

        reconnectAttempts += 1
        logger.info("🔄 Auto-reconnect attempt \(self.reconnectAttempts)/\(self.maxReconnectAttempts)")

        // Try to reconnect to known peripheral
        let knownPeripherals = centralManager.retrievePeripherals(withIdentifiers: [lastID])
        if let peripheral = knownPeripherals.first {
            let device = deviceMap[lastID] ?? MultimeterDevice(peripheral: peripheral)
            deviceMap[lastID] = device
            device.connectionState = .connecting

            // Set timeout for this reconnect attempt
            let timeoutWork = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                if device.connectionState == .connecting {
                    self.logger.warning("Reconnect attempt timed out")
                    self.centralManager.cancelPeripheralConnection(peripheral)
                    self.scheduleReconnect(delay: 1.0)  // Try again quickly
                }
            }
            connectionTimeoutWork?.cancel()
            connectionTimeoutWork = timeoutWork
            DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: timeoutWork)

            centralManager.connect(peripheral, options: [
                CBConnectPeripheralOptionNotifyOnConnectionKey: true,
                CBConnectPeripheralOptionNotifyOnDisconnectionKey: true
            ])
        } else {
            // Peripheral not found, start scanning to find it again
            logger.info("Device not cached, scanning to find it...")
            startScanning()
        }
    }

    private func scheduleReconnect(delay: TimeInterval = 1.0) {
        guard autoReconnectEnabled && lastConnectedDeviceID != nil else { return }

        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.attemptReconnect()
        }
    }

    // MARK: - Device Control

    func sendCommand(_ command: OwonB35Command) {
        guard let device = connectedDevice,
              let peripheral = device.peripheral,
              let characteristic = device.controlCharacteristic else {
            logger.warning("Cannot send command - not connected or no control characteristic")
            return
        }

        peripheral.writeValue(
            command.data,
            for: characteristic,
            type: .withoutResponse
        )
        logger.debug("Sent command: \(String(describing: command))")
    }

    // MARK: - Recording

    func startRecording(name: String = "") {
        guard connectedDevice != nil else { return }

        currentSession = MeasurementSession(name: name)
        isRecording = true
        logger.info("Started recording session: \(name)")
    }

    func stopRecording() -> MeasurementSession? {
        guard var session = currentSession else { return nil }

        session.end()
        isRecording = false

        let completedSession = session
        currentSession = nil

        logger.info("Stopped recording - \(completedSession.readingCount) readings")
        return completedSession
    }

    // MARK: - Private Helpers

    private func discoverServices(for device: MultimeterDevice) {
        guard let peripheral = device.peripheral else {
            logger.warning("Cannot discover services - no peripheral")
            return
        }

        device.connectionState = .discovering
        peripheral.delegate = self
        // Discover all services first, then filter for what we need
        // Some devices may use different service UUIDs
        peripheral.discoverServices(nil)
        logger.info("Discovering services for \(device.name)")
    }

    private func handleMeasurementData(_ data: Data, from device: MultimeterDevice) {
        guard let reading = OwonB35Protocol.parseMeasurement(data: data) else {
            logger.warning("Failed to parse measurement: \(data.hexString)")
            return
        }

        // Update current reading
        currentReading = reading
        device.lastReading = reading
        device.batteryLow = reading.isLowBattery

        // Record if session is active
        if isRecording, currentSession != nil {
            currentSession?.addReading(reading)
        }

        logger.debug("Reading: \(reading.fullDisplayString)")
    }
}

// MARK: - CBCentralManagerDelegate

extension BLEManager: CBCentralManagerDelegate {

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .unknown:
            state = .unknown
        case .resetting:
            state = .resetting
        case .unsupported:
            state = .unsupported
        case .unauthorized:
            state = .unauthorized
        case .poweredOff:
            state = .poweredOff
        case .poweredOn:
            state = .poweredOn
            // Auto-start scanning when Bluetooth is ready
            if connectedDevice == nil {
                logger.info("Bluetooth ready - auto-starting scan")
                startScanning()
            }
            // Try to reconnect to last device
            if lastConnectedDeviceID != nil && connectedDevice == nil {
                scheduleReconnect(delay: 0.5)
            }
        @unknown default:
            state = .unknown
        }
        logger.info("Bluetooth state: \(String(describing: self.state))")
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        // Filter for likely multimeters
        let name = peripheral.name ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String

        // Skip unnamed devices
        guard let deviceName = name, !deviceName.isEmpty else { return }

        // Check if this is a known multimeter type
        let type = MultimeterType.detectType(from: deviceName)

        // Only show known multimeter types
        guard type != .unknown else { return }

        if let existing = deviceMap[peripheral.identifier] {
            existing.rssi = RSSI.intValue
        } else {
            let device = MultimeterDevice(peripheral: peripheral, rssi: RSSI.intValue)
            device.name = deviceName
            deviceMap[peripheral.identifier] = device
            discoveredDevices.append(device)
            logger.info("Discovered meter: \(deviceName) (\(type.displayName)) RSSI: \(RSSI)")

            // Auto-connect if this is the only meter and we're not already connected
            if discoveredDevices.count == 1 && connectedDevice == nil {
                logger.info("Auto-connecting to only available meter: \(deviceName)")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                    self?.connect(to: device)
                }
            }
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        // Cancel connection timeout
        connectionTimeoutWork?.cancel()
        connectionTimeoutWork = nil

        guard let device = deviceMap[peripheral.identifier] else {
            logger.warning("Connected to unknown peripheral: \(peripheral.identifier)")
            return
        }

        device.connectionState = .connected
        connectedDevice = device
        lastConnectedDeviceID = peripheral.identifier  // Remember for auto-reconnect
        reconnectAttempts = 0
        logger.info("Connected to \(device.name) - discovering services...")
        discoverServices(for: device)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        // Cancel connection timeout
        connectionTimeoutWork?.cancel()
        connectionTimeoutWork = nil

        guard let device = deviceMap[peripheral.identifier] else { return }

        device.connectionState = .error(error?.localizedDescription ?? "Connection failed")
        logger.error("Failed to connect to \(device.name): \(error?.localizedDescription ?? "unknown")")

        // Try to reconnect if this was our last connected device
        if peripheral.identifier == lastConnectedDeviceID {
            scheduleReconnect(delay: 3.0)
        }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard let device = deviceMap[peripheral.identifier] else { return }

        device.connectionState = .disconnected
        device.measurementCharacteristic = nil
        device.controlCharacteristic = nil
        device.commandCharacteristic = nil

        let wasConnected = connectedDevice?.id == device.id
        if wasConnected {
            connectedDevice = nil
            currentReading = nil
        }

        logger.info("Disconnected from \(device.name): \(error?.localizedDescription ?? "clean")")

        // Auto-reconnect unless it was a manual disconnect
        if wasConnected && !isManualDisconnect && lastConnectedDeviceID != nil {
            logger.info("Will attempt auto-reconnect to \(device.name)")
            scheduleReconnect(delay: 1.0)
        }

        // Reset manual disconnect flag
        isManualDisconnect = false
    }
}

// MARK: - CBPeripheralDelegate

extension BLEManager: CBPeripheralDelegate {

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let device = deviceMap[peripheral.identifier] else { return }

        if let error = error {
            device.connectionState = .error(error.localizedDescription)
            logger.error("Service discovery failed: \(error.localizedDescription)")
            return
        }

        guard let services = peripheral.services else {
            logger.warning("No services found on \(device.name)")
            device.connectionState = .error("No services found")
            return
        }

        logger.info("Found \(services.count) services on \(device.name)")

        for service in services {
            logger.info("Service: \(service.uuid.uuidString)")
            // Discover all characteristics for each service
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let device = deviceMap[peripheral.identifier] else { return }

        if let error = error {
            device.connectionState = .error(error.localizedDescription)
            logger.error("Characteristic discovery failed: \(error.localizedDescription)")
            return
        }

        guard let characteristics = service.characteristics else {
            logger.warning("No characteristics in service \(service.uuid)")
            return
        }

        logger.info("Service \(service.uuid.uuidString) has \(characteristics.count) characteristics")

        for characteristic in characteristics {
            let props = characteristic.properties
            let propsStr = [
                props.contains(.read) ? "R" : "",
                props.contains(.write) ? "W" : "",
                props.contains(.writeWithoutResponse) ? "w" : "",
                props.contains(.notify) ? "N" : "",
                props.contains(.indicate) ? "I" : ""
            ].joined()
            logger.info("  Char: \(characteristic.uuid.uuidString) [\(propsStr)]")

            switch characteristic.uuid {
            case OwonB35UUIDs.measurement:
                device.measurementCharacteristic = characteristic
                // Subscribe to notifications
                peripheral.setNotifyValue(true, for: characteristic)
                logger.info("Subscribed to measurement notifications (FFF4)")

            case OwonB35UUIDs.control:
                device.controlCharacteristic = characteristic
                logger.info("Found control characteristic (FFF3)")

            case OwonB35UUIDs.command:
                device.commandCharacteristic = characteristic
                logger.info("Found command characteristic (FFF1)")

            default:
                // Check for any notify characteristic as fallback
                if props.contains(.notify) && device.measurementCharacteristic == nil {
                    logger.info("Found alternate notify characteristic: \(characteristic.uuid)")
                    device.measurementCharacteristic = characteristic
                    peripheral.setNotifyValue(true, for: characteristic)
                }
            }
        }

        // Check if we have what we need
        if device.measurementCharacteristic != nil {
            device.connectionState = .ready
            logger.info("Device ready: \(device.name)")
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let device = deviceMap[peripheral.identifier],
              let data = characteristic.value else { return }

        if let error = error {
            logger.error("Value update error: \(error.localizedDescription)")
            return
        }

        if characteristic.uuid == OwonB35UUIDs.measurement {
            handleMeasurementData(data, from: device)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        if let error = error {
            logger.error("Notification state error: \(error.localizedDescription)")
        } else {
            logger.debug("Notifications \(characteristic.isNotifying ? "enabled" : "disabled") for \(characteristic.uuid)")
        }
    }
}
