import Foundation
import Testing
@testable import AIElementsSwift

private func assertSendable<T: Sendable>(_: T.Type) {}

@Suite("Sendable values and the glass fallback")
struct AIPlatformPortabilityAndConcurrencyTests {
    @Test("Core theme, palette, and domain value types conform to Sendable")
    func sendableConformance() {
        assertSendable(AIElementsTheme.self)
        assertSendable(AICodePalette.self)
        assertSendable(AIDiffPalette.self)
        assertSendable(AILiquidGlassMaterial.self)
        assertSendable(AILiquidGlassStyle.self)
        assertSendable(AIPasteboard.self)
        assertSendable(AIModelOption.self)
        assertSendable(AIModelCapability.self)
        assertSendable(AIModelCapabilityProfile.self)
        assertSendable(AIMicDevice.self)
        assertSendable(AITokenUsageBreakdown.self)
        assertSendable(AIMemoryItem.self)
        assertSendable(AIMCPServerDescriptor.self)
        assertSendable(AIJSONValue.self)
        assertSendable(AISystemBannerSeverity.self)
        assertSendable(AIPromptTemplate.self)
        assertSendable(AIWorkflowLayoutResult.self)
    }

    @Test("Liquid Glass material fallback always honors Reduce Transparency across all platforms")
    func liquidGlassFallbacks() {
        #expect(AILiquidGlassMaterial.resolve(isAvailable: true, reduceTransparency: false) == .glass)
        #expect(AILiquidGlassMaterial.resolve(isAvailable: true, reduceTransparency: true) == .regularMaterial)
        #expect(AILiquidGlassMaterial.resolve(isAvailable: false, reduceTransparency: false) == .ultraThinMaterial)
        #expect(AILiquidGlassMaterial.resolve(isAvailable: false, reduceTransparency: true) == .regularMaterial)
    }
}
