import SwiftUI

/// Semantic category for a single step in `AIChainOfThought`.
public enum AIChainOfThoughtStepKind: String, Equatable, Sendable, CaseIterable {
    case thought
    case search
    case fetch
    case read
    case verify
    case note

    public var label: String {
        switch self {
        case .thought: "Thought"
        case .search: "Search"
        case .fetch: "Fetch"
        case .read: "Read"
        case .verify: "Verify"
        case .note: "Note"
        }
    }

    public var iconName: AIIconName {
        switch self {
        case .thought: .brain
        case .search: .search
        case .fetch: .globe
        case .read: .fileText
        case .verify: .circleCheckBig
        case .note: .bookmark
        }
    }
}

/// Explicit host-supplied status for a chain-of-thought research step.
public enum AIChainOfThoughtStatus: String, Equatable, Sendable, CaseIterable {
    case pending
    case running
    case completed
    case failed

    public var label: String {
        switch self {
        case .pending: "Pending"
        case .running: "Running"
        case .completed: "Completed"
        case .failed: "Failed"
        }
    }

    public var iconName: AIIconName {
        switch self {
        case .pending: .circle
        case .running: .loaderCircle
        case .completed: .circleCheckBig
        case .failed: .circleX
        }
    }
}

/// A single provider-visible research step inside `AIChainOfThought`.
public struct AIChainOfThoughtStep: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String?
    public let kind: AIChainOfThoughtStepKind
    public let status: AIChainOfThoughtStatus
    public let searchQueries: [String]
    public let sources: [AICitationSource]
    public let duration: TimeInterval?

    public init(
        id: String = UUID().uuidString,
        title: String,
        detail: String? = nil,
        kind: AIChainOfThoughtStepKind = .thought,
        status: AIChainOfThoughtStatus = .completed,
        searchQueries: [String] = [],
        sources: [AICitationSource] = [],
        duration: TimeInterval? = nil
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.kind = kind
        self.status = status
        self.searchQueries = searchQueries
        self.sources = sources
        self.duration = duration
    }
}

/// Aggregate summary computed from a list of `AIChainOfThoughtStep` values.
public struct AIChainOfThoughtSummary: Equatable, Sendable {
    public let totalSteps: Int
    public let completedSteps: Int
    public let runningSteps: Int
    public let failedSteps: Int
    public let totalSources: Int
    public let totalQueries: Int
    public let totalDuration: TimeInterval?

    public init(
        totalSteps: Int,
        completedSteps: Int,
        runningSteps: Int,
        failedSteps: Int,
        totalSources: Int,
        totalQueries: Int,
        totalDuration: TimeInterval?
    ) {
        self.totalSteps = totalSteps
        self.completedSteps = completedSteps
        self.runningSteps = runningSteps
        self.failedSteps = failedSteps
        self.totalSources = totalSources
        self.totalQueries = totalQueries
        self.totalDuration = totalDuration
    }

    public var isActive: Bool { runningSteps > 0 }

    public var headline: String {
        guard totalSteps > 0 else { return "No research steps" }
        if isActive {
            return "Researching… (\(completedSteps) of \(totalSteps) steps)"
        }
        return totalSteps == 1 ? "1 research step" : "\(totalSteps) research steps"
    }

    public var detailSummary: String? {
        var parts: [String] = []
        if totalQueries > 0 {
            parts.append(totalQueries == 1 ? "1 query" : "\(totalQueries) queries")
        }
        if totalSources > 0 {
            parts.append(totalSources == 1 ? "1 source" : "\(totalSources) sources")
        }
        if failedSteps > 0 {
            parts.append("\(failedSteps) failed")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// Pure, unit-testable summary and formatting helpers for `AIChainOfThought`.
public enum AIChainOfThoughtFormatter {
    /// Summarizes steps, deduplicating sources across steps and summing valid durations.
    public static func summarize(_ steps: [AIChainOfThoughtStep]) -> AIChainOfThoughtSummary {
        var completed = 0
        var running = 0
        var failed = 0
        var queries = 0
        var allSources: [AICitationSource] = []
        var validDurations: [TimeInterval] = []

        for step in steps {
            switch step.status {
            case .completed: completed += 1
            case .running: running += 1
            case .failed: failed += 1
            case .pending: break
            }
            queries += step.searchQueries.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
            allSources.append(contentsOf: step.sources)
            if let d = step.duration, d.isFinite, d >= 0 {
                validDurations.append(min(d, 31_536_000))
            }
        }

        let uniqueSources = AISourcesGrouper.deduplicated(allSources)
        let totalDuration = validDurations.isEmpty ? nil : validDurations.reduce(0, +)

        return AIChainOfThoughtSummary(
            totalSteps: steps.count,
            completedSteps: completed,
            runningSteps: running,
            failedSteps: failed,
            totalSources: uniqueSources.count,
            totalQueries: queries,
            totalDuration: totalDuration
        )
    }

    /// Formats a valid non-negative duration, rejecting negative or non-finite values.
    public static func durationLabel(_ seconds: TimeInterval?) -> String? {
        guard let seconds, seconds.isFinite, seconds >= 0 else { return nil }
        let clamped = min(seconds, 31_536_000)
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

    /// Builds a concise VoiceOver description for a research step.
    public static func accessibilityStepLabel(_ step: AIChainOfThoughtStep) -> String {
        var parts = ["\(step.kind.label): \(step.title)", step.status.label]
        if let durationText = durationLabel(step.duration) {
            parts.append("Duration \(durationText)")
        }
        return parts.joined(separator: ", ")
    }
}

/// Structured provider-visible multi-step research timeline displaying search
/// queries, fetched sources, notes, and explicit execution states.
public struct AIChainOfThought: View {
    private let title: String?
    private let steps: [AIChainOfThoughtStep]
    private let onOpenSource: ((URL) -> Void)?
    private let summary: AIChainOfThoughtSummary

    @State private var isExpanded: Bool
    @State private var sourceOpenTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var headerIconSize: CGFloat = 15
    @ScaledMetric(relativeTo: .caption) private var nodeSize: CGFloat = 22
    @ScaledMetric(relativeTo: .caption) private var chevronSize: CGFloat = 12

    public init(
        title: String? = nil,
        steps: [AIChainOfThoughtStep],
        initiallyExpanded: Bool = true,
        onOpenSource: ((URL) -> Void)? = nil
    ) {
        self.title = title
        self.steps = steps
        self.onOpenSource = onOpenSource
        self.summary = AIChainOfThoughtFormatter.summarize(steps)
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    public var body: some View {
        if !steps.isEmpty {
            AILiquidGlassContainer(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    if isExpanded {
                        Divider().overlay(theme.border)
                        timelineBody
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                    }
                }
                .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
                .overlay(
                    RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                        .stroke(theme.border, lineWidth: 1)
                )
            }
            .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: isExpanded)
            .sensoryFeedback(.selection, trigger: isExpanded)
            .sensoryFeedback(.selection, trigger: sourceOpenTrigger)
        }
    }

    private var header: some View {
        let heading = title ?? summary.headline
        return Button {
            isExpanded.toggle()
        } label: {
            HStack(spacing: 10) {
                AIIcon(.brain, size: headerIconSize)
                    .foregroundStyle(summary.isActive ? theme.accent : theme.muted)

                VStack(alignment: .leading, spacing: 2) {
                    if summary.isActive && AIHIG.shouldAnimate(reduceMotion: reduceMotion) {
                        AIShimmer(heading)
                            .font(.footnote.weight(.semibold))
                    } else {
                        Text(heading)
                            .font(.footnote.weight(.semibold))
                    }
                    if let detail = summary.detailSummary {
                        Text(detail)
                            .font(.caption2)
                            .foregroundStyle(theme.muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let durationText = AIChainOfThoughtFormatter.durationLabel(summary.totalDuration) {
                    Text(durationText)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(theme.muted)
                }

                AIIcon(.chevronDown, size: chevronSize)
                    .foregroundStyle(theme.muted)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .padding(.horizontal, 12)
            .frame(minHeight: theme.minimumInteractiveSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(heading)\(summary.detailSummary.map { ", \($0)" } ?? "")")
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Toggle research timeline")
    }

    private var timelineBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                stepRow(step, isLast: index == steps.count - 1)
            }
        }
        .padding(12)
    }

    private func stepRow(_ step: AIChainOfThoughtStep, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 0) {
                AIIcon(step.kind.iconName, size: 11)
                    .foregroundStyle(tint(for: step.status))
                    .frame(width: nodeSize, height: nodeSize)
                    .background(tint(for: step.status).opacity(0.14), in: Circle())
                    .accessibilityHidden(true)

                if !isLast {
                    Rectangle()
                        .fill(theme.border)
                        .frame(width: 1.5)
                        .frame(minHeight: 16)
                        .padding(.vertical, 3)
                        .accessibilityHidden(true)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(step.title)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.primary)
                    Spacer(minLength: 4)
                    if let durationText = AIChainOfThoughtFormatter.durationLabel(step.duration) {
                        Text(durationText)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(theme.muted)
                    }
                    AIIcon(step.status.iconName, size: 11)
                        .foregroundStyle(tint(for: step.status))
                }

                if let detail = step.detail, !detail.isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                let queries = step.searchQueries.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                if !queries.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(queries.enumerated()), id: \.offset) { _, query in
                                HStack(spacing: 4) {
                                    AIIcon(.search, size: 10)
                                        .foregroundStyle(theme.muted)
                                    Text(query)
                                        .font(.caption2)
                                        .foregroundStyle(.primary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(theme.surface, in: Capsule())
                                .overlay(Capsule().stroke(theme.border, lineWidth: 0.5))
                            }
                        }
                    }
                }

                if !step.sources.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(step.sources) { source in
                                Button {
                                    openSource(source.url)
                                } label: {
                                    HStack(spacing: 4) {
                                        AIIcon(.globe, size: 10)
                                            .foregroundStyle(theme.accent)
                                        Text(source.domain)
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(theme.surface, in: Capsule())
                                    .overlay(Capsule().stroke(theme.border, lineWidth: 0.75))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Open \(source.title) on \(source.domain)")
                            }
                        }
                    }
                }
            }
            .padding(.bottom, isLast ? 0 : 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(AIChainOfThoughtFormatter.accessibilityStepLabel(step))
    }

    private func tint(for status: AIChainOfThoughtStatus) -> Color {
        switch status {
        case .pending: theme.muted
        case .running: theme.accent
        case .completed: .green
        case .failed: .red
        }
    }

    private func openSource(_ url: URL) {
        sourceOpenTrigger += 1
        if let onOpenSource {
            onOpenSource(url)
        } else {
            openURL(url)
        }
    }
}

#if DEBUG
#Preview("Chain of thought timeline") {
    ScrollView {
        AIChainOfThought(
            steps: [
                AIChainOfThoughtStep(
                    id: "1",
                    title: "Search Apple HIG Liquid Glass guidance",
                    detail: "Checking fallback behavior for Reduce Transparency.",
                    kind: .search,
                    status: .completed,
                    searchQueries: ["Liquid Glass Reduce Transparency", "GlassEffectContainer SwiftUI"],
                    duration: 0.45
                ),
                AIChainOfThoughtStep(
                    id: "2",
                    title: "Read official documentation",
                    kind: .read,
                    status: .completed,
                    sources: [
                        AICitationSource(title: "HIG Materials", url: URL(string: "https://developer.apple.com/design/hig")!, snippet: "Materials guidance"),
                        AICitationSource(title: "SwiftUI Glass", url: URL(string: "https://swift.org/documentation")!, snippet: "API reference")
                    ],
                    duration: 0.92
                ),
                AIChainOfThoughtStep(
                    id: "3",
                    title: "Verify cross-platform macOS and iOS availability",
                    detail: "Confirming iOS 17 and macOS 14.2 fallbacks.",
                    kind: .verify,
                    status: .running,
                    duration: 0.30
                )
            ],
            onOpenSource: { _ in }
        )
        .padding(24)
    }
    .frame(width: 540, height: 480)
}
#endif
