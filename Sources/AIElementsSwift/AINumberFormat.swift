import Foundation

/// Pure-Swift, locale-independent numeric and hex formatters that avoid
/// `String(format:)` / `NSString` Objective-C bridging and remain invariant
/// across device decimal-separator locales.
enum AINumberFormat {
    private static let hexDigits: [UInt8] = [
        0x30, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37,
        0x38, 0x39, 0x41, 0x42, 0x43, 0x44, 0x45, 0x46
    ]

    /// Formats a non-negative integer with at least two digits (`00`..`99`, or full digits above `99`).
    static func twoDigits(_ value: Int) -> String {
        let clamped = max(0, value)
        return clamped < 10 ? "0\(clamped)" : "\(clamped)"
    }

    /// Formats an uppercase `#RRGGBB` hex string from 0...255 RGB channels.
    static func hexColor(red: Int, green: Int, blue: Int) -> String {
        let r = min(max(red, 0), 255)
        let g = min(max(green, 0), 255)
        let b = min(max(blue, 0), 255)
        let bytes: [UInt8] = [
            0x23, // '#'
            hexDigits[r >> 4], hexDigits[r & 0x0F],
            hexDigits[g >> 4], hexDigits[g & 0x0F],
            hexDigits[b >> 4], hexDigits[b & 0x0F]
        ]
        return String(decoding: bytes, as: UTF8.self)
    }

    /// Formats `value` with a fixed number of decimal places (`1...4`) using an ASCII
    /// `.` decimal separator and IEEE-754 half-to-even rounding (matching POSIX `%.Nf`).
    static func fixed(_ value: Double, decimals: Int) -> String {
        guard value.isFinite else { return "\(value)" }
        let clampedDecimals = min(max(decimals, 0), 4)
        let scale: Int64
        switch clampedDecimals {
        case 0: scale = 1
        case 1: scale = 10
        case 2: scale = 100
        case 3: scale = 1_000
        default: scale = 10_000
        }

        let magnitude = abs(value)
        guard magnitude < 1e14 else { return "\(value)" }
        let scaled = Int64((magnitude * Double(scale)).rounded(.toNearestOrEven))
        let sign = (value < 0 && scaled > 0) ? "-" : ""

        if clampedDecimals == 0 {
            return "\(sign)\(scaled)"
        }

        let whole = scaled / scale
        let fraction = Int(scaled % scale)
        switch clampedDecimals {
        case 1:
            return "\(sign)\(whole).\(fraction)"
        case 2:
            return "\(sign)\(whole).\(twoDigits(fraction))"
        case 3:
            let padded: String
            if fraction < 10 {
                padded = "00\(fraction)"
            } else if fraction < 100 {
                padded = "0\(fraction)"
            } else {
                padded = "\(fraction)"
            }
            return "\(sign)\(whole).\(padded)"
        default:
            let padded: String
            if fraction < 10 {
                padded = "000\(fraction)"
            } else if fraction < 100 {
                padded = "00\(fraction)"
            } else if fraction < 1_000 {
                padded = "0\(fraction)"
            } else {
                padded = "\(fraction)"
            }
            return "\(sign)\(whole).\(padded)"
        }
    }
}
