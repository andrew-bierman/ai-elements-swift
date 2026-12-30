import SwiftUI

/// The rating a user gave a response.
public enum AIFeedbackValue: String, Equatable, Sendable, CaseIterable {
    case up
    case down

    public var label: String {
        switch self {
        case .up: "Good response"
        case .down: "Bad response"
        }
    }

    public var systemImage: String {
        switch self {
        case .up: "hand.thumbsup"
        case .down: "hand.thumbsdown"
        }
    }

    public var selectedSystemImage: String { systemImage + ".fill" }
}

/// A tag the user can attach to a rating to explain it.
public struct AIFeedbackReason: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String

    public init(id: String, label: String) {
        self.id = id
        self.label = label
    }

    /// Suggested reasons for a positive rating.
    public static let positive: [AIFeedbackReason] = [
        .init(id: "accurate", label: "Accurate"),
        .init(id: "helpful", label: "Helpful"),
        .init(id: "clear", label: "Clear"),
        .init(id: "creative", label: "Creative")
    ]

    /// Suggested reasons for a negative rating.
    public static let negative: [AIFeedbackReason] = [
        .init(id: "inaccurate", label: "Inaccurate"),
        .init(id: "unhelpful", label: "Not helpful"),
        .init(id: "unclear", label: "Unclear"),
        .init(id: "unsafe", label: "Unsafe"),
        .init(id: "incomplete", label: "Incomplete")
    ]
}

/// What the host receives whenever the feedback changes.
public struct AIFeedbackSubmission: Equatable, Sendable {
    /// The rating, or `nil` when the user cleared it.
    public let value: AIFeedbackValue?
    /// The selected reason ids, in the order the reasons were offered.
    public let reasonIDs: [String]

    public init(value: AIFeedbackValue?, reasonIDs: [String] = []) {
        self.value = value
        self.reasonIDs = reasonIDs
    }
}

/// Pure selection logic for `AIFeedbackControl`.
public struct AIFeedbackSelection: Equatable, Sendable {
    public private(set) var value: AIFeedbackValue?
    public private(set) var reasonIDs: Set<String>

    public init(value: AIFeedbackValue? = nil, reasonIDs: Set<String> = []) {
        self.value = value
        self.reasonIDs = value == nil ? [] : reasonIDs
    }

    /// Selects `newValue`. Tapping the active rating clears it; switching
    /// rating discards reasons, since they belong to the previous rating.
    public mutating func select(_ newValue: AIFeedbackValue) {
        if value == newValue {
            value = nil
        } else {
            value = newValue
        }
        reasonIDs = []
    }

    /// Toggles a reason. Ignored while no rating is selected.
    public mutating func toggle(reason id: String) {
        guard value != nil else { return }
        if reasonIDs.contains(id) {
            reasonIDs.remove(id)
        } else {
            reasonIDs.insert(id)
        }
    }

    /// The reasons offered for the current rating.
    public func availableReasons(
        positive: [AIFeedbackReason] = AIFeedbackReason.positive,
        negative: [AIFeedbackReason] = AIFeedbackReason.negative
    ) -> [AIFeedbackReason] {
        switch value {
        case .up: positive
        case .down: negative
        case nil: []
        }
    }

    /// Builds the submission, ordering reason ids as offered.
    public func submission(offered: [AIFeedbackReason]) -> AIFeedbackSubmission {
        AIFeedbackSubmission(
            value: value,
            reasonIDs: offered.map(\.id).filter { reasonIDs.contains($0) }
        )
    }
}

/// Thumbs up / down with optional reason chips and haptic feedback.
///
/// The view owns the transient selection and reports every change through
/// `onChange`; persisting the feedback is the host's job.
public struct AIFeedbackControl: View {
    private let positiveReasons: [AIFeedbackReason]
    private let negativeReasons: [AIFeedbackReason]
    private let onChange: (AIFeedbackSubmission) -> Void

    @State private var selection: AIFeedbackSelection
    @State private var ratingCount = 0
    @State private var reasonCount = 0
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        initialValue: AIFeedbackValue? = nil,
        positiveReasons: [AIFeedbackReason] = AIFeedbackReason.positive,
        negativeReasons: [AIFeedbackReason] = AIFeedbackReason.negative,
        onChange: @escaping (AIFeedbackSubmission) -> Void = { _ in }
    ) {
        self.positiveReasons = positiveReasons
        self.negativeReasons = negativeReasons
        self.onChange = onChange
        _selection = State(initialValue: AIFeedbackSelection(value: initialValue))
    }

    private var reasons: [AIFeedbackReason] {
        selection.availableReasons(positive: positiveReasons, negative: negativeReasons)
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 2) {
                    ratingButton(.up)
                    ratingButton(.down)
                }
                .padding(.horizontal, 4)
                .liquidGlassSurface(style: .interactive, cornerRadius: 999)
                .overlay(Capsule().stroke(theme.border, lineWidth: 0.75))

                if !reasons.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(reasons) { reason in chip(reason) }
                        }
                    }
                }
            }
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Response feedback")
    }

    private func ratingButton(_ value: AIFeedbackValue) -> some View {
        let isSelected = selection.value == value
        let haptic: SensoryFeedback = value == .up ? .success : .warning
        return Button {
            selection.select(value)
            ratingCount += 1
            report()
        } label: {
            Image(systemName: isSelected ? value.selectedSystemImage : value.systemImage)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isSelected ? theme.accent : theme.muted)
                .frame(
                    minWidth: theme.minimumInteractiveSize,
                    minHeight: theme.minimumInteractiveSize
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(haptic, trigger: ratingCount) { _, _ in
            selection.value == value
        }
        .accessibilityLabel(value.label)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func chip(_ reason: AIFeedbackReason) -> some View {
        let isSelected = selection.reasonIDs.contains(reason.id)
        return Button {
            selection.toggle(reason: reason.id)
            reasonCount += 1
            report()
        } label: {
            Text(reason.label)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 12)
                .frame(minHeight: theme.minimumInteractiveSize)
                .foregroundStyle(isSelected ? theme.accent : theme.muted)
                .liquidGlassSurface(style: .interactive, cornerRadius: 999)
                .overlay(
                    Capsule()
                        .fill(isSelected ? theme.accent.opacity(0.14) : Color.clear)
                )
                .overlay(Capsule().stroke(isSelected ? theme.accent : theme.border, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: reasonCount)
        .accessibilityLabel(reason.label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func report() {
        onChange(selection.submission(offered: reasons))
    }
}

#if DEBUG
#Preview("Feedback control") {
    VStack(alignment: .leading, spacing: 20) {
        AIFeedbackControl()
        AIFeedbackControl(initialValue: .down)
    }
    .padding(24)
    .frame(width: 420)
}
#endif
