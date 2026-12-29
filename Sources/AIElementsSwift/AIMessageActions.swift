import SwiftUI

/// Explicit user feedback attached to an assistant message.
public enum AIMessageFeedback: String, Equatable, Sendable, CaseIterable {
    case none
    case positive
    case negative

    /// Toggles `target`: selecting the active state clears feedback back to `.none`.
    public func toggling(_ target: Self) -> Self {
        self == target ? .none : target
    }

    public var accessibilityLabel: String {
        switch self {
        case .none: "No feedback"
        case .positive: "Helpful"
        case .negative: "Not helpful"
        }
    }
}

/// Optional display metadata rendered in a message header.
///
/// Hosts supply author/model names and timestamps; the component never invents
/// attribution or clocks.
public struct AIMessageMetadata: Equatable, Sendable {
    public let author: String?
    public let modelName: String?
    public let timestamp: Date?
    public let badge: String?
    public let isEdited: Bool

    public init(
        author: String? = nil,
        modelName: String? = nil,
        timestamp: Date? = nil,
        badge: String? = nil,
        isEdited: Bool = false
    ) {
        self.author = author
        self.modelName = modelName
        self.timestamp = timestamp
        self.badge = badge
        self.isEdited = isEdited
    }

    /// True when no displayable metadata fields are present.
    public var isEmpty: Bool {
        let hasAuthor = author.map { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? false
        let hasModel = modelName.map { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? false
        let hasBadge = badge.map { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? false
        return !hasAuthor && !hasModel && !hasBadge && timestamp == nil && !isEdited
    }

    /// Deterministic relative timestamp label relative to `now`.
    public static func formattedTimestamp(_ date: Date, relativeTo now: Date = Date()) -> String {
        let delta = now.timeIntervalSince(date)
        if delta >= 0 && delta < 60 {
            return "Just now"
        }
        if delta >= 60 && delta < 3_600 {
            return "\(Int(delta / 60))m ago"
        }
        if delta >= 3_600 && delta < 86_400 {
            return "\(Int(delta / 3_600))h ago"
        }
        return date.formatted(date: .abbreviated, time: .shortened)
    }
}

/// A host-defined custom action button displayed in `AIMessageActionBar`.
public struct AIMessageAction: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let icon: AIIconName
    public let isProminent: Bool
    public let isDisabled: Bool

    public init(
        id: String? = nil,
        title: String,
        icon: AIIconName,
        isProminent: Bool = false,
        isDisabled: Bool = false
    ) {
        self.id = id ?? title
        self.title = title
        self.icon = icon
        self.isProminent = isProminent
        self.isDisabled = isDisabled
    }
}

/// Liquid Glass action pill for message-level affordances (copy, regenerate,
/// edit, feedback, and custom actions).
public struct AIMessageActionBar: View {
    private let copyText: String?
    private let onCopy: (() -> Void)?
    private let onRegenerate: (() -> Void)?
    private let onEdit: (() -> Void)?
    private let feedback: Binding<AIMessageFeedback>?
    private let customActions: [AIMessageAction]
    private let onCustomAction: ((AIMessageAction) -> Void)?

    @State private var isCopied = false
    @State private var copyTrigger = 0
    @State private var selectionTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 13
    @ScaledMetric(relativeTo: .body) private var barCornerRadius: CGFloat = 22

    public init(
        copyText: String? = nil,
        onCopy: (() -> Void)? = nil,
        onRegenerate: (() -> Void)? = nil,
        onEdit: (() -> Void)? = nil,
        feedback: Binding<AIMessageFeedback>? = nil,
        customActions: [AIMessageAction] = [],
        onCustomAction: ((AIMessageAction) -> Void)? = nil
    ) {
        self.copyText = copyText
        self.onCopy = onCopy
        self.onRegenerate = onRegenerate
        self.onEdit = onEdit
        self.feedback = feedback
        self.customActions = customActions
        self.onCustomAction = onCustomAction
    }

    private var hasAnyAction: Bool {
        copyText != nil || onCopy != nil || onRegenerate != nil || onEdit != nil || feedback != nil || !customActions.isEmpty
    }

    public var body: some View {
        if hasAnyAction {
            AILiquidGlassContainer(spacing: 4) {
                HStack(spacing: 2) {
                    if copyText != nil || onCopy != nil {
                        copyButton
                    }
                    if let onRegenerate {
                        actionButton(
                            icon: .rotateCcw,
                            label: "Regenerate response",
                            hint: "Generate a new response"
                        ) {
                            selectionTrigger += 1
                            onRegenerate()
                        }
                    }
                    if let onEdit {
                        actionButton(
                            icon: .squarePen,
                            label: "Edit message",
                            hint: "Edit this message"
                        ) {
                            selectionTrigger += 1
                            onEdit()
                        }
                    }
                    if let feedback {
                        feedbackButton(target: .positive, binding: feedback)
                        feedbackButton(target: .negative, binding: feedback)
                    }
                    ForEach(customActions) { action in
                        actionButton(
                            icon: action.icon,
                            label: action.title,
                            hint: action.title,
                            isActive: action.isProminent,
                            isDisabled: action.isDisabled
                        ) {
                            selectionTrigger += 1
                            onCustomAction?(action)
                        }
                    }
                }
                .padding(.horizontal, 4)
                .liquidGlassSurface(style: .interactive, cornerRadius: barCornerRadius)
                .overlay(
                    RoundedRectangle(cornerRadius: barCornerRadius)
                        .stroke(theme.border, lineWidth: 0.75)
                )
            }
            .sensoryFeedback(.success, trigger: copyTrigger)
            .sensoryFeedback(.selection, trigger: selectionTrigger)
            .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.18) : nil, value: isCopied)
        }
    }

    private var copyButton: some View {
        Button(action: performCopy) {
            HStack(spacing: 4) {
                AIIcon(isCopied ? .check : .copy, size: iconSize)
                    .foregroundStyle(isCopied ? theme.accent : theme.muted)
                if isCopied {
                    Text("Copied")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(theme.accent)
                }
            }
            .padding(.horizontal, isCopied ? 8 : 0)
            .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Copy message")
        .accessibilityValue(isCopied ? "Copied" : "Not copied")
        .accessibilityHint("Copies the message text to the clipboard")
    }

    private func feedbackButton(target: AIMessageFeedback, binding: Binding<AIMessageFeedback>) -> some View {
        let isSelected = binding.wrappedValue == target
        let symbolName: String
        switch (target, isSelected) {
        case (.positive, true): symbolName = "hand.thumbsup.fill"
        case (.positive, false): symbolName = "hand.thumbsup"
        case (.negative, true): symbolName = "hand.thumbsdown.fill"
        case (.negative, false): symbolName = "hand.thumbsdown"
        case (.none, _): symbolName = "hand.thumbsup"
        }
        let label = target == .positive ? "Mark response helpful" : "Mark response not helpful"

        return Button {
            selectionTrigger += 1
            binding.wrappedValue = binding.wrappedValue.toggling(target)
        } label: {
            Image(systemName: symbolName)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(isSelected ? theme.accent : theme.muted)
                .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    private func actionButton(
        icon: AIIconName,
        label: String,
        hint: String,
        isActive: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            AIIcon(icon, size: iconSize)
                .foregroundStyle(isActive ? theme.accent : theme.muted)
                .opacity(isDisabled ? 0.4 : 1.0)
                .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }

    private func performCopy() {
        if let copyText {
            AIPasteboard.copy(copyText)
        }
        onCopy?()
        copyTrigger += 1
        isCopied = true
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            isCopied = false
        }
    }
}

/// Pure formatting helpers for `AIConversationScrollButton`.
public enum AIConversationScrollState {
    /// Formats a positive unread count badge, capping large numbers at `"99+"`.
    public static func badgeText(for unreadCount: Int) -> String? {
        guard unreadCount > 0 else { return nil }
        return unreadCount > 99 ? "99+" : "\(unreadCount)"
    }

    /// VoiceOver label combining the scroll action with any unread message count.
    public static func accessibilityLabel(unreadCount: Int) -> String {
        guard unreadCount > 0 else { return "Scroll to latest message" }
        let noun = unreadCount == 1 ? "new message" : "new messages"
        return "Scroll to latest message, \(unreadCount) \(noun)"
    }
}

/// Floating Liquid Glass pill to jump back to the bottom of a conversation.
public struct AIConversationScrollButton: View {
    private let unreadCount: Int
    private let label: String?
    private let action: () -> Void

    @State private var tapCount = 0
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 14
    @ScaledMetric(relativeTo: .body) private var cornerRadius: CGFloat = 22

    public init(
        unreadCount: Int = 0,
        label: String? = nil,
        action: @escaping () -> Void
    ) {
        self.unreadCount = unreadCount
        self.label = label
        self.action = action
    }

    public var body: some View {
        Button {
            tapCount += 1
            action()
        } label: {
            HStack(spacing: 6) {
                AIIcon(.arrowDown, size: iconSize)
                    .foregroundStyle(.primary)
                if let label, !label.isEmpty {
                    Text(label)
                        .font(.footnote.weight(.medium))
                }
                if let badge = AIConversationScrollState.badgeText(for: unreadCount) {
                    Text(badge)
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(theme.accent, in: Capsule())
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, (label != nil || unreadCount > 0) ? 14 : 0)
            .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
            .liquidGlassSurface(style: .interactive, cornerRadius: cornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(theme.border, lineWidth: 0.75)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: tapCount)
        .accessibilityLabel(AIConversationScrollState.accessibilityLabel(unreadCount: unreadCount))
        .accessibilityHint("Jumps to the most recent message")
    }
}
