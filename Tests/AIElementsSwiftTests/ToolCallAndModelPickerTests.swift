import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Tool call status, category, and argument models")
struct AIToolCallModelTests {
    @Test("Every tool call status has a label and distinct SF Symbol")
    func statusMetadata() {
        let icons = AIToolCallStatus.allCases.map(\.iconName)
        #expect(icons.count == Set(icons).count)
        #expect(AIToolCallStatus.allCases.allSatisfy { !$0.label.isEmpty })

        #expect(AIToolCallStatus.running.isActive)
        #expect(AIToolCallStatus.awaitingApproval.isActive)
        #expect(!AIToolCallStatus.queued.isActive)
        #expect(!AIToolCallStatus.completed.isActive)

        #expect(AIToolCallStatus.completed.isTerminal)
        #expect(AIToolCallStatus.failed.isTerminal)
        #expect(AIToolCallStatus.cancelled.isTerminal)
        #expect(!AIToolCallStatus.running.isTerminal)
    }

    @Test("Bridges all foundational AIToolState cases")
    func bridgesToolState() {
        #expect(AIToolCallStatus(toolState: .pending) == .queued)
        #expect(AIToolCallStatus(toolState: .running) == .running)
        #expect(AIToolCallStatus(toolState: .completed) == .completed)
        #expect(AIToolCallStatus(toolState: .failed) == .failed)
        #expect(AIToolCallStatus(toolState: .cancelled) == .cancelled)
    }

    @Test("Categories expose unique semantic icons and labels")
    func categoryMetadata() {
        let icons = AIToolCallCategory.allCases.map(\.iconName)
        #expect(icons.count == Set(icons).count)
        #expect(AIToolCallCategory.allCases.allSatisfy { !$0.label.isEmpty })
    }

    @Test("Sensitive tool arguments mask their values")
    func argumentMasking() {
        let secret = AIToolCallArgument(name: "token", value: "sk-live-123", isSensitive: true)
        #expect(secret.id == "token")
        #expect(secret.displayValue == "••••••")

        let plain = AIToolCallArgument(name: "query", value: "SwiftUI")
        #expect(plain.displayValue == "SwiftUI")
    }
}

@Suite("Tool call formatter and group summaries")
struct AIToolCallFormatterTests {
    @Test("Formats valid durations and rejects invalid host values")
    func durationFormatting() {
        #expect(AIToolCallFormatter.durationLabel(nil) == nil)
        #expect(AIToolCallFormatter.durationLabel(-0.5) == nil)
        #expect(AIToolCallFormatter.durationLabel(.nan) == nil)
        #expect(AIToolCallFormatter.durationLabel(.infinity) == nil)
        #expect(AIToolCallFormatter.durationLabel(0.25) == "250ms")
        #expect(AIToolCallFormatter.durationLabel(3.46) == "3.5s")
        #expect(AIToolCallFormatter.durationLabel(125.0) == "2m 5s")
    }

    @Test("Pretty-prints valid JSON objects and arrays while rejecting plain text")
    func jsonFormatting() {
        let pretty = AIToolCallFormatter.prettyPrintedJSON("{\"b\":2,\"a\":1}")
        #expect(pretty != nil)
        #expect(pretty?.contains("\"a\" : 1") == true)
        #expect(AIToolCallFormatter.detectLanguage(for: "{\"ok\":true}") == .json)
        #expect(AIToolCallFormatter.detectLanguage(for: "[1, 2, 3]") == .json)
        #expect(AIToolCallFormatter.prettyPrintedJSON("plain output") == nil)
        #expect(AIToolCallFormatter.detectLanguage(for: "plain output") == .plainText)
    }

    @Test("Truncates long output to maxLines and reports hidden line count")
    func outputTruncation() {
        let empty = AIToolCallFormatter.truncatedPreview("", maxLines: 4)
        #expect(!empty.isTruncated)
        #expect(empty.totalLineCount == 0)

        let short = AIToolCallFormatter.truncatedPreview("one\ntwo\nthree", maxLines: 3)
        #expect(!short.isTruncated)
        #expect(short.hiddenLineCount == 0)
        #expect(short.totalLineCount == 3)

        let long = AIToolCallFormatter.truncatedPreview("1\n2\n3\n4\n5", maxLines: 2)
        #expect(long.isTruncated)
        #expect(long.text == "1\n2")
        #expect(long.hiddenLineCount == 3)
        #expect(long.totalLineCount == 5)
    }

    @Test("Summarizes tool call groups and aggregates valid durations")
    func groupSummary() {
        let empty = AIToolCallFormatter.summarize([])
        #expect(empty.headline == "No tool calls")
        #expect(empty.statusSummary == "Idle")
        #expect(empty.totalDuration == nil)

        let allDone = AIToolCallFormatter.summarize([.completed, .completed], durations: [0.4, 0.6])
        #expect(allDone.headline == "2 tool calls")
        #expect(allDone.statusSummary == "All completed")
        #expect(allDone.totalDuration == 1.0)

        let mixed = AIToolCallFormatter.summarize(
            [.completed, .running, .failed, .queued],
            durations: [1.0, nil, -2.0, .nan]
        )
        #expect(mixed.headline == "4 tool calls")
        #expect(mixed.completedCount == 1)
        #expect(mixed.runningCount == 1)
        #expect(mixed.failedCount == 1)
        #expect(mixed.pendingCount == 1)
        #expect(mixed.statusSummary == "1 running · 1 completed · 1 failed · 1 pending")
        #expect(mixed.totalDuration == 1.0)
    }

    @Test("Builds readable VoiceOver accessibility summaries")
    func accessibilitySummary() {
        let text = AIToolCallFormatter.accessibilitySummary(
            name: "search_docs",
            category: .search,
            status: .completed,
            summary: "5 hits",
            duration: 0.42
        )
        #expect(text == "Search: search_docs, 5 hits, Completed, Duration 420ms")
    }
}

@Suite("Model picker catalog filtering, grouping, and formatting")
struct AIModelCatalogTests {
    private var sampleModels: [AIModelOption] {
        [
            AIModelOption(
                id: "gemini-neon",
                name: "Gemini Neon",
                provider: "Google",
                subtitle: "Deep reasoning",
                contextWindowTokens: 1_000_000,
                capabilities: [.reasoning, .code, .vision, .longContext],
                badge: "XHigh",
                isRecommended: true
            ),
            AIModelOption(
                id: "claude-sonnet",
                name: "Claude Sonnet",
                provider: "Anthropic",
                subtitle: "Balanced coding",
                contextWindowTokens: 200_000,
                capabilities: [.reasoning, .code, .tools]
            ),
            AIModelOption(
                id: "gemini-flash",
                name: "Gemini Flash",
                provider: "Google",
                subtitle: "Low latency",
                contextWindowTokens: 1_000_000,
                capabilities: [.fast, .vision]
            ),
            AIModelOption(
                id: "local-mlx",
                name: "Local MLX",
                provider: "On-Device",
                contextWindowTokens: 32_768,
                capabilities: [.code],
                disabledReason: "Not downloaded"
            )
        ]
    }

    @Test("Capabilities expose unique labels and non-empty SF Symbols")
    func capabilityMetadata() {
        let labels = AIModelCapability.allCases.map(\.label)
        #expect(labels.count == Set(labels).count)
        #expect(AIModelCapability.allCases.allSatisfy { !$0.systemName.isEmpty })
    }

    @Test("Formats context window capacities cleanly")
    func contextWindowFormatting() {
        #expect(AIModelCatalog.formatContextWindow(nil) == nil)
        #expect(AIModelCatalog.formatContextWindow(0) == nil)
        #expect(AIModelCatalog.formatContextWindow(-100) == nil)
        #expect(AIModelCatalog.formatContextWindow(512) == "512")
        #expect(AIModelCatalog.formatContextWindow(8_192) == "8K")
        #expect(AIModelCatalog.formatContextWindow(128_000) == "128K")
        #expect(AIModelCatalog.formatContextWindow(200_000) == "200K")
        #expect(AIModelCatalog.formatContextWindow(1_000_000) == "1M")
        #expect(AIModelCatalog.formatContextWindow(1_500_000) == "1.5M")
        #expect(AIModelCatalog.formatContextWindow(2_000_000) == "2M")
    }

    @Test("Filters by multi-term query, capability set, and availability")
    func catalogFiltering() {
        let byQuery = AIModelCatalog.filter(sampleModels, query: "google vision")
        #expect(byQuery.map(\.id) == ["gemini-neon", "gemini-flash"])

        let byCaps = AIModelCatalog.filter(sampleModels, requiredCapabilities: [.reasoning, .tools])
        #expect(byCaps.map(\.id) == ["claude-sonnet"])

        let availableOnly = AIModelCatalog.filter(sampleModels, includeDisabled: false)
        #expect(!availableOnly.contains(where: { $0.id == "local-mlx" }))
        #expect(availableOnly.count == 3)
    }

    @Test("Groups models by provider in deterministic first-seen order")
    func providerGrouping() {
        let groups = AIModelCatalog.groupedByProvider(sampleModels)
        #expect(groups.map(\.provider) == ["Google", "Anthropic", "On-Device"])
        #expect(groups[0].models.map(\.id) == ["gemini-neon", "gemini-flash"])
        #expect(groups[1].models.map(\.id) == ["claude-sonnet"])
        #expect(groups[2].models.map(\.id) == ["local-mlx"])
    }

    @Test("Pins available recent models without duplicates or unknown IDs")
    func recentPinning() {
        let recents = AIModelCatalog.pinnedRecents(
            sampleModels,
            recentIDs: ["claude-sonnet", "missing", "local-mlx", "claude-sonnet", "gemini-neon"]
        )
        #expect(recents.map(\.id) == ["claude-sonnet", "gemini-neon"])
    }

    @Test("Detects unknown custom model selections without fabricating options")
    func unknownSelectionDetection() {
        #expect(!AIModelCatalog.isUnknownSelection(in: sampleModels, selectedID: "gemini-neon"))
        #expect(!AIModelCatalog.isUnknownSelection(in: sampleModels, selectedID: ""))
        #expect(AIModelCatalog.isUnknownSelection(in: sampleModels, selectedID: "custom-finetune-v1"))
    }
}
