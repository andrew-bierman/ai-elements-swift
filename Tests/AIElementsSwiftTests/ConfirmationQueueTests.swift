import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Approval state machine")
struct AIApprovalStateTests {
    @Test("Labels describe the approval lifecycle")
    func labels() {
        #expect(AIApprovalState.pending.label == "Awaiting approval")
        #expect(AIApprovalState.approved.label == "Approved")
        #expect(AIApprovalState.denied.label == "Denied")
        #expect(AIApprovalState.responded.label == "Responded")
    }

    @Test("Pending accepts every decision")
    func transitionsFromPending() {
        #expect(AIApprovalState.pending.transition(.approve) == .approved)
        #expect(AIApprovalState.pending.transition(.deny) == .denied)
        #expect(AIApprovalState.pending.transition(.respond) == .responded)
    }

    @Test("Terminal states reject further transitions")
    func terminalStates() {
        #expect(AIApprovalState.approved.isTerminal)
        #expect(AIApprovalState.denied.isTerminal)
        #expect(AIApprovalState.responded.isTerminal)
        #expect(!AIApprovalState.pending.isTerminal)
        #expect(AIApprovalState.approved.transition(.deny) == nil)
        #expect(AIApprovalState.denied.transition(.approve) == nil)
        #expect(AIApprovalState.responded.transition(.approve) == nil)
    }

    @Test("Every state has a distinct SF Symbol")
    func icons() {
        let icons = AIApprovalState.allCases.map(\.iconName)
        #expect(icons.count == Set(icons).count)
        #expect(AIApprovalState.pending.iconName == .clock)
        #expect(AIApprovalState.approved.iconName == .circleCheckBig)
        #expect(AIApprovalState.denied.iconName == .circleX)
    }

    @Test("Actions carry accessibility labels")
    func actionLabels() {
        #expect(AIApprovalAction.approve.label == "Approve")
        #expect(AIApprovalAction.deny.label == "Deny")
        #expect(AIApprovalAction.respond.label == "Send response")
    }
}

@Suite("Confirmation risk and parameters")
struct AIConfirmationContentTests {
    @Test("Risk levels are labelled and ordered")
    func riskLabels() {
        #expect(AIConfirmationRiskLevel.none.label == "No risk")
        #expect(AIConfirmationRiskLevel.low.label == "Low risk")
        #expect(AIConfirmationRiskLevel.medium.label == "Medium risk")
        #expect(AIConfirmationRiskLevel.high.label == "High risk")
        #expect(!AIConfirmationRiskLevel.none.isElevated)
        #expect(!AIConfirmationRiskLevel.low.isElevated)
        #expect(AIConfirmationRiskLevel.medium.isElevated)
        #expect(AIConfirmationRiskLevel.high.isElevated)
    }

    @Test("Risk levels always ship a summary")
    func riskSummaries() {
        for level in AIConfirmationRiskLevel.allCases {
            #expect(!level.summary.isEmpty)
        }
    }

    @Test("Sensitive parameters are masked")
    func sensitiveParameters() {
        let parameter = AIConfirmationParameter(name: "token", value: "sk-live-9f3", isSensitive: true)
        #expect(parameter.displayValue != "sk-live-9f3")
        #expect(parameter.displayValue == "••••••")
        #expect(parameter.id == "token")
    }

    @Test("Parameter identifiers are unique per name")
    func parameterIdentifiers() {
        let first = AIConfirmationParameter(name: "path", value: "/a")
        let second = AIConfirmationParameter(name: "path", value: "/b")
        #expect(first.id == second.id)
        #expect(first != second)
    }
}

@Suite("Queue status and actions")
struct AIQueueActionTests {
    private var items: [AIQueueItem] {
        [
            AIQueueItem(id: "a", title: "First"),
            AIQueueItem(id: "b", title: "Second"),
            AIQueueItem(id: "c", title: "Third")
        ]
    }

    @Test("Statuses are labelled")
    func statusLabels() {
        #expect(AIQueueStatus.queued.label == "Queued")
        #expect(AIQueueStatus.running.label == "Running")
        #expect(AIQueueStatus.completed.label == "Completed")
        #expect(AIQueueStatus.failed.label == "Failed")
        #expect(AIQueueStatus.cancelled.label == "Cancelled")
    }

    @Test("Moving an item up swaps it with its predecessor")
    func moveUp() {
        let moved = AIQueueActions.moving(items, id: "b", offset: -1)
        #expect(moved.map(\.id) == ["b", "a", "c"])
    }

    @Test("Moving an item down swaps it with its successor")
    func moveDown() {
        let moved = AIQueueActions.moving(items, id: "b", offset: 1)
        #expect(moved.map(\.id) == ["a", "c", "b"])
    }

    @Test("Moves are clamped to the bounds of the queue")
    func clampedMoves() {
        #expect(AIQueueActions.moving(items, id: "a", offset: -1).map(\.id) == ["a", "b", "c"])
        #expect(AIQueueActions.moving(items, id: "c", offset: 1).map(\.id) == ["a", "b", "c"])
        #expect(AIQueueActions.moving(items, from: 0, to: 99).map(\.id) == ["b", "c", "a"])
    }

    @Test("Unknown items never move the queue")
    func unknownItem() {
        #expect(AIQueueActions.moving(items, id: "z", offset: -1).map(\.id) == ["a", "b", "c"])
        #expect(AIQueueActions.promoting(items, id: "z").map(\.id) == ["a", "b", "c"])
    }

    @Test("Running now promotes the item to the front")
    func promote() {
        #expect(AIQueueActions.promoting(items, id: "c").map(\.id) == ["c", "a", "b"])
    }

    @Test("Cancelling removes only the selected item")
    func remove() {
        #expect(AIQueueActions.removing(items, id: "b").map(\.id) == ["a", "c"])
        #expect(AIQueueActions.removing(items, id: "z").count == 3)
    }

    @Test("Clearing empties the queue")
    func clear() {
        #expect(AIQueueActions.clearing(items).isEmpty)
    }

    @Test("The next item to run is the first queued one")
    func nextUp() {
        let mixed = [
            AIQueueItem(id: "a", title: "First", status: .completed),
            AIQueueItem(id: "b", title: "Second", status: .queued),
            AIQueueItem(id: "c", title: "Third", status: .queued)
        ]
        #expect(AIQueueActions.nextUp(mixed)?.id == "b")
        #expect(AIQueueActions.nextUp([]) == nil)
        #expect(AIQueueActions.nextUp([AIQueueItem(id: "d", title: "Done", status: .running)]) == nil)
    }

    @Test("Pending and per-status counts are reported")
    func counts() {
        let mixed = [
            AIQueueItem(id: "a", title: "First", status: .queued),
            AIQueueItem(id: "b", title: "Second", status: .queued),
            AIQueueItem(id: "c", title: "Third", status: .running)
        ]
        #expect(AIQueueActions.pendingCount(mixed) == 2)
        #expect(AIQueueActions.pendingCount([]) == 0)
        #expect(AIQueueActions.counts(mixed)[.queued] == 2)
        #expect(AIQueueActions.counts(mixed)[.running] == 1)
        #expect(AIQueueActions.counts(mixed)[.failed] == nil)
    }

    @Test("Every status has a distinct SF Symbol")
    func statusIcons() {
        let icons = AIQueueStatus.allCases.map(\.iconName)
        #expect(icons.count == Set(icons).count)
        #expect(AIQueueStatus.queued.iconName == .circle)
        #expect(AIQueueStatus.running.iconName == .clock)
        #expect(AIQueueStatus.completed.iconName == .circleCheckBig)
        #expect(AIQueueStatus.failed.iconName == .circleX)
        #expect(AIQueueStatus.cancelled.iconName == .x)
    }
}
