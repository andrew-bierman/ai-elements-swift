import Foundation

/// Pure-Swift, locale-independent numeric formatters that avoid
/// `String(format:)` / `NSString` Objective-C bridging and remain invariant
/// across device decimal-separator locales.
enum AINumberFormat {
    /// Formats a non-negative integer with at least two digits (`00`..`99`, or full digits above `99`).
    static func twoDigits(_ value: Int) -> String {
        let clamped = max(0, value)
        return clamped < 10 ? "0\(clamped)" : "\(clamped)"
    }

    /// Formats `value` with a fixed number of decimal places (`1...4`) using an ASCII
    /// `.` decimal separator and half-away-from-zero rounding.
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
        let scaled = Int64((magnitude * Double(scale)).rounded())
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
