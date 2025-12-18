//
//  OwonB35Protocol.swift
//  Ohm School
//
//  Protocol parser for Owon B35/B35+ multimeters
//  Reference: https://github.com/DeanCording/owonb35/blob/master/owonb35.c
//

import Foundation
import CoreBluetooth

// MARK: - BLE UUIDs for Owon B35

struct OwonB35UUIDs {
    // Service UUID - the main service containing all characteristics
    static let service = CBUUID(string: "FFF0")

    // Characteristic UUIDs
    static let command = CBUUID(string: "FFF1")      // Write: timestamps, config
    static let control = CBUUID(string: "FFF3")      // Write: button commands
    static let measurement = CBUUID(string: "FFF4")  // Notify: measurement data
}

// MARK: - Control Commands

enum OwonB35Command: UInt16 {
    case select = 0x0101    // SELECT button
    case auto = 0x0002      // AUTO button
    case range = 0x0102     // RANGE button
    case light = 0x0003     // Backlight toggle
    case relative = 0x0103  // REL button
    case hold = 0x0005      // HOLD button
    case minMax = 0x0006    // MIN/MAX button
    case exitMinMax = 0x0106

    var data: Data {
        var value = self.rawValue.bigEndian
        return Data(bytes: &value, count: 2)
    }
}

// MARK: - Protocol Parser

struct OwonB35Protocol {

    /// Parse measurement packet from the Owon B35
    /// Supports both ASCII format (14 bytes) and binary format (6 bytes)
    static func parseMeasurement(data: Data) -> MeasurementReading? {
        let bytes = [UInt8](data)

        // Detect protocol type by checking for ASCII format markers
        // ASCII format: starts with '+' (0x2B) or '-' (0x2D), ends with CR LF (0x0D 0x0A)
        if bytes.count >= 10 && (bytes[0] == 0x2B || bytes[0] == 0x2D) {
            return parseASCIIFormat(bytes: bytes, data: data)
        } else if bytes.count >= 6 {
            return parseBinaryFormat(bytes: bytes, data: data)
        }

        return nil
    }

    /// Parse ASCII/hybrid format (B35T+ and some B35 variants)
    /// Format: [sign][d0][d1][d2][d3][space][func][dec][NULL][flags...][CR][LF]
    /// Byte 6 is the function indicator:
    ///   '0' = DC V, '1' = AC V, '2' = DC mA, '3' = DC A, '4' = Ohms, etc.
    private static func parseASCIIFormat(bytes: [UInt8], data: Data) -> MeasurementReading? {
        guard bytes.count >= 8 else {
            print("⚠️ ASCII packet too short: \(bytes.count) bytes")
            return nil
        }

        // Byte 0: Sign ('+' 0x2B or '-' 0x2D)
        let isNegative = bytes[0] == 0x2D

        // Bytes 1-4: 4-digit value
        var valueStr = ""
        for i in 1...4 {
            if i < bytes.count && bytes[i] >= 0x30 && bytes[i] <= 0x39 {
                valueStr.append(Character(UnicodeScalar(bytes[i])))
            }
        }
        var rawValue = Int16(valueStr) ?? 0
        if isNegative {
            rawValue = -rawValue
        }

        // Byte 5: Space (0x20)
        // Byte 6: Function indicator
        let byte6 = bytes.count > 6 ? bytes[6] : 0x30

        // Byte 7: Decimal places (if digit) or flags
        let byte7 = bytes.count > 7 ? bytes[7] : 0
        var decimalPlaces = 1  // Default

        if byte7 >= 0x30 && byte7 <= 0x39 {
            decimalPlaces = Int(byte7) - 0x30
        }

        // Byte 11: Range indicator for scaling
        let byte11 = bytes.count > 11 ? bytes[11] : 0

        // Get all flag bytes
        let byte9 = bytes.count > 9 ? bytes[9] : 0
        let byte10 = bytes.count > 10 ? bytes[10] : 0

        // AC/DC detection from byte 7 flags
        let isAC = (byte7 & 0x08) != 0   // Bit 3 = AC
        let isDC = (byte7 & 0x10) != 0   // Bit 4 = DC

        var function: MeasurementFunction = .voltageDC
        var scale: MeasurementScale = .unit

        // b11 = 61 (0x3D) indicates special modes
        if byte11 == 61 {
            // Use b10 to determine which special mode
            switch byte10 {
            case 2:   // Temp
                function = .temperatureC
                scale = .unit
            case 8:   // Hz
                function = .frequency
                scale = .unit
            case 16:  // hFE
                function = .hFE
                scale = .unit
            case 32:  // Ohms
                function = .resistance
                // Determine ohms scale from b6 or decimal
                if decimalPlaces >= 3 {
                    scale = .kilo
                } else if decimalPlaces == 1 {
                    scale = .mega
                } else {
                    scale = .unit
                }
            default:
                print("⚠️ Unknown special mode b10=\(byte10)")
                function = .voltageDC
            }
        } else {
            // Normal modes - use b10 to determine Voltage vs Current
            // b10 = 128 → Voltage
            // b10 = 64 → Current
            let isVoltage = (byte10 == 128)
            let isCurrent = (byte10 == 64)

            // Use b9 for scale
            // b9 = 0 → unit (V, A)
            // b9 = 64 → milli (mV, mA)
            // b9 = 128 → micro (µA)
            switch byte9 {
            case 0:
                scale = .unit
            case 64:
                scale = .milli
            case 128:
                scale = .micro
            default:
                scale = .unit
            }

            if isVoltage {
                function = isAC ? .voltageAC : .voltageDC
            } else if isCurrent {
                function = isAC ? .currentAC : .currentDC
            } else {
                // Fallback
                print("⚠️ Unknown mode b10=\(byte10) b9=\(byte9)")
                function = isAC ? .voltageAC : .voltageDC
            }
        }

        // Status flags (byte9/byte10 already declared above)
        let isAutoRange = (byte9 & 0x40) != 0
        let isHold = false  // TODO: find correct bit
        let isRelative = false  // TODO: find correct bit
        let isLowBattery = (byte11 & 0x08) != 0

        // Check for overload
        let isOverload = valueStr.contains("?") || valueStr.contains(":") ||
                         (rawValue == 9999 || rawValue == -9999)

        #if DEBUG
        let signStr = isNegative ? "-" : "+"
        // Show ALL relevant bytes for debugging
        let b8 = bytes.count > 8 ? bytes[8] : 0
        print("📊 RAW: b6=\(byte6) b7=\(byte7) b8=\(b8) b9=\(byte9) b10=\(byte10) b11=\(byte11)")
        print("   VAL: \(signStr)\(valueStr) dec=\(decimalPlaces) → \(function.name) \(scale.prefix)\(function.symbol)")
        #endif

        return MeasurementReading(
            function: function,
            scale: scale,
            rawValue: rawValue,
            decimalPlaces: decimalPlaces,
            isOverload: isOverload,
            isLowBattery: isLowBattery,
            isHold: isHold,
            isRelative: isRelative,
            isAutoRange: isAutoRange
        )
    }

    /// Parse binary format (original B35)
    /// Packet structure (little-endian 16-bit words):
    /// - Word 0 (bytes 0-1): Config - function[6:9], scale[3:5], decimal[0:2]
    /// - Word 1 (bytes 2-3): Status flags
    /// - Word 2 (bytes 4-5): Measurement value (sign-magnitude format)
    private static func parseBinaryFormat(bytes: [UInt8], data: Data) -> MeasurementReading? {
        // Word 0: Configuration (LITTLE-ENDIAN: low byte first)
        let config = UInt16(bytes[0]) | (UInt16(bytes[1]) << 8)

        // Extract fields from config word
        let functionRaw = Int((config >> 6) & 0x0F)
        let scaleRaw = Int((config >> 3) & 0x07)
        let decimalPlaces = Int(config & 0x07)

        // Word 1: Status flags (little-endian)
        let status = UInt16(bytes[2]) | (UInt16(bytes[3]) << 8)
        let isHold = (status & 0x0001) != 0
        let isRelative = (status & 0x0002) != 0
        let isAutoRange = (status & 0x0004) != 0
        let isLowBattery = (status & 0x0008) != 0

        // Word 2: Measurement value (little-endian, sign-magnitude format)
        let rawUnsigned = UInt16(bytes[4]) | (UInt16(bytes[5]) << 8)
        let isOverload = rawUnsigned == 0x7FFF

        let rawValue: Int16
        if rawUnsigned >= 0x8000 {
            rawValue = -Int16(rawUnsigned & 0x7FFF)
        } else {
            rawValue = Int16(rawUnsigned)
        }

        #if DEBUG
        print("📊 BIN: [\(data.hexString)] func=\(functionRaw) scale=\(scaleRaw) dec=\(decimalPlaces) val=\(rawValue)")
        #endif

        guard let function = MeasurementFunction(rawValue: functionRaw),
              let scale = MeasurementScale(rawValue: scaleRaw == 0 ? 4 : scaleRaw) else {
            print("⚠️ Unknown function=\(functionRaw) scale=\(scaleRaw)")
            return nil
        }

        return MeasurementReading(
            function: function,
            scale: scale,
            rawValue: rawValue,
            decimalPlaces: decimalPlaces,
            isOverload: isOverload,
            isLowBattery: isLowBattery,
            isHold: isHold,
            isRelative: isRelative,
            isAutoRange: isAutoRange
        )
    }

    /// Create a timestamp command for data recording
    static func timestampCommand() -> Data {
        let now = Date()
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: now)

        var data = Data(count: 8)
        data[0] = 0x00  // Command type
        data[1] = UInt8((components.year ?? 2025) - 2000)
        data[2] = UInt8(components.month ?? 1)
        data[3] = UInt8(components.day ?? 1)
        data[4] = UInt8(components.hour ?? 0)
        data[5] = UInt8(components.minute ?? 0)
        data[6] = UInt8(components.second ?? 0)
        data[7] = 0x00  // Reserved

        return data
    }

    /// Create an interval command for recording frequency
    static func intervalCommand(seconds: UInt16) -> Data {
        var data = Data(count: 4)
        data[0] = 0x01  // Command type: interval
        data[1] = UInt8(seconds >> 8)
        data[2] = UInt8(seconds & 0xFF)
        data[3] = 0x00  // Reserved
        return data
    }
}

// MARK: - Debug Extensions

extension Data {
    var hexString: String {
        map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}

extension String {
    func leftPadded(to length: Int, with character: Character = "0") -> String {
        String(repeating: character, count: max(0, length - count)) + self
    }
}
