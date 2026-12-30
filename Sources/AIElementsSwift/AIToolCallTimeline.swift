import SwiftUI

/// One step of a multi-step tool run. State and timestamps are supplied by the
/// host; the timeline never infers progress from output text.
public struct AIToolCallStep: Identifiable, Equatable, Sendable {
    public let id: String
    public var title: String
    public var state: AIToolState
    public var startedAt: Date?
    public var finishedAt: Date?
    public var input: String?
    public var output: String?
    public var error: String?

    public init(
        id: String,
        title: String,
        state: AIToolState,
        startedAt: Date? = nil,
        finishedAt: Date? = nil,
        input: String? = nil,
        output: String? = nil,
        error: String? = nil
    ) {
        self.id = id
        self.title = title
        self.state = state
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.input = input
        self.output = output
        self.error = error
    }

    /// Elapsed time of this step. Running steps measure against `now`;
    /// finished steps use their own end. Never negative, nil until started.
    public func duration(at now: Date) -> TimeInterval? {
        guard let startedAt else { return nil }
        let end: Date
        switch state {
        case .pending: return nil
        case .running: end = now
        case .completed, .failed, .cancelled: end = finishedAt ?? now
        }
        return max(0, end.timeIntervalSince(startedAt))
    }

    var hasDetails: Bool {
        [input, output, error].contains { !($0 ?? "").isEmpty }
    }
}

/// Pure helpers behind the timeline's copy, kept out of the view for testing.
public enum AIToolCallTimelineFormat {
    /// "0.4s", "12s", "1m 5s". Sub-second values keep one decimal so quick
    /// tools do not all read "0s"; invalid input yields nil.
    public static func duration(_ seconds: TimeInterval?) -> String? {
        guard let seconds, seconds.isFinite, seconds >= 0 else { return nil }
        if seconds < 1 { return String(format: "%.1fs", (seconds * 10).rounded(.down) / 10) }
        let total = Int(min(seconds.rounded(.down), 31_536_000))
        return total < 60 ? "\(total)s" : "\(total / 60)m \(total % 60)s"
    }

    /// "2 of 4 steps complete", "3 steps complete · 1 failed".
    public static func summary(_ steps: [AIToolCallStep]) -> String {
        let done = steps.filter { $0.state == .completed }.count
        let failed = steps.filter { $0.state == .failed }.count
        let base = done == steps.count
            ? "\(done) \(done == 1 ? "step" : "steps") complete"
            : "\(done) of \(steps.count) steps complete"
        return failed > 0 ? "\(base) · \(failed) failed" : base
    }

    /// Whether the timeline requires a live 1 Hz timer (true only while at least one step is `.running`).
    public static func requiresLiveTimer(_ steps: [AIToolCallStep]) -> Bool {
        steps.contains { $0.state == .running }
    }

    /// Whole-run elapsed time: earliest start to latest finish (or `now`
    /// while anything is still running).
    public static func totalDuration(_ steps: [AIToolCallStep], at now: Date) -> TimeInterval? {
        guard let start = steps.compactMap(\.startedAt).min() else { return nil }
        let active = requiresLiveTimer(steps)
        let end = active ? now : (steps.compactMap(\.finishedAt).max() ?? now)
        return max(0, end.timeIntervalSince(start))
    }
}

/// A vertical timeline of tool invocations with live status, per-step
/// duration and expandable arguments/results. The 1 Hz `TimelineView` is
/// mounted only while at least one step is `.running`.
public struct AIToolCallTimeline: View {
    private let steps: [AIToolCallStep]
    private let isLive: Bool
    private let finishedCount: Int
    private let summaryText: String
    private let settledDate: Date

    @State private var expanded: Set<String>
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 14
    @ScaledMetric(relativeTo: .footnote) private var railWidth: CGFloat = 20

    public init(steps: [AIToolCallStep], initiallyExpanded: Set<String> = []) {
        self.steps = steps
        self.isLive = AIToolCallTimelineFormat.requiresLiveTimer(steps)
        self.finishedCount = steps.filter { $0.state == .completed || $0.state == .failed }.count
        self.summaryText = AIToolCallTimelineFormat.summary(steps)
        self.settledDate = steps.compactMap(\.finishedAt).max() ?? Date()
        _expanded = State(initialValue: initiallyExpanded)
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            Group {
                if isLive {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        timelineContent(now: context.date)
                    }
                } else {
                    timelineContent(now: settledDate)
                }
            }
            .padding(12)
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .sensoryFeedback(.success, trigger: finishedCount)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tool timeline")
    }

    private func timelineContent(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(now: now)
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                row(step, isLast: index == steps.count - 1, now: now)
            }
        }
    }

    private func header(now: Date) -> some View {
        HStack(spacing: 6) {
            Text(summaryText).font(.footnote.weight(.semibold))
            Spacer(minLength: 8)
            if let total = AIToolCallTimelineFormat.totalDuration(steps, at: now),
               let label = AIToolCallTimelineFormat.duration(total) {
                Text(label).font(.caption.monospacedDigit()).foregroundStyle(theme.muted)
            }
        }
        .padding(.bottom, 10)
    }

    private func row(_ step: AIToolCallStep, isLast: Bool, now: Date) -> some View {
        let isOpen = expanded.contains(step.id)
        return HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 0) {
                AIExecutionIndicator(state: step.state)
                    .pulseWhenActive(active: step.state == .running && !reduceMotion)
                    .frame(width: railWidth, height: railWidth)
                if !isLast {
                    Rectangle().fill(theme.border).frame(width: 1).frame(maxHeight: .infinity)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    guard step.hasDetails else { return }
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                        if isOpen { expanded.remove(step.id) } else { expanded.insert(step.id) }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(step.title).font(.footnote.weight(.medium))
                        Spacer(minLength: 8)
                        if let label = AIToolCallTimelineFormat.duration(step.duration(at: now)) {
                            Text(label).font(.caption.monospacedDigit()).foregroundStyle(theme.muted)
                        }
                        if step.hasDetails {
                            AIIcon(isOpen ? .chevronDown : .chevronRight, size: iconSize * 0.8)
                                .foregroundStyle(theme.muted).accessibilityHidden(true)
                        }
                    }
                    .frame(minHeight: step.hasDetails ? theme.minimumInteractiveSize : nil)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityLabel(step, now: now))
                .accessibilityHint(step.hasDetails ? (isOpen ? "Hides details" : "Shows details") : "")
                if isOpen {
                    VStack(alignment: .leading, spacing: 8) {
                        detail("Arguments", step.input)
                        detail("Result", step.output)
                        detail("Error", step.error)
                    }
                }
            }
            .padding(.bottom, isLast ? 0 : 12)
        }
    }

    private func accessibilityLabel(_ step: AIToolCallStep, now: Date) -> String {
        var parts = [step.title, step.state.label]
        if let label = AIToolCallTimelineFormat.duration(step.duration(at: now)) { parts.append(label) }
        return parts.joined(separator: ", ")
    }

    @ViewBuilder private func detail(_ title: String, _ text: String?) -> some View {
        if let text, !text.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(theme.muted)
                Text(verbatim: text).font(.footnote.monospaced())
                    .aiTextSelectionEnabled()
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private extension View {
    /// Gentle pulse for live status; a no-op when Reduce Motion is on.
    @ViewBuilder func pulseWhenActive(active: Bool) -> some View {
        if active { self.opacity(1).phaseAnimator([1.0, 0.45]) { view, phase in view.opacity(phase) } animation: { _ in .easeInOut(duration: 0.8) } }
        else { self }
    }
}

#if DEBUG
#Preview("Tool call timeline") {
    let now = Date()
    return AIToolCallTimeline(
        steps: [
            .init(id: "1", title: "Search meetings", state: .completed, startedAt: now.addingTimeInterval(-14), finishedAt: now.addingTimeInterval(-12), input: "{\"query\": \"launch plan\"}", output: "2 passages returned"),
            .init(id: "2", title: "Read source", state: .failed, startedAt: now.addingTimeInterval(-12), finishedAt: now.addingTimeInterval(-11), error: "Source is no longer available"),
            .init(id: "3", title: "Summarize passages", state: .running, startedAt: now.addingTimeInterval(-4), input: "2 passages"),
            .init(id: "4", title: "Draft answer", state: .pending)
        ],
        initiallyExpanded: ["1"]
    ).padding(24).frame(width: 460)
}
#endif
