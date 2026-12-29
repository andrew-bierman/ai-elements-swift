import Foundation
import Testing
@testable import AIElementsSwift

@Suite("AIContextBreakdown token accounting")
struct AIContextBreakdownTests {
    @Test("Used and remaining sum to capacity")
    func usedAndRemaining() {
        let breakdown = AIContextBreakdown(system: 2_000, history: 18_000, tools: 4_000, output: 1_000, capacity: 128_000)
        #expect(breakdown.usedTokens == 25_000, "used is the sum of the four slices")
        #expect(breakdown.remainingTokens == 103_000, "remaining is capacity minus used")
        #expect(breakdown.isOverCapacity == false, "under capacity is not over")
    }

    @Test("Negative counts and tiny capacities clamp instead of going NaN")
    func clamping() {
        let breakdown = AIContextBreakdown(system: -5, history: -1, tools: 0, output: 0, capacity: 0)
        #expect(breakdown.system == 0, "negative system clamps to zero")
        #expect(breakdown.history == 0, "negative history clamps to zero")
        #expect(breakdown.capacity == 1, "capacity clamps to at least one")
        #expect(breakdown.fractionUsed == 0, "empty window has zero fraction")
    }

    @Test("Over-capacity clamps the ring fraction but keeps the overflow")
    func overCapacity() {
        let breakdown = AIContextBreakdown(system: 0, history: 120_000, tools: 0, output: 20_000, capacity: 128_000)
        #expect(breakdown.usedTokens == 140_000, "used can exceed capacity")
        #expect(breakdown.remainingTokens == 0, "remaining never goes negative")
        #expect(breakdown.fractionUsed == 1, "ring fraction clamps to one")
        #expect(breakdown.isOverCapacity == true, "used above capacity is over")
        #expect(breakdown.level == .critical, "over capacity is critical")
    }

    @Test("Fraction is used over capacity")
    func fraction() {
        let breakdown = AIContextBreakdown(history: 32_000, capacity: 128_000)
        #expect(breakdown.fractionUsed == 0.25, "32k of 128k is a quarter")
        #expect(breakdown.level == .normal, "a quarter is normal")
    }

    @Test("Breakdown entries are in display order and include remaining")
    func entriesOrder() {
        let breakdown = AIContextBreakdown(system: 1_000, history: 2_000, tools: 3_000, output: 4_000, capacity: 10_000)
        #expect(breakdown.entries.map(\.category) == [.system, .history, .tools, .output, .remaining], "entries follow display order")
        #expect(breakdown.entries.last?.tokens == 0, "remaining entry holds the leftover tokens")
        #expect(breakdown.entries.first?.fractionOfCapacity == 0.1, "system is a tenth of capacity")
        #expect(breakdown.entries[1].fractionOfUsed == 2.0 / 10.0, "history is a fifth of used tokens")
    }

    @Test("Entry fractions of capacity sum to one when not over capacity")
    func entryFractionsSum() {
        let breakdown = AIContextBreakdown(system: 1_000, history: 2_000, tools: 3_000, output: 4_000, capacity: 10_000)
        let sum = breakdown.entries.reduce(0.0) { $0 + $1.fractionOfCapacity }
        #expect(abs(sum - 1.0) < 0.000_001, "slices partition the window")
    }

    @Test("Accessibility summary states percent, used, and remaining")
    func accessibilitySummary() {
        let breakdown = AIContextBreakdown(history: 32_000, capacity: 128_000)
        let summary = breakdown.accessibilitySummary
        #expect(summary.contains("25 percent"), "summary includes the percent")
        #expect(summary.contains("32000 of 128000"), "summary includes used and capacity")
        #expect(summary.contains("96000 remaining"), "summary includes remaining")
    }
}

@Suite("AIContextLevel thresholds")
struct AIContextLevelTests {
    @Test("Boundaries: 70 percent warns, 90 percent is critical")
    func boundaries() {
        #expect(AIContextLevel.classify(fraction: 0.69) == .normal, "just under 70 percent is normal")
        #expect(AIContextLevel.classify(fraction: 0.7) == .warning, "70 percent is warning")
        #expect(AIContextLevel.classify(fraction: 0.89) == .warning, "just under 90 percent is warning")
        #expect(AIContextLevel.classify(fraction: 0.9) == .critical, "90 percent is critical")
        #expect(AIContextLevel.classify(fraction: 1.0) == .critical, "full is critical")
        #expect(AIContextLevel.classify(fraction: 0) == .normal, "empty is normal")
    }

    @Test("Non-finite fractions classify as normal instead of crashing")
    func nonFinite() {
        #expect(AIContextLevel.classify(fraction: .nan) == .normal, "NaN is normal")
        #expect(AIContextLevel.classify(fraction: .infinity) == .normal, "infinity is normal")
    }

    @Test("Used-over-capacity classification matches fraction classification")
    func usedOverCapacity() {
        #expect(AIContextLevel.classify(used: 90, capacity: 100) == .critical, "90 of 100 is critical")
        #expect(AIContextLevel.classify(used: 70, capacity: 100) == .warning, "70 of 100 is warning")
        #expect(AIContextLevel.classify(used: 10, capacity: 0) == .normal, "zero capacity is normal")
    }

    @Test("Warning and critical flags are exclusive")
    func flags() {
        #expect(AIContextLevel.warning.isWarning == true, "warning is warning")
        #expect(AIContextLevel.warning.isCritical == false, "warning is not critical")
        #expect(AIContextLevel.critical.isCritical == true, "critical is critical")
        #expect(AIContextLevel.normal.isWarning == false, "normal is not warning")
    }
}

@Suite("Token formatting")
struct TokenFormattingTests {
    @Test("Small counts print as plain integers")
    func smallCounts() {
        #expect(AIContextBreakdown.formatTokens(0) == "0", "zero prints plainly")
        #expect(AIContextBreakdown.formatTokens(999) == "999", "under a thousand prints plainly")
        #expect(AIContextBreakdown.formatTokens(-42) == "0", "negative counts clamp to zero")
    }

    @Test("Thousands use the k suffix")
    func thousands() {
        #expect(AIContextBreakdown.formatTokens(1_000) == "1.0k", "one thousand is 1.0k")
        #expect(AIContextBreakdown.formatTokens(12_500) == "12.5k", "twelve and a half thousand")
        #expect(AIContextBreakdown.formatTokens(128_000) == "128.0k", "128k window")
    }

    @Test("Millions use the M suffix")
    func millions() {
        #expect(AIContextBreakdown.formatTokens(1_000_000) == "1.0M", "one million is 1.0M")
        #expect(AIContextBreakdown.formatTokens(2_500_000) == "2.5M", "two and a half million")
    }
}

@Suite("AICitationSource domain and label helpers")
struct AICitationSourceTests {
    @Test("Domain strips www and lower-cases the host")
    func domainNormalization() {
        let url = URL(string: "https://WWW.Example.COM/path?q=1")!
        #expect(AICitationSource.domain(for: url) == "example.com", "www and case are normalized")
        #expect(AICitationSource.domain(for: URL(string: "https://docs.example.org/x")!) == "docs.example.org", "subdomains are kept")
    }

    @Test("Domain falls back to the URL string when there is no host")
    func domainFallback() {
        #expect(AICitationSource.domain(for: URL(string: "relative/path")!) == "relative/path", "hostless URLs fall back to the string")
    }

    @Test("Only http and https URLs with a host are valid")
    func validity() {
        #expect(AICitationSource.isValid(URL(string: "https://example.com/a")!) == true, "https is valid")
        #expect(AICitationSource.isValid(URL(string: "http://example.com")!) == true, "http is valid")
        #expect(AICitationSource.isValid(URL(string: "ftp://example.com")!) == false, "ftp is not a web link")
        #expect(AICitationSource.isValid(URL(string: "file:///tmp/x")!) == false, "file URLs have no host")
    }

    @Test("Citation labels are bracketed and 1-based")
    func labels() {
        #expect(AICitationSource.label(for: 1) == "[1]", "first citation")
        #expect(AICitationSource.label(for: 12) == "[12]", "double-digit citation")
        #expect(AICitationSource.label(for: 0) == "[1]", "zero clamps to one")
        #expect(AICitationSource.label(for: -3) == "[1]", "negative clamps to one")
        #expect(AICitation.normalizedNumber(0) == 1, "view normalizes the same way")
        #expect(AICitation.label(for: 2) == "[2]", "view label matches source label")
    }

    @Test("Source defaults its id to the URL and keeps an explicit id")
    func identity() {
        let url = URL(string: "https://example.com/a")!
        #expect(AICitationSource(title: "T", url: url, snippet: "S").id == "https://example.com/a", "default id is the URL")
        #expect(AICitationSource(id: "src-1", title: "T", url: url, snippet: "S").id == "src-1", "explicit id wins")
    }

    @Test("Category metadata is stable for the breakdown rows")
    func categoryMetadata() {
        #expect(AIContextCategory.allCases.map(\.rawValue) == ["system", "history", "tools", "output", "remaining"], "category order is stable")
        #expect(AIContextCategory.history.title == "Conversation history", "history title")
        #expect(AIContextCategory.remaining.isRemaining == true, "remaining flags itself")
        #expect(AIContextCategory.system.isRemaining == false, "system is not remaining")
    }
}
