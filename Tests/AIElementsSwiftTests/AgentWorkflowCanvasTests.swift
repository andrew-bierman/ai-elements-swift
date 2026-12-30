import CoreGraphics
import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Agent card status and metrics")
struct AIAgentCardTests {
    @Test("Agent statuses expose unique SF Symbols and expected lifecycle flags")
    func statusMetadata() {
        let icons = AIAgentStatus.allCases.map(\.iconName)
        #expect(icons.count == Set(icons).count)
        #expect(AIAgentStatus.allCases.allSatisfy { !$0.label.isEmpty })
        #expect(AIAgentStatus.thinking.isActive)
        #expect(AIAgentStatus.working.isActive)
        #expect(AIAgentStatus.waitingForHandoff.isActive)
        #expect(!AIAgentStatus.idle.isActive)
        #expect(AIAgentStatus.completed.isTerminal)
        #expect(AIAgentStatus.failed.isTerminal)
        #expect(AIAgentStatus.cancelled.isTerminal)
    }

    @Test("Formats valid agent metrics and rejects negative or non-finite values")
    func metricsFormatting() {
        let valid = AIAgentMetrics(toolCallCount: 1, tokenCount: 1_250, elapsedSeconds: 0.45)
        #expect(valid.formattedToolCalls == "1 tool")
        #expect(valid.formattedTokens == "1.3K tok")
        #expect(valid.formattedElapsed == "450ms")
        #expect(valid.summaryText == "1 tool · 1.3K tok · 450ms")

        let invalid = AIAgentMetrics(toolCallCount: -1, tokenCount: -50, elapsedSeconds: .nan)
        #expect(invalid.summaryText == nil)
    }
}

@Suite("Workflow canvas topological layout and viewport")
struct AIWorkflowCanvasTests {
    @Test("Node kinds expose distinct icons and non-empty labels")
    func nodeKindMetadata() {
        let icons = AIWorkflowNodeKind.allCases.map(\.iconName)
        #expect(icons.count == Set(icons).count)
        #expect(AIWorkflowNodeKind.allCases.allSatisfy { !$0.label.isEmpty })
    }

    @Test("Lays out a diamond DAG into clean topological columns without cycles")
    func diamondDAGLayout() {
        let nodes = [
            AIWorkflowNode(id: "a", title: "Start", kind: .trigger),
            AIWorkflowNode(id: "b", title: "Branch 1", kind: .tool),
            AIWorkflowNode(id: "c", title: "Branch 2", kind: .tool),
            AIWorkflowNode(id: "d", title: "Merge", kind: .output)
        ]
        let edges = [
            AIWorkflowEdge(sourceID: "a", targetID: "b"),
            AIWorkflowEdge(sourceID: "a", targetID: "c"),
            AIWorkflowEdge(sourceID: "b", targetID: "d"),
            AIWorkflowEdge(sourceID: "c", targetID: "d"),
            AIWorkflowEdge(sourceID: "d", targetID: "missing")
        ]

        let result = AIWorkflowLayoutEngine.layout(nodes: nodes, edges: edges)
        #expect(!result.hasCycle)
        #expect(result.cycleNodeIDs.isEmpty)
        #expect(result.edges.count == 4)

        let byID = Dictionary(uniqueKeysWithValues: result.positionedNodes.map { ($0.id, $0) })
        #expect(byID["a"]?.column == 0)
        #expect(byID["b"]?.column == 1)
        #expect(byID["c"]?.column == 1)
        #expect(byID["d"]?.column == 2)
        #expect((byID["d"]?.center.x ?? 0) > (byID["b"]?.center.x ?? 0))
    }

    @Test("Detects cycles deterministically without hanging")
    func cycleDetection() {
        let nodes = [
            AIWorkflowNode(id: "root", title: "Root"),
            AIWorkflowNode(id: "x", title: "Loop X"),
            AIWorkflowNode(id: "y", title: "Loop Y")
        ]
        let edges = [
            AIWorkflowEdge(sourceID: "root", targetID: "x"),
            AIWorkflowEdge(sourceID: "x", targetID: "y"),
            AIWorkflowEdge(sourceID: "y", targetID: "x")
        ]

        let result = AIWorkflowLayoutEngine.layout(nodes: nodes, edges: edges)
        #expect(result.hasCycle)
        #expect(result.cycleNodeIDs == ["x", "y"])
        #expect(result.positionedNodes.count == 3)
    }

    @Test("Viewport clamps zoom bounds and resets cleanly")
    func viewportClamping() {
        var vp = AIWorkflowViewport(scale: 5.0)
        #expect(vp.scale == AIWorkflowViewport.maxScale)
        #expect(vp.zoomPercentLabel == "200%")

        vp.offset = CGSize(width: 40, height: -20)
        vp.reset()
        #expect(vp.scale == 1.0)
        #expect(vp.offset == .zero)

        for _ in 0..<10 { vp.zoomOut() }
        #expect(vp.scale == AIWorkflowViewport.minScale)
    }
}
