import SwiftUI

/// One slice of a context-window breakdown. `remaining` is derived, never
/// supplied by the caller, so the slices always sum to the capacity.
public enum AIContextCategory: String, CaseIterable, Sendable, Equatable, Identifiable {
    case system
    case history
    case tools
    case output
    case remaining

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .system: "System prompt"
        case .history: "Conversation history"
        case .tools: "Tool results"
        case .output: "Model output"
        case .remaining: "Remaining"
        }
    }

    public var icon: AIIconName {
        switch self {
        case .system: .cpu
        case .history: .clock
        case .tools: .wrench
        case .output: .squarePen
        case .remaining: .circle
        }
    }

    public var isRemaining: Bool { self == .remaining }

    /// Distinct tint per slice so the breakdown reads at a glance. The
    /// ring itself uses `AIContextLevel` tints instead.
    public var color: Color {
        switch self {
        case .system: .indigo
        case .history: .blue
        case .tools: .orange
        case .output: .green
        case .remaining: .secondary
        }
    }
}

/// Usage level derived purely from the fraction of the window consumed.
/// Thresholds are the single source of truth for ring colour and copy.
public enum AIContextLevel: Sendable, Equatable, CaseIterable {
    case normal
    case warning
    case critical

    public static let warningThreshold: Double = 0.7
    public static let criticalThreshold: Double = 0.9

    public static func classify(fraction: Double) -> Self {
        guard fraction.isFinite else { return .normal }
        if fraction >= criticalThreshold { return .critical }
        if fraction >= warningThreshold { return .warning }
        return .normal
    }

    public static func classify(used: Int, capacity: Int) -> Self {
        classify(fraction: capacity > 0 ? Double(used) / Double(capacity) : 0)
    }

    public var title: String {
        switch self {
        case .normal: "Within limits"
        case .warning: "Near limit"
        case .critical: "Almost full"
        }
    }

    public var isWarning: Bool { self == .warning }
    public var isCritical: Bool { self == .critical }
}

/// Token counts for one context window. Negative counts clamp to zero and a
/// capacity below one clamps to one, so fractions can never be NaN or
/// negative regardless of what the host reports.
public struct AIContextBreakdown: Sendable, Equatable {
    public let system: Int
    public let history: Int
    public let tools: Int
    public let output: Int
    public let capacity: Int

    public init(system: Int = 0, history: Int = 0, tools: Int = 0, output: Int = 0, capacity: Int) {
        self.system = max(0, system)
        self.history = max(0, history)
        self.tools = max(0, tools)
        self.output = max(0, output)
        self.capacity = max(1, capacity)
    }

    public var usedTokens: Int { system + history + tools + output }
    public var remainingTokens: Int { max(0, capacity - usedTokens) }
    public var isOverCapacity: Bool { usedTokens > capacity }

    /// Ring-ready fraction, clamped to 0...1 even when over capacity.
    public var fractionUsed: Double {
        min(1, max(0, Double(usedTokens) / Double(capacity)))
    }

    public var level: AIContextLevel { AIContextLevel.classify(fraction: fractionUsed) }

    /// One entry per category, in display order, including `remaining`.
    public var entries: [AIContextBreakdownEntry] {
        let used = usedTokens
        func entry(_ category: AIContextCategory, _ tokens: Int) -> AIContextBreakdownEntry {
            AIContextBreakdownEntry(
                category: category,
                tokens: tokens,
                fractionOfCapacity: Double(tokens) / Double(capacity),
                fractionOfUsed: used > 0 ? Double(tokens) / Double(used) : 0
            )
        }
        return [
            entry(.system, system),
            entry(.history, history),
            entry(.tools, tools),
            entry(.output, output),
            entry(.remaining, remainingTokens)
        ]
    }

    /// Plain-language summary for VoiceOver and tests.
    public var accessibilitySummary: String {
        "Context usage \(Int((fractionUsed * 100).rounded())) percent. "
            + "\(usedTokens) of \(capacity) tokens used, \(remainingTokens) remaining."
    }

    /// Compact token counts: `999`, `1.2k`, `12.5k`, `1.2M`.
    public static func formatTokens(_ tokens: Int) -> String {
        let value = max(0, tokens)
        if value >= 1_000_000 {
            return "\(AINumberFormat.fixed(Double(value) / 1_000_000, decimals: 1))M"
        }
        if value >= 1_000 {
            return "\(AINumberFormat.fixed(Double(value) / 1_000, decimals: 1))k"
        }
        return "\(value)"
    }
}

/// One row of the breakdown popover.
public struct AIContextBreakdownEntry: Identifiable, Sendable, Equatable {
    public let category: AIContextCategory
    public let tokens: Int
    public let fractionOfCapacity: Double
    public let fractionOfUsed: Double

    public var id: String { category.id }
    public var title: String { category.title }
    public var icon: AIIconName { category.icon }
    public var color: Color { category.color }
    public var formattedTokens: String { AIContextBreakdown.formatTokens(tokens) }
}

/// Context-window usage ring with a popover breakdown.
///
/// Tapping the ring toggles the breakdown popover. The ring animates only
/// when Reduce Motion is off, and the level colour follows the
/// `AIContextLevel` thresholds (warning at 70%, critical at 90%).
public struct AIContextMeter: View {
    private let breakdown: AIContextBreakdown
    @State private var isPresented: Bool
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var ringSize: CGFloat = 72
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 13
    @ScaledMetric(relativeTo: .caption) private var padding: CGFloat = 12

    public init(breakdown: AIContextBreakdown, initiallyPresented: Bool = false) {
        self.breakdown = breakdown
        _isPresented = State(initialValue: initiallyPresented)
    }

    public init(system: Int = 0, history: Int = 0, tools: Int = 0, output: Int = 0,
                capacity: Int, initiallyPresented: Bool = false) {
        self.init(breakdown: AIContextBreakdown(system: system, history: history,
                                                tools: tools, output: output, capacity: capacity),
                  initiallyPresented: initiallyPresented)
    }

    private var levelColor: Color {
        switch breakdown.level {
        case .normal: theme.accent
        case .warning: .orange
        case .critical: .red
        }
    }

    public var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            HStack(spacing: 12) {
                ring
                VStack(alignment: .leading, spacing: 2) {
                    Text("Context").font(.caption.weight(.semibold))
                    Text("\(AIContextBreakdown.formatTokens(breakdown.usedTokens)) / \(AIContextBreakdown.formatTokens(breakdown.capacity))")
                        .font(.caption.monospaced()).foregroundStyle(theme.muted)
                    if breakdown.level != .normal {
                        Label(breakdown.level.title, systemImage: "exclamationmark.triangle")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(levelColor)
                    }
                }
                Spacer(minLength: 0)
                AIIcon(.chevronDown, size: iconSize)
                    .rotationEffect(.degrees(isPresented ? 180 : 0))
                    .foregroundStyle(theme.muted)
            }
            .padding(padding)
            .liquidGlassSurface(style: .interactive, cornerRadius: theme.glassCornerRadius)
            .contentShape(RoundedRectangle(cornerRadius: theme.glassCornerRadius))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isPresented)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isPresented)
        .aiRectBoundsPopover(isPresented: $isPresented) {
            breakdownPopover
        }
        .accessibilityLabel("Context usage")
        .accessibilityValue(breakdown.accessibilitySummary)
        .accessibilityHint("Show token breakdown")
        .accessibilityAddTraits(.isButton)
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(theme.border, lineWidth: 8)
            Circle()
                .trim(from: 0, to: breakdown.fractionUsed)
                .stroke(levelColor, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: breakdown.fractionUsed)
            Text("\(Int((breakdown.fractionUsed * 100).rounded()))%")
                .font(.caption.weight(.bold)).monospaced()
        }
        .frame(width: ringSize, height: ringSize)
        .accessibilityHidden(true)
    }

    private var breakdownPopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                AIIcon(.cpu, size: iconSize).foregroundStyle(theme.muted)
                Text("Context breakdown").font(.callout.weight(.semibold))
                Spacer()
                Text(breakdown.level.title)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(levelColor.opacity(0.15), in: Capsule())
                    .foregroundStyle(levelColor)
            }
            ForEach(breakdown.entries) { entry in
                breakdownRow(entry)
            }
            Divider()
            HStack {
                Text("Remaining").font(.caption.weight(.semibold))
                Spacer()
                Text("\(AIContextBreakdown.formatTokens(breakdown.remainingTokens)) tokens")
                    .font(.caption.monospaced())
            }
            if breakdown.isOverCapacity {
                Label("Over capacity by \(AIContextBreakdown.formatTokens(breakdown.usedTokens - breakdown.capacity)) tokens",
                      systemImage: "exclamationmark.circle")
                    .font(.caption).foregroundStyle(.red)
            } else if breakdown.level == .critical {
                Text("Almost full — consider starting a new conversation.").font(.caption).foregroundStyle(.red)
            } else if breakdown.level == .warning {
                Text("Near the limit — long replies may be truncated.").font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(16)
        .liquidGlassSurface(style: .regular, cornerRadius: theme.glassCornerRadius)
        .frame(maxWidth: 340)
        .accessibilityElement(children: .contain)
    }

    private func breakdownRow(_ entry: AIContextBreakdownEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                AIIcon(entry.icon, size: iconSize).foregroundStyle(entry.color)
                Text(entry.title).font(.caption.weight(.medium))
                Spacer()
                Text("\(entry.formattedTokens) · \(Int((entry.fractionOfCapacity * 100).rounded()))%")
                    .font(.caption.monospaced()).foregroundStyle(theme.muted)
            }
            ZStack(alignment: .leading) {
                Capsule().fill(theme.border).frame(height: 6)
                Capsule().fill(entry.color)
                    .frame(width: max(2, 300 * entry.fractionOfCapacity), height: 6)
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entry.title): \(entry.formattedTokens) tokens, \(Int((entry.fractionOfCapacity * 100).rounded())) percent of context")
    }
}

#if DEBUG
#Preview("Context meter") {
    VStack(alignment: .leading, spacing: 16) {
        AIContextMeter(system: 2_000, history: 18_000, tools: 4_000, output: 1_000, capacity: 128_000)
        AIContextMeter(system: 2_000, history: 92_000, tools: 8_000, output: 3_000, capacity: 128_000)
        AIContextMeter(system: 2_000, history: 118_000, tools: 6_000, output: 4_000, capacity: 128_000)
    }
    .padding(24)
    .frame(width: 420)
}
#endif
