import Foundation
import Testing
@testable import AIElementsSwift

@Suite("AIQuestion selection policy and status")
struct AIQuestionPolicyTests {
    private var sampleOptions: [AIQuestionOption] {
        [
            AIQuestionOption(id: "a", title: "Alpha", detail: "First option"),
            AIQuestionOption(id: "b", title: "Beta"),
            AIQuestionOption(id: "c", title: "Gamma")
        ]
    }

    @Test("Selection modes expose labels and multiplicity")
    func selectionModes() {
        #expect(AIQuestionSelectionMode.single.label == "Choose one")
        #expect(!AIQuestionSelectionMode.single.allowsMultiple)
        #expect(AIQuestionSelectionMode.multiple.label == "Choose one or more")
        #expect(AIQuestionSelectionMode.multiple.allowsMultiple)
    }

    @Test("Question statuses have distinct icons and terminal flags")
    func statusLifecycle() {
        let icons = AIQuestionStatus.allCases.map(\.iconName)
        #expect(icons.count == Set(icons).count)
        #expect(!AIQuestionStatus.pending.isTerminal)
        #expect(AIQuestionStatus.submitted.isTerminal)
        #expect(AIQuestionStatus.skipped.isTerminal)
        #expect(AIQuestionStatus.pending.label == "Awaiting answer")
        #expect(AIQuestionStatus.submitted.label == "Answered")
        #expect(AIQuestionStatus.skipped.label == "Skipped")
    }

    @Test("Single-select replaces prior selection and preserves required choice")
    func singleSelectToggling() {
        let required = AIQuestionSelectionPolicy(mode: .single, minSelections: 1)
        let first = required.toggling("a", in: [])
        #expect(first == ["a"])
        let switched = required.toggling("b", in: first)
        #expect(switched == ["b"])
        let kept = required.toggling("b", in: switched)
        #expect(kept == ["b"])

        let optional = AIQuestionSelectionPolicy(mode: .single, minSelections: 0)
        #expect(optional.toggling("a", in: ["a"]).isEmpty)
    }

    @Test("Multi-select toggles options and enforces maxSelections")
    func multiSelectToggling() {
        let policy = AIQuestionSelectionPolicy(mode: .multiple, minSelections: 1, maxSelections: 2)
        let s1 = policy.toggling("a", in: [])
        let s2 = policy.toggling("b", in: s1)
        #expect(s2 == ["a", "b"])
        let capped = policy.toggling("c", in: s2)
        #expect(capped == ["a", "b"])
        let deselected = policy.toggling("a", in: capped)
        #expect(deselected == ["b"])
    }

    @Test("Ordered selection follows host option order")
    func orderedSelection() {
        let policy = AIQuestionSelectionPolicy(mode: .multiple)
        let ordered = policy.orderedSelection(from: ["c", "a"], options: sampleOptions)
        #expect(ordered == ["a", "c"])
    }

    @Test("Submission validation respects selection bounds and freeform text")
    func submissionValidation() {
        let strict = AIQuestionSelectionPolicy(mode: .single, allowsFreeform: false, minSelections: 1)
        #expect(!strict.canSubmit(selectedIDs: [], freeformText: "custom"))
        #expect(strict.canSubmit(selectedIDs: ["a"], freeformText: ""))
        #expect(strict.validationMessage(selectedIDs: [], freeformText: "") == "Select at least 1 option")

        let freeform = AIQuestionSelectionPolicy(mode: .single, allowsFreeform: true, minSelections: 1)
        #expect(!freeform.canSubmit(selectedIDs: [], freeformText: "   "))
        #expect(freeform.canSubmit(selectedIDs: [], freeformText: "Use staging"))
        #expect(freeform.validationMessage(selectedIDs: [], freeformText: "") == "Select an option or enter a response")
        #expect(freeform.validationMessage(selectedIDs: [], freeformText: "Use staging") == nil)
    }

    @Test("Response summary joins selected option titles and freeform text")
    func responseSummary() {
        let policy = AIQuestionSelectionPolicy(mode: .multiple, allowsFreeform: true)
        let summary = policy.responseSummary(
            selectedIDs: ["a", "c"],
            options: sampleOptions,
            freeformText: "With canary",
            status: .submitted
        )
        #expect(summary == "Alpha, Gamma, With canary")
        #expect(
            policy.responseSummary(
                selectedIDs: ["a"],
                options: sampleOptions,
                freeformText: "",
                status: .skipped
            ) == "Skipped"
        )
    }

    @Test("AIQuestionResponse reports whether an answer is present")
    func responseHasAnswer() {
        #expect(!AIQuestionResponse().hasAnswer)
        #expect(!AIQuestionResponse(freeformText: "  \n ").hasAnswer)
        #expect(AIQuestionResponse(selectedOptionIDs: ["a"]).hasAnswer)
        #expect(AIQuestionResponse(freeformText: "Custom").hasAnswer)
    }
}

@Suite("AICheckpoint formatting and state helpers")
struct AICheckpointFormattingTests {
    @Test("Checkpoint statuses carry labels, icons, and active flags")
    func statusMetadata() {
        #expect(AICheckpointStatus.saved.label == "Saved")
        #expect(AICheckpointStatus.current.label == "Current")
        #expect(AICheckpointStatus.restored.label == "Restored")
        #expect(AICheckpointStatus.branched.label == "Branched")

        #expect(!AICheckpointStatus.saved.isActive)
        #expect(AICheckpointStatus.current.isActive)
        #expect(AICheckpointStatus.restored.isActive)
        #expect(!AICheckpointStatus.branched.isActive)
    }

    @Test("Relative timestamp formats seconds, minutes, hours, and days")
    func relativeTimestamps() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(AICheckpointFormatting.relativeTimestamp(for: now.addingTimeInterval(-15), relativeTo: now) == "Just now")
        #expect(AICheckpointFormatting.relativeTimestamp(for: now.addingTimeInterval(-300), relativeTo: now) == "5m ago")
        #expect(AICheckpointFormatting.relativeTimestamp(for: now.addingTimeInterval(-7200), relativeTo: now) == "2h ago")
        #expect(AICheckpointFormatting.relativeTimestamp(for: now.addingTimeInterval(-86400 * 3), relativeTo: now) == "3d ago")
        let older = AICheckpointFormatting.relativeTimestamp(for: now.addingTimeInterval(-86400 * 14), relativeTo: now)
        #expect(!older.isEmpty)
        #expect(!older.hasSuffix("ago"))
    }

    @Test("Message count labels handle nil, zero, singular, and plural")
    func messageCountLabels() {
        #expect(AICheckpointFormatting.messageCountLabel(nil) == nil)
        #expect(AICheckpointFormatting.messageCountLabel(0) == "No messages")
        #expect(AICheckpointFormatting.messageCountLabel(-4) == "No messages")
        #expect(AICheckpointFormatting.messageCountLabel(1) == "1 message")
        #expect(AICheckpointFormatting.messageCountLabel(12) == "12 messages")
    }

    @Test("Available actions omit restore when checkpoint is current")
    func availableActions() {
        #expect(AICheckpointFormatting.availableActions(for: .saved) == [.restore, .branch, .inspect])
        #expect(AICheckpointFormatting.availableActions(for: .current) == [.branch, .inspect])
        #expect(AICheckpointFormatting.availableActions(for: .restored, canInspect: false) == [.restore, .branch])
    }

    @Test("Action state transitions update status only for restore and branch")
    func actionTransitions() {
        #expect(AICheckpointFormatting.nextStatus(after: .restore, from: .saved) == .restored)
        #expect(AICheckpointFormatting.nextStatus(after: .branch, from: .saved) == .branched)
        #expect(AICheckpointFormatting.nextStatus(after: .inspect, from: .saved) == .saved)
        #expect(AICheckpointFormatting.nextStatus(after: .inspect, from: .current) == .current)
    }

    @Test("Accessibility summary includes label, status, branch, count, and timestamp")
    func accessibilitySummary() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let metadata = AICheckpointMetadata(
            id: "cp-1",
            label: "Before refactor",
            timestamp: now.addingTimeInterval(-120),
            messageCount: 6,
            branchName: "main",
            status: .saved
        )
        let summary = AICheckpointFormatting.accessibilitySummary(for: metadata, relativeTo: now)
        #expect(summary == "Checkpoint: Before refactor, Saved, Branch main, 6 messages, 2m ago")
    }
}
