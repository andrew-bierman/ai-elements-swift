import Foundation
import SwiftUI

/// How many options the user may pick in an `AIQuestion`.
public enum AIQuestionSelectionMode: String, Equatable, Sendable, CaseIterable {
    case single
    case multiple

    /// Short human-readable description of the selection mode.
    public var label: String {
        switch self {
        case .single: "Choose one"
        case .multiple: "Choose one or more"
        }
    }

    /// Whether more than one option can be selected at a time.
    public var allowsMultiple: Bool { self == .multiple }
}

/// A single host-supplied choice in an `AIQuestion`.
public struct AIQuestionOption: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String?

    public init(id: String? = nil, title: String, detail: String? = nil) {
        self.id = id ?? title
        self.title = title
        self.detail = detail
    }
}

/// Lifecycle state of an `AIQuestion` card.
public enum AIQuestionStatus: String, Equatable, Sendable, CaseIterable {
    case pending
    case submitted
    case skipped

    /// Short status label shown in the badge and read by VoiceOver.
    public var label: String {
        switch self {
        case .pending: "Awaiting answer"
        case .submitted: "Answered"
        case .skipped: "Skipped"
        }
    }

    /// SF Symbol representing this status.
    public var iconName: AIIconName {
        switch self {
        case .pending: .clock
        case .submitted: .circleCheckBig
        case .skipped: .arrowRight
        }
    }

    /// Terminal states no longer accept edits or submissions.
    public var isTerminal: Bool { self != .pending }
}

/// The payload emitted when the user submits or skips an `AIQuestion`.
public struct AIQuestionResponse: Equatable, Sendable {
    public let selectedOptionIDs: [String]
    public let freeformText: String
    public let isSkipped: Bool

    public init(
        selectedOptionIDs: [String] = [],
        freeformText: String = "",
        isSkipped: Bool = false
    ) {
        self.selectedOptionIDs = selectedOptionIDs
        self.freeformText = freeformText
        self.isSkipped = isSkipped
    }

    /// Whether the response contains at least one selected option or non-empty text.
    public var hasAnswer: Bool {
        !selectedOptionIDs.isEmpty
            || !freeformText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// Pure, unit-testable selection and validation rules for `AIQuestion`.
public struct AIQuestionSelectionPolicy: Equatable, Sendable {
    public let mode: AIQuestionSelectionMode
    public let allowsFreeform: Bool
    public let allowsSkip: Bool
    public let minSelections: Int
    public let maxSelections: Int?

    public init(
        mode: AIQuestionSelectionMode = .single,
        allowsFreeform: Bool = false,
        allowsSkip: Bool = true,
        minSelections: Int = 1,
        maxSelections: Int? = nil
    ) {
        self.mode = mode
        self.allowsFreeform = allowsFreeform
        self.allowsSkip = allowsSkip
        self.minSelections = max(0, minSelections)
        if let maxSelections {
            self.maxSelections = max(self.minSelections, maxSelections)
        } else {
            self.maxSelections = nil
        }
    }

    /// Computes the next set of selected option IDs after tapping `optionID`.
    public func toggling(_ optionID: String, in selectedIDs: Set<String>) -> Set<String> {
        switch mode {
        case .single:
            if selectedIDs.contains(optionID) {
                return minSelections == 0 ? [] : selectedIDs
            }
            return [optionID]
        case .multiple:
            var next = selectedIDs
            if next.contains(optionID) {
                next.remove(optionID)
                return next
            }
            if let maxSelections, next.count >= maxSelections {
                return selectedIDs
            }
            next.insert(optionID)
            return next
        }
    }

    /// Returns selected option IDs in the host's display order.
    public func orderedSelection(
        from selectedIDs: Set<String>,
        options: [AIQuestionOption]
    ) -> [String] {
        options.map(\.id).filter { selectedIDs.contains($0) }
    }

    /// Whether the current selection and freeform input satisfy this policy.
    public func canSubmit(selectedIDs: Set<String>, freeformText: String) -> Bool {
        if let maxSelections, selectedIDs.count > maxSelections {
            return false
        }
        let trimmed = freeformText.trimmingCharacters(in: .whitespacesAndNewlines)
        if allowsFreeform && !trimmed.isEmpty {
            return true
        }
        return selectedIDs.count >= minSelections
    }

    /// Human-readable reason submission is blocked, or `nil` when valid.
    public func validationMessage(selectedIDs: Set<String>, freeformText: String) -> String? {
        guard !canSubmit(selectedIDs: selectedIDs, freeformText: freeformText) else {
            return nil
        }
        if let maxSelections, selectedIDs.count > maxSelections {
            return "Select at most \(maxSelections) option\(maxSelections == 1 ? "" : "s")"
        }
        if allowsFreeform && minSelections <= 1 {
            return "Select an option or enter a response"
        }
        return "Select at least \(minSelections) option\(minSelections == 1 ? "" : "s")"
    }

    /// Builds a concise summary of the user's answer for terminal states and VoiceOver.
    public func responseSummary(
        selectedIDs: Set<String>,
        options: [AIQuestionOption],
        freeformText: String,
        status: AIQuestionStatus
    ) -> String {
        if status == .skipped {
            return "Skipped"
        }
        let selectedTitles = options
            .filter { selectedIDs.contains($0.id) }
            .map(\.title)
        let trimmed = freeformText.trimmingCharacters(in: .whitespacesAndNewlines)
        var parts = selectedTitles
        if !trimmed.isEmpty {
            parts.append(trimmed)
        }
        return parts.isEmpty ? status.label : parts.joined(separator: ", ")
    }
}

/// A structured host-supplied clarification card supporting single-select,
/// multi-select, optional freeform text, and submit/skip actions.
public struct AIQuestion: View {
    private let title: String
    private let prompt: String?
    private let options: [AIQuestionOption]
    private let policy: AIQuestionSelectionPolicy
    private let freeformPlaceholder: String
    private let onSubmit: (AIQuestionResponse) -> Void
    private let onSkip: () -> Void
    private let onStatusChange: (AIQuestionStatus) -> Void

    @State private var status: AIQuestionStatus
    @State private var selectedIDs: Set<String>
    @State private var freeformText: String
    @State private var selectionFeedbackCount: Int = 0
    @State private var submitFeedbackCount: Int = 0
    @State private var skipFeedbackCount: Int = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 16
    @ScaledMetric(relativeTo: .body) private var contentPadding: CGFloat = 14
    @ScaledMetric(relativeTo: .body) private var spacing: CGFloat = 12

    public init(
        title: String,
        prompt: String? = nil,
        options: [AIQuestionOption] = [],
        policy: AIQuestionSelectionPolicy = AIQuestionSelectionPolicy(),
        freeformPlaceholder: String = "Add a custom response...",
        initialStatus: AIQuestionStatus = .pending,
        initialSelectedIDs: Set<String> = [],
        initialFreeformText: String = "",
        onSubmit: @escaping (AIQuestionResponse) -> Void = { _ in },
        onSkip: @escaping () -> Void = {},
        onStatusChange: @escaping (AIQuestionStatus) -> Void = { _ in }
    ) {
        self.title = title
        self.prompt = prompt
        self.options = options
        self.policy = policy
        self.freeformPlaceholder = freeformPlaceholder
        self.onSubmit = onSubmit
        self.onSkip = onSkip
        self.onStatusChange = onStatusChange
        _status = State(initialValue: initialStatus)
        _selectedIDs = State(initialValue: initialSelectedIDs)
        _freeformText = State(initialValue: initialFreeformText)
    }

    private var canSubmit: Bool {
        !status.isTerminal && policy.canSubmit(selectedIDs: selectedIDs, freeformText: freeformText)
    }

    private var summaryText: String {
        policy.responseSummary(
            selectedIDs: selectedIDs,
            options: options,
            freeformText: freeformText,
            status: status
        )
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            header
            if let prompt, !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(prompt)
                    .font(.subheadline)
                    .foregroundStyle(theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !options.isEmpty && !status.isTerminal {
                optionList
            }
            if policy.allowsFreeform && !status.isTerminal {
                freeformField
            }
            if status.isTerminal {
                terminalSummary
            } else {
                actionRow
            }
        }
        .padding(contentPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                .stroke(theme.border, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Clarification question: \(title)")
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
            value: status
        )
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.15) : nil,
            value: selectedIDs
        )
    }

    // MARK: - Sections

    private var header: some View {
        HStack(alignment: .top, spacing: 8) {
            AIIcon(.squarePen, size: iconSize)
                .foregroundStyle(theme.accent)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(status.isTerminal ? status.label : policy.mode.label)
                    .font(.caption)
                    .foregroundStyle(theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            statusBadge
        }
    }

    private var statusBadge: some View {
        HStack(spacing: 4) {
            AIIcon(status.iconName, size: 12)
            Text(status.label)
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(theme.surface, in: Capsule())
        .foregroundStyle(statusTint)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Status: \(status.label)")
    }

    private var optionList: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(options) { option in
                optionRow(option)
            }
        }
    }

    private func optionRow(_ option: AIQuestionOption) -> some View {
        let isSelected = selectedIDs.contains(option.id)
        let indicator: AIIconName = if isSelected {
            .circleCheckBig
        } else {
            policy.mode.allowsMultiple ? .square : .circle
        }

        return Button {
            toggleOption(option.id)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                AIIcon(indicator, size: iconSize)
                    .foregroundStyle(isSelected ? theme.accent : theme.muted)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let detail = option.detail,
                       !detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minHeight: AIHIG.hitTargetSize(for: 0))
            .background(
                isSelected ? theme.accent.opacity(0.10) : theme.surface,
                in: RoundedRectangle(cornerRadius: 10)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? theme.accent.opacity(0.5) : theme.border, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: selectionFeedbackCount)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(optionAccessibilityLabel(option))
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityHint("Toggles \(option.title)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var freeformField: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Additional input")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.muted)
            TextField(freeformPlaceholder, text: $freeformText, axis: .vertical)
                .aiPlainTextFieldStyle()
                .font(.subheadline)
                .padding(10)
                .frame(minHeight: AIHIG.hitTargetSize(for: 0))
                .background(theme.surface, in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(theme.border, lineWidth: 1)
                )
                .accessibilityLabel("Additional input")
                .accessibilityHint("Optional freeform response")
        }
    }

    private var terminalSummary: some View {
        HStack(spacing: 8) {
            AIIcon(status.iconName, size: 14)
                .foregroundStyle(statusTint)
            Text(summaryText)
                .font(.subheadline)
                .foregroundStyle(status == .skipped ? theme.muted : .primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(status.label): \(summaryText)")
    }

    private var actionRow: some View {
        HStack(spacing: 8) {
            Button(action: submit) {
                HStack(spacing: 6) {
                    AIIcon(.arrowUp, size: 13)
                    Text("Submit")
                        .font(.footnote.weight(.medium))
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: AIHIG.hitTargetSize(for: 0))
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canSubmit)
            .sensoryFeedback(.success, trigger: submitFeedbackCount)
            .accessibilityLabel("Submit answer")
            .accessibilityHint(
                policy.validationMessage(selectedIDs: selectedIDs, freeformText: freeformText)
                    ?? "Sends your answer"
            )

            if policy.allowsSkip {
                Button(action: skip) {
                    HStack(spacing: 6) {
                        AIIcon(.arrowRight, size: 13)
                        Text("Skip")
                            .font(.footnote.weight(.medium))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: AIHIG.hitTargetSize(for: 0))
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.muted)
                .sensoryFeedback(.selection, trigger: skipFeedbackCount)
                .accessibilityLabel("Skip question")
                .accessibilityHint("Continues without answering")
            }
        }
    }

    // MARK: - Actions

    private func toggleOption(_ id: String) {
        guard !status.isTerminal else { return }
        let next = policy.toggling(id, in: selectedIDs)
        guard next != selectedIDs else { return }
        selectedIDs = next
        selectionFeedbackCount += 1
    }

    private func submit() {
        guard canSubmit else { return }
        let ordered = policy.orderedSelection(from: selectedIDs, options: options)
        let response = AIQuestionResponse(
            selectedOptionIDs: ordered,
            freeformText: freeformText.trimmingCharacters(in: .whitespacesAndNewlines),
            isSkipped: false
        )
        status = .submitted
        submitFeedbackCount += 1
        onSubmit(response)
        onStatusChange(.submitted)
    }

    private func skip() {
        guard !status.isTerminal && policy.allowsSkip else { return }
        status = .skipped
        skipFeedbackCount += 1
        onSkip()
        onStatusChange(.skipped)
    }

    // MARK: - Helpers

    private var statusTint: Color {
        switch status {
        case .pending: theme.muted
        case .submitted: .green
        case .skipped: theme.muted
        }
    }

    private func optionAccessibilityLabel(_ option: AIQuestionOption) -> String {
        guard let detail = option.detail,
              !detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return option.title
        }
        return "\(option.title), \(detail)"
    }
}

#if DEBUG
#Preview("AI Question") {
    ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            AIQuestion(
                title: "Which target should I deploy to?",
                prompt: "Staging runs smoke tests before promoting to production.",
                options: [
                    AIQuestionOption(id: "staging", title: "Staging", detail: "Deploy and run automated checks"),
                    AIQuestionOption(id: "prod", title: "Production", detail: "Promote directly to live traffic")
                ],
                policy: AIQuestionSelectionPolicy(mode: .single, allowsFreeform: false, allowsSkip: true)
            )
            AIQuestion(
                title: "Which platforms should be included?",
                options: [
                    AIQuestionOption(id: "ios", title: "iOS 17+"),
                    AIQuestionOption(id: "macos", title: "macOS 14.2+"),
                    AIQuestionOption(id: "visionos", title: "visionOS")
                ],
                policy: AIQuestionSelectionPolicy(
                    mode: .multiple,
                    allowsFreeform: true,
                    allowsSkip: true,
                    minSelections: 1,
                    maxSelections: 2
                ),
                initialSelectedIDs: ["ios"]
            )
            AIQuestion(
                title: "Database migration strategy",
                options: [
                    AIQuestionOption(id: "expand", title: "Expand & contract")
                ],
                initialStatus: .submitted,
                initialSelectedIDs: ["expand"]
            )
            AIQuestion(
                title: "Optional release notes",
                initialStatus: .skipped
            )
        }
        .padding(24)
    }
    .frame(width: 540, height: 780)
}
#endif
