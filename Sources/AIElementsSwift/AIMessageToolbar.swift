import SwiftUI

/// An action offered by `AIMessageToolbar`.
public enum AIMessageToolbarAction: String, Equatable, Sendable, CaseIterable, Identifiable {
    case copy
    case regenerate
    case edit
    case branch
    case share

    public var id: String { rawValue }

    /// The default set of actions, in display order.
    public static let standard: [AIMessageToolbarAction] = [.copy, .regenerate, .edit, .branch, .share]

    /// The accessibility label / tooltip of the control.
    public var label: String {
        switch self {
        case .copy: "Copy"
        case .regenerate: "Regenerate"
        case .edit: "Edit"
        case .branch: "Branch"
        case .share: "Share"
        }
    }

    /// The label announced once the action has been confirmed.
    public var confirmedLabel: String {
        switch self {
        case .copy: "Copied"
        case .share: "Shared"
        default: label
        }
    }

    /// The accessibility hint describing what the action does.
    public var hint: String {
        switch self {
        case .copy: "Copies the message to the clipboard"
        case .regenerate: "Generates a new response"
        case .edit: "Edits the message"
        case .branch: "Starts a new branch from this message"
        case .share: "Shares the message"
        }
    }

    /// The SF Symbol rendered for the action.
    public var systemImage: String {
        switch self {
        case .copy: "doc.on.doc"
        case .regenerate: "arrow.clockwise"
        case .edit: "square.and.pencil"
        case .branch: "arrow.triangle.branch"
        case .share: "square.and.arrow.up"
        }
    }

    /// The SF Symbol rendered while the confirmation is showing.
    public var confirmedSystemImage: String { hasConfirmation ? "checkmark" : systemImage }

    /// Whether the action flashes a confirmation after it fires.
    public var hasConfirmation: Bool { self == .copy || self == .share }
}

/// When the toolbar is shown.
public enum AIMessageToolbarVisibility: String, Equatable, Sendable, CaseIterable {
    /// Always visible (the default on touch platforms).
    case always
    /// Revealed while the pointer hovers or a control has keyboard focus.
    case onHover

    /// Pure visibility rule so the hover / focus behaviour is testable.
    public func isVisible(isHovering: Bool, hasFocus: Bool, hasConfirmation: Bool) -> Bool {
        switch self {
        case .always: true
        case .onHover: isHovering || hasFocus || hasConfirmation
        }
    }

    /// The platform default: hover on pointer platforms, always on touch.
    public static var platformDefault: AIMessageToolbarVisibility {
        #if os(macOS)
        .onHover
        #else
        .always
        #endif
    }
}

/// Pure confirmation state: which action (if any) is flashing its
/// "done" state. Each confirmation carries a token so a stale timer can
/// never clear a newer confirmation.
public struct AIMessageToolbarConfirmation: Equatable, Sendable {
    public private(set) var action: AIMessageToolbarAction?
    public private(set) var token: Int = 0

    public init() {}

    /// Starts a confirmation for `action`. Actions without a confirmation
    /// state are ignored and return `false`.
    @discardableResult
    public mutating func confirm(_ action: AIMessageToolbarAction) -> Bool {
        guard action.hasConfirmation else { return false }
        token += 1
        self.action = action
        return true
    }

    /// Clears the confirmation, but only if `token` is still current.
    public mutating func expire(token: Int) {
        guard token == self.token else { return }
        action = nil
    }

    public func isConfirmed(_ action: AIMessageToolbarAction) -> Bool { self.action == action }
}

/// A floating Liquid Glass action bar for a message: copy, regenerate,
/// edit, branch, and share.
///
/// Copy writes `text` to the clipboard itself; every action is also
/// reported through `onAction` so the host can perform the real work.
public struct AIMessageToolbar: View {
    private let text: String
    private let actions: [AIMessageToolbarAction]
    private let visibility: AIMessageToolbarVisibility
    private let confirmationDuration: Duration
    private let onAction: (AIMessageToolbarAction) -> Void

    @State private var isHovering = false
    @State private var confirmation = AIMessageToolbarConfirmation()
    @FocusState private var focusedAction: AIMessageToolbarAction?
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        text: String = "",
        actions: [AIMessageToolbarAction] = AIMessageToolbarAction.standard,
        visibility: AIMessageToolbarVisibility = .platformDefault,
        confirmationDuration: Duration = .seconds(1.5),
        onAction: @escaping (AIMessageToolbarAction) -> Void = { _ in }
    ) {
        self.text = text
        self.actions = actions
        self.visibility = visibility
        self.confirmationDuration = confirmationDuration
        self.onAction = onAction
    }

    private var isVisible: Bool {
        visibility.isVisible(
            isHovering: isHovering,
            hasFocus: focusedAction != nil,
            hasConfirmation: confirmation.action != nil
        )
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(actions) { action in
                actionButton(action)
            }
        }
        .padding(4)
        .liquidGlassSurface(style: .interactive, cornerRadius: 22)
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(theme.border, lineWidth: 1))
        .opacity(isVisible ? 1 : 0)
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.15) : nil, value: isVisible)
        .contentShape(Rectangle())
        .aiOnHover { isHovering = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Message actions")
        .task(id: confirmation.token) {
            guard confirmation.action != nil else { return }
            let current = confirmation.token
            try? await Task.sleep(for: confirmationDuration)
            guard !Task.isCancelled else { return }
            confirmation.expire(token: current)
        }
    }

    private func actionButton(_ action: AIMessageToolbarAction) -> some View {
        let confirmed = confirmation.isConfirmed(action)
        return Button {
            perform(action)
        } label: {
            Image(systemName: confirmed ? action.confirmedSystemImage : action.systemImage)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(confirmed ? Color.green : theme.muted)
                .frame(
                    minWidth: AIHIG.hitTargetSize(for: 0, minimum: theme.minimumInteractiveSize - 8),
                    minHeight: AIHIG.hitTargetSize(for: 0, minimum: theme.minimumInteractiveSize - 8)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focused($focusedAction, equals: action)
        .aiTooltip(confirmed ? action.confirmedLabel : action.label)
        .sensoryFeedback(.selection, trigger: confirmation.token)
        .accessibilityLabel(confirmed ? action.confirmedLabel : action.label)
        .accessibilityHint(action.hint)
    }

    private func perform(_ action: AIMessageToolbarAction) {
        if action == .copy { AIPasteboard.copy(text) }
        confirmation.confirm(action)
        onAction(action)
    }
}

#if DEBUG
#Preview("Message toolbar") {
    VStack(alignment: .leading, spacing: 20) {
        AIMessageToolbar(text: "Hello", visibility: .always)
        AIMessageToolbar(text: "Hello", actions: [.copy, .regenerate], visibility: .always)
    }
    .padding(24)
    .frame(width: 360)
}
#endif
