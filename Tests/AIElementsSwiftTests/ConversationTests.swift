import Foundation
import Testing
@testable import AIElementsSwift

/// Plays the scroll view's part: it holds the geometry and reports each change.
private struct ScrollSimulator {
    var state = AIConversationScrollState()
    private(set) var offsetY: CGFloat = 1_400
    private(set) var contentHeight: CGFloat = 2_000
    private(set) var viewportHeight: CGFloat = 600

    /// Starts at the bottom.
    init() { report() }

    private var bottomOffset: CGFloat { contentHeight - viewportHeight }

    mutating func scroll(by delta: CGFloat) {
        offsetY += delta
        report()
    }

    mutating func scrollToBottom() {
        offsetY = bottomOffset
        report()
    }

    mutating func resizeContent(by delta: CGFloat, movingOffsetBy offsetDelta: CGFloat = 0) {
        contentHeight += delta
        offsetY += offsetDelta
        report()
    }

    mutating func resizeViewport(by delta: CGFloat, movingOffsetBy offsetDelta: CGFloat = 0) {
        viewportHeight += delta
        offsetY += offsetDelta
        report()
    }

    /// One streamed token: the content grows, and the view follows if asked to.
    /// Returns what `contentDidGrow` answered.
    mutating func stream(newItems: Int = 0, height: CGFloat = 80) -> Bool {
        let follows = state.contentDidGrow(newItems: newItems)
        resizeContent(by: height)
        if follows { scrollToBottom() }
        return follows
    }

    private mutating func report() {
        state.scrollGeometryChanged(
            offsetY: offsetY,
            contentHeight: contentHeight,
            viewportHeight: viewportHeight
        )
    }
}

@Suite("Conversation scroll state")
struct AIConversationScrollStateTests {
    @Test("Starts pinned to the bottom with no pill")
    func initial() {
        let state = AIConversationScrollState()
        #expect(state.isAtBottom)
        #expect(!state.isPausedByUser)
        #expect(state.unreadCount == 0)
        #expect(!state.shouldShowScrollButton)
    }

    @Test("New content while pinned asks the view to scroll")
    func followsWhenPinned() {
        var scroll = ScrollSimulator()
        for _ in 0..<5 {
            let follows = scroll.stream(newItems: 1)
            #expect(follows)
        }
        #expect(scroll.state.isAtBottom)
        #expect(scroll.state.unreadCount == 0)
    }

    @Test("Content growing below the viewport does not pause")
    func growthIsNotUserScroll() {
        var scroll = ScrollSimulator()
        scroll.resizeContent(by: 500)
        #expect(!scroll.state.isAtBottom)
        #expect(!scroll.state.isPausedByUser)
        #expect(!scroll.state.shouldShowScrollButton)
        let follows = scroll.state.contentDidGrow()
        #expect(follows)
    }

    @Test("Scrolling up while content streams pauses and shows the pill")
    func pausesWhileStreaming() {
        var scroll = ScrollSimulator()
        let first = scroll.stream()
        let second = scroll.stream()
        #expect(first)
        #expect(second)

        scroll.scroll(by: -120)
        #expect(scroll.state.isPausedByUser)
        #expect(scroll.state.shouldShowScrollButton)

        let offset = scroll.offsetY
        let third = scroll.stream(newItems: 2)
        let fourth = scroll.stream(newItems: 1)
        #expect(!third)
        #expect(!fourth)
        #expect(scroll.offsetY == offset)
        #expect(scroll.state.unreadCount == 3)
        #expect(scroll.state.shouldShowScrollButton)
    }

    @Test("Scrolling up before the view catches up with new content pauses")
    func pausesBeforeCatchingUp() {
        var scroll = ScrollSimulator()
        let follows = scroll.state.contentDidGrow(newItems: 1)
        #expect(follows)
        scroll.resizeContent(by: 200, movingOffsetBy: -20)
        #expect(scroll.state.isPausedByUser)
    }

    @Test("A slow drag pauses even when each step is under a point")
    func slowDrag() {
        var scroll = ScrollSimulator()
        for _ in 0..<80 { scroll.scroll(by: -0.5) }
        #expect(scroll.state.isPausedByUser)
    }

    @Test("Sub-point jitter does not pause")
    func jitter() {
        var scroll = ScrollSimulator()
        scroll.resizeContent(by: 300)
        for _ in 0..<10 {
            scroll.scroll(by: -0.5)
            scroll.scroll(by: 0.5)
        }
        #expect(!scroll.state.isPausedByUser)
    }

    @Test("An animated scroll to the bottom does not pause")
    func animatedScroll() {
        var scroll = ScrollSimulator()
        scroll.resizeContent(by: 400)
        for _ in 0..<4 {
            scroll.scroll(by: 100)
            #expect(!scroll.state.isPausedByUser)
        }
        #expect(scroll.state.isAtBottom)
    }

    @Test("A shrinking viewport does not pause")
    func viewportShrinks() {
        var scroll = ScrollSimulator()
        scroll.resizeViewport(by: -300)
        #expect(!scroll.state.isPausedByUser)
        #expect(!scroll.state.shouldShowScrollButton)
        let follows = scroll.stream()
        #expect(follows)
        #expect(scroll.state.isAtBottom)
    }

    @Test("Offset moved up by layout does not pause")
    func layoutMovesOffset() {
        var shrunk = ScrollSimulator()
        shrunk.resizeContent(by: 400)
        shrunk.resizeContent(by: -300, movingOffsetBy: -300)
        #expect(!shrunk.state.isAtBottom)
        #expect(!shrunk.state.isPausedByUser)

        var expanded = ScrollSimulator()
        expanded.resizeContent(by: 400)
        expanded.resizeViewport(by: 200, movingOffsetBy: -200)
        #expect(!expanded.state.isAtBottom)
        #expect(!expanded.state.isPausedByUser)
    }

    @Test("Moving within the threshold still counts as the bottom")
    func withinThreshold() {
        var scroll = ScrollSimulator()
        scroll.scroll(by: -scroll.state.bottomThreshold)
        #expect(scroll.state.isAtBottom)
        #expect(!scroll.state.isPausedByUser)
        scroll.scroll(by: -2)
        #expect(!scroll.state.isAtBottom)
        #expect(scroll.state.isPausedByUser)
    }

    @Test("The threshold is configurable")
    func customThreshold() {
        var state = AIConversationScrollState(bottomThreshold: 100)
        state.scrollGeometryChanged(offsetY: 1_400, contentHeight: 2_000, viewportHeight: 600)
        state.scrollGeometryChanged(offsetY: 1_310, contentHeight: 2_000, viewportHeight: 600)
        #expect(state.isAtBottom)
        state.scrollGeometryChanged(offsetY: 1_290, contentHeight: 2_000, viewportHeight: 600)
        #expect(state.isPausedByUser)
    }

    @Test("A negative threshold is treated as zero")
    func negativeThreshold() {
        var state = AIConversationScrollState(bottomThreshold: -10)
        #expect(state.bottomThreshold == 0)
        state.scrollGeometryChanged(offsetY: 1_400, contentHeight: 2_000, viewportHeight: 600)
        state.scrollGeometryChanged(offsetY: 1_300, contentHeight: 2_000, viewportHeight: 600)
        #expect(state.isPausedByUser)
        // The exact end of the content must still count as the bottom.
        state.scrollGeometryChanged(offsetY: 1_400, contentHeight: 2_000, viewportHeight: 600)
        #expect(state.isAtBottom)
        #expect(!state.isPausedByUser)
    }

    @Test("Returning to the bottom resumes following and clears unread")
    func resumes() {
        var scroll = ScrollSimulator()
        scroll.scroll(by: -300)
        let whilePaused = scroll.stream(newItems: 4)
        #expect(!whilePaused)

        // Heading down is not enough; the reader has to arrive.
        scroll.scroll(by: 100)
        #expect(scroll.state.isPausedByUser)
        #expect(scroll.state.unreadCount == 4)

        scroll.scroll(by: 260)
        #expect(scroll.state.isAtBottom)
        #expect(!scroll.state.isPausedByUser)
        #expect(scroll.state.unreadCount == 0)
        let afterReturn = scroll.stream(newItems: 1)
        #expect(afterReturn)
    }

    @Test("Jumping to the bottom resets the pill and keeps following on the way down")
    func jump() {
        var scroll = ScrollSimulator()
        scroll.scroll(by: -400)
        _ = scroll.state.contentDidGrow(newItems: 2)
        scroll.state.didJumpToBottom()
        #expect(!scroll.state.shouldShowScrollButton)
        #expect(scroll.state.unreadCount == 0)

        scroll.scroll(by: 200)
        #expect(!scroll.state.shouldShowScrollButton)
        let follows = scroll.stream()
        #expect(follows)
        #expect(scroll.state.isAtBottom)
    }

    @Test("Scrolling up after a jump pauses again")
    func scrollUpAfterJump() {
        var scroll = ScrollSimulator()
        scroll.scroll(by: -400)
        scroll.state.didJumpToBottom()
        scroll.scrollToBottom()
        scroll.scroll(by: -100)
        #expect(scroll.state.shouldShowScrollButton)
    }

    @Test("Negative item counts never reduce unread")
    func negativeCount() {
        var scroll = ScrollSimulator()
        scroll.scroll(by: -300)
        _ = scroll.state.contentDidGrow(newItems: 2)
        _ = scroll.state.contentDidGrow(newItems: -5)
        #expect(scroll.state.unreadCount == 2)
    }

    @Test("Content that fits the viewport is always at the bottom")
    func shortContent() {
        var state = AIConversationScrollState()
        state.scrollGeometryChanged(offsetY: 0, contentHeight: 200, viewportHeight: 600)
        state.scrollGeometryChanged(offsetY: -80, contentHeight: 200, viewportHeight: 600)
        #expect(state.isAtBottom)
        #expect(!state.isPausedByUser)
    }
}

@Suite("Conversation scroll tracker")
struct AIConversationScrollTrackerTests {
    @Test("Publishes the pill and unread count from the state")
    func publishes() {
        let tracker = AIConversationScrollTracker()
        tracker.update { $0.scrollGeometryChanged(offsetY: 1_400, contentHeight: 2_000, viewportHeight: 600) }
        #expect(!tracker.showsScrollButton)

        tracker.update { $0.scrollGeometryChanged(offsetY: 1_000, contentHeight: 2_000, viewportHeight: 600) }
        let follows = tracker.update { $0.contentDidGrow(newItems: 3) }
        #expect(!follows)
        #expect(tracker.showsScrollButton)
        #expect(tracker.unreadCount == 3)

        tracker.update { $0.didJumpToBottom() }
        #expect(!tracker.showsScrollButton)
        #expect(tracker.unreadCount == 0)
    }
}

@Suite("Conversation scroll button")
struct AIConversationScrollButtonTests {
    @Test("Badge is hidden at zero and capped at 99+")
    func badge() {
        #expect(AIConversationScrollButton.badgeText(for: 0) == nil)
        #expect(AIConversationScrollButton.badgeText(for: -2) == nil)
        #expect(AIConversationScrollButton.badgeText(for: 7) == "7")
        #expect(AIConversationScrollButton.badgeText(for: 99) == "99")
        #expect(AIConversationScrollButton.badgeText(for: 100) == "99+")
    }

    @Test("VoiceOver label includes the unread count")
    func label() {
        #expect(AIConversationScrollButton.accessibilityLabel(for: 0) == "Jump to latest message")
        #expect(AIConversationScrollButton.accessibilityLabel(for: 1) == "Jump to latest message, 1 new message")
        #expect(AIConversationScrollButton.accessibilityLabel(for: 5) == "Jump to latest message, 5 new messages")
    }
}

@Suite("Conversation scroll initial layout")
struct ConversationScrollInitialLayoutTests {
    /// Readings recorded on the iOS Simulator before the view had settled.
    @Test func offsetResetDuringFirstLayoutDoesNotPause() {
        var state = AIConversationScrollState()
        for offset in [0.0, 997, 0, 997] {
            state.scrollGeometryChanged(offsetY: offset, contentHeight: 1742, viewportHeight: 700)
        }
        #expect(state.isPausedByUser == false)
        #expect(state.contentDidGrow() == true)
    }
}

@Suite("Conversation scroll geometry mapping")
struct ConversationScrollGeometryMappingTests {
    /// A 700pt scroll view resting at the end of 1742pt of content.
    @Test(arguments: [(0.0, 0.0), (47.0, 0.0), (47.0, 34.0), (103.0, 336.0)])
    func restingAtTheEndIsTheBottomWhateverTheInsets(top: Double, bottom: Double) {
        let geometry = AIConversationScrollGeometry(
            contentOffsetY: 1742 + bottom - 700,
            contentHeight: 1742,
            containerHeight: 700 - top - bottom,
            topInset: top
        )
        #expect(geometry.contentHeight - geometry.offsetY - geometry.viewportHeight == 0)
    }
}
