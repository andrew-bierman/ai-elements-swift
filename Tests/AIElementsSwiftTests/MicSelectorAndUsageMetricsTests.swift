import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Microphone selector meter and filtering")
struct AIMicSelectorTests {
    @Test("Normalizes decibel readings safely across bounds and non-finite inputs")
    func decibelNormalization() {
        #expect(AIMicLevelMeter.normalizedLevel(fromDecibels: -60) == 0)
        #expect(AIMicLevelMeter.normalizedLevel(fromDecibels: -90) == 0)
        #expect(AIMicLevelMeter.normalizedLevel(fromDecibels: -30) == 0.5)
        #expect(AIMicLevelMeter.normalizedLevel(fromDecibels: 0) == 1)
        #expect(AIMicLevelMeter.normalizedLevel(fromDecibels: 6) == 1)
        #expect(AIMicLevelMeter.normalizedLevel(fromDecibels: .nan) == 0)
        #expect(AIMicLevelMeter.normalizedLevel(fromDecibels: -.infinity) == 0)
        #expect(AIMicLevelMeter.normalizedLevel(fromDecibels: -10, floorDecibels: 0) == 0)
    }

    @Test("Classifies loudness zones and generates accurate VU meter segments")
    func peakStateAndSegments() {
        #expect(AIMicLevelMeter.peakState(forNormalizedLevel: 0.01) == .silent)
        #expect(AIMicLevelMeter.peakState(forNormalizedLevel: 0.5) == .normal)
        #expect(AIMicLevelMeter.peakState(forNormalizedLevel: 0.8) == .hot)
        #expect(AIMicLevelMeter.peakState(forNormalizedLevel: 0.96) == .clipping)

        let half = AIMicLevelMeter.segments(level: 0.5, barCount: 10)
        #expect(half.count == 10)
        #expect(half.filter { $0.isActive }.count == 5)
        #expect(half.last?.peakState == .clipping)

        #expect(AIMicLevelMeter.formattedDecibels(-60) == "-∞ dB")
        #expect(AIMicLevelMeter.formattedDecibels(-12.4) == "-12 dB")
        #expect(AIMicLevelMeter.formattedDecibels(.nan) == "-∞ dB")
    }

    @Test("Formats hardware technical summaries and prioritizes available/selected/default devices")
    func filteringAndOrdering() {
        let builtin = AIMicDevice(id: "builtin", name: "Built-in Mic", transport: .builtIn, channelCount: 1, sampleRateHz: 48_000, isDefault: true)
        let usb = AIMicDevice(id: "usb", name: "Studio USB", transport: .usb, channelCount: 2, sampleRateHz: 44_100)
        let offline = AIMicDevice(id: "bt", name: "Headset", transport: .bluetooth, isAvailable: false)

        #expect(builtin.technicalSummary == "Built-in · 48 kHz · Mono")
        #expect(usb.technicalSummary == "USB · 44.1 kHz · 2ch")

        let ordered = AIMicSelectorFilter.filter([offline, usb, builtin], selectedID: "usb")
        #expect(ordered.map { $0.id } == ["usb", "builtin", "bt"])

        let availableOnly = AIMicSelectorFilter.filter([offline, usb, builtin], includeUnavailable: false)
        #expect(availableOnly.map { $0.id } == ["builtin", "usb"])

        let queried = AIMicSelectorFilter.filter([offline, usb, builtin], query: "bluetooth")
        #expect(queried.map { $0.id } == ["bt"])
    }

    @Test("Permission states expose clear authorization and action labels")
    func permissionMetadata() {
        #expect(AIMicPermissionState.granted.isAuthorized)
        #expect(AIMicPermissionState.granted.actionLabel == nil)
        #expect(!AIMicPermissionState.denied.isAuthorized)
        #expect(AIMicPermissionState.denied.actionLabel == "Open Settings")
        #expect(AIMicPermissionState.undetermined.actionLabel == "Allow access")
        #expect(AIMicPermissionState.restricted.actionLabel == nil)
    }
}

@Suite("Token usage telemetry and aggregation")
struct AITokenUsageMetricsTests {
    @Test("Clamps negative and oversized cached token inputs safely")
    func breakdownSafetyAndRatios() {
        let clamped = AITokenUsageBreakdown(
            inputTokens: 1_000,
            cachedInputTokens: 2_500,
            outputTokens: -50,
            reasoningTokens: 500,
            estimatedCostUSD: -1.0
        )
        #expect(clamped.cachedInputTokens == 1_000)
        #expect(clamped.uncachedInputTokens == 0)
        #expect(clamped.outputTokens == 0)
        #expect(clamped.totalTokens == 1_500)
        #expect(clamped.cacheHitRatio == 1.0)
        #expect(clamped.reasoningShare == 1.0)
        #expect(clamped.estimatedCostUSD == nil)

        let typical = AITokenUsageBreakdown(
            inputTokens: 10_000,
            cachedInputTokens: 7_500,
            outputTokens: 1_500,
            reasoningTokens: 500,
            estimatedCostUSD: 0.015
        )
        #expect(typical.uncachedInputTokens == 2_500)
        #expect(typical.totalTokens == 12_000)
        #expect(abs(typical.cacheHitRatio - 0.75) < 0.0001)
        #expect(abs(typical.reasoningShare - 0.25) < 0.0001)
    }

    @Test("Aggregates session entries and generates normalized proportional segments")
    func aggregationAndSegments() {
        let entries = [
            AITokenUsageEntry(
                id: "1",
                label: "Plan",
                modelName: "Model A",
                usage: AITokenUsageBreakdown(inputTokens: 4_000, cachedInputTokens: 2_000, outputTokens: 500, reasoningTokens: 500, estimatedCostUSD: 0.01)
            ),
            AITokenUsageEntry(
                id: "2",
                label: "Draft",
                modelName: "Model B",
                usage: AITokenUsageBreakdown(inputTokens: 6_000, cachedInputTokens: 4_000, outputTokens: 1_500, reasoningTokens: 0, estimatedCostUSD: 0.02)
            )
        ]

        let total = AITokenUsageAggregator.aggregate(entries)
        #expect(total.inputTokens == 10_000)
        #expect(total.cachedInputTokens == 6_000)
        #expect(total.outputTokens == 2_000)
        #expect(total.reasoningTokens == 500)
        #expect(total.totalTokens == 12_500)
        #expect(abs((total.estimatedCostUSD ?? 0) - 0.03) < 0.0001)

        let segments = AITokenUsageAggregator.segments(for: total)
        #expect(segments.count == 4)
        let fractionSum = segments.reduce(0.0) { $0 + $1.fraction }
        #expect(abs(fractionSum - 1.0) < 0.0001)
        #expect(AITokenUsageAggregator.segments(for: AITokenUsageBreakdown(inputTokens: 0, outputTokens: 0)).isEmpty)
    }

    @Test("Derives throughput safely and formats tokens, cost, duration, and rates")
    func formattingAndLatency() {
        let derived = AILatencyTelemetry(timeToFirstTokenSeconds: 0.34, totalDurationSeconds: 10.0)
        #expect(derived.effectiveTokensPerSecond(generatedTokens: 742) == 74.2)

        let zeroDuration = AILatencyTelemetry(timeToFirstTokenSeconds: 0.2, totalDurationSeconds: 0)
        #expect(zeroDuration.effectiveTokensPerSecond(generatedTokens: 100) == nil)

        let explicit = AILatencyTelemetry(totalDurationSeconds: 5, measuredTokensPerSecond: 120)
        #expect(explicit.effectiveTokensPerSecond(generatedTokens: 10) == 120)

        #expect(AITokenUsageAggregator.formatTokens(842) == "842")
        #expect(AITokenUsageAggregator.formatTokens(1_250) == "1.25K")
        #expect(AITokenUsageAggregator.formatTokens(12_400) == "12.4K")
        #expect(AITokenUsageAggregator.formatTokens(1_250_000) == "1.25M")

        #expect(AITokenUsageAggregator.formatCost(0) == "$0.00")
        #expect(AITokenUsageAggregator.formatCost(0.00004) == "<$0.0001")
        #expect(AITokenUsageAggregator.formatCost(0.0042) == "$0.0042")
        #expect(AITokenUsageAggregator.formatCost(0.125) == "$0.125")
        #expect(AITokenUsageAggregator.formatCost(1.5) == "$1.50")

        #expect(AITokenUsageAggregator.formatPercentage(0.684) == "68%")
        #expect(AITokenUsageAggregator.formatDuration(0.34) == "340 ms")
        #expect(AITokenUsageAggregator.formatDuration(1.85) == "1.9 s")
        #expect(AITokenUsageAggregator.formatDuration(72) == "1m 12s")
        #expect(AITokenUsageAggregator.formatRate(74.2) == "74.2 tok/s")
        #expect(AITokenUsageAggregator.formatRate(125.6) == "126 tok/s")

        let summary = AITokenUsageAggregator.summaryText(
            title: "Turn",
            breakdown: AITokenUsageBreakdown(inputTokens: 1_000, cachedInputTokens: 500, outputTokens: 200, estimatedCostUSD: 0.01),
            latency: derived
        )
        #expect(summary.contains("1.20K tokens"))
        #expect(summary.contains("50%"))
        #expect(summary.contains("340 ms"))
    }
}
