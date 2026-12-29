import SwiftUI

/// Visual presentation style for `AIReasoning`.
public enum AIReasoningSurfaceStyle: String, Equatable, Sendable, CaseIterable {
    /// Clean inline disclosure matching the original compact reasoning header.
    case inline
    /// Elevated Liquid Glass card surface suited for rich multi-step reasoning traces.
    case glass
    /// Subtle bordered surface for dense sidebars or inspector panes.
    case compact

    /// Corner radius applied when the reasoning view draws a surface container.
    public var cornerRadius: CGFloat {
        switch self {
        case .inline: 0
        case .glass: 14
        case .compact: 10
        }
    }
}

/// Execution state for a single host-supplied reasoning step.
public enum AIReasoningStepStatus: String, Equatable, Sendable, CaseIterable {
    case pending
    case active
    case completed

    public var label: String {
        switch self {
        case .pending: "Pending"
        case .active: "In progress"
        case .completed: "Completed"
        }
    }

    public var iconName: AIIconName {
        switch self {
        case .pending: .circle
        case .active: .loaderCircle
        case .completed: .circleCheckBig
        }
    }
}

/// A structured provider-visible checkpoint rendered inside `AIReasoning`.
///
/// The host supplies all visible steps; the view never infers or extracts
/// hidden chain-of-thought content.
public struct AIReasoningStep: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String?
    public let status: AIReasoningStepStatus

    public init(
        id: String = UUID().uuidString,
        title: String,
        detail: String? = nil,
        status: AIReasoningStepStatus = .completed
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.status = status
    }
}

/// Pure, unit-testable expansion policy for uncontrolled `AIReasoning` views.
///
/// Manual user toggles always win over automatic streaming/completion behavior.
public enum AIReasoningExpansionPolicy {
    public static func resolvedExpansion(
        isExpanded: Bool,
        userToggledManually: Bool,
        previousState: AIReasoningState,
        nextState: AIReasoningState,
        autoExpandWhileStreaming: Bool,
        autoCollapseOnComplete: Bool
    ) -> Bool {
        guard !userToggledManually else { return isExpanded }
        guard previousState != nextState else { return isExpanded }
        if nextState == .streaming && autoExpandWhileStreaming {
            return true
        }
        if nextState == .completed && autoCollapseOnComplete {
            return false
        }
        return isExpanded
    }
}

/// Pure formatting helpers for `AIReasoning` headers, badges, and VoiceOver.
public enum AIReasoningFormatter {
    /// Summarizes host-supplied reasoning steps, or returns `nil` when empty.
    public static func stepSummary(steps: [AIReasoningStep]) -> String? {
        guard !steps.isEmpty else { return nil }
        let completed = steps.filter { $0.status == .completed }.count
        if completed == steps.count {
            return steps.count == 1 ? "1 step" : "\(steps.count) steps"
        }
        return "\(completed) of \(steps.count) steps"
    }

    /// Formats a non-negative reasoning token count without locale variance.
    public static func tokenSummary(_ tokenCount: Int?) -> String? {
        guard let tokenCount, tokenCount >= 0 else { return nil }
        if tokenCount == 1 { return "1 token" }
        if tokenCount < 1_000 { return "\(tokenCount) tokens" }
        let tenths = (tokenCount + 50) / 100
        let whole = tenths / 10
        let frac = tenths % 10
        return frac == 0 ? "\(whole)K tokens" : "\(whole).\(frac)K tokens"
    }

    /// Builds a concise VoiceOver summary combining state, steps, tokens, and duration.
    public static func accessibilityHeader(
        state: AIReasoningState,
        elapsedSeconds: TimeInterval?,
        steps: [AIReasoningStep] = [],
        tokenCount: Int? = nil
    ) -> String {
        var parts = [state.label]
        if let stepText = stepSummary(steps: steps) {
            parts.append(stepText)
        }
        if let tokenText = tokenSummary(tokenCount) {
            parts.append(tokenText)
        }
        if let duration = AIReasoning.durationLabel(elapsedSeconds) {
            parts.append("Elapsed \(duration)")
        }
        return parts.joined(separator: ", ")
    }
}
