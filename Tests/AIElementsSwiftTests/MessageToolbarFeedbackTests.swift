import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Message toolbar")
struct AIMessageToolbarTests {
    @Test("Standard actions are in display order")
    func standardOrder() {
        #expect(AIMessageToolbarAction.standard == [.copy, .regenerate, .edit, .branch, .share])
        #expect(Set(AIMessageToolbarAction.allCases.map(\.id)).count == 5)
    }

    @Test("Only copy and share confirm")
    func confirmations() {
        #expect(AIMessageToolbarAction.copy.hasConfirmation)
        #expect(AIMessageToolbarAction.share.hasConfirmation)
        #expect(!AIMessageToolbarAction.regenerate.hasConfirmation)
        #expect(AIMessageToolbarAction.copy.confirmedLabel == "Copied")
        #expect(AIMessageToolbarAction.copy.confirmedSystemImage == "checkmark")
        #expect(AIMessageToolbarAction.edit.confirmedSystemImage == AIMessageToolbarAction.edit.systemImage)
        #expect(AIMessageToolbarAction.edit.confirmedLabel == "Edit")
    }

    @Test("Hover visibility reveals on hover, focus, or confirmation")
    func visibility() {
        let hover = AIMessageToolbarVisibility.onHover
        #expect(!hover.isVisible(isHovering: false, hasFocus: false, hasConfirmation: false))
        #expect(hover.isVisible(isHovering: true, hasFocus: false, hasConfirmation: false))
        #expect(hover.isVisible(isHovering: false, hasFocus: true, hasConfirmation: false))
        #expect(hover.isVisible(isHovering: false, hasFocus: false, hasConfirmation: true))
        #expect(AIMessageToolbarVisibility.always.isVisible(isHovering: false, hasFocus: false, hasConfirmation: false))
    }

    @Test("Confirmation ignores non-confirming actions")
    func confirmIgnores() {
        var state = AIMessageToolbarConfirmation()
        // `#expect` captures its operands immutably, so call the mutating method first.
        let regenerate = state.confirm(.regenerate)
        #expect(!regenerate)
        #expect(state.action == nil)
        let copy = state.confirm(.copy)
        #expect(copy)
        #expect(state.isConfirmed(.copy))
    }

    @Test("A stale expiry never clears a newer confirmation")
    func staleToken() {
        var state = AIMessageToolbarConfirmation()
        state.confirm(.copy)
        let first = state.token
        state.confirm(.share)
        state.expire(token: first)
        #expect(state.action == .share)
        state.expire(token: state.token)
        #expect(state.action == nil)
    }
}

@Suite("Feedback control")
struct AIFeedbackControlTests {
    @Test("Tapping the active rating clears it")
    func toggleRating() {
        var selection = AIFeedbackSelection()
        selection.select(.up)
        #expect(selection.value == .up)
        selection.select(.up)
        #expect(selection.value == nil)
    }

    @Test("Switching rating discards reasons")
    func switchingClearsReasons() {
        var selection = AIFeedbackSelection()
        selection.select(.down)
        selection.toggle(reason: "unclear")
        #expect(selection.reasonIDs == ["unclear"])
        selection.select(.up)
        #expect(selection.reasonIDs.isEmpty)
    }

    @Test("Reasons are ignored without a rating and toggle off")
    func reasonToggle() {
        var selection = AIFeedbackSelection()
        selection.toggle(reason: "clear")
        #expect(selection.reasonIDs.isEmpty)
        selection.select(.up)
        selection.toggle(reason: "clear")
        selection.toggle(reason: "clear")
        #expect(selection.reasonIDs.isEmpty)
    }

    @Test("Available reasons follow the rating")
    func available() {
        var selection = AIFeedbackSelection()
        #expect(selection.availableReasons().isEmpty)
        selection.select(.up)
        #expect(selection.availableReasons() == AIFeedbackReason.positive)
        selection.select(.down)
        #expect(selection.availableReasons() == AIFeedbackReason.negative)
    }

    @Test("Submission orders reasons as offered")
    func submissionOrder() {
        var selection = AIFeedbackSelection()
        selection.select(.down)
        selection.toggle(reason: "unclear")
        selection.toggle(reason: "inaccurate")
        let submission = selection.submission(offered: AIFeedbackReason.negative)
        #expect(submission == AIFeedbackSubmission(value: .down, reasonIDs: ["inaccurate", "unclear"]))
    }

    @Test("Initial reasons are dropped without a rating")
    func initialInvariant() {
        #expect(AIFeedbackSelection(value: nil, reasonIDs: ["x"]).reasonIDs.isEmpty)
        #expect(AIFeedbackValue.up.selectedSystemImage == "hand.thumbsup.fill")
    }
}
