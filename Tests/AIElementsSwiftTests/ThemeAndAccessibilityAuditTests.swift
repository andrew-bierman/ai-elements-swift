import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Layout density and spacing/radius scales")
struct AIDensityAndScalesTests {
    @Test("Density presets are strictly monotonic in padding, spacing, and corner radius")
    func monotonicDensity() {
        let compact = AIDensity.compact
        let comfortable = AIDensity.comfortable
        let spacious = AIDensity.spacious

        #expect(compact.spacingScale < comfortable.spacingScale)
        #expect(comfortable.spacingScale < spacious.spacingScale)

        #expect(compact.cardPadding < comfortable.cardPadding)
        #expect(comfortable.cardPadding < spacious.cardPadding)

        #expect(compact.stackSpacing < comfortable.stackSpacing)
        #expect(comfortable.stackSpacing < spacious.stackSpacing)

        #expect(compact.glassCornerRadius < comfortable.glassCornerRadius)
        #expect(comfortable.glassCornerRadius < spacious.glassCornerRadius)
    }

    @Test("Spacing ladder increases monotonically and clamps extreme scale factors")
    func spacingLadder() {
        let base = AISpacingScale()
        #expect(base.xxs < base.xs)
        #expect(base.xs < base.sm)
        #expect(base.sm < base.md)
        #expect(base.md < base.lg)
        #expect(base.lg < base.xl)
        #expect(base.xl < base.xxl)

        let clampedLow = AISpacingScale(scale: -5.0)
        #expect(clampedLow == AISpacingScale(scale: 0.5))

        let clampedHigh = AISpacingScale(scale: 99.0)
        #expect(clampedHigh == AISpacingScale(scale: 2.0))
    }

    @Test("Radius scale preserves pill radius and grows with density")
    func radiusLadder() {
        for density in AIDensity.allCases {
            let r = density.radii
            #expect(r.sm < r.md)
            #expect(r.md < r.lg)
            #expect(r.lg < r.xl)
            #expect(r.pill == 999)
        }
    }
}

@Suite("Theme presets and HIG token invariants")
struct AIThemePresetTests {
    @Test("All presets expose non-empty metadata and enforce at least 44pt interactive targets")
    func presetInvariants() {
        for preset in AIThemePreset.allCases {
            #expect(!preset.label.isEmpty)
            #expect(!preset.description.isEmpty)
            for density in AIDensity.allCases {
                let theme = AIElementsTheme.preset(preset, density: density)
                #expect(theme.minimumInteractiveSize >= AIHIG.minimumInteractiveSize)
                #expect(theme.glassCornerRadius == density.glassCornerRadius)
            }
        }
    }

    @Test("High contrast preset enlarges hit targets and glass container spacing")
    func highContrastEnhancements() {
        let hc = AIElementsTheme.preset(.highContrast)
        #expect(hc.minimumInteractiveSize >= 48)
        #expect(hc.glassSpacing >= 4)
    }

    @Test("withDensity updates corner radius without altering interactive floor")
    func withDensityTransform() {
        let base = AIElementsTheme.preset(.highContrast, density: .comfortable)
        let compact = base.withDensity(.compact)
        #expect(compact.glassCornerRadius == AIDensity.compact.glassCornerRadius)
        #expect(compact.minimumInteractiveSize == base.minimumInteractiveSize)
    }
}

@Suite("sRGB color parsing and WCAG 2.1 contrast auditing")
struct AIWCAGContrastTests {
    @Test("Hex parsing supports 6-digit, 3-digit, hash-prefixed, and rejects malformed strings")
    func hexParsing() {
        let white = AISRGBColor(hex: "#FFFFFF")
        #expect(white == AISRGBColor(red: 1, green: 1, blue: 1))
        #expect(white?.hexString == "#FFFFFF")

        let shortBlack = AISRGBColor(hex: "000")
        #expect(shortBlack == AISRGBColor(red: 0, green: 0, blue: 0))
        #expect(shortBlack?.hexString == "#000000")

        let accent = AISRGBColor(hex: " #3B82F6 ")
        #expect(accent?.hexString == "#3B82F6")

        #expect(AISRGBColor(hex: "") == nil)
        #expect(AISRGBColor(hex: "#12345") == nil)
        #expect(AISRGBColor(hex: "#GGGGGG") == nil)
    }

    @Test("Non-finite and out-of-range sRGB components clamp cleanly to 0...1")
    func componentClamping() {
        let clamped = AISRGBColor(red: -1.5, green: 2.5, blue: .nan)
        #expect(clamped.red == 0)
        #expect(clamped.green == 1)
        #expect(clamped.blue == 0)
    }

    @Test("Contrast ratio satisfies WCAG mathematical bounds and symmetry")
    func wcagBoundsAndSymmetry() {
        let black = AISRGBColor(red: 0, green: 0, blue: 0)
        let white = AISRGBColor(red: 1, green: 1, blue: 1)
        let midGray = AISRGBColor(red: 0.5, green: 0.5, blue: 0.5)

        #expect(abs(AIWCAGContrast.ratio(between: black, and: white) - 21.0) < 0.001)
        #expect(abs(AIWCAGContrast.ratio(between: white, and: black) - 21.0) < 0.001)
        #expect(abs(AIWCAGContrast.ratio(between: midGray, and: midGray) - 1.0) < 0.001)

        #expect(AIWCAGContrast.level(foreground: black, background: white) == .aaaNormal)
        #expect(AIWCAGContrast.level(foreground: midGray, background: midGray) == .fail)
        #expect(AIWCAGContrast.meets(.aaaNormal, foreground: black, background: white))
        #expect(!AIWCAGContrast.meets(.aaLarge, foreground: midGray, background: midGray))
    }

    @Test("bestForeground chooses black on light surfaces and white on dark surfaces")
    func bestForegroundSelection() {
        let darkBg = AISRGBColor(red: 0.08, green: 0.10, blue: 0.14)
        let lightBg = AISRGBColor(red: 0.96, green: 0.95, blue: 0.92)

        #expect(AIWCAGContrast.bestForeground(on: darkBg) == AISRGBColor(red: 1, green: 1, blue: 1))
        #expect(AIWCAGContrast.bestForeground(on: lightBg) == AISRGBColor(red: 0, green: 0, blue: 0))
    }

    @Test("Built-in Midnight, Paper, and High Contrast preset palettes pass their WCAG audits")
    func builtInPresetAudits() {
        let midnight = AIElementsThemeAudit.auditMidnight()
        let paper = AIElementsThemeAudit.auditPaper()
        let highContrast = AIElementsThemeAudit.auditHighContrast()

        #expect(!midnight.isEmpty)
        #expect(!paper.isEmpty)
        #expect(!highContrast.isEmpty)

        #expect(midnight.allSatisfy { $0.passed })
        #expect(paper.allSatisfy { $0.passed })
        #expect(highContrast.allSatisfy { $0.passed })
    }
}
