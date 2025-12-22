# Ohm School

**Bluetooth Multimeter Companion for iOS & visionOS**

<p align="center">
  <img src="docs/assets/hero.png" alt="Ohm School Screenshot" width="600">
</p>

Ohm School connects to Bluetooth Low Energy (BLE) multimeters and displays real-time measurements on your iPhone, iPad, or Apple Vision Pro. Features include live trend charts, session recording, and on Vision Pro—a head-locked HUD that follows your gaze.

## Supported Multimeters

| Brand | Model | Protocol | Status |
|-------|-------|----------|--------|
| Owon | B35 | Binary (6-byte) | ✅ Supported |
| Owon | B35T | ASCII (14-byte) | ✅ Supported |
| Owon | B35T+ | ASCII (14-byte) | ✅ Supported |
| Owon | B41T+ | ASCII (14-byte) | ✅ Should work |
| LILLIPUT | BDM Series | ASCII (14-byte) | ✅ Supported |

> **Note:** These meters are often rebranded. If your meter advertises via Bluetooth as "B35", "BDM", or "LILLIPUT", it will likely work.

## Features

- **Real-Time Display** — See voltage, current, resistance, capacitance, frequency, and temperature instantly
- **Live Trend Charts** — Visualize measurements over time with smooth animations
- **Auto-Connect** — Automatically connects to the first discovered meter
- **Auto-Reconnect** — Aggressively reconnects if connection is lost
- **Session Recording** — Record measurements for later review
- **visionOS Support** — Floating windows and head-locked HUD on Apple Vision Pro

## BLE Protocol

### Service & Characteristics

| UUID | Name | Properties | Description |
|------|------|------------|-------------|
| `FFF0` | Main Service | — | Primary service containing all characteristics |
| `FFF1` | Command | Write | Timestamps, recording config |
| `FFF3` | Control | Write | Button commands (SELECT, HOLD, REL, etc.) |
| `FFF4` | Measurement | Notify | Real-time measurement data |

### Control Commands (FFF3)

Write these 2-byte values to simulate button presses:

```swift
enum OwonB35Command: UInt16 {
    case select   = 0x0101  // SELECT button
    case auto     = 0x0002  // AUTO button
    case range    = 0x0102  // RANGE button
    case light    = 0x0003  // Backlight toggle
    case relative = 0x0103  // REL/Delta button
    case hold     = 0x0005  // HOLD button
    case minMax   = 0x0006  // MIN/MAX button
}
```

### Measurement Packet Format

The meter sends notifications on `FFF4` with measurement data. There are two formats:

#### Binary Format (6 bytes) — Original B35

```
Byte 0-1: Config word (little-endian)
  - Bits 0-2:  Decimal places (0-7)
  - Bits 3-5:  Scale (1=nano, 2=micro, 3=milli, 4=unit, 5=kilo, 6=mega)
  - Bits 6-9:  Function code

Byte 2-3: Status flags (little-endian)
  - Bit 0: HOLD
  - Bit 1: REL/Delta
  - Bit 2: Auto-range
  - Bit 3: Low battery

Byte 4-5: Measurement value (sign-magnitude, little-endian)
  - 0x7FFF = Overload
  - MSB set = negative
```

#### ASCII Format (14 bytes) — B35T/B35T+

```
Byte 0:     Sign ('+' 0x2B or '-' 0x2D)
Byte 1-4:   4-digit ASCII value ("0123")
Byte 5:     Space (0x20)
Byte 6:     Function indicator
Byte 7:     Decimal places / flags
Byte 8:     Reserved
Byte 9:     Scale flags
Byte 10:    Function flags
Byte 11:    Range indicator
Byte 12-13: CR LF (0x0D 0x0A)
```

**Function Flags (Byte 10):**

| Value | Function |
|-------|----------|
| 128 | Voltage (DC/AC based on byte 7) |
| 64 | Current (DC/AC based on byte 7) |
| 32 | Resistance |
| 16 | hFE (transistor gain) |
| 8 | Frequency |
| 4 | Capacitance |
| 2 | Temperature °C |
| 1 | Temperature °F |

**Scale Flags (Byte 9):**

| Value | Scale |
|-------|-------|
| 0 | Base unit |
| 64 | Milli (m) |
| 128 | Micro (µ) |

**AC/DC Detection (Byte 7 flags):**
- Bit 3 (0x08): AC mode
- Bit 4 (0x10): DC mode

### Measurement Functions

| Code | Function | Symbol |
|------|----------|--------|
| 0 | DC Voltage | V DC |
| 1 | AC Voltage | V AC |
| 2 | DC Current | A DC |
| 3 | AC Current | A AC |
| 4 | Resistance | Ω |
| 5 | Capacitance | F |
| 6 | Frequency | Hz |
| 7 | Duty Cycle | % |
| 8 | Temperature (C) | °C |
| 9 | Temperature (F) | °F |
| 10 | Diode | V |
| 11 | hFE | — |
| 12 | Continuity | Ω |

## Building

### Requirements

- Xcode 15+
- iOS 17.0+ / visionOS 2.0+
- Swift 5.9+

### Build

```bash
# Clone the repo
git clone https://github.com/nathanabrewer/Ohm-School.git
cd Ohm-School

# Open in Xcode
open "Ohm School.xcodeproj"

# Build for iOS
xcodebuild -scheme "Ohm School" -destination "platform=iOS Simulator,name=iPhone 16 Pro"

# Build for visionOS
xcodebuild -scheme "Ohm School" -destination "platform=visionOS Simulator,name=Apple Vision Pro"
```

### Demo Mode

For screenshots without a physical meter, enable demo mode in `BLEManager.swift`:

```swift
#if DEBUG
let DEMO_MODE = true  // Shows fake 1.667V reading
#endif
```

## Architecture

```
Ohm School/
├── Ohm_SchoolApp.swift      # App entry, visionOS scenes
├── ContentView.swift         # Main UI (iOS & visionOS layouts)
├── Models/
│   ├── Measurement.swift     # MeasurementReading, MeasurementSession
│   └── MultimeterDevice.swift # Device model, connection state
├── Services/
│   ├── BLEManager.swift      # CoreBluetooth management
│   └── OwonB35Protocol.swift # Packet parsing
└── Views/
    ├── MeasurementHUDView.swift  # Main display components
    ├── TrendChartView.swift      # Live charts
    ├── DeviceListView.swift      # Device scanner
    └── ...
```

## Protocol References

- [DeanCording/owonb35](https://github.com/DeanCording/owonb35) — Original B35 binary protocol
- [sercona/Owon-Multimeters](https://github.com/sercona/Owon-Multimeters) — Multi-meter Linux support
- [reaper7/M5Stack_BLE_client_Owon_B35T](https://github.com/reaper7/M5Stack_BLE_client_Owon_B35T) — ESP32 implementation

## License

MIT License — See [LICENSE](LICENSE) for details.

## Links

- **Website:** https://ohmschool.brewersystems.com
- **Support:** https://ohmschool.brewersystems.com/support.html
- **Privacy Policy:** https://ohmschool.brewersystems.com/privacy.html

---

<p align="center">
  <strong>Ohm School</strong> — Built with ❤️ for makers, hackers, and electricians
</p>
