//
//  Measurement.swift
//  Ohm School
//
//  Data models for multimeter measurements
//

import Foundation

// MARK: - Measurement Function Types

enum MeasurementFunction: Int, CaseIterable, Codable {
    case voltageDC = 0
    case voltageAC = 1
    case currentDC = 2
    case currentAC = 3
    case resistance = 4
    case capacitance = 5
    case frequency = 6
    case dutyCycle = 7
    case temperatureC = 8
    case temperatureF = 9
    case diode = 10
    case hFE = 11
    case continuity = 12

    var symbol: String {
        switch self {
        case .voltageDC: return "V"
        case .voltageAC: return "V"
        case .currentDC: return "A"
        case .currentAC: return "A"
        case .resistance: return "Ω"
        case .capacitance: return "F"
        case .frequency: return "Hz"
        case .dutyCycle: return "%"
        case .temperatureC: return "°C"
        case .temperatureF: return "°F"
        case .diode: return "V"
        case .hFE: return ""
        case .continuity: return "Ω"
        }
    }

    var name: String {
        switch self {
        case .voltageDC: return "DC Voltage"
        case .voltageAC: return "AC Voltage"
        case .currentDC: return "DC Current"
        case .currentAC: return "AC Current"
        case .resistance: return "Resistance"
        case .capacitance: return "Capacitance"
        case .frequency: return "Frequency"
        case .dutyCycle: return "Duty Cycle"
        case .temperatureC: return "Temperature"
        case .temperatureF: return "Temperature"
        case .diode: return "Diode"
        case .hFE: return "hFE"
        case .continuity: return "Continuity"
        }
    }

    var acModifier: String {
        switch self {
        case .voltageAC, .currentAC: return "AC"
        case .voltageDC, .currentDC: return "DC"
        default: return ""
        }
    }
}

// MARK: - Scale/Prefix

enum MeasurementScale: Int, Codable {
    case pico = 0    // p  10^-12
    case nano = 1    // n  10^-9
    case micro = 2   // µ  10^-6
    case milli = 3   // m  10^-3
    case unit = 4    //    10^0
    case kilo = 5    // k  10^3
    case mega = 6    // M  10^6

    var prefix: String {
        switch self {
        case .pico: return "p"
        case .nano: return "n"
        case .micro: return "µ"
        case .milli: return "m"
        case .unit: return ""
        case .kilo: return "k"
        case .mega: return "M"
        }
    }

    var multiplier: Double {
        switch self {
        case .pico: return 1e-12
        case .nano: return 1e-9
        case .micro: return 1e-6
        case .milli: return 1e-3
        case .unit: return 1
        case .kilo: return 1e3
        case .mega: return 1e6
        }
    }
}

// MARK: - Measurement Reading

struct MeasurementReading: Identifiable, Codable {
    let id: UUID
    let timestamp: Date
    let function: MeasurementFunction
    let scale: MeasurementScale
    let rawValue: Int16
    let decimalPlaces: Int
    let isOverload: Bool
    let isLowBattery: Bool
    let isHold: Bool
    let isRelative: Bool
    let isAutoRange: Bool

    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        function: MeasurementFunction,
        scale: MeasurementScale,
        rawValue: Int16,
        decimalPlaces: Int,
        isOverload: Bool = false,
        isLowBattery: Bool = false,
        isHold: Bool = false,
        isRelative: Bool = false,
        isAutoRange: Bool = true
    ) {
        self.id = id
        self.timestamp = timestamp
        self.function = function
        self.scale = scale
        self.rawValue = rawValue
        self.decimalPlaces = decimalPlaces
        self.isOverload = isOverload
        self.isLowBattery = isLowBattery
        self.isHold = isHold
        self.isRelative = isRelative
        self.isAutoRange = isAutoRange
    }

    /// The displayed value with decimal point applied
    var displayValue: Double {
        Double(rawValue) / pow(10, Double(decimalPlaces))
    }

    /// The actual value in base units (e.g., Volts, not millivolts)
    var baseValue: Double {
        displayValue * scale.multiplier
    }

    /// Formatted string for display (e.g., "12.34")
    var formattedValue: String {
        if isOverload {
            return "OL"
        }
        return String(format: "%.\(decimalPlaces)f", displayValue)
    }

    /// Full unit string with prefix (e.g., "mV", "kΩ")
    var unitString: String {
        "\(scale.prefix)\(function.symbol)"
    }

    /// Full display string (e.g., "12.34 mV DC")
    var fullDisplayString: String {
        let modifier = function.acModifier.isEmpty ? "" : " \(function.acModifier)"
        return "\(formattedValue) \(unitString)\(modifier)"
    }
}

// MARK: - Measurement Session (for logging/trends)

struct MeasurementSession: Identifiable, Codable {
    let id: UUID
    let startTime: Date
    var endTime: Date?
    var readings: [MeasurementReading]
    var name: String
    var notes: String

    init(
        id: UUID = UUID(),
        startTime: Date = Date(),
        name: String = "",
        notes: String = ""
    ) {
        self.id = id
        self.startTime = startTime
        self.endTime = nil
        self.readings = []
        self.name = name
        self.notes = notes
    }

    var duration: TimeInterval {
        (endTime ?? Date()).timeIntervalSince(startTime)
    }

    var readingCount: Int {
        readings.count
    }

    var minValue: Double? {
        readings.map(\.baseValue).min()
    }

    var maxValue: Double? {
        readings.map(\.baseValue).max()
    }

    var averageValue: Double? {
        guard !readings.isEmpty else { return nil }
        return readings.map(\.baseValue).reduce(0, +) / Double(readings.count)
    }

    mutating func addReading(_ reading: MeasurementReading) {
        readings.append(reading)
    }

    mutating func end() {
        endTime = Date()
    }
}
