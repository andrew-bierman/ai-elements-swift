import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Sources deduplication and domain grouping")
struct AISourcesGrouperTests {
    private var sampleSources: [AICitationSource] {
        [
            AICitationSource(title: "HIG Materials", url: URL(string: "https://developer.apple.com/design/hig")!, snippet: "Materials"),
            AICitationSource(title: "Duplicate HIG", url: URL(string: "https://DEVELOPER.APPLE.COM/design/hig")!, snippet: "Duplicate"),
            AICitationSource(title: "SwiftUI Docs", url: URL(string: "https://developer.apple.com/documentation/swiftui")!, snippet: "SwiftUI"),
            AICitationSource(title: "Swift Testing", url: URL(string: "https://www.swift.org/testing")!, snippet: "Testing")
        ]
    }

    @Test("Deduplicates sources by normalized URL while preserving order")
    func deduplicatesSources() {
        let deduped = AISourcesGrouper.deduplicated(sampleSources)
        #expect(deduped.count == 3)
        #expect(deduped.map(\.title) == ["HIG Materials", "SwiftUI Docs", "Swift Testing"])
    }

    @Test("Groups deduplicated sources by domain in deterministic first-seen order")
    func groupsByDomain() {
        let groups = AISourcesGrouper.groupedByDomain(sampleSources)
        #expect(groups.map(\.domain) == ["developer.apple.com", "swift.org"])
        #expect(groups[0].count == 2)
        #expect(groups[1].count == 1)
        #expect(AISourcesGrouper.uniqueDomains(sampleSources) == ["developer.apple.com", "swift.org"])
    }

    @Test("Computes domain badge overflow and summary labels cleanly")
    func overflowAndSummary() {
        let split = AISourcesGrouper.overflowDomains(["a.com", "b.com", "c.com", "d.com", "e.com"], limit: 3)
        #expect(split.visible == ["a.com", "b.com", "c.com"])
        #expect(split.overflowCount == 2)

        let noOverflow = AISourcesGrouper.overflowDomains(["a.com", "b.com"], limit: 3)
        #expect(noOverflow.visible == ["a.com", "b.com"])
        #expect(noOverflow.overflowCount == 0)

        #expect(AISourcesGrouper.summaryLabel(sourceCount: 0, domainCount: 0) == "No sources")
        #expect(AISourcesGrouper.summaryLabel(sourceCount: 1, domainCount: 1) == "1 source")
        #expect(AISourcesGrouper.summaryLabel(sourceCount: 3, domainCount: 1) == "3 sources")
        #expect(AISourcesGrouper.summaryLabel(sourceCount: 4, domainCount: 2) == "4 sources · 2 domains")
    }
}

@Suite("Chain of thought step metadata and summaries")
struct AIChainOfThoughtTests {
    @Test("Step kinds and statuses expose distinct icons and non-empty labels")
    func kindAndStatusMetadata() {
        let kindIcons = AIChainOfThoughtStepKind.allCases.map(\.iconName)
        #expect(kindIcons.count == Set(kindIcons).count)
        #expect(AIChainOfThoughtStepKind.allCases.allSatisfy { !$0.label.isEmpty })

        let statusIcons = AIChainOfThoughtStatus.allCases.map(\.iconName)
        #expect(statusIcons.count == Set(statusIcons).count)
        #expect(AIChainOfThoughtStatus.allCases.allSatisfy { !$0.label.isEmpty })
    }

    @Test("Summarizes active and completed timelines with source deduplication")
    func summarizesTimeline() {
        let sourceA = AICitationSource(title: "Doc A", url: URL(string: "https://example.com/a")!, snippet: "A")
        let sourceB = AICitationSource(title: "Doc B", url: URL(string: "https://example.org/b")!, snippet: "B")

        let steps = [
            AIChainOfThoughtStep(
                id: "1",
                title: "Search docs",
                kind: .search,
                status: .completed,
                searchQueries: ["liquid glass", "   ", "swift testing"],
                sources: [sourceA],
                duration: 0.4
            ),
            AIChainOfThoughtStep(
                id: "2",
                title: "Verify sources",
                kind: .verify,
                status: .running,
                sources: [sourceA, sourceB],
                duration: 0.6
            )
        ]

        let summary = AIChainOfThoughtFormatter.summarize(steps)
        #expect(summary.totalSteps == 2)
        #expect(summary.completedSteps == 1)
        #expect(summary.runningSteps == 1)
        #expect(summary.failedSteps == 0)
        #expect(summary.totalQueries == 2)
        #expect(summary.totalSources == 2)
        #expect(summary.totalDuration == 1.0)
        #expect(summary.isActive)
        #expect(summary.headline == "Researching… (1 of 2 steps)")
        #expect(summary.detailSummary == "2 queries · 2 sources")
    }

    @Test("Handles empty timelines and invalid durations safely")
    func emptyAndInvalidDurations() {
        let empty = AIChainOfThoughtFormatter.summarize([])
        #expect(empty.headline == "No research steps")
        #expect(empty.detailSummary == nil)
        #expect(empty.totalDuration == nil)

        #expect(AIChainOfThoughtFormatter.durationLabel(nil) == nil)
        #expect(AIChainOfThoughtFormatter.durationLabel(-1) == nil)
        #expect(AIChainOfThoughtFormatter.durationLabel(.nan) == nil)
        #expect(AIChainOfThoughtFormatter.durationLabel(.infinity) == nil)
        #expect(AIChainOfThoughtFormatter.durationLabel(0.35) == "350ms")
        #expect(AIChainOfThoughtFormatter.durationLabel(4.2) == "4.2s")
        #expect(AIChainOfThoughtFormatter.durationLabel(125) == "2m 5s")
    }

    @Test("Builds readable VoiceOver step labels")
    func accessibilityLabels() {
        let step = AIChainOfThoughtStep(
            id: "1",
            title: "Query release notes",
            kind: .search,
            status: .completed,
            duration: 0.5
        )
        #expect(AIChainOfThoughtFormatter.accessibilityStepLabel(step) == "Search: Query release notes, Completed, Duration 500ms")
    }
}
