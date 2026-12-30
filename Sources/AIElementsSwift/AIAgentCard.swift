import SwiftUI

/// Explicit execution lifecycle for a sub-agent displayed in `AIAgentCard`.
public enum AIAgentStatus: String, Equatable, Hashable, Sendable, CaseIterable {
    case idle
    case thinking
    case working
    case waitingForHandoff
    case completed
    case failed
    case cancelled

    public var label: String {
        switch self {
        case .idle: "Idle"
        case .thinking: "Thinking"
        case .working: "Working"
        case .waitingForHandoff: "Handoff"
        case .completed: "Completed"
        case .failed: "Failed"
        case .cancelled: "Cancelled"
        }
    }

    public var iconName: AIIconName {
        switch self {
        case .idle: .circle
        case .thinking: .brain
        case .working: .loaderCircle
        case .waitingForHandoff: .arrowRight
        case .completed: .circleCheckBig
        case .failed: .circleX
        case .cancelled: .x
        }
    }

    public var isActive: Bool {
        self == .thinking || self == .working || self == .waitingForHandoff
    }

    public var isTerminal: Bool {
        self == .completed || self == .failed || self == .cancelled
    }
}

/// A handoff event emitted by a sub-agent to another agent.
public struct AIAgentHandoff: Identifiable, Equatable, Sendable {
    public let id: String
    public let targetAgent: String
    public let reason: String?

    public init(id: String? = nil, targetAgent: String, reason: String? = nil) {
        self.id = id ?? "\(targetAgent)|\(reason ?? "")"
        self.targetAgent = targetAgent
        self.reason = reason
    }
}

/// Optional host-supplied execution metrics for `AIAgentCard`.
///
/// Negative or non-finite values are rejected cleanly; no metrics are invented.
public struct AIAgentMetrics: Equatable, Sendable {
    public let toolCallCount: Int?
    public let tokenCount: Int?
    public let elapsedSeconds: TimeInterval?

    public init(
        toolCallCount: Int? = nil,
        tokenCount: Int? = nil,
        elapsedSeconds: TimeInterval? = nil
    ) {
        self.toolCallCount = toolCallCount
        self.tokenCount = tokenCount
        self.elapsedSeconds = elapsedSeconds
    }

    public var formattedToolCalls: String? {
        guard let toolCallCount, toolCallCount >= 0 else { return nil }
        return toolCallCount == 1 ? "1 tool" : "\(toolCallCount) tools"
    }

    public var formattedTokens: String? {
        guard let tokenCount, tokenCount >= 0 else { return nil }
        if tokenCount < 1_000 { return "\(tokenCount) tok" }
        let tenths = (tokenCount + 50) / 100
        let whole = tenths / 10
        let frac = tenths % 10
        return frac == 0 ? "\(whole)K tok" : "\(whole).\(frac)K tok"
    }

    public var formattedElapsed: String? {
        guard let elapsedSeconds, elapsedSeconds.isFinite, elapsedSeconds >= 0 else { return nil }
        let clamped = min(elapsedSeconds, 31_536_000)
        let tenths = Int((clamped * 10).rounded())
        if tenths < 10 {
            return "\(Int((clamped * 1000).rounded()))ms"
        }
        let wholeSeconds = tenths / 10
        if wholeSeconds < 60 {
            return "\(wholeSeconds).\(tenths % 10)s"
        }
        return "\(wholeSeconds / 60)m \(wholeSeconds % 60)s"
    }

    public var summaryText: String? {
        let parts = [formattedToolCalls, formattedTokens, formattedElapsed].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// Liquid Glass sub-agent execution card showing role/model badges, live
/// status lifecycle, tool/token/duration counters, and handoff indicators.
public struct AIAgentCard: View {
    private let name: String
    private let role: String?
    private let modelName: String?
    private let status: AIAgentStatus
    private let currentTask: String?
    private let metrics: AIAgentMetrics?
    private let handoffs: [AIAgentHandoff]
    private let onInspect: (() -> Void)?
    private let onStop: (() -> Void)?

    @State private var actionTrigger = 0
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 14

    public init(
        name: String,
        role: String? = nil,
        modelName: String? = nil,
        status: AIAgentStatus,
        currentTask: String? = nil,
        metrics: AIAgentMetrics? = nil,
        handoffs: [AIAgentHandoff] = [],
        onInspect: (() -> Void)? = nil,
        onStop: (() -> Void)? = nil
    ) {
        self.name = name
        self.role = role
        self.modelName = modelName
        self.status = status
        self.currentTask = currentTask
        self.metrics = metrics
        self.handoffs = handoffs
        self.onInspect = onInspect
        self.onStop = onStop
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                headerRow
                if let currentTask, !currentTask.isEmpty {
                    Text(currentTask)
                        .font(.footnote)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !handoffs.isEmpty {
                    handoffStrip
                }
                if metrics?.summaryText != nil || onInspect != nil || (status.isActive && onStop != nil) {
                    footerRow
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(status == .failed ? Color.red.opacity(0.35) : theme.border, lineWidth: 1)
            )
        }
        .sensoryFeedback(.selection, trigger: actionTrigger)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(name)\(role.map { ", \($0)" } ?? ""), \(status.label)")
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: 10) {
            AIIcon(.cpu, size: iconSize)
                .foregroundStyle(status.isActive ? theme.accent : theme.muted)
                .frame(width: 30, height: 30)
                .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if let role, !role.isEmpty {
                        Text(role)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(theme.muted)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(theme.surface, in: Capsule())
                    }
                }
                if let modelName, !modelName.isEmpty {
                    Text(modelName)
                        .font(.caption2)
                        .foregroundStyle(theme.muted)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            statusBadge
        }
    }

    private var statusBadge: some View {
        HStack(spacing: 4) {
            AIIcon(status.iconName, size: 11)
            if (status == .thinking || status == .working) && AIHIG.shouldAnimate(reduceMotion: reduceMotion) {
                AIShimmer(status.label)
                    .font(.caption2.weight(.medium))
            } else {
                Text(status.label)
                    .font(.caption2.weight(.medium))
            }
        }
        .foregroundStyle(statusTint)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(statusTint.opacity(0.12), in: Capsule())
    }

    private var handoffStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(handoffs) { handoff in
                    HStack(spacing: 4) {
                        AIIcon(.arrowRight, size: 10)
                            .foregroundStyle(theme.accent)
                        Text(handoff.targetAgent)
                            .font(.caption2.weight(.semibold))
                        if let reason = handoff.reason, !reason.isEmpty {
                            Text("· \(reason)")
                                .font(.caption2)
                                .foregroundStyle(theme.muted)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(theme.surface, in: Capsule())
                    .overlay(Capsule().stroke(theme.border, lineWidth: 0.5))
                }
            }
        }
    }

    private var footerRow: some View {
        HStack(spacing: 8) {
            if let summary = metrics?.summaryText {
                Text(summary)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.muted)
            }
            Spacer(minLength: 8)
            if status.isActive, let onStop {
                Button {
                    actionTrigger += 1
                    onStop()
                } label: {
                    HStack(spacing: 4) {
                        AIIcon(.square, size: 10)
                        Text("Stop")
                            .font(.caption.weight(.medium))
                    }
                    .foregroundStyle(.red)
                    .padding(.horizontal, 10)
                    .frame(minHeight: theme.minimumInteractiveSize)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop \(name)")
            }
            if let onInspect {
                Button {
                    actionTrigger += 1
                    onInspect()
                } label: {
                    HStack(spacing: 4) {
                        Text("Inspect")
                            .font(.caption.weight(.medium))
                        AIIcon(.arrowUpRight, size: 11)
                    }
                    .foregroundStyle(theme.accent)
                    .padding(.horizontal, 10)
                    .frame(minHeight: theme.minimumInteractiveSize)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Inspect \(name)")
            }
        }
    }

    private var statusTint: Color {
        switch status {
        case .idle, .cancelled: theme.muted
        case .thinking, .working: theme.accent
        case .waitingForHandoff: .orange
        case .completed: .green
        case .failed: .red
        }
    }
}

#if DEBUG
#Preview("Sub-agent cards") {
    VStack(spacing: 14) {
        AIAgentCard(
            name: "swift-ai-xhigh",
            role: "UI Architect",
            modelName: "Gemini Neon",
            status: .working,
            currentTask: "Building interactive DAG workflow canvas and sub-agent execution cards.",
            metrics: AIAgentMetrics(toolCallCount: 14, tokenCount: 12_400, elapsedSeconds: 42.5),
            handoffs: [AIAgentHandoff(targetAgent: "ci-verifier", reason: "iOS + macOS build")],
            onInspect: {},
            onStop: {}
        )
        AIAgentCard(
            name: "doc-auditor",
            role: "Verifier",
            modelName: "Claude Sonnet",
            status: .completed,
            currentTask: "Verified VoiceOver traits and 44 pt touch targets.",
            metrics: AIAgentMetrics(toolCallCount: 5, tokenCount: 3_200, elapsedSeconds: 9.4),
            onInspect: {}
        )
    }
    .padding(24)
    .frame(width: 480)
}
#endif
