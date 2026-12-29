import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Plan step statuses")
struct PlanStepStatusTests {
    @Test("Every plan status has a label and a unique SF Symbol")
    func statusLabelsAndIcons() {
        #expect(AIPlanStepStatus.allCases.count == 5)
        #expect(AIPlanStepStatus.pending.label == "Pending")
        #expect(AIPlanStepStatus.running.label == "Running")
        #expect(AIPlanStepStatus.completed.label == "Completed")
        #expect(AIPlanStepStatus.failed.label == "Failed")
        #expect(AIPlanStepStatus.skipped.label == "Skipped")
        #expect(AIPlanStepStatus.allCases.allSatisfy { !$0.label.isEmpty })
        let symbols = AIPlanStepStatus.allCases.map(\.icon.systemName)
        #expect(symbols.allSatisfy { !$0.isEmpty })
        #expect(Set(symbols).count == symbols.count)
    }

    @Test("Workflow status shares plan status semantics")
    func workflowStatusAlias() {
        #expect(AIWorkflowStepStatus.allCases == AIPlanStepStatus.allCases)
        #expect(AIWorkflowStepStatus.completed.label == "Completed")
        #expect(AIWorkflowStepStatus.skipped.icon.systemName == "arrow.right")
    }
}

@Suite("Plan step model and progress")
struct PlanProgressTests {
    private func steps(_ statuses: [AIPlanStepStatus]) -> [AIPlanStep] {
        statuses.enumerated().map { index, status in
            AIPlanStep(id: "step-\(index)", title: "Step \(index)", status: status)
        }
    }

    @Test("Step defaults to pending with a non-empty identity")
    func stepDefaults() {
        let step = AIPlanStep(title: "Draft response")
        #expect(step.title == "Draft response")
        #expect(step.status == .pending)
        #expect(step.detail == nil)
        #expect(!step.id.isEmpty)
        let second = AIPlanStep(title: "Draft response")
        #expect(step.id != second.id)
    }

    @Test("Step preserves explicit fields and equality")
    func stepExplicitFields() {
        let lhs = AIPlanStep(id: "1", title: "Review", detail: "Check diff", status: .running)
        let rhs = AIPlanStep(id: "1", title: "Review", detail: "Check diff", status: .running)
        #expect(lhs == rhs)
        #expect(lhs.id == "1")
        #expect(lhs.detail == "Check diff")
        #expect(lhs.status == .running)
    }

    @Test("Empty plans report zero progress without dividing by zero")
    func emptyPlanProgress() {
        let empty: [AIPlanStep] = []
        #expect(AIPlan.completedCount(in: empty) == 0)
        #expect(AIPlan.progressSummary(steps: empty) == "0/0 complete")
        #expect(AIPlan.completionFraction(in: empty) == 0)
    }

    @Test("Only completed steps count toward progress")
    func completedOnlyProgress() {
        let mixed = steps([.pending, .running, .completed, .failed, .skipped])
        #expect(AIPlan.completedCount(in: mixed) == 1)
        #expect(AIPlan.progressSummary(steps: mixed) == "1/5 complete")
        #expect(AIPlan.completionFraction(in: mixed) == 0.2)
    }

    @Test("Progress summary reports completed over total")
    func progressSummaryFormat() {
        let threeOfFive = steps([.completed, .completed, .running, .completed, .pending])
        #expect(AIPlan.completedCount(in: threeOfFive) == 3)
        #expect(AIPlan.progressSummary(steps: threeOfFive) == "3/5 complete")
        #expect(AIPlan.completionFraction(in: threeOfFive) == 3.0 / 5.0)
    }

    @Test("Fully completed plans reach one")
    func fullyCompletedProgress() {
        let done = steps([.completed, .completed, .completed])
        #expect(AIPlan.completedCount(in: done) == 3)
        #expect(AIPlan.progressSummary(steps: done) == "3/3 complete")
        #expect(AIPlan.completionFraction(in: done) == 1.0)
    }

    @Test("Step accessibility label includes detail only when meaningful")
    func stepAccessibilityLabel() {
        #expect(AIPlan.stepAccessibilityLabel(title: "Verify", detail: nil) == "Verify")
        #expect(AIPlan.stepAccessibilityLabel(title: "Verify", detail: "   ") == "Verify")
        #expect(AIPlan.stepAccessibilityLabel(title: "Verify", detail: "Run tests") == "Verify, Run tests")
    }
}

@Suite("Workflow step helpers")
struct WorkflowStepTests {
    @Test("Disclosure content ignores nil and whitespace-only text")
    func disclosureContentDetection() {
        #expect(AIWorkflowStep.hasDisclosureContent(input: nil, output: nil, detail: nil) == false)
        #expect(AIWorkflowStep.hasDisclosureContent(input: " \n\t", output: "", detail: nil) == false)
        #expect(AIWorkflowStep.hasDisclosureContent(input: nil, output: "result", detail: nil) == true)
        #expect(AIWorkflowStep.hasDisclosureContent(input: nil, output: nil, detail: "context") == true)
        #expect(AIWorkflowStep.hasDisclosureContent(input: "prompt", output: nil, detail: nil) == true)
    }

    @Test("Header accessibility label combines available metadata")
    func headerAccessibilityLabel() {
        #expect(AIWorkflowStep.headerAccessibilityLabel(
            title: "Build",
            summary: nil,
            status: .completed,
            duration: 1.2
        ) == "Build, Completed, Duration 1.2s")
        #expect(AIWorkflowStep.headerAccessibilityLabel(
            title: "Build",
            summary: "Compiling package",
            status: .running,
            duration: nil
        ) == "Build, Compiling package, Running")
        #expect(AIWorkflowStep.headerAccessibilityLabel(
            title: "Build",
            summary: "   ",
            status: .pending,
            duration: nil
        ) == "Build, Pending")
    }

    @Test("Invalid or missing durations are hidden")
    func invalidDurations() {
        #expect(AIWorkflowStep.durationLabel(nil) == nil)
        #expect(AIWorkflowStep.durationLabel(-1) == nil)
        #expect(AIWorkflowStep.durationLabel(.infinity) == nil)
        #expect(AIWorkflowStep.durationLabel(.nan) == nil)
    }

    @Test("Sub-second durations use milliseconds")
    func millisecondDurations() {
        #expect(AIWorkflowStep.durationLabel(0) == "0ms")
        #expect(AIWorkflowStep.durationLabel(0.25) == "250ms")
        #expect(AIWorkflowStep.durationLabel(0.999) == "1.0s")
    }

    @Test("Short durations use tenths of a second")
    func secondDurations() {
        #expect(AIWorkflowStep.durationLabel(1) == "1.0s")
        #expect(AIWorkflowStep.durationLabel(1.24) == "1.2s")
        #expect(AIWorkflowStep.durationLabel(18.4) == "18.4s")
        #expect(AIWorkflowStep.durationLabel(59.94) == "59.9s")
        #expect(AIWorkflowStep.durationLabel(59.96) == "1m 0s")
    }

    @Test("Minute durations use minutes and seconds")
    func minuteDurations() {
        #expect(AIWorkflowStep.durationLabel(60) == "1m 0s")
        #expect(AIWorkflowStep.durationLabel(125.9) == "2m 5s")
        #expect(AIWorkflowStep.durationLabel(.greatestFiniteMagnitude) == "525600m 0s")
    }
}
