import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Reasoning trace steps and surface styles")
struct AIReasoningTraceTests {
    @Test("Surface styles expose HIG corner radii")
    func surfaceRadii() {
        #expect(AIReasoningSurfaceStyle.inline.cornerRadius == 0)
        #expect(AIReasoningSurfaceStyle.glass.cornerRadius == 14)
        #expect(AIReasoningSurfaceStyle.compact.cornerRadius == 10)
    }

    @Test("Step statuses have unique SF Symbols and labels")
    func stepStatusIcons() {
        let icons = AIReasoningStepStatus.allCases.map(\.iconName)
        #expect(icons.count == Set(icons).count)
        #expect(AIReasoningStepStatus.pending.label == "Pending")
        #expect(AIReasoningStepStatus.active.label == "In progress")
        #expect(AIReasoningStepStatus.completed.label == "Completed")
    }
}

@Suite("Reasoning expansion policy")
struct AIReasoningExpansionPolicyTests {
    @Test("Auto-expands on streaming and auto-collapses on completion when enabled")
    func automaticTransitions() {
        let expanded = AIReasoningExpansionPolicy.resolvedExpansion(
            isExpanded: false,
            userToggledManually: false,
            previousState: .waiting,
            nextState: .streaming,
            autoExpandWhileStreaming: true,
            autoCollapseOnComplete: true
        )
        #expect(expanded)

        let collapsed = AIReasoningExpansionPolicy.resolvedExpansion(
            isExpanded: true,
            userToggledManually: false,
            previousState: .streaming,
            nextState: .completed,
            autoExpandWhileStreaming: true,
            autoCollapseOnComplete: true
        )
        #expect(!collapsed)
    }

    @Test("Manual user toggle is never overridden by automatic transitions")
    func manualToggleAlwaysWins() {
        let staysExpanded = AIReasoningExpansionPolicy.resolvedExpansion(
            isExpanded: true,
            userToggledManually: true,
            previousState: .streaming,
            nextState: .completed,
            autoExpandWhileStreaming: true,
            autoCollapseOnComplete: true
        )
        #expect(staysExpanded)

        let staysCollapsed = AIReasoningExpansionPolicy.resolvedExpansion(
            isExpanded: false,
            userToggledManually: true,
            previousState: .waiting,
            nextState: .streaming,
            autoExpandWhileStreaming: true,
            autoCollapseOnComplete: true
        )
        #expect(!staysCollapsed)
    }

    @Test("No-op state transitions preserve current expansion")
    func sameStatePreservesExpansion() {
        let unchanged = AIReasoningExpansionPolicy.resolvedExpansion(
            isExpanded: true,
            userToggledManually: false,
            previousState: .completed,
            nextState: .completed,
            autoExpandWhileStreaming: true,
            autoCollapseOnComplete: true
        )
        #expect(unchanged)
    }
}

@Suite("Reasoning formatters")
struct AIReasoningFormatterTests {
    @Test("Summarizes step progress cleanly")
    func stepSummary() {
        #expect(AIReasoningFormatter.stepSummary(steps: []) == nil)

        let singleDone = [AIReasoningStep(id: "1", title: "Analyze", status: .completed)]
        #expect(AIReasoningFormatter.stepSummary(steps: singleDone) == "1 step")

        let allDone = [
            AIReasoningStep(id: "1", title: "One", status: .completed),
            AIReasoningStep(id: "2", title: "Two", status: .completed)
        ]
        #expect(AIReasoningFormatter.stepSummary(steps: allDone) == "2 steps")

        let partial = [
            AIReasoningStep(id: "1", title: "One", status: .completed),
            AIReasoningStep(id: "2", title: "Two", status: .active),
            AIReasoningStep(id: "3", title: "Three", status: .pending)
        ]
        #expect(AIReasoningFormatter.stepSummary(steps: partial) == "1 of 3 steps")
    }

    @Test("Formats reasoning token counts and rejects negative values")
    func tokenSummary() {
        #expect(AIReasoningFormatter.tokenSummary(nil) == nil)
        #expect(AIReasoningFormatter.tokenSummary(-1) == nil)
        #expect(AIReasoningFormatter.tokenSummary(1) == "1 token")
        #expect(AIReasoningFormatter.tokenSummary(420) == "420 tokens")
        #expect(AIReasoningFormatter.tokenSummary(1_240) == "1.2K tokens")
        #expect(AIReasoningFormatter.tokenSummary(2_000) == "2K tokens")
    }

    @Test("Builds a combined VoiceOver header summary")
    func accessibilityHeader() {
        let steps = [
            AIReasoningStep(id: "1", title: "Scan", status: .completed),
            AIReasoningStep(id: "2", title: "Verify", status: .active)
        ]
        let label = AIReasoningFormatter.accessibilityHeader(
            state: .streaming,
            elapsedSeconds: 8.5,
            steps: steps,
            tokenCount: 350
        )
        #expect(label == "Thinking…, 1 of 2 steps, 350 tokens, Elapsed 8s")
    }
}
