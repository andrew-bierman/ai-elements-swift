import SwiftUI

/// Execution phase of a provider-visible reasoning summary rendered by `AIReasoning`.
public enum AIReasoningState: Equatable, Sendable {
    case waiting, streaming, completed

    public var label: String {
        switch self {
        case .waiting: "Thinking…"
        case .streaming: "Thinking…"
        case .completed: "Reasoning"
        }
    }
}

/// Displays only provider-visible reasoning summaries supplied by the host.
/// This component never synthesizes reasoning, requests hidden chain of thought,
/// or runs a timer. Elapsed duration is optional and supplied by the host.
/// Supports both uncontrolled expansion (which survives updates with a stable
/// view identity) and host-controlled `Binding<Bool>` expansion.
public struct AIReasoning: View {
    private let summary: String
    private let state: AIReasoningState
    private let elapsedSeconds: TimeInterval?
    private let steps: [AIReasoningStep]
    private let tokenCount: Int?
    private let surfaceStyle: AIReasoningSurfaceStyle
    private let autoExpandWhileStreaming: Bool
    private let autoCollapseOnComplete: Bool
    private let showsCopyButton: Bool
    private let externalExpanded: Binding<Bool>?

    @State private var internalExpanded: Bool
    @State private var userToggledManually = false
    @State private var isCopied = false
    @State private var copyTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 16
    @ScaledMetric(relativeTo: .caption) private var stepIconSize: CGFloat = 12

    /// Creates an uncontrolled reasoning disclosure. Manual user toggles always
    /// take precedence over `autoExpandWhileStreaming` and `autoCollapseOnComplete`.
    public init(
        summary: String,
        state: AIReasoningState,
        elapsedSeconds: TimeInterval? = nil,
        initiallyExpanded: Bool = false,
        steps: [AIReasoningStep] = [],
        tokenCount: Int? = nil,
        surfaceStyle: AIReasoningSurfaceStyle = .inline,
        autoExpandWhileStreaming: Bool = false,
        autoCollapseOnComplete: Bool = false,
        showsCopyButton: Bool = false
    ) {
        self.summary = summary
        self.state = state
        self.elapsedSeconds = elapsedSeconds
        self.steps = steps
        self.tokenCount = tokenCount
        self.surfaceStyle = surfaceStyle
        self.autoExpandWhileStreaming = autoExpandWhileStreaming
        self.autoCollapseOnComplete = autoCollapseOnComplete
        self.showsCopyButton = showsCopyButton
        self.externalExpanded = nil
        _internalExpanded = State(initialValue: initiallyExpanded)
    }

    /// Creates a reasoning disclosure whose expanded state is owned by the host.
    public init(
        summary: String,
        state: AIReasoningState,
        isExpanded: Binding<Bool>,
        elapsedSeconds: TimeInterval? = nil,
        steps: [AIReasoningStep] = [],
        tokenCount: Int? = nil,
        surfaceStyle: AIReasoningSurfaceStyle = .inline,
        showsCopyButton: Bool = false
    ) {
        self.summary = summary
        self.state = state
        self.elapsedSeconds = elapsedSeconds
        self.steps = steps
        self.tokenCount = tokenCount
        self.surfaceStyle = surfaceStyle
        self.autoExpandWhileStreaming = false
        self.autoCollapseOnComplete = false
        self.showsCopyButton = showsCopyButton
        self.externalExpanded = isExpanded
        _internalExpanded = State(initialValue: isExpanded.wrappedValue)
    }

    private var expandedBinding: Binding<Bool> {
        if let externalExpanded {
            return externalExpanded
        }
        return Binding(
            get: { internalExpanded },
            set: { newValue in
                userToggledManually = true
                internalExpanded = newValue
            }
        )
    }

    private var hasCopyableContent: Bool {
        !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var body: some View {
        disclosureContent
            .modifier(AIReasoningSurfaceModifier(style: surfaceStyle))
            .onChange(of: state) { oldValue, newValue in
                guard externalExpanded == nil else { return }
                let next = AIReasoningExpansionPolicy.resolvedExpansion(
                    isExpanded: internalExpanded,
                    userToggledManually: userToggledManually,
                    previousState: oldValue,
                    nextState: newValue,
                    autoExpandWhileStreaming: autoExpandWhileStreaming,
                    autoCollapseOnComplete: autoCollapseOnComplete
                )
                if next != internalExpanded {
                    if AIHIG.shouldAnimate(reduceMotion: reduceMotion) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            internalExpanded = next
                        }
                    } else {
                        internalExpanded = next
                    }
                }
            }
            .sensoryFeedback(.success, trigger: copyTrigger)
            .onDisappear { resetTask?.cancel() }
    }

    private var disclosureContent: some View {
        DisclosureGroup(isExpanded: expandedBinding) {
            VStack(alignment: .leading, spacing: 10) {
                if !steps.isEmpty {
                    stepsSection
                }
                if !summary.isEmpty {
                    AIResponse(summary, inlineContent: Self.summaryInlineContent)
                        .font(.footnote)
                        .foregroundStyle(theme.muted)
                        .aiTextSelectionEnabled()
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if showsCopyButton && hasCopyableContent {
                    HStack {
                        Spacer()
                        Button(action: copySummary) {
                            HStack(spacing: 4) {
                                AIIcon(isCopied ? .check : .copy, size: 12)
                                Text(isCopied ? "Copied" : "Copy summary")
                                    .font(.caption2.weight(.medium))
                            }
                            .foregroundStyle(isCopied ? theme.accent : theme.muted)
                            .padding(.horizontal, 8)
                            .frame(minHeight: 28)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Copy reasoning summary")
                        .accessibilityValue(isCopied ? "Copied" : "Not copied")
                    }
                }
            }
            .padding(.top, 10)
        } label: {
            HStack(spacing: 8) {
                AIIcon(.brain, size: iconSize)
                    .foregroundStyle(state == .streaming ? theme.accent : theme.muted)
                    .accessibilityHidden(true)
                Group {
                    if state == .completed {
                        Text(state.label)
                    } else {
                        AIShimmer(state.label)
                    }
                }
                .font(.footnote.weight(.medium))

                if let stepBadge = AIReasoningFormatter.stepSummary(steps: steps) {
                    Text(stepBadge)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(theme.muted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(theme.surface, in: Capsule())
                }

                Spacer(minLength: 8)

                if let tokenText = AIReasoningFormatter.tokenSummary(tokenCount) {
                    Text(tokenText)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(theme.muted)
                }

                if let duration = Self.durationLabel(elapsedSeconds) {
                    Text(duration)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(theme.muted)
                        .accessibilityLabel("Elapsed \(duration)")
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                AIReasoningFormatter.accessibilityHeader(
                    state: state,
                    elapsedSeconds: elapsedSeconds,
                    steps: steps,
                    tokenCount: tokenCount
                )
            )
        }
        .foregroundStyle(theme.muted)
        .disclosureGroupStyle(AIElementsDisclosureStyle())
    }

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(steps) { step in
                HStack(alignment: .top, spacing: 8) {
                    AIIcon(step.status.iconName, size: stepIconSize)
                        .foregroundStyle(step.status == .active ? theme.accent : theme.muted)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.title)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary)
                        if let detail = step.detail, !detail.isEmpty {
                            Text(detail)
                                .font(.caption2)
                                .foregroundStyle(theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(step.title), \(step.status.label)")
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
    }

    private func copySummary() {
        AIPasteboard.copy(summary)
        copyTrigger += 1
        isCopied = true
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            isCopied = false
        }
    }

    // Reasoning is explanatory content, not a source of executable links/actions.
    nonisolated static func summaryInlineContent(_ markdown: String) -> AttributedString {
        var result = (try? AttributedString(markdown: markdown, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(markdown)
        for run in Array(result.runs) where run[AttributeScopes.FoundationAttributes.LinkAttribute.self] != nil {
            result[run.range][AttributeScopes.FoundationAttributes.LinkAttribute.self] = nil
        }
        return result
    }

    nonisolated static func durationLabel(_ seconds: TimeInterval?) -> String? {
        guard let seconds, seconds.isFinite, seconds >= 0 else { return nil }
        // Avoid overflow for erroneous host durations while preserving useful values.
        let total = Int(min(seconds.rounded(.down), 31_536_000))
        return total < 60 ? "\(total)s" : "\(total / 60)m \(total % 60)s"
    }
}

private struct AIReasoningSurfaceModifier: ViewModifier {
    let style: AIReasoningSurfaceStyle
    @Environment(\.aiElementsTheme) private var theme

    func body(content: Content) -> some View {
        switch style {
        case .inline:
            content
        case .glass:
            content
                .padding(12)
                .liquidGlassSurface(cornerRadius: style.cornerRadius)
                .overlay(
                    RoundedRectangle(cornerRadius: style.cornerRadius)
                        .stroke(theme.border, lineWidth: 1)
                )
        case .compact:
            content
                .padding(10)
                .background(theme.surface, in: RoundedRectangle(cornerRadius: style.cornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: style.cornerRadius)
                        .stroke(theme.border, lineWidth: 0.75)
                )
        }
    }
}

#if DEBUG
private struct AIReasoningPreviewHost: View {
    @State private var controlledExpanded = true

    private let sampleSteps: [AIReasoningStep] = [
        AIReasoningStep(id: "1", title: "Inspect meeting notes", detail: "2 relevant excerpts", status: .completed),
        AIReasoningStep(id: "2", title: "Cross-check launch dates", detail: "Comparing Q4 milestones", status: .active),
        AIReasoningStep(id: "3", title: "Draft concise answer", status: .pending)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                AIReasoning(
                    summary: "**Comparing** the launch checklist against the latest review notes.",
                    state: .streaming,
                    elapsedSeconds: 4.2,
                    initiallyExpanded: true,
                    steps: sampleSteps,
                    tokenCount: 420,
                    surfaceStyle: .glass,
                    showsCopyButton: true
                )
                AIReasoning(
                    summary: "Verified all action items are assigned and dated.",
                    state: .completed,
                    isExpanded: $controlledExpanded,
                    elapsedSeconds: 12.0,
                    tokenCount: 1_240,
                    surfaceStyle: .compact,
                    showsCopyButton: true
                )
            }
            .padding(24)
        }
        .frame(width: 520, height: 480)
    }
}

#Preview("Reasoning flagship states") {
    AIReasoningPreviewHost()
}
#endif
