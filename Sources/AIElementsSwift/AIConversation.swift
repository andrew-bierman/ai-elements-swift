import SwiftUI

/// Pure scroll-tracking state for `AIConversation`.
///
/// The view feeds it two kinds of events: the scroll geometry whenever it
/// changes, and when content grows. Everything else (pause detection, unread
/// counting, whether to auto-scroll) is decided here so it can be unit-tested
/// without a view hierarchy.
public struct AIConversationScrollState: Equatable, Sendable {
    /// `true` while the newest content is on screen, within `bottomThreshold`.
    /// Briefly `false` while following, between content growing and the view
    /// catching up.
    public private(set) var isAtBottom: Bool
    /// `true` once the user scrolled away from the bottom; auto-scroll stays off
    /// until they return or jump back.
    public private(set) var isPausedByUser: Bool
    /// Items that arrived while the user was scrolled away.
    public private(set) var unreadCount: Int
    /// How far above the end of the content, in points, still counts as the bottom.
    public let bottomThreshold: CGFloat

    /// Upward movement up to this many points is layout noise, not a scroll.
    private static let movementTolerance: CGFloat = 1

    private struct Geometry: Equatable, Sendable {
        var offsetY: CGFloat
        var contentHeight: CGFloat
        var viewportHeight: CGFloat
    }

    /// The geometry that upward movement is measured from.
    private var reference: Geometry?
    /// Set once the geometry has been at the bottom. Until then the view is still
    /// settling, and SwiftUI can report the top of the content between two
    /// readings near the end, which must not read as the user scrolling up.
    private var hasReachedBottom = false

    /// - Parameter bottomThreshold: How far above the end of the content still
    ///   counts as the bottom. Negative values are treated as zero.
    public init(bottomThreshold: CGFloat = 32) {
        isAtBottom = true
        isPausedByUser = false
        unreadCount = 0
        self.bottomThreshold = max(bottomThreshold, 0)
    }

    /// The jump-to-bottom pill is shown only while the user is paused above the bottom.
    public var shouldShowScrollButton: Bool { isPausedByUser && !isAtBottom }

    /// The scroll position, content height, or viewport height changed.
    ///
    /// Only an upward scroll that ends above the bottom pauses following.
    /// Content growth, a shrinking viewport (keyboard, rotation), and an
    /// animated scroll to the bottom never move the offset up, so they don't.
    ///
    /// - Parameters:
    ///   - offsetY: Distance from the top of the content to the top of the viewport.
    ///   - contentHeight: Height of the scrollable content.
    ///   - viewportHeight: Height of the visible area.
    public mutating func scrollGeometryChanged(
        offsetY: CGFloat,
        contentHeight: CGFloat,
        viewportHeight: CGFloat
    ) {
        let current = Geometry(offsetY: offsetY, contentHeight: contentHeight, viewportHeight: viewportHeight)
        let distanceFromBottom = contentHeight - offsetY - viewportHeight

        guard distanceFromBottom > bottomThreshold else {
            reachedBottom()
            hasReachedBottom = true
            reference = current
            return
        }

        isAtBottom = false
        guard hasReachedBottom, let last = reference else {
            reference = current
            return
        }

        let movedUp = last.offsetY - offsetY
        // The scroll view itself moves the offset up when content shrinks (lazy
        // stacks correcting an estimated height) or the viewport grows.
        let movedByLayout = max(last.contentHeight - contentHeight, 0)
            + max(viewportHeight - last.viewportHeight, 0)

        if movedUp > movedByLayout + Self.movementTolerance {
            isPausedByUser = true
        } else if movedUp > 0 && movedByLayout == 0 {
            // Keep the old reference so a slow drag adds up instead of being
            // dismissed as noise one small step at a time.
            return
        }
        reference = current
    }

    /// The end of the content entered or left the viewport.
    @available(*, deprecated, message: "Use scrollGeometryChanged(offsetY:contentHeight:viewportHeight:), which can tell a user scroll from content growth.")
    public mutating func bottomVisibilityChanged(_ isVisible: Bool) {
        if isVisible {
            reachedBottom()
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
        return true
    }

    /// The user tapped the pill (or the host jumped to the bottom).
    public mutating func didJumpToBottom() {
        reachedBottom()
    }

    private mutating func reachedBottom() {
        isAtBottom = true
        isPausedByUser = false
        unreadCount = 0
    }
}

/// Holds the scroll state for the view and publishes only what it draws.
///
/// The geometry changes on every scrolled frame. Keeping it out of observation
/// means the message list is re-evaluated only when the pill changes.
@Observable
final class AIConversationScrollTracker {
    private(set) var showsScrollButton = false
    private(set) var unreadCount = 0
    @ObservationIgnored private var state = AIConversationScrollState()

    @discardableResult
    func update<Result>(_ change: (inout AIConversationScrollState) -> Result) -> Result {
        let result = change(&state)
        if showsScrollButton != state.shouldShowScrollButton {
            showsScrollButton = state.shouldShowScrollButton
        }
        if unreadCount != state.unreadCount {
            unreadCount = state.unreadCount
        }
        return result
    }
}

struct AIConversationScrollGeometry: Equatable, Sendable {
    var offsetY: CGFloat
    var contentHeight: CGFloat
    var viewportHeight: CGFloat
}

extension AIConversationScrollGeometry {
    /// Maps the fields of `ScrollGeometry`.
    ///
    /// The container height excludes the content insets, and the offset starts
    /// at `-topInset`. Shifting the offset by the top inset therefore makes the
    /// distance from the bottom zero at rest, whatever the insets are (status
    /// bar, navigation bar, keyboard, home indicator). `visibleRect` is not
    /// used: whether it includes the insets is not documented.
    init(contentOffsetY: CGFloat, contentHeight: CGFloat, containerHeight: CGFloat, topInset: CGFloat) {
        self.init(offsetY: contentOffsetY + topInset,
                  contentHeight: contentHeight,
                  viewportHeight: containerHeight)
    }
}

private struct AIConversationContentFrameKey: PreferenceKey {
    static var defaultValue: CGRect? { nil }

    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        value = value ?? nextValue()
    }
}

private let aiConversationScrollSpace = "ai-conversation-scroll"

/// Applied to the scroll content. Publishes its frame on systems without
/// `onScrollGeometryChange`; does nothing on newer ones.
private struct AIConversationContentFrameReader: ViewModifier {
    func body(content: Content) -> some View {
        // `onScrollGeometryChange` requires iOS 18 / macOS 15 / tvOS 18 / watchOS 11 / visionOS 2
        // (Swift 6.0+ SDK); earlier OSes and toolchains take the preference fallback.
        #if compiler(>=6.0)
        if #available(iOS 18.0, macOS 15.0, tvOS 18.0, watchOS 11.0, visionOS 2.0, *) {
            content
        } else {
            publishingFrame(content)
        }
        #else
        publishingFrame(content)
        #endif
    }

    private func publishingFrame(_ content: Content) -> some View {
        content.background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: AIConversationContentFrameKey.self,
                    value: proxy.frame(in: .named(aiConversationScrollSpace))
                )
            }
        }
    }
}

/// Applied to the scroll view. Reports its geometry whenever it changes.
private struct AIConversationScrollGeometryReader: ViewModifier {
    let action: (AIConversationScrollGeometry) -> Void

    func body(content: Content) -> some View {
        #if compiler(>=6.0)
        if #available(iOS 18.0, macOS 15.0, tvOS 18.0, watchOS 11.0, visionOS 2.0, *) {
            content.onScrollGeometryChange(for: AIConversationScrollGeometry.self) { geometry in
                AIConversationScrollGeometry(
                    contentOffsetY: geometry.contentOffset.y,
                    contentHeight: geometry.contentSize.height,
                    containerHeight: geometry.containerSize.height,
                    topInset: geometry.contentInsets.top
                )
            } action: { _, geometry in
                action(geometry)
            }
        } else {
            readingContentFrame(content)
        }
        #else
        readingContentFrame(content)
        #endif
    }

    private func readingContentFrame(_ content: Content) -> some View {
        content
            .coordinateSpace(.named(aiConversationScrollSpace))
            .backgroundPreferenceValue(AIConversationContentFrameKey.self) { frame in
                GeometryReader { viewport in
                    Color.clear.onChange(
                        of: frame.map {
                            AIConversationScrollGeometry(
                                offsetY: -$0.minY,
                                contentHeight: $0.height,
                                viewportHeight: viewport.size.height
                            )
                        },
                        initial: true
                    ) { _, geometry in
                        if let geometry { action(geometry) }
                    }
                }
            }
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

    @State private var scrollTracker = AIConversationScrollTracker()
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
                }
                .padding(contentPadding)
                .modifier(AIConversationContentFrameReader())
            }
            .modifier(AIConversationScrollGeometryReader { geometry in
                scrollTracker.update {
                    $0.scrollGeometryChanged(
                        offsetY: geometry.offsetY,
                        contentHeight: geometry.contentHeight,
                        viewportHeight: geometry.viewportHeight
                    )
                }
            })
            .overlay(alignment: .bottom) {
                if showsScrollButton && scrollTracker.showsScrollButton {
                    AIConversationScrollButton(unreadCount: scrollTracker.unreadCount) {
                        scrollTracker.update { $0.didJumpToBottom() }
                        scrollToBottom(proxy, animated: true)
                    }
                    .padding(.bottom, contentPadding)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
                       value: scrollTracker.showsScrollButton)
            .onAppear {
                if scrollTracker.update({ $0.contentDidGrow() }) { scrollToBottom(proxy, animated: false) }
            }
            .onChange(of: items.count) { oldCount, newCount in
                if scrollTracker.update({ $0.contentDidGrow(newItems: newCount - oldCount) }) {
                    scrollToBottom(proxy, animated: true)
                }
            }
            .onChange(of: scrollTrigger) { _, _ in
                if scrollTracker.update({ $0.contentDidGrow() }) { scrollToBottom(proxy, animated: false) }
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
    nonisolated public static func badgeText(for unreadCount: Int) -> String? {
        guard unreadCount > 0 else { return nil }
        return unreadCount > 99 ? "99+" : String(unreadCount)
    }

    /// The VoiceOver label, including the unread count when there is one.
    nonisolated public static func accessibilityLabel(for unreadCount: Int) -> String {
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
