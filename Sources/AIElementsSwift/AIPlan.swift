import Foundation
import SwiftUI

/// Execution state for a single plan step, supplied explicitly by the host.
public enum AIPlanStepStatus: String, CaseIterable, Sendable {
    case pending
    case running
    case completed
    case failed
    case skipped

    /// Short status label shown in the interface and read by VoiceOver.
    public var label: String {
        switch self {
        case .pending: "Pending"
        case .running: "Running"
        case .completed: "Completed"
        case .failed: "Failed"
        case .skipped: "Skipped"
        }
    }

    /// SF Symbol used for the status indicator.
    public var icon: AIIconName {
        switch self {
        case .pending: .circle
        case .running: .loaderCircle
        case .completed: .circleCheckBig
        case .failed: .circleX
        case .skipped: .arrowRight
        }
    }
}

/// One host-supplied step in an `AIPlan`.
public struct AIPlanStep: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String?
    public let status: AIPlanStepStatus

    public init(
        id: String = UUID().uuidString,
        title: String,
        detail: String? = nil,
        status: AIPlanStepStatus = .pending
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.status = status
    }
}

/// A collapsible multi-step plan card. Progress is derived only from the
/// statuses supplied by the host; the view never invents completion or timing.
public struct AIPlan: View {
    private let title: String
    private let steps: [AIPlanStep]
    @State private var isExpanded: Bool
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .headline) private var iconSize: CGFloat = 17
    @ScaledMetric(relativeTo: .subheadline) private var indicatorSize: CGFloat = 18
    @ScaledMetric(relativeTo: .caption) private var chevronSize: CGFloat = 13

    public init(
        title: String = "Plan",
        steps: [AIPlanStep],
        initiallyExpanded: Bool = true
    ) {
        self.title = title
        self.steps = steps
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    /// Number of steps the host marked as completed.
    nonisolated public static func completedCount(in steps: [AIPlanStep]) -> Int {
        steps.filter { $0.status == .completed }.count
    }

    /// Human-readable progress summary, e.g. `"3/5 complete"`.
    nonisolated public static func progressSummary(steps: [AIPlanStep]) -> String {
        "\(completedCount(in: steps))/\(steps.count) complete"
    }

    /// Fraction in `0...1` for the progress bar. Empty plans report `0`.
    nonisolated public static func completionFraction(in steps: [AIPlanStep]) -> Double {
        guard !steps.isEmpty else { return 0 }
        return Double(completedCount(in: steps)) / Double(steps.count)
    }

    nonisolated static func stepAccessibilityLabel(title: String, detail: String?) -> String {
        guard let detail, !detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return title
        }
        return "\(title), \(detail)"
    }

    private var progressSummary: String { Self.progressSummary(steps: steps) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if isExpanded {
                stepList
                    .padding(.top, 14)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                .stroke(theme.border, lineWidth: 1)
        )
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: isExpanded)
    }

    private var header: some View {
        Button {
            isExpanded.toggle()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    AIIcon(.bookOpen, size: iconSize)
                        .foregroundStyle(theme.accent)
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Spacer(minLength: 8)
                    Text(progressSummary)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(theme.muted)
                    AIIcon(.chevronDown, size: chevronSize)
                        .foregroundStyle(theme.muted)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                if !steps.isEmpty {
                    ProgressView(value: Self.completionFraction(in: steps))
                        .progressViewStyle(.linear)
                        .tint(theme.accent)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isExpanded)
        .accessibilityLabel(title)
        .accessibilityValue("\(progressSummary), \(isExpanded ? "expanded" : "collapsed")")
        .accessibilityHint("Expand or collapse plan steps")
    }

    private var stepList: some View {
        VStack(alignment: .leading, spacing: 12) {
            if steps.isEmpty {
                Text("No steps yet")
                    .font(.footnote)
                    .foregroundStyle(theme.muted)
            } else {
                ForEach(steps) { step in
                    stepRow(step)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stepRow(_ step: AIPlanStep) -> some View {
        let tint = statusTint(step.status)
        return HStack(alignment: .top, spacing: 10) {
            AIIcon(step.status.icon, size: indicatorSize)
                .foregroundStyle(tint)
                .frame(width: indicatorSize, height: indicatorSize)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(step.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                if let detail = step.detail,
                   !detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Group {
                if step.status == .running {
                    AIShimmer(step.status.label)
                } else {
                    Text(step.status.label)
                }
            }
            .font(.caption)
            .foregroundStyle(tint)
            .padding(.top, 1)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.stepAccessibilityLabel(title: step.title, detail: step.detail))
        .accessibilityValue(step.status.label)
    }

    private func statusTint(_ status: AIPlanStepStatus) -> Color {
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
#Preview("AI Plan") {
    ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            AIPlan(
                title: "Launch checklist",
                steps: [
                    .init(id: "1", title: "Finalize release notes", status: .completed),
                    .init(id: "2", title: "Verify test matrix", detail: "macOS and iOS", status: .completed),
                    .init(id: "3", title: "Publish build", status: .running),
                    .init(id: "4", title: "Update website", status: .pending),
                    .init(id: "5", title: "Legacy migration", status: .skipped)
                ],
                initiallyExpanded: true
            )
            AIPlan(
                title: "Investigate regression",
                steps: [
                    .init(id: "a", title: "Reproduce failure", status: .failed),
                    .init(id: "b", title: "Patch", status: .pending)
                ],
                initiallyExpanded: false
            )
        }
        .padding(24)
    }
    .frame(width: 560, height: 560)
}
#endif
