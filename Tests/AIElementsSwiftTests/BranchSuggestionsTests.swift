import SwiftUI
import Testing
@testable import AIElementsSwift

@Suite("Branch navigation rules")
struct AIBranchNavigationTests {
    @Test("Negative and zero counts clamp to empty")
    func emptyCounts() {
        #expect(AIBranchNavigation.clampedCount(-3) == 0)
        #expect(AIBranchNavigation.clampedCount(0) == 0)
        #expect(AIBranchNavigation.clampedCount(4) == 4)
        #expect(AIBranchNavigation.displayPosition(selection: 0, count: 0) == 0)
        #expect(AIBranchNavigation.valueLabel(selection: 0, count: 0) == "0 / 0")
        #expect(AIBranchNavigation.accessibilityValue(selection: 0, count: 0) == "No branches")
    }

    @Test("Selections clamp to the available branch range")
    func selectionClamping() {
        #expect(AIBranchNavigation.clampedSelection(-5, count: 3) == 0)
        #expect(AIBranchNavigation.clampedSelection(0, count: 3) == 0)
        #expect(AIBranchNavigation.clampedSelection(2, count: 3) == 2)
        #expect(AIBranchNavigation.clampedSelection(9, count: 3) == 2)
        #expect(AIBranchNavigation.clampedSelection(9, count: 0) == 0)
    }

    @Test("Previous and next targets stop at the boundaries")
    func navigationBoundaries() {
        #expect(AIBranchNavigation.previousTarget(selection: 0, count: 3) == nil)
        #expect(AIBranchNavigation.previousTarget(selection: 1, count: 3) == 0)
        #expect(AIBranchNavigation.previousTarget(selection: 2, count: 3) == 1)
        #expect(AIBranchNavigation.nextTarget(selection: 0, count: 3) == 1)
        #expect(AIBranchNavigation.nextTarget(selection: 1, count: 3) == 2)
        #expect(AIBranchNavigation.nextTarget(selection: 2, count: 3) == nil)
        #expect(AIBranchNavigation.previousTarget(selection: 0, count: 0) == nil)
        #expect(AIBranchNavigation.nextTarget(selection: 0, count: 0) == nil)
        #expect(AIBranchNavigation.previousTarget(selection: 0, count: 1) == nil)
        #expect(AIBranchNavigation.nextTarget(selection: 0, count: 1) == nil)
    }

    @Test("Boundary availability matches navigation targets")
    func boundaryAvailability() {
        #expect(AIBranchNavigation.canGoPrevious(selection: 0, count: 3) == false)
        #expect(AIBranchNavigation.canGoPrevious(selection: 1, count: 3) == true)
        #expect(AIBranchNavigation.canGoNext(selection: 1, count: 3) == true)
        #expect(AIBranchNavigation.canGoNext(selection: 2, count: 3) == false)
        #expect(AIBranchNavigation.canGoPrevious(selection: 0, count: 0) == false)
        #expect(AIBranchNavigation.canGoNext(selection: 0, count: 0) == false)
    }

    @Test("Out-of-range stored selections still navigate from the clamped edge")
    func outOfRangeNavigation() {
        #expect(AIBranchNavigation.previousTarget(selection: 99, count: 3) == 1)
        #expect(AIBranchNavigation.nextTarget(selection: 99, count: 3) == nil)
        #expect(AIBranchNavigation.nextTarget(selection: -4, count: 3) == 1)
        #expect(AIBranchNavigation.previousTarget(selection: -4, count: 3) == nil)
    }

    @Test("Displayed labels are one-based and stay within range")
    func displayLabels() {
        #expect(AIBranchNavigation.displayPosition(selection: 0, count: 3) == 1)
        #expect(AIBranchNavigation.displayPosition(selection: 1, count: 3) == 2)
        #expect(AIBranchNavigation.displayPosition(selection: 2, count: 3) == 3)
        #expect(AIBranchNavigation.displayPosition(selection: 99, count: 3) == 3)
        #expect(AIBranchNavigation.valueLabel(selection: 1, count: 3) == "2 / 3")
        #expect(AIBranchNavigation.accessibilityValue(selection: 1, count: 3) == "Branch 2 of 3")
    }

    @Test("Summary lookup returns the selected metadata or nil")
    func summaryLookup() {
        let summaries = [
            AIBranchSummary(title: "First", detail: "Initial plan"),
            AIBranchSummary(title: "Second")
        ]
        #expect(AIBranchNavigation.summary(for: 0, in: summaries)?.title == "First")
        #expect(AIBranchNavigation.summary(for: 0, in: summaries)?.detail == "Initial plan")
        #expect(AIBranchNavigation.summary(for: 1, in: summaries)?.title == "Second")
        #expect(AIBranchNavigation.summary(for: 1, in: summaries)?.detail == nil)
        #expect(AIBranchNavigation.summary(for: 2, in: summaries) == nil)
        #expect(AIBranchNavigation.summary(for: -1, in: summaries) == nil)
        #expect(AIBranchNavigation.summary(for: 0, in: []) == nil)
    }

    @Test("Branch summaries compare by value")
    func summaryEquality() {
        #expect(AIBranchSummary(title: "Same", detail: "Detail") == AIBranchSummary(title: "Same", detail: "Detail"))
        #expect(AIBranchSummary(title: "A") != AIBranchSummary(title: "B"))
        #expect(AIBranchSummary(title: "A") != AIBranchSummary(title: "A", detail: "Extra"))
    }

    @MainActor
    @Test("Branch view constructs with navigation and summaries")
    func branchViewConstruction() {
        let plain = AIBranch(count: 3, selection: .constant(1))
        _ = plain.body
        let summarized = AIBranch(
            count: 3,
            selection: .constant(2),
            summaries: [AIBranchSummary(title: "First"), AIBranchSummary(title: "Second")],
            onSelect: { _ in }
        )
        _ = summarized.body
    }
}

@Suite("Suggestion models and flow layout")
struct AISuggestionsTests {
    @Test("Suggestions default their stable identifier to the title")
    func suggestionIdentity() {
        let defaulted = AISuggestion(title: "Summarize")
        #expect(defaulted.id == "Summarize")
        #expect(defaulted.title == "Summarize")
        #expect(defaulted.icon == nil)

        let explicit = AISuggestion(id: "summarize-action", title: "Summarize", icon: .fileText)
        #expect(explicit.id == "summarize-action")
        #expect(explicit.icon == .fileText)
        #expect(defaulted != explicit)
    }

    @Test("Suggestions compare by value")
    func suggestionEquality() {
        #expect(AISuggestion(title: "Same") == AISuggestion(id: "Same", title: "Same"))
        #expect(AISuggestion(title: "A") != AISuggestion(title: "B"))
        #expect(AISuggestion(title: "A", icon: .check) != AISuggestion(title: "A", icon: .search))
    }

    @Test("Layout variants remain distinguishable")
    func layoutVariants() {
        #expect(AISuggestionsLayout.horizontal != AISuggestionsLayout.wrapping)
        #expect(AISuggestionsLayout.horizontal == .horizontal)
        #expect(AISuggestionsLayout.wrapping == .wrapping)
    }

    @Test("Empty flow layout has zero size")
    func emptyFlowLayout() {
        let result = AIFlowLayoutEngine.layout(sizes: [], maxWidth: 200, spacing: 8)
        #expect(result.origins.isEmpty)
        #expect(result.size == .zero)
    }

    @Test("Single item sits at the origin with its own size")
    func singleFlowLayout() {
        let result = AIFlowLayoutEngine.layout(sizes: [CGSize(width: 80, height: 44)], maxWidth: 200, spacing: 8)
        #expect(result.origins == [CGPoint(x: 0, y: 0)])
        #expect(result.size == CGSize(width: 80, height: 44))
    }

    @Test("Items that fit stay on one row with spacing between them")
    func singleRowFlowLayout() {
        let sizes = [
            CGSize(width: 60, height: 44),
            CGSize(width: 70, height: 44),
            CGSize(width: 50, height: 44)
        ]
        let result = AIFlowLayoutEngine.layout(sizes: sizes, maxWidth: 300, spacing: 8)
        #expect(result.origins == [
            CGPoint(x: 0, y: 0),
            CGPoint(x: 68, y: 0),
            CGPoint(x: 146, y: 0)
        ])
        #expect(result.size == CGSize(width: 196, height: 44))
    }

    @Test("Items wrap onto rows using the maximum width and row height")
    func wrappingFlowLayout() {
        let sizes = [
            CGSize(width: 110, height: 44),
            CGSize(width: 110, height: 44),
            CGSize(width: 60, height: 52),
            CGSize(width: 90, height: 40)
        ]
        let result = AIFlowLayoutEngine.layout(sizes: sizes, maxWidth: 250, spacing: 10)
        #expect(result.origins == [
            CGPoint(x: 0, y: 0),
            CGPoint(x: 120, y: 0),
            CGPoint(x: 0, y: 54),
            CGPoint(x: 70, y: 54)
        ])
        #expect(result.size == CGSize(width: 240, height: 106))
    }

    @Test("A chip wider than the row stays alone and following chips wrap")
    func oversizedFirstItem() {
        let sizes = [
            CGSize(width: 150, height: 44),
            CGSize(width: 30, height: 20)
        ]
        let result = AIFlowLayoutEngine.layout(sizes: sizes, maxWidth: 100, spacing: 5)
        #expect(result.origins == [
            CGPoint(x: 0, y: 0),
            CGPoint(x: 0, y: 49)
        ])
        #expect(result.size == CGSize(width: 150, height: 69))
    }

    @Test("Infinite width never wraps and spacing is clamped non-negative")
    func infiniteWidthAndNegativeSpacing() {
        let sizes = [
            CGSize(width: 100, height: 44),
            CGSize(width: 100, height: 44)
        ]
        let infinite = AIFlowLayoutEngine.layout(sizes: sizes, maxWidth: .infinity, spacing: 8)
        #expect(infinite.origins == [CGPoint(x: 0, y: 0), CGPoint(x: 108, y: 0)])
        #expect(infinite.size == CGSize(width: 208, height: 44))

        let negativeSpacing = AIFlowLayoutEngine.layout(sizes: sizes, maxWidth: 300, spacing: -12)
        #expect(negativeSpacing.origins == [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0)])
        #expect(negativeSpacing.size == CGSize(width: 200, height: 44))
    }

    @Test("Negative item sizes are treated as zero")
    func negativeSizes() {
        let result = AIFlowLayoutEngine.layout(
            sizes: [CGSize(width: -10, height: -5), CGSize(width: 40, height: 30)],
            maxWidth: 200,
            spacing: 8
        )
        #expect(result.origins == [CGPoint(x: 0, y: 0), CGPoint(x: 8, y: 0)])
        #expect(result.size == CGSize(width: 48, height: 30))
    }

    @MainActor
    @Test("Suggestions view constructs for horizontal and wrapping layouts")
    func suggestionsViewConstruction() {
        let suggestions = [
            AISuggestion(title: "One", icon: .fileText),
            AISuggestion(title: "Two", icon: .check)
        ]
        let horizontal = AISuggestions(suggestions: suggestions, layout: .horizontal) { _ in }
        _ = horizontal.body
        let wrapping = AISuggestions(suggestions: suggestions, layout: .wrapping) { _ in }
        _ = wrapping.body
    }
}
