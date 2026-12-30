import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Locale-independent number formatting")
struct AINumberFormatTests {
    @Test("Two-digit padding handles zero, single-digit, and multi-digit values")
    func twoDigitPadding() {
        #expect(AINumberFormat.twoDigits(-5) == "00")
        #expect(AINumberFormat.twoDigits(0) == "00")
        #expect(AINumberFormat.twoDigits(7) == "07")
        #expect(AINumberFormat.twoDigits(42) == "42")
        #expect(AINumberFormat.twoDigits(120) == "120")
    }

    @Test("Hex color formatting clamps channels and outputs uppercase RRGGBB")
    func hexColorFormatting() {
        #expect(AINumberFormat.hexColor(red: 0, green: 0, blue: 0) == "#000000")
        #expect(AINumberFormat.hexColor(red: 255, green: 128, blue: 15) == "#FF800F")
        #expect(AINumberFormat.hexColor(red: -10, green: 300, blue: 16) == "#00FF10")
    }

    @Test("Fixed decimal formatting uses ASCII dot and half-away-from-zero rounding across 1 to 4 decimals")
    func fixedDecimals() {
        #expect(AINumberFormat.fixed(0.0, decimals: 1) == "0.0")
        #expect(AINumberFormat.fixed(1.85, decimals: 1) == "1.9")
        #expect(AINumberFormat.fixed(12.34, decimals: 1) == "12.3")
        #expect(AINumberFormat.fixed(1.999, decimals: 2) == "2.00")
        #expect(AINumberFormat.fixed(0.005, decimals: 3) == "0.005")
        #expect(AINumberFormat.fixed(0.0005, decimals: 4) == "0.0005")
        #expect(AINumberFormat.fixed(0.0504, decimals: 4) == "0.0504")
        #expect(AINumberFormat.fixed(-0.001, decimals: 2) == "0.00")
        #expect(AINumberFormat.fixed(-1.25, decimals: 1) == "-1.3")
    }
}
