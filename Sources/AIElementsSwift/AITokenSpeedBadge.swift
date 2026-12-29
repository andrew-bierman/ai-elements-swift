import SwiftUI

/// Per-million-token prices used to estimate the cost of a response.
public struct AITokenPricing: Equatable, Sendable {
    public var inputPerMillion: Double
    public var outputPerMillion: Double

    public init(inputPerMillion: Double, outputPerMillion: Double) {
        self.inputPerMillion = inputPerMillion
        self.outputPerMillion = outputPerMillion
    }

    /// The estimated cost in USD, or `nil` when the pricing is invalid.
    public func cost(inputTokens: Int, outputTokens: Int) -> Double? {
        guard inputPerMillion >= 0, outputPerMillion >= 0 else { return nil }
        let input = Double(max(inputTokens, 0)) * inputPerMillion
        let output = Double(max(outputTokens, 0)) * outputPerMillion
        return (input + output) / 1_000_000
    }
}

/// Pure timing math for a streaming response, evaluated at a point in time.
public struct AITokenSpeedMetrics: Equatable, Sendable {
    public var tokenCount: Int
    public var startedAt: Date
    public var firstTokenAt: Date?
    public var endedAt: Date?

    public init(tokenCount: Int, startedAt: Date, firstTokenAt: Date? = nil, endedAt: Date? = nil) {
        self.tokenCount = tokenCount
        self.startedAt = startedAt
        self.firstTokenAt = firstTokenAt
        self.endedAt = endedAt
    }

    /// Whether the response is still streaming.
    public var isStreaming: Bool { endedAt == nil }

    /// Time from request to first token, in seconds.
    public var latency: TimeInterval? {
        guard let firstTokenAt else { return nil }
        return max(firstTokenAt.timeIntervalSince(startedAt), 0)
    }

    /// Generation speed in tokens per second, measured from the first token
    /// so latency does not depress it. `nil` until it is measurable.
    public func tokensPerSecond(now: Date) -> Double? {
        guard let firstTokenAt, tokenCount > 0 else { return nil }
        let elapsed = (endedAt ?? now).timeIntervalSince(firstTokenAt)
        guard elapsed > 0 else { return nil }
        return Double(tokenCount) / elapsed
    }

    public static func formatSpeed(_ tokensPerSecond: Double?) -> String {
        guard let tokensPerSecond, tokensPerSecond.isFinite else { return "– tok/s" }
        return tokensPerSecond >= 100
            ? "\(Int(tokensPerSecond.rounded())) tok/s"
            : String(format: "%.1f tok/s", tokensPerSecond)
    }

    public static func formatLatency(_ seconds: TimeInterval?) -> String? {
        guard let seconds, seconds.isFinite else { return nil }
        return seconds < 1
            ? "\(Int((seconds * 1000).rounded())) ms"
            : String(format: "%.1f s", seconds)
    }

    public static func formatCost(_ dollars: Double?) -> String? {
        guard let dollars, dollars.isFinite, dollars >= 0 else { return nil }
        if dollars == 0 { return "$0.00" }
        if dollars < 0.01 { return String(format: "$%.4f", dollars) }
        return String(format: "$%.2f", dollars)
    }
}

/// A compact pill with live tokens/sec, time-to-first-token latency, and
/// an optional cost estimate.
///
/// While streaming it refreshes a few times a second; once `endedAt` is
/// set it freezes on the final figures.
public struct AITokenSpeedBadge: View {
    private let metrics: AITokenSpeedMetrics
    private let cost: Double?
    @Environment(\.aiElementsTheme) private var theme

    public init(metrics: AITokenSpeedMetrics, cost: Double? = nil) {
        self.metrics = metrics
        self.cost = cost
    }

    public var body: some View {
        if metrics.isStreaming {
            TimelineView(.periodic(from: .now, by: 0.25)) { context in
                pill(now: context.date)
            }
        } else {
            pill(now: metrics.endedAt ?? Date())
        }
    }

    private func pill(now: Date) -> some View {
        let speed = AITokenSpeedMetrics.formatSpeed(metrics.tokensPerSecond(now: now))
        let latency = AITokenSpeedMetrics.formatLatency(metrics.latency)
        let costText = AITokenSpeedMetrics.formatCost(cost)
        let parts = [speed, latency, costText].compactMap { $0 }
        return HStack(spacing: 6) {
            Image(systemName: "bolt.fill").font(.caption2).foregroundStyle(theme.accent)
            ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                if index > 0 { Text("·").foregroundStyle(theme.muted) }
                Text(part).monospacedDigit()
            }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(theme.muted)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(theme.surface, in: Capsule())
        .overlay(Capsule().stroke(theme.border, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Generation speed: " + parts.joined(separator: ", "))
    }
}

#if DEBUG
#Preview("Token speed badge") {
    let start = Date(timeIntervalSinceNow: -4)
    VStack(alignment: .leading, spacing: 16) {
        AITokenSpeedBadge(metrics: .init(tokenCount: 220, startedAt: start,
                                         firstTokenAt: start.addingTimeInterval(0.42),
                                         endedAt: start.addingTimeInterval(4)), cost: 0.0042)
        AITokenSpeedBadge(metrics: .init(tokenCount: 90, startedAt: start,
                                         firstTokenAt: start.addingTimeInterval(1.2)))
    }
    .padding(24)
}
#endif
