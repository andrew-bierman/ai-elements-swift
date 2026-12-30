import Foundation
import SwiftUI

/// Workflow steps share the explicit execution states used by plans.
public typealias AIWorkflowStepStatus = AIPlanStepStatus

/// An expandable workflow step card with an explicit status badge, optional
/// host-supplied duration, and input/output/detail disclosure. A connector line
/// sits below the card for stacking; pass `showsConnector: false` on the last
/// step. Timing and status are never inferred by the view.
public struct AIWorkflowStep: View {
    private let title: String
    private let status: AIWorkflowStepStatus
    private let summary: String?
    private let duration: TimeInterval?
    private let input: String?
    private let output: String?
    private let detail: String?
    private let showsConnector: Bool
    @State private var isExpanded: Bool
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var indicatorSize: CGFloat = 22
    @ScaledMetric(relativeTo: .caption) private var badgeIconSize: CGFloat = 11
    @ScaledMetric(relativeTo: .caption) private var chevronSize: CGFloat = 13
    @ScaledMetric(relativeTo: .body) private var connectorHeight: CGFloat = 18
    @ScaledMetric(relativeTo: .body) private var connectorWidth: CGFloat = 2

    public init(
        title: String,
        status: AIWorkflowStepStatus,
        summary: String? = nil,
        duration: TimeInterval? = nil,
        input: String? = nil,
        output: String? = nil,
        detail: String? = nil,
        initiallyExpanded: Bool = false,
        showsConnector: Bool = true
    ) {
        self.title = title
        self.status = status
        self.summary = summary
        self.duration = duration
        self.input = input
        self.output = output
        self.detail = detail
        self.showsConnector = showsConnector
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    nonisolated static func hasText(_ text: String?) -> Bool {
        guard let text else { return false }
        return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    nonisolated static func hasDisclosureContent(input: String?, output: String?, detail: String?) -> Bool {
        hasText(input) || hasText(output) || hasText(detail)
    }

    nonisolated static func headerAccessibilityLabel(
        title: String,
        summary: String?,
        status: AIWorkflowStepStatus,
        duration: TimeInterval?
    ) -> String {
        var parts = [title]
        if let summary, hasText(summary) { parts.append(summary) }
        parts.append(status.label)
        if let durationText = durationLabel(duration) {
            parts.append("Duration \(durationText)")
        }
        return parts.joined(separator: ", ")
    }

    /// Formats a host-supplied duration. Negative, non-finite, or missing
    /// durations are not displayed. Sub-second durations use milliseconds.
    nonisolated public static func durationLabel(_ seconds: TimeInterval?) -> String? {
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

    private var hasDetails: Bool {
        Self.hasDisclosureContent(input: input, output: output, detail: detail)
    }

    public var body: some View {
        VStack(spacing: 0) {
            card
            if showsConnector {
                connector
            }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if isExpanded && hasDetails {
                details
                    .padding(.top, 12)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                .stroke(theme.border, lineWidth: 1)
        )
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isExpanded)
    }

    @ViewBuilder private var header: some View {
        if hasDetails {
            Button {
                isExpanded.toggle()
            } label: {
                headerContent
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: isExpanded)
            .accessibilityLabel(Self.headerAccessibilityLabel(
                title: title, summary: summary, status: status, duration: duration
            ))
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
            .accessibilityHint("Expand or collapse step details")
        } else {
            headerContent
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Self.headerAccessibilityLabel(
                    title: title, summary: summary, status: status, duration: duration
                ))
        }
    }

    private var headerContent: some View {
        let tint = statusTint(status)
        return HStack(alignment: .center, spacing: 10) {
            ZStack {
                Circle().fill(tint.opacity(0.14))
                AIIcon(status.icon, size: badgeIconSize + 2)
                    .foregroundStyle(tint)
            }
            .frame(width: indicatorSize, height: indicatorSize)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                if let summary, Self.hasText(summary) {
                    Text(summary)
                        .font(.caption)
                        .foregroundStyle(theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 4) {
                    AIIcon(status.icon, size: badgeIconSize)
                    Text(status.label)
                }
                .font(.caption2.weight(.medium))
                .foregroundStyle(tint)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(tint.opacity(0.12), in: Capsule())

                if let durationText = Self.durationLabel(duration) {
                    HStack(spacing: 3) {
                        AIIcon(.clock, size: badgeIconSize)
                        Text(durationText)
                            .font(.caption2.monospacedDigit())
                    }
                    .foregroundStyle(theme.muted)
                }
            }
            .accessibilityHidden(true)

            if hasDetails {
                AIIcon(.chevronDown, size: chevronSize)
                    .foregroundStyle(theme.muted)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            Rectangle()
                .fill(theme.border)
                .frame(height: 1)
                .accessibilityHidden(true)
            section("Input", text: input, monospaced: true)
            section("Output", text: output, monospaced: true)
            section("Detail", text: detail, monospaced: false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func section(_ title: String, text: String?, monospaced: Bool) -> some View {
        if let text, Self.hasText(text) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.muted)
                Text(verbatim: text)
                    .font(monospaced ? .footnote.monospaced() : .footnote)
                    .aiTextSelectionEnabled()
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var connector: some View {
        RoundedRectangle(cornerRadius: connectorWidth / 2)
            .fill(theme.border)
            .frame(width: connectorWidth, height: connectorHeight)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 14 + indicatorSize / 2 - connectorWidth / 2)
            .padding(.vertical, 2)
            .accessibilityHidden(true)
    }

    private func statusTint(_ status: AIWorkflowStepStatus) -> Color {
        switch status {
        case .pending: theme.muted
        case .running: theme.accent
        case .completed: .green
        case .failed: .red
        case .skipped: theme.muted.opacity(0.7)
        }
    }
}

#if DEBUG
#Preview("AI Workflow Step") {
    ScrollView {
        VStack(spacing: 0) {
            AIWorkflowStep(
                title: "Fetch repository metadata",
                status: .completed,
                summary: "Read package manifest and branch",
                duration: 0.42,
                input: "owner: andrew-bierman\nrepo: ai-elements-swift",
                output: "branch: main\nswift: 6.2",
                initiallyExpanded: true
            )
            AIWorkflowStep(
                title: "Run test matrix",
                status: .running,
                summary: "Executing swift test on macOS 26",
                duration: 18.4
            )
            AIWorkflowStep(
                title: "Open pull request",
                status: .failed,
                summary: "Remote branch rejected",
                duration: 1.2,
                output: "error: non-fast-forward",
                initiallyExpanded: true,
                showsConnector: false
            )
        }
        .padding(24)
    }
    .frame(width: 560, height: 600)
}
#endif
