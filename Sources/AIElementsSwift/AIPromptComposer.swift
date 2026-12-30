import SwiftUI

/// Explicit submission lifecycle for `AIPromptComposer`, owned by the host.
public enum AIPromptSubmissionState: Equatable, Sendable {
    case idle
    case submitting
    case streaming
    case disabled(String? = nil)

    /// True while a request is in flight or streaming.
    public var isBusy: Bool {
        self == .submitting || self == .streaming
    }

    /// True when the host has explicitly disabled input.
    public var isDisabled: Bool {
        if case .disabled = self { return true }
        return false
    }

    /// Optional explanation supplied when disabled.
    public var disabledReason: String? {
        if case .disabled(let reason) = self { return reason }
        return nil
    }
}

/// Primary button mode derived by `AIPromptSubmissionPolicy`.
public enum AIPromptPrimaryAction: Equatable, Sendable {
    case send(enabled: Bool)
    case stop
    case submitting
}

/// Character budget snapshot for a prompt draft.
public struct AIPromptBudget: Equatable, Sendable {
    public let characterCount: Int
    public let maxCharacters: Int?
    public let isOverLimit: Bool
    public let remainingCharacters: Int?
    public let usageRatio: Double?

    public init(
        characterCount: Int,
        maxCharacters: Int?,
        isOverLimit: Bool,
        remainingCharacters: Int?,
        usageRatio: Double?
    ) {
        self.characterCount = characterCount
        self.maxCharacters = maxCharacters
        self.isOverLimit = isOverLimit
        self.remainingCharacters = remainingCharacters
        self.usageRatio = usageRatio
    }

    /// Compact counter label (`"120 / 4000"`), or `nil` when unbounded.
    public var label: String? {
        guard let maxCharacters else { return nil }
        return "\(characterCount) / \(maxCharacters)"
    }

    /// True when the draft has reached at least 85% of the character budget.
    public var isNearLimit: Bool {
        guard let usageRatio else { return false }
        return !isOverLimit && usageRatio >= 0.85
    }
}

/// A removable attachment item displayed in `AIPromptComposer`'s tray.
public struct AIPromptAttachmentItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String?
    public let icon: AIIconName

    public init(
        id: String = UUID().uuidString,
        title: String,
        subtitle: String? = nil,
        icon: AIIconName = .fileText
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
    }
}

/// Pure, unit-testable submission and draft-budget rules for `AIPromptComposer`.
public enum AIPromptSubmissionPolicy {
    /// Trims surrounding whitespace and newlines from a draft before sending.
    public static func normalizedDraft(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Computes character budget metadata for `text`.
    public static func budget(for text: String, maxCharacters: Int?) -> AIPromptBudget {
        let count = text.count
        guard let maxCharacters, maxCharacters > 0 else {
            return AIPromptBudget(
                characterCount: count,
                maxCharacters: nil,
                isOverLimit: false,
                remainingCharacters: nil,
                usageRatio: nil
            )
        }
        let remaining = maxCharacters - count
        let ratio = min(max(Double(count) / Double(maxCharacters), 0), 1)
        return AIPromptBudget(
            characterCount: count,
            maxCharacters: maxCharacters,
            isOverLimit: count > maxCharacters,
            remainingCharacters: remaining,
            usageRatio: ratio
        )
    }

    /// True when the current draft and state allow a submission.
    public static func canSubmit(
        text: String,
        attachmentCount: Int,
        state: AIPromptSubmissionState,
        maxCharacters: Int? = nil
    ) -> Bool {
        guard state == .idle else { return false }
        let budget = budget(for: text, maxCharacters: maxCharacters)
        guard !budget.isOverLimit else { return false }
        return !normalizedDraft(text).isEmpty || attachmentCount > 0
    }

    /// Resolves which primary button mode the composer should present.
    public static func primaryAction(
        text: String,
        attachmentCount: Int,
        state: AIPromptSubmissionState,
        maxCharacters: Int? = nil
    ) -> AIPromptPrimaryAction {
        switch state {
        case .streaming:
            return .stop
        case .submitting:
            return .submitting
        case .idle, .disabled:
            return .send(enabled: canSubmit(
                text: text,
                attachmentCount: attachmentCount,
                state: state,
                maxCharacters: maxCharacters
            ))
        }
    }

    /// VoiceOver label describing the current primary action button.
    public static func primaryActionAccessibilityLabel(for action: AIPromptPrimaryAction) -> String {
        switch action {
        case .send: "Send message"
        case .stop: "Stop generating"
        case .submitting: "Sending message"
        }
    }
}

/// Flagship Liquid Glass chat composer built atop `AIPromptInput`.
///
/// Includes a multiline native `TextField`, removable attachment tray,
/// character budget indicator, customizable leading/trailing toolbar slots,
/// and a smart Send/Stop submission button. The host owns networking and
/// attachment storage.
public struct AIPromptComposer<LeadingTools: View, TrailingTools: View>: View {
    @Binding private var text: String
    private let placeholder: String
    private let state: AIPromptSubmissionState
    private let attachments: [AIPromptAttachmentItem]
    private let maxCharacters: Int?
    private let surfaceStyle: AIPromptSurfaceStyle
    private let onRemoveAttachment: ((AIPromptAttachmentItem) -> Void)?
    private let onAttach: (() -> Void)?
    private let onSubmit: (String) -> Void
    private let onStop: (() -> Void)?
    private let leadingTools: LeadingTools
    private let trailingTools: TrailingTools

    @FocusState private var isEditorFocused: Bool
    @State private var submitTrigger = 0
    @State private var stopTrigger = 0
    @State private var attachTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var actionIconSize: CGFloat = 14

    public init(
        text: Binding<String>,
        placeholder: String = "Ask anything…",
        state: AIPromptSubmissionState = .idle,
        attachments: [AIPromptAttachmentItem] = [],
        maxCharacters: Int? = nil,
        surfaceStyle: AIPromptSurfaceStyle = .floating,
        onRemoveAttachment: ((AIPromptAttachmentItem) -> Void)? = nil,
        onAttach: (() -> Void)? = nil,
        onSubmit: @escaping (String) -> Void,
        onStop: (() -> Void)? = nil,
        @ViewBuilder leadingTools: () -> LeadingTools,
        @ViewBuilder trailingTools: () -> TrailingTools
    ) {
        self._text = text
        self.placeholder = placeholder
        self.state = state
        self.attachments = attachments
        self.maxCharacters = maxCharacters
        self.surfaceStyle = surfaceStyle
        self.onRemoveAttachment = onRemoveAttachment
        self.onAttach = onAttach
        self.onSubmit = onSubmit
        self.onStop = onStop
        self.leadingTools = leadingTools()
        self.trailingTools = trailingTools()
    }

    private var budget: AIPromptBudget {
        AIPromptSubmissionPolicy.budget(for: text, maxCharacters: maxCharacters)
    }

    private var primaryAction: AIPromptPrimaryAction {
        AIPromptSubmissionPolicy.primaryAction(
            text: text,
            attachmentCount: attachments.count,
            state: state,
            maxCharacters: maxCharacters
        )
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let reason = state.disabledReason, !reason.isEmpty {
                HStack(spacing: 6) {
                    AIIcon(.circleAlert, size: 12)
                        .foregroundStyle(.orange)
                    Text(reason)
                        .font(.caption)
                        .foregroundStyle(theme.muted)
                }
                .padding(.horizontal, 6)
                .accessibilityElement(children: .combine)
            }

            AIPromptInput(
                isFocused: isEditorFocused,
                isDisabled: state.isDisabled,
                surfaceStyle: surfaceStyle
            ) {
                attachmentTray
            } editor: {
                TextField(placeholder, text: $text, axis: .vertical)
                    .aiPlainTextFieldStyle()
                    .lineLimit(1...8)
                    .focused($isEditorFocused)
                    .disabled(state.isDisabled)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 4)
                    .onSubmit {
                        submitIfAllowed()
                    }
                    .accessibilityLabel(placeholder)
            } footer: {
                footerBar
            }
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.18) : nil, value: attachments.count)
        .sensoryFeedback(.success, trigger: submitTrigger)
        .sensoryFeedback(.warning, trigger: stopTrigger)
        .sensoryFeedback(.selection, trigger: attachTrigger)
    }

    @ViewBuilder private var attachmentTray: some View {
        if !attachments.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(attachments) { item in
                        AIAttachment(title: item.title) {
                            onRemoveAttachment?(item)
                        }
                    }
                }
                .padding(.bottom, 2)
            }
        }
    }

    private var footerBar: some View {
        AILiquidGlassContainer(spacing: 6) {
            HStack(spacing: 8) {
                if let onAttach {
                    Button {
                        attachTrigger += 1
                        onAttach()
                    } label: {
                        AIIcon(.paperclip, size: actionIconSize)
                            .foregroundStyle(theme.muted)
                            .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isDisabled)
                    .accessibilityLabel("Attach file")
                    .accessibilityHint("Add context or attachments to your message")
                }

                leadingTools

                Spacer(minLength: 8)

                if let counter = budget.label {
                    Text(counter)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(budget.isOverLimit ? .red : (budget.isNearLimit ? .orange : theme.muted))
                        .accessibilityLabel("\(budget.characterCount) of \(budget.maxCharacters ?? 0) characters")
                }

                trailingTools

                primaryButton
            }
        }
    }

    @ViewBuilder private var primaryButton: some View {
        switch primaryAction {
        case .send(let enabled):
            Button(action: submitIfAllowed) {
                AIIcon(.arrowUp, size: actionIconSize)
                    .foregroundStyle(enabled ? .white : theme.muted)
                    .frame(width: 32, height: 32)
                    .background(enabled ? theme.accent : theme.surface, in: Circle())
                    .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!enabled)
            .accessibilityLabel(AIPromptSubmissionPolicy.primaryActionAccessibilityLabel(for: primaryAction))
            .accessibilityHint(enabled ? "Sends your message" : "Enter a message or add an attachment to send")

        case .stop:
            Button {
                stopTrigger += 1
                onStop?()
            } label: {
                AIIcon(.square, size: 12)
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.red, in: Circle())
                    .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(AIPromptSubmissionPolicy.primaryActionAccessibilityLabel(for: primaryAction))
            .accessibilityHint("Stops the active response")

        case .submitting:
            ProgressView()
                .aiSmallControlSize()
                .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                .accessibilityLabel(AIPromptSubmissionPolicy.primaryActionAccessibilityLabel(for: primaryAction))
        }
    }

    private func submitIfAllowed() {
        guard AIPromptSubmissionPolicy.canSubmit(
            text: text,
            attachmentCount: attachments.count,
            state: state,
            maxCharacters: maxCharacters
        ) else { return }
        let normalized = AIPromptSubmissionPolicy.normalizedDraft(text)
        submitTrigger += 1
        onSubmit(normalized)
    }
}

public extension AIPromptComposer where LeadingTools == EmptyView, TrailingTools == EmptyView {
    /// Convenience initializer without custom toolbar slots.
    init(
        text: Binding<String>,
        placeholder: String = "Ask anything…",
        state: AIPromptSubmissionState = .idle,
        attachments: [AIPromptAttachmentItem] = [],
        maxCharacters: Int? = nil,
        surfaceStyle: AIPromptSurfaceStyle = .floating,
        onRemoveAttachment: ((AIPromptAttachmentItem) -> Void)? = nil,
        onAttach: (() -> Void)? = nil,
        onSubmit: @escaping (String) -> Void,
        onStop: (() -> Void)? = nil
    ) {
        self.init(
            text: text,
            placeholder: placeholder,
            state: state,
            attachments: attachments,
            maxCharacters: maxCharacters,
            surfaceStyle: surfaceStyle,
            onRemoveAttachment: onRemoveAttachment,
            onAttach: onAttach,
            onSubmit: onSubmit,
            onStop: onStop,
            leadingTools: { EmptyView() },
            trailingTools: { EmptyView() }
        )
    }
}

#if DEBUG
private struct AIPromptComposerPreviewHost: View {
    @State private var draft = "Summarize the SwiftUI Liquid Glass changes in this PR."
    @State private var attachments = [
        AIPromptAttachmentItem(id: "1", title: "AILiquidGlass.swift"),
        AIPromptAttachmentItem(id: "2", title: "Package.swift")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AIPromptComposer(
                text: $draft,
                attachments: attachments,
                maxCharacters: 500,
                onRemoveAttachment: { item in
                    attachments.removeAll { $0.id == item.id }
                },
                onAttach: {},
                onSubmit: { _ in draft = "" }
            )
            AIPromptComposer(
                text: .constant(""),
                state: .streaming,
                onSubmit: { _ in },
                onStop: {}
            )
            AIPromptComposer(
                text: .constant(""),
                state: .disabled("Sign in to start a conversation."),
                onSubmit: { _ in }
            )
        }
        .padding(24)
        .frame(width: 560, height: 420)
    }
}

#Preview("Prompt composer states") {
    AIPromptComposerPreviewHost()
}
#endif
