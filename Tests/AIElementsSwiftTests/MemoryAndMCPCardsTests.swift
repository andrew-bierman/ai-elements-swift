import Foundation
import Testing
@testable import AIElementsSwift

@Suite("AI memory card filtering and summaries")
struct AIMemoryCardTests {
    private var sampleItems: [AIMemoryItem] {
        [
            AIMemoryItem(
                id: "m1",
                title: "Preferred language",
                content: "Always write Swift 6 strict-concurrency-safe code.",
                category: .instruction,
                source: "Settings",
                tags: ["swift", "concurrency"],
                isPinned: false
            ),
            AIMemoryItem(
                id: "m2",
                title: "Liquid Glass design rule",
                content: "Honor Reduce Transparency and Reduce Motion.",
                category: .preference,
                tags: ["hig", "glass"],
                isPinned: true
            ),
            AIMemoryItem(
                id: "m3",
                title: "Repository name",
                content: "Maintained at andrew-bierman/ai-elements-swift.",
                category: .fact,
                confidence: .medium,
                tags: ["git"],
                isPinned: false
            )
        ]
    }

    @Test("Summarizes total, pinned, and per-category counts accurately")
    func summarizesMemoryCounts() {
        let summary = AIMemoryFilter.summarize(sampleItems)
        #expect(summary.total == 3)
        #expect(summary.pinned == 1)
        #expect(summary.count(for: .instruction) == 1)
        #expect(summary.count(for: .preference) == 1)
        #expect(summary.count(for: .fact) == 1)
        #expect(summary.count(for: .episode) == 0)
    }

    @Test("Orders pinned memories first and filters by category, pin, and query")
    func filtersAndOrdersMemories() {
        let ordered = AIMemoryFilter.filter(sampleItems)
        #expect(ordered.map { $0.id } == ["m2", "m1", "m3"])

        let pinned = AIMemoryFilter.filter(sampleItems, pinnedOnly: true)
        #expect(pinned.map { $0.id } == ["m2"])

        let byTag = AIMemoryFilter.filter(sampleItems, query: "concurrency")
        #expect(byTag.map { $0.id } == ["m1"])

        let byCategory = AIMemoryFilter.filter(sampleItems, category: .fact)
        #expect(byCategory.map { $0.id } == ["m3"])
    }
}

@Suite("MCP server fleet summary and filtering")
struct AIMCPServerCardTests {
    private var sampleServers: [AIMCPServerDescriptor] {
        [
            AIMCPServerDescriptor(
                id: "gh",
                name: "GitHub",
                endpoint: "https://api.github.com/mcp",
                transport: .streamableHTTP,
                state: .connected,
                latencyMs: 92,
                tools: [
                    AIMCPToolDescriptor(name: "list_prs", risk: .readOnly, isEnabled: true),
                    AIMCPToolDescriptor(name: "delete_branch", risk: .destructive, isEnabled: false)
                ]
            ),
            AIMCPServerDescriptor(
                id: "db",
                name: "Postgres",
                endpoint: "stdio://pg-mcp",
                transport: .stdio,
                state: .authRequired,
                latencyMs: -10,
                tools: [
                    AIMCPToolDescriptor(name: "run_query", summary: "Execute read-only SQL", risk: .readOnly, isEnabled: true)
                ]
            ),
            AIMCPServerDescriptor(
                id: "docs",
                name: "Apple Docs",
                endpoint: "https://docs.example.com/sse",
                transport: .sse,
                state: .degraded,
                latencyMs: 1_450,
                tools: []
            )
        ]
    }

    @Test("Aggregates server health and enabled tool counts")
    func fleetSummary() {
        let summary = AIMCPFleetHelper.summarize(sampleServers)
        #expect(summary.totalServers == 3)
        #expect(summary.connectedCount == 1)
        #expect(summary.attentionCount == 2)
        #expect(summary.totalTools == 3)
        #expect(summary.enabledTools == 2)
        #expect(sampleServers[1].latencyMs == nil)
    }

    @Test("Prioritizes attention-needed servers and matches server endpoints and tool names")
    func fleetFilteringAndLatency() {
        let ordered = AIMCPFleetHelper.filter(sampleServers)
        #expect(ordered.map { $0.id } == ["docs", "db", "gh"])

        let attention = AIMCPFleetHelper.filter(sampleServers, mode: .needsAttention)
        #expect(attention.map { $0.id } == ["docs", "db"])

        let connected = AIMCPFleetHelper.filter(sampleServers, mode: .connected)
        #expect(connected.map { $0.id } == ["gh"])

        let byTool = AIMCPFleetHelper.filter(sampleServers, query: "sql")
        #expect(byTool.map { $0.id } == ["db"])

        #expect(AIMCPFleetHelper.formatLatency(92) == "92ms")
        #expect(AIMCPFleetHelper.formatLatency(1_449) == "1.4s")
        #expect(AIMCPFleetHelper.formatLatency(1_450) == "1.5s")
        #expect(AIMCPFleetHelper.formatLatency(-1) == nil)
        #expect(AIMCPFleetHelper.formatLatency(nil) == nil)
    }
}
