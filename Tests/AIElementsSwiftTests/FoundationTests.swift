import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Liquid Glass material resolution")
struct LiquidGlassMaterialTests {
    @Test("Glass only when available and transparency is welcome")
    func glassWhenAvailable() {
        #expect(AILiquidGlassMaterial.resolve(isAvailable: true, reduceTransparency: false) == .glass)
    }

    @Test("Reduce Transparency always wins with an opaque-ish material")
    func reduceTransparencyWins() {
        #expect(AILiquidGlassMaterial.resolve(isAvailable: true, reduceTransparency: true) == .regularMaterial)
        #expect(AILiquidGlassMaterial.resolve(isAvailable: false, reduceTransparency: true) == .regularMaterial)
    }

    @Test("Older platforms fall back to ultraThinMaterial")
    func olderPlatformFallback() {
        #expect(AILiquidGlassMaterial.resolve(isAvailable: false, reduceTransparency: false) == .ultraThinMaterial)
    }
}

@Suite("Theme and HIG helpers")
struct FoundationThemeTests {
    @Test("Theme defaults encode the HIG tokens")
    func themeDefaults() {
        let theme = AIElementsTheme()
        #expect(theme.glassCornerRadius == 16)
        #expect(theme.glassSpacing == 0)
        #expect(theme.minimumInteractiveSize == 44)
    }

    @Test("Hit targets are never smaller than the HIG minimum")
    func hitTargetMinimum() {
        #expect(AIHIG.hitTargetSize(for: 20) == 44)
        #expect(AIHIG.hitTargetSize(for: 44) == 44)
        #expect(AIHIG.hitTargetSize(for: 48) == 48)
        #expect(AIHIG.hitTargetSize(for: 20, minimum: 32) == 32)
    }

    @Test("Animation is gated on Reduce Motion")
    func reduceMotionGate() {
        #expect(AIHIG.shouldAnimate(reduceMotion: false) == true)
        #expect(AIHIG.shouldAnimate(reduceMotion: true) == false)
    }
}
