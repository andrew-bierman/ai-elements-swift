import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Prompt surface and submission state")
struct AIPromptSubmissionStateTests {
    @Test("Surface styles carry expected HIG corner radii")
    func surfaceRadii() {
        #expect(AIPromptSurfaceStyle.glass.cornerRadius == 12)
        #expect(AIPromptSurfaceStyle.bordered.cornerRadius == 12)
        #expect(AIPromptSurfaceStyle.floating.cornerRadius == 18)
    }

    @Test("Submission states expose busy and disabled metadata")
    func submissionStateFlags() {
        #expect(!AIPromptSubmissionState.idle.isBusy)
        #expect(!AIPromptSubmissionState.idle.isDisabled)
        #expect(AIPromptSubmissionState.submitting.isBusy)
        #expect(AIPromptSubmissionState.streaming.isBusy)

        let disabled = AIPromptSubmissionState.disabled("Offline")
        #expect(disabled.isDisabled)
        #expect(!disabled.isBusy)
        #expect(disabled.disabledReason == "Offline")
    }
}

@Suite("Prompt character budget and submission policy")
struct AIPromptSubmissionPolicyTests {
    @Test("Normalizes surrounding whitespace and newlines")
    func draftNormalization() {
        #expect(AIPromptSubmissionPolicy.normalizedDraft("  hello world \n\t ") == "hello world")
        #expect(AIPromptSubmissionPolicy.normalizedDraft("   \n  ").isEmpty)
    }

    @Test("Calculates character budgets, near-limit warnings, and over-limit states")
    func budgetCalculations() {
        let unbounded = AIPromptSubmissionPolicy.budget(for: "hello", maxCharacters: nil)
        #expect(unbounded.characterCount == 5)
        #expect(!unbounded.isOverLimit)
        #expect(!unbounded.isNearLimit)
        #expect(unbounded.label == nil)

        let normal = AIPromptSubmissionPolicy.budget(for: "hello", maxCharacters: 100)
        #expect(normal.remainingCharacters == 95)
        #expect(!normal.isNearLimit)
        #expect(!normal.isOverLimit)
        #expect(normal.label == "5 / 100")

        let near = AIPromptSubmissionPolicy.budget(for: String(repeating: "a", count: 85), maxCharacters: 100)
        #expect(near.isNearLimit)
        #expect(!near.isOverLimit)

        let over = AIPromptSubmissionPolicy.budget(for: String(repeating: "a", count: 101), maxCharacters: 100)
        #expect(over.isOverLimit)
        #expect(!over.isNearLimit)
        #expect(over.remainingCharacters == -1)
    }

    @Test("Allows submission with text or attachments when idle and within limits")
    func submitEligibility() {
        #expect(!AIPromptSubmissionPolicy.canSubmit(text: "   ", attachmentCount: 0, state: .idle))
        #expect(AIPromptSubmissionPolicy.canSubmit(text: "Hi", attachmentCount: 0, state: .idle))
        #expect(AIPromptSubmissionPolicy.canSubmit(text: "   ", attachmentCount: 1, state: .idle))
        #expect(!AIPromptSubmissionPolicy.canSubmit(text: "Hi", attachmentCount: 0, state: .streaming))
        #expect(!AIPromptSubmissionPolicy.canSubmit(text: "Hi", attachmentCount: 0, state: .submitting))
        #expect(!AIPromptSubmissionPolicy.canSubmit(text: "Hi", attachmentCount: 1, state: .disabled("Paused")))
        #expect(!AIPromptSubmissionPolicy.canSubmit(text: "123456", attachmentCount: 0, state: .idle, maxCharacters: 5))
    }

    @Test("Derives primary action mode and accessibility labels for every state")
    func primaryActionDerivation() {
        let disabledSend = AIPromptSubmissionPolicy.primaryAction(text: "", attachmentCount: 0, state: .idle)
        #expect(disabledSend == .send(enabled: false))
        #expect(AIPromptSubmissionPolicy.primaryActionAccessibilityLabel(for: disabledSend) == "Send message")

        let enabledSend = AIPromptSubmissionPolicy.primaryAction(text: "Go", attachmentCount: 0, state: .idle)
        #expect(enabledSend == .send(enabled: true))

        let stop = AIPromptSubmissionPolicy.primaryAction(text: "Go", attachmentCount: 0, state: .streaming)
        #expect(stop == .stop)
        #expect(AIPromptSubmissionPolicy.primaryActionAccessibilityLabel(for: stop) == "Stop generating")

        let submitting = AIPromptSubmissionPolicy.primaryAction(text: "Go", attachmentCount: 0, state: .submitting)
        #expect(submitting == .submitting)
        #expect(AIPromptSubmissionPolicy.primaryActionAccessibilityLabel(for: submitting) == "Sending message")
    }
}
