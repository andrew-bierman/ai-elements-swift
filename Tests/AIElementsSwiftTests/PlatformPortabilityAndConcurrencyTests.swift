import Foundation
import Testing
@testable import AIElementsSwift

private func assertSendable<T: Sendable>(_: T.Type) {}

@Suite("Multi-platform capabilities and Swift 6 Sendable guarantees")
struct AIPlatformPortabilityAndConcurrencyTests {
    @Test("Core theme, palette, and domain value types conform to Sendable")
    func sendableConformance() {
        assertSendable(AIElementsTheme.self)
        assertSendable(AICodePalette.self)
        assertSendable(AIDiffPalette.self)
        assertSendable(AILiquidGlassMaterial.self)
        assertSendable(AILiquidGlassStyle.self)
        assertSendable(AIPasteboard.self)
        assertSendable(AIPlatformCapabilities.self)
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
        assertSendable(AIComponentDescriptor.self)
    }

    @Test("AIElementsTheme supports equality comparisons across presets and density transforms")
    func themeEquality() {
        let a = AIElementsTheme.preset(.midnight, density: .comfortable)
        let b = AIElementsTheme.preset(.midnight, density: .comfortable)
        let c = a.withDensity(.compact)
        #expect(a == b)
        #expect(a != c)
    }

    @Test("Platform capability flags stay internally consistent on the host platform")
    func platformCapabilities() {
        #expect(AIPlatformCapabilities.supportsPasteboard == AIPasteboard.isSupported)
        #if os(macOS) || os(iOS) || os(visionOS)
        #expect(AIPlatformCapabilities.supportsPasteboard)
        #expect(AIPlatformCapabilities.supportsTextSelection)
        #expect(AIPlatformCapabilities.supportsPopover)
        #expect(AIPlatformCapabilities.supportsTooltip)
        #expect(AIPlatformCapabilities.supportsShareLink)
        #elseif os(tvOS)
        #expect(!AIPlatformCapabilities.supportsPasteboard)
        #expect(!AIPlatformCapabilities.supportsTextSelection)
        #expect(!AIPlatformCapabilities.supportsPopover)
        #expect(!AIPlatformCapabilities.supportsShareLink)
        #elseif os(watchOS)
        #expect(!AIPlatformCapabilities.supportsPasteboard)
        #expect(!AIPlatformCapabilities.supportsTextSelection)
        #expect(!AIPlatformCapabilities.supportsPopover)
        #expect(AIPlatformCapabilities.supportsShareLink)
        #endif
    }

    @Test("Liquid Glass material fallback always honors Reduce Transparency across all platforms")
    func liquidGlassFallbacks() {
        #expect(AILiquidGlassMaterial.resolve(isAvailable: true, reduceTransparency: false) == .glass)
        #expect(AILiquidGlassMaterial.resolve(isAvailable: true, reduceTransparency: true) == .regularMaterial)
        #expect(AILiquidGlassMaterial.resolve(isAvailable: false, reduceTransparency: false) == .ultraThinMaterial)
        #expect(AILiquidGlassMaterial.resolve(isAvailable: false, reduceTransparency: true) == .regularMaterial)
    }
}
