import SwiftUI

/// Token consumption metrics for a single turn or aggregated session.
/// All figures are host-supplied from real provider responses; none are estimated internally.
public struct AITokenUsageBreakdown: Equatable, Sendable {
    public let inputTokens: Int
    public let cachedInputTokens: Int
    public let outputTokens: Int
    public let reasoningTokens: Int
    public let estimatedCostUSD: Double?

    public init(
        inputTokens: Int,
        cachedInputTokens: Int = 0,
        outputTokens: Int,
        reasoningTokens: Int = 0,
        estimatedCostUSD: Double? = nil
    ) {
        let safeInput = max(0, inputTokens)
        let safeCached = min(safeInput, max(0, cachedInputTokens))
        self.inputTokens = safeInput
        self.cachedInputTokens = safeCached
        self.outputTokens = max(0, outputTokens)
        self.reasoningTokens = max(0, reasoningTokens)
        if let cost = estimatedCostUSD, cost.isFinite, cost >= 0 {
            self.estimatedCostUSD = cost
        } else {
            self.estimatedCostUSD = nil
        }
    }

    /// Input tokens that missed the prompt cache.
    public var uncachedInputTokens: Int {
        max(0, inputTokens - cachedInputTokens)
    }

    /// Total billable/processed tokens (`input + output + reasoning`).
    public var totalTokens: Int {
        inputTokens + outputTokens + reasoningTokens
    }

    /// Fraction of `inputTokens` served from prompt cache (`0...1`).
    public var cacheHitRatio: Double {
        guard inputTokens > 0 else { return 0 }
        return Double(cachedInputTokens) / Double(inputTokens)
    }

    /// Fraction of generated tokens (`output + reasoning`) spent in reasoning (`0...1`).
    public var reasoningShare: Double {
        let generated = outputTokens + reasoningTokens
        guard generated > 0 else { return 0 }
        return Double(reasoningTokens) / Double(generated)
    }
}

/// Measured provider latency and throughput supplied by the host.
public struct AILatencyTelemetry: Equatable, Sendable {
    public let timeToFirstTokenSeconds: Double?
    public let totalDurationSeconds: Double?
    public let measuredTokensPerSecond: Double?

    public init(
        timeToFirstTokenSeconds: Double? = nil,
        totalDurationSeconds: Double? = nil,
        measuredTokensPerSecond: Double? = nil
    ) {
        self.timeToFirstTokenSeconds = Self.sanitized(timeToFirstTokenSeconds)
        self.totalDurationSeconds = Self.sanitized(totalDurationSeconds)
        self.measuredTokensPerSecond = Self.sanitized(measuredTokensPerSecond)
    }

    /// Explicit host throughput when provided, otherwise derived from `generatedTokens / totalDurationSeconds`.
    public func effectiveTokensPerSecond(generatedTokens: Int) -> Double? {
        if let measuredTokensPerSecond, measuredTokensPerSecond > 0 {
            return measuredTokensPerSecond
        }
        guard generatedTokens > 0,
              let totalDurationSeconds,
              totalDurationSeconds > 0
        else { return nil }
        return Double(generatedTokens) / totalDurationSeconds
    }

    private static func sanitized(_ value: Double?) -> Double? {
        guard let value, value.isFinite, value >= 0 else { return nil }
        return value
    }
}

/// A single turn or per-model row inside an expandable `AITokenUsageCard`.
public struct AITokenUsageEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let modelName: String?
    public let usage: AITokenUsageBreakdown
    public let latency: AILatencyTelemetry?

    public init(
        id: String,
        label: String,
        modelName: String? = nil,
        usage: AITokenUsageBreakdown,
        latency: AILatencyTelemetry? = nil
    ) {
        self.id = id
        self.label = label
        self.modelName = modelName
        self.usage = usage
        self.latency = latency
    }
}

/// Segment category inside the stacked proportional token bar.
public enum AITokenUsageSegmentKind: String, CaseIterable, Equatable, Sendable {
    case cachedInput
    case uncachedInput
    case reasoning
    case output

    public var label: String {
        switch self {
        case .cachedInput: "Cached input"
        case .uncachedInput: "Uncached input"
        case .reasoning: "Reasoning"
        case .output: "Output"
        }
    }
}

/// One proportional slice of the token breakdown bar.
public struct AITokenUsageSegment: Identifiable, Equatable, Sendable {
    public let kind: AITokenUsageSegmentKind
    public let tokens: Int
    public let fraction: Double

    public var id: AITokenUsageSegmentKind { kind }

    public init(kind: AITokenUsageSegmentKind, tokens: Int, fraction: Double) {
        self.kind = kind
        self.tokens = tokens
        self.fraction = fraction
    }
}

/// Pure rollup, bar segmentation, and formatting utilities for `AITokenUsageCard`.
public enum AITokenUsageAggregator {
    /// Aggregates multiple turn/model entries into one combined breakdown.
    public static func aggregate(_ entries: [AITokenUsageEntry]) -> AITokenUsageBreakdown {
        var input = 0
        var cached = 0
        var output = 0
        var reasoning = 0
        var totalCost = 0.0
        var hasCost = false

        for entry in entries {
            input += entry.usage.inputTokens
            cached += entry.usage.cachedInputTokens
            output += entry.usage.outputTokens
            reasoning += entry.usage.reasoningTokens
            if let cost = entry.usage.estimatedCostUSD {
                totalCost += cost
                hasCost = true
            }
        }

        return AITokenUsageBreakdown(
            inputTokens: input,
            cachedInputTokens: cached,
            outputTokens: output,
            reasoningTokens: reasoning,
            estimatedCostUSD: hasCost ? totalCost : nil
        )
    }

    /// Computes non-empty proportional bar segments that sum cleanly to `1.0`.
    public static func segments(for breakdown: AITokenUsageBreakdown) -> [AITokenUsageSegment] {
        let total = breakdown.totalTokens
        guard total > 0 else { return [] }
        let raw: [(AITokenUsageSegmentKind, Int)] = [
            (.cachedInput, breakdown.cachedInputTokens),
            (.uncachedInput, breakdown.uncachedInputTokens),
            (.reasoning, breakdown.reasoningTokens),
            (.output, breakdown.outputTokens)
        ]
        return raw.compactMap { kind, count in
            guard count > 0 else { return nil }
            return AITokenUsageSegment(
                kind: kind,
                tokens: count,
                fraction: Double(count) / Double(total)
            )
        }
    }

    /// Compact human-readable token formatter (`842`, `12.4K`, `1.25M`).
    public static func formatTokens(_ count: Int) -> String {
        let safe = max(0, count)
        if safe >= 1_000_000 {
            return "\(AINumberFormat.fixed(Double(safe) / 1_000_000.0, decimals: 2))M"
        }
        if safe >= 10_000 {
            return "\(AINumberFormat.fixed(Double(safe) / 1_000.0, decimals: 1))K"
        }
        if safe >= 1_000 {
            return "\(AINumberFormat.fixed(Double(safe) / 1_000.0, decimals: 2))K"
        }
        return "\(safe)"
    }

    /// Formats USD cost with clean precision for micro-cents through dollars.
    public static func formatCost(_ usd: Double) -> String {
        guard usd.isFinite, usd >= 0 else { return "$0.00" }
        if usd == 0 { return "$0.00" }
        if usd < 0.0001 { return "<$0.0001" }
        if usd < 0.01 { return "$\(AINumberFormat.fixed(usd, decimals: 4))" }
        if usd < 1.0 { return "$\(AINumberFormat.fixed(usd, decimals: 3))" }
        return "$\(AINumberFormat.fixed(usd, decimals: 2))"
    }

    /// Formats a `0...1` ratio as an integer percentage (`"68%"`).
    public static func formatPercentage(_ ratio: Double) -> String {
        guard ratio.isFinite else { return "0%" }
        let clamped = min(1, max(0, ratio))
        return "\(Int((clamped * 100).rounded()))%"
    }

    /// Formats seconds as `"340 ms"`, `"1.8 s"`, or `"1m 12s"`.
    public static func formatDuration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0 ms" }
        if seconds < 1.0 {
            return "\(Int((seconds * 1_000).rounded())) ms"
        }
        if seconds < 60.0 {
            return "\(AINumberFormat.fixed(seconds, decimals: 1)) s"
        }
        let whole = Int(seconds.rounded())
        let mins = whole / 60
        let secs = whole % 60
        return "\(mins)m \(secs)s"
    }

    /// Formats token throughput (`"74.2 tok/s"`).
    public static func formatRate(_ tokensPerSecond: Double) -> String {
        guard tokensPerSecond.isFinite, tokensPerSecond > 0 else { return "0 tok/s" }
        if tokensPerSecond >= 100 {
            return "\(Int(tokensPerSecond.rounded())) tok/s"
        }
        return "\(AINumberFormat.fixed(tokensPerSecond, decimals: 1)) tok/s"
    }

    /// Builds a clean plain-text telemetry snapshot for clipboard copy.
    public static func summaryText(
        title: String,
        breakdown: AITokenUsageBreakdown,
        latency: AILatencyTelemetry? = nil
    ) -> String {
        var lines: [String] = [
            "\(title): \(formatTokens(breakdown.totalTokens)) tokens"
        ]
        lines.append("Input: \(breakdown.inputTokens) (cached: \(breakdown.cachedInputTokens), \(formatPercentage(breakdown.cacheHitRatio)))")
        lines.append("Output: \(breakdown.outputTokens)")
        if breakdown.reasoningTokens > 0 {
            lines.append("Reasoning: \(breakdown.reasoningTokens)")
        }
        if let cost = breakdown.estimatedCostUSD {
            lines.append("Cost: \(formatCost(cost))")
        }
        if let ttft = latency?.timeToFirstTokenSeconds {
            lines.append("TTFT: \(formatDuration(ttft))")
        }
        if let rate = latency?.effectiveTokensPerSecond(generatedTokens: breakdown.outputTokens + breakdown.reasoningTokens) {
            lines.append("Throughput: \(formatRate(rate))")
        }
        return lines.joined(separator: "\n")
    }
}

/// Liquid Glass token usage, prompt-cache hit ratio, latency, and cost telemetry card.
public struct AITokenUsageCard: View {
    private let title: String
    private let modelName: String?
    private let breakdown: AITokenUsageBreakdown
    private let latency: AILatencyTelemetry?
    private let entries: [AITokenUsageEntry]

    @State private var isExpanded: Bool
    @State private var isCopied = false
    @State private var expandTrigger = 0
    @State private var copyTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 12
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 13

    public init(
        title: String = "Token usage",
        modelName: String? = nil,
        breakdown: AITokenUsageBreakdown,
        latency: AILatencyTelemetry? = nil,
        entries: [AITokenUsageEntry] = [],
        initiallyExpanded: Bool = false
    ) {
        self.title = title
        self.modelName = modelName
        self.breakdown = breakdown
        self.latency = latency
        self.entries = entries
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    /// Convenience initializer that aggregates `entries` into a session summary automatically.
    public init(
        title: String = "Session usage",
        entries: [AITokenUsageEntry],
        latency: AILatencyTelemetry? = nil,
        initiallyExpanded: Bool = false
    ) {
        self.init(
            title: title,
            modelName: entries.count == 1 ? entries.first?.modelName : "\(entries.count) turns",
            breakdown: AITokenUsageAggregator.aggregate(entries),
            latency: latency,
            entries: entries,
            initiallyExpanded: initiallyExpanded
        )
    }

    private var segments: [AITokenUsageSegment] {
        AITokenUsageAggregator.segments(for: breakdown)
    }

    private var throughput: Double? {
        latency?.effectiveTokensPerSecond(
            generatedTokens: breakdown.outputTokens + breakdown.reasoningTokens
        )
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                Divider().overlay(theme.border)
                summarySection
                if isExpanded {
                    Divider().overlay(theme.border)
                    detailsSection
                }
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: isExpanded)
        .sensoryFeedback(.selection, trigger: expandTrigger)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .onDisappear { resetTask?.cancel() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button {
                expandTrigger += 1
                isExpanded.toggle()
            } label: {
                HStack(spacing: 8) {
                    AIIcon(.cpu, size: iconSize)
                        .foregroundStyle(theme.accent)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(title)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.primary)
                        if let modelName, !modelName.isEmpty {
                            Text(modelName)
                                .font(.caption2)
                                .foregroundStyle(theme.muted)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 8)

                    Text("\(AITokenUsageAggregator.formatTokens(breakdown.totalTokens)) tok")
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.primary)

                    if let cost = breakdown.estimatedCostUSD {
                        Text(AITokenUsageAggregator.formatCost(cost))
                            .font(.caption.weight(.medium).monospacedDigit())
                            .foregroundStyle(theme.accent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(theme.accent.opacity(0.12), in: Capsule())
                    }

                    AIIcon(isExpanded ? .chevronUp : .chevronDown, size: 12)
                        .foregroundStyle(theme.muted)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(title), \(AITokenUsageAggregator.formatTokens(breakdown.totalTokens)) tokens")
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
            .accessibilityHint("Shows or hides detailed token and latency breakdown")

            Button(action: copyTelemetry) {
                AIIcon(isCopied ? .check : .copy, size: iconSize)
                    .foregroundStyle(isCopied ? .green : theme.muted)
                    .frame(
                        minWidth: theme.minimumInteractiveSize,
                        minHeight: theme.minimumInteractiveSize
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isCopied ? "Usage copied" : "Copy token usage summary")
        }
        .padding(.leading, padding)
        .padding(.trailing, 4)
    }

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !segments.isEmpty {
                GeometryReader { proxy in
                    let totalSpacing = CGFloat(max(0, segments.count - 1)) * 2
                    let usableWidth = max(0, proxy.size.width - totalSpacing)
                    HStack(spacing: 2) {
                        ForEach(segments) { segment in
                            RoundedRectangle(cornerRadius: 3)
                                .fill(color(for: segment.kind))
                                .frame(width: max(2, usableWidth * segment.fraction))
                        }
                    }
                }
                .frame(height: 8)
                .accessibilityHidden(true)
            }

            HStack(spacing: 8) {
                if breakdown.cachedInputTokens > 0 {
                    metricPill(
                        label: "Cache \(AITokenUsageAggregator.formatPercentage(breakdown.cacheHitRatio))",
                        tint: .green
                    )
                }
                if let ttft = latency?.timeToFirstTokenSeconds {
                    metricPill(
                        label: "TTFT \(AITokenUsageAggregator.formatDuration(ttft))",
                        tint: theme.muted
                    )
                }
                if let throughput {
                    metricPill(
                        label: AITokenUsageAggregator.formatRate(throughput),
                        tint: theme.accent
                    )
                }
                Spacer(minLength: 0)
            }
        }
        .padding(padding)
    }

    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(spacing: 6) {
                breakdownRow(
                    kind: .cachedInput,
                    tokens: breakdown.cachedInputTokens,
                    note: breakdown.cachedInputTokens > 0 ? AITokenUsageAggregator.formatPercentage(breakdown.cacheHitRatio) : nil
                )
                breakdownRow(kind: .uncachedInput, tokens: breakdown.uncachedInputTokens)
                if breakdown.reasoningTokens > 0 {
                    breakdownRow(
                        kind: .reasoning,
                        tokens: breakdown.reasoningTokens,
                        note: AITokenUsageAggregator.formatPercentage(breakdown.reasoningShare)
                    )
                }
                breakdownRow(kind: .output, tokens: breakdown.outputTokens)
            }

            if !entries.isEmpty {
                Divider().overlay(theme.border)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Breakdown")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.muted)

                    ForEach(entries) { entry in
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.label)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                                if let model = entry.modelName, !model.isEmpty {
                                    Text(model)
                                        .font(.caption2)
                                        .foregroundStyle(theme.muted)
                                        .lineLimit(1)
                                }
                            }
                            Spacer(minLength: 8)
                            Text(AITokenUsageAggregator.formatTokens(entry.usage.totalTokens))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.primary)
                            if let cost = entry.usage.estimatedCostUSD {
                                Text(AITokenUsageAggregator.formatCost(cost))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(theme.muted)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .padding(padding)
    }

    private func breakdownRow(
        kind: AITokenUsageSegmentKind,
        tokens: Int,
        note: String? = nil
    ) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(color(for: kind))
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(kind.label)
                .font(.caption)
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            if let note {
                Text(note)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.muted)
            }
            Text(AITokenUsageAggregator.formatTokens(tokens))
                .font(.caption.weight(.medium).monospacedDigit())
                .foregroundStyle(.primary)
                .frame(minWidth: 52, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private func metricPill(label: String, tint: Color) -> some View {
        Text(label)
            .font(.caption2.weight(.medium).monospacedDigit())
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.12), in: Capsule())
    }

    private func color(for kind: AITokenUsageSegmentKind) -> Color {
        switch kind {
        case .cachedInput: .green
        case .uncachedInput: .blue
        case .reasoning: .purple
        case .output: theme.accent
        }
    }

    private func copyTelemetry() {
        let text = AITokenUsageAggregator.summaryText(
            title: title,
            breakdown: breakdown,
            latency: latency
        )
        AIPasteboard.copy(text)
        copyTrigger += 1
        isCopied = true
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            isCopied = false
        }
    }
}

#if DEBUG
#Preview("Token usage card") {
    VStack(spacing: 16) {
        AITokenUsageCard(
            title: "Turn telemetry",
            modelName: "Claude Sonnet 4.6",
            breakdown: AITokenUsageBreakdown(
                inputTokens: 18_400,
                cachedInputTokens: 14_200,
                outputTokens: 1_240,
                reasoningTokens: 680,
                estimatedCostUSD: 0.0245
            ),
            latency: AILatencyTelemetry(
                timeToFirstTokenSeconds: 0.42,
                totalDurationSeconds: 14.8
            ),
            initiallyExpanded: true
        )
    }
    .padding(24)
    .frame(width: 420)
}
#endif
