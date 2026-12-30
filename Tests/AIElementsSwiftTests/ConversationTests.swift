import Testing
@testable import AIElementsSwift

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
        var state = AIConversationScrollState()
        let grew1 = state.contentDidGrow(newItems: 1)
        #expect(grew1)
        #expect(state.unreadCount == 0)
    }

    @Test("Growth does not read as the user scrolling away")
    func growthIsNotUserScroll() {
        var state = AIConversationScrollState()
        _ = state.contentDidGrow(newItems: 1)
        state.bottomVisibilityChanged(false)
        #expect(!state.isPausedByUser)
        state.bottomVisibilityChanged(true)
        state.bottomVisibilityChanged(false)
        #expect(state.isPausedByUser)
    }

    @Test("Scrolling away pauses auto-scroll and counts unread items")
    func pausesAndCounts() {
        var state = AIConversationScrollState()
        state.bottomVisibilityChanged(false)
        #expect(state.isPausedByUser)
        #expect(state.shouldShowScrollButton)
        let grew2 = state.contentDidGrow(newItems: 2)
        #expect(!grew2)
        let grew3 = state.contentDidGrow(newItems: 1)
        #expect(!grew3)
        #expect(state.unreadCount == 3)
    }

    @Test("Returning to the bottom resumes following and clears unread")
    func resumes() {
        var state = AIConversationScrollState()
        state.bottomVisibilityChanged(false)
        _ = state.contentDidGrow(newItems: 4)
        state.bottomVisibilityChanged(true)
        #expect(!state.isPausedByUser)
        #expect(state.unreadCount == 0)
        let grew4 = state.contentDidGrow(newItems: 1)
        #expect(grew4)
    }

    @Test("Jumping to the bottom resets the pill")
    func jump() {
        var state = AIConversationScrollState()
        state.bottomVisibilityChanged(false)
        _ = state.contentDidGrow(newItems: 2)
        state.didJumpToBottom()
        #expect(!state.shouldShowScrollButton)
        #expect(state.unreadCount == 0)
    }

    @Test("Negative item counts never reduce unread")
    func negativeCount() {
        var state = AIConversationScrollState()
        state.bottomVisibilityChanged(false)
        _ = state.contentDidGrow(newItems: -5)
        #expect(state.unreadCount == 0)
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
