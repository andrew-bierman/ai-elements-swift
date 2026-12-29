import SwiftUI

/// Pure scroll-tracking state for `AIConversation`.
///
/// The view feeds it two kinds of events: whether the bottom sentinel is
/// visible, and when content grows. Everything else (pause detection, unread
/// counting, whether to auto-scroll) is decided here so it can be unit-tested
/// without a view hierarchy.
public struct AIConversationScrollState: Equatable, Sendable {
    /// `true` while the newest content is on screen.
    public private(set) var isAtBottom: Bool
    /// `true` once the user scrolled away from the bottom; auto-scroll stays off
    /// until they return or jump back.
    public private(set) var isPausedByUser: Bool
    /// Items that arrived while the user was scrolled away.
    public private(set) var unreadCount: Int
    /// Set when we asked the view to follow new content; the sentinel briefly
    /// leaves the viewport while content grows, and that must not read as the
    /// user scrolling away.
    private var expectingGrowth: Bool

    public init() {
        isAtBottom = true
        isPausedByUser = false
        unreadCount = 0
        expectingGrowth = false
    }

    /// The jump-to-bottom pill is shown only while the user is paused above the bottom.
    public var shouldShowScrollButton: Bool { isPausedByUser && !isAtBottom }

    /// The bottom sentinel entered or left the viewport.
    public mutating func bottomVisibilityChanged(_ isVisible: Bool) {
        if isVisible {
            isAtBottom = true
            isPausedByUser = false
            unreadCount = 0
            expectingGrowth = false
        } else if expectingGrowth {
            // Content grew under us; the scroll that follows will bring the bottom back.
            return
        } else {
            isAtBottom = false
            isPausedByUser = true
        }
    }

    /// Content grew (new items or streamed text). Returns `true` when the view
    /// should scroll to the bottom; otherwise the items count as unread.
    @discardableResult
    public mutating func contentDidGrow(newItems: Int = 0) -> Bool {
        if isPausedByUser {
            unreadCount += max(newItems, 0)
            return false
        }
        expectingGrowth = true
        return true
    }

    /// The user tapped the pill (or the host jumped to the bottom).
    public mutating func didJumpToBottom() {
        isAtBottom = true
        isPausedByUser = false
        unreadCount = 0
        expectingGrowth = true
    }
}

private let aiConversationBottomID = "ai-conversation-bottom"

/// An auto-scrolling message container.
///
/// New items keep the newest content in view until the user scrolls up; then
/// auto-scroll pauses, unread items are counted, and a floating
/// `AIConversationScrollButton` offers a way back to the bottom.
public struct AIConversation<Item: Identifiable, Row: View>: View {
    private let items: [Item]
    private let scrollTrigger: Int
    private let showsScrollButton: Bool
    private let row: (Item) -> Row

    @State private var scrollState = AIConversationScrollState()
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var rowSpacing: CGFloat = 12
    @ScaledMetric(relativeTo: .body) private var contentPadding: CGFloat = 16

    /// - Parameters:
    ///   - items: The messages, oldest first.
    ///   - scrollTrigger: Change this while streaming (e.g. a token counter) so
    ///     growth inside the last item keeps following the bottom.
    ///   - showsScrollButton: Shows the floating jump-to-bottom pill when paused.
    ///   - row: Builds the view for one item.
    public init(
        items: [Item],
        scrollTrigger: Int = 0,
        showsScrollButton: Bool = true,
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.items = items
        self.scrollTrigger = scrollTrigger
        self.showsScrollButton = showsScrollButton
        self.row = row
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: rowSpacing) {
                    ForEach(items) { item in
                        row(item)
                    }
                    Color.clear
                        .frame(height: 1)
                        .id(aiConversationBottomID)
                        .accessibilityHidden(true)
                        .onAppear { scrollState.bottomVisibilityChanged(true) }
                        .onDisappear { scrollState.bottomVisibilityChanged(false) }
                }
                .padding(contentPadding)
            }
            .overlay(alignment: .bottom) {
                if showsScrollButton && scrollState.shouldShowScrollButton {
                    AIConversationScrollButton(unreadCount: scrollState.unreadCount) {
                        scrollState.didJumpToBottom()
                        scrollToBottom(proxy, animated: true)
                    }
                    .padding(.bottom, contentPadding)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
                       value: scrollState.shouldShowScrollButton)
            .onAppear {
                if scrollState.contentDidGrow() { scrollToBottom(proxy, animated: false) }
            }
            .onChange(of: items.count) { oldCount, newCount in
                if scrollState.contentDidGrow(newItems: newCount - oldCount) {
                    scrollToBottom(proxy, animated: true)
                }
            }
            .onChange(of: scrollTrigger) { _, _ in
                if scrollState.contentDidGrow() { scrollToBottom(proxy, animated: false) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Conversation")
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        if animated && AIHIG.shouldAnimate(reduceMotion: reduceMotion) {
            withAnimation(.easeOut(duration: 0.25)) {
                proxy.scrollTo(aiConversationBottomID, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(aiConversationBottomID, anchor: .bottom)
        }
    }
}

/// A floating Liquid Glass pill that jumps to the newest message, with an
/// unread badge.
public struct AIConversationScrollButton: View {
    private let unreadCount: Int
    private let action: () -> Void

    @State private var tapCount = 0
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 13
    @ScaledMetric(relativeTo: .body) private var horizontalPadding: CGFloat = 14

    public init(unreadCount: Int = 0, action: @escaping () -> Void) {
        self.unreadCount = unreadCount
        self.action = action
    }

    /// The badge text: hidden at zero, capped at "99+".
    public static func badgeText(for unreadCount: Int) -> String? {
        guard unreadCount > 0 else { return nil }
        return unreadCount > 99 ? "99+" : String(unreadCount)
    }

    /// The VoiceOver label, including the unread count when there is one.
    public static func accessibilityLabel(for unreadCount: Int) -> String {
        switch unreadCount {
        case ..<1: "Jump to latest message"
        case 1: "Jump to latest message, 1 new message"
        default: "Jump to latest message, \(unreadCount) new messages"
        }
    }

    public var body: some View {
        Button {
            tapCount += 1
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.down")
                    .font(.system(size: iconSize, weight: .semibold))
                if let badge = Self.badgeText(for: unreadCount) {
                    Text(badge)
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(theme.accent, in: Capsule())
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: AIHIG.hitTargetSize(for: 0))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(theme.accent)
        .liquidGlassSurface(style: .interactive, cornerRadius: AIHIG.minimumInteractiveSize / 2)
        .overlay(Capsule().stroke(theme.border, lineWidth: 1))
        .sensoryFeedback(.selection, trigger: tapCount)
        .accessibilityLabel(Self.accessibilityLabel(for: unreadCount))
        .accessibilityHint("Scrolls to the newest message")
    }
}

#if DEBUG
private struct AIConversationPreviewMessage: Identifiable {
    let id: Int
    let text: String
}

private struct AIConversationPreview: View {
    @State private var messages = (1...30).map { AIConversationPreviewMessage(id: $0, text: "Message \($0)") }

    var body: some View {
        VStack(spacing: 8) {
            AIConversation(items: messages) { message in
                Text(message.text)
                    .padding(10)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
            }
            Button("Add message") {
                messages.append(.init(id: messages.count + 1, text: "Message \(messages.count + 1)"))
            }
        }
        .padding()
        .frame(width: 420, height: 480)
    }
}

#Preview("Conversation") { AIConversationPreview() }

#Preview("Scroll button") {
    VStack(spacing: 16) {
        AIConversationScrollButton(action: {})
        AIConversationScrollButton(unreadCount: 3, action: {})
        AIConversationScrollButton(unreadCount: 120, action: {})
    }
    .padding(24)
}
#endif
