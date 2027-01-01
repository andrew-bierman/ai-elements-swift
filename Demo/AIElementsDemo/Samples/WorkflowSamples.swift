import AIElementsSwift
import SwiftUI

// One sample per component file, with the kind of content an app would show.

struct PlanSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            AIPlan(
                title: "Launch checklist",
                steps: [
                    .init(id: "1", title: "Finalize release notes", status: .completed),
                    .init(id: "2", title: "Verify test matrix", detail: "macOS and iOS", status: .completed),
                    .init(id: "3", title: "Publish build", status: .running),
                    .init(id: "4", title: "Update website", status: .pending),
                    .init(id: "5", title: "Legacy migration", status: .skipped)
                ],
                initiallyExpanded: true
            )
            AIPlan(
                title: "Investigate regression",
                steps: [
                    .init(id: "a", title: "Reproduce failure", status: .failed),
                    .init(id: "b", title: "Patch", status: .pending)
                ],
                initiallyExpanded: false
            )
        }
    }
}

struct TaskListSample: View {
    var body: some View {
        AITaskList(
            title: "Agent execution plan",
            tasks: [
                AITaskItem(
                    id: "1",
                    title: "Audit SwiftUI components",
                    status: .completed,
                    children: [
                        AITaskItem(id: "1.1", title: "Verify Liquid Glass fallbacks", status: .completed),
                        AITaskItem(id: "1.2", title: "Check 44 pt HIG targets", status: .completed)
                    ]
                ),
                AITaskItem(
                    id: "2",
                    title: "Run cross-platform CI",
                    detail: "macOS 26 swift test + iOS Simulator build",
                    status: .inProgress,
                    children: [
                        AITaskItem(id: "2.1", title: "macOS Swift Testing suite", status: .completed),
                        AITaskItem(id: "2.2", title: "iOS Simulator build", status: .inProgress)
                    ]
                ),
                AITaskItem(id: "3", title: "Publish release tag", status: .pending)
            ],
            onSelectTask: { _ in }
        )
    }
}

struct WorkflowStepSample: View {
    var body: some View {
        VStack(spacing: 0) {
            AIWorkflowStep(
                title: "Fetch repository metadata",
                status: .completed,
                summary: "Read package manifest and branch",
                duration: 0.42,
                input: "owner: acme\nrepo: ai-elements-swift",
                output: "branch: main\nswift: 6.2",
                initiallyExpanded: true
            )
            AIWorkflowStep(
                title: "Run test matrix",
                status: .running,
                summary: "Executing swift test on macOS 26",
                duration: 18.4
            )
            AIWorkflowStep(
                title: "Open pull request",
                status: .failed,
                summary: "Remote branch rejected",
                duration: 1.2,
                output: "error: non-fast-forward",
                initiallyExpanded: true,
                showsConnector: false
            )
        }
    }
}

struct WorkflowCanvasSample: View {
    var body: some View {
        AIWorkflowCanvas(
            nodes: [
                AIWorkflowNode(id: "start", title: "User prompt", subtitle: "Trigger", kind: .trigger, status: .completed),
                AIWorkflowNode(id: "plan", title: "Planner agent", subtitle: "Nova 4", kind: .agent, status: .completed),
                AIWorkflowNode(id: "search", title: "Search code", subtitle: "ripgrep", kind: .tool, status: .running),
                AIWorkflowNode(id: "tests", title: "Run tests", subtitle: "macos-26", kind: .tool, status: .pending),
                AIWorkflowNode(id: "reply", title: "Synthesize PR", subtitle: "Output", kind: .output, status: .pending)
            ],
            edges: [
                AIWorkflowEdge(sourceID: "start", targetID: "plan"),
                AIWorkflowEdge(sourceID: "plan", targetID: "search"),
                AIWorkflowEdge(sourceID: "plan", targetID: "tests"),
                AIWorkflowEdge(sourceID: "search", targetID: "reply"),
                AIWorkflowEdge(sourceID: "tests", targetID: "reply")
            ],
            selectedNodeID: "search",
            onSelectNode: { _ in }
        )
    }
}

struct AgentCardSample: View {
    var body: some View {
        VStack(spacing: 14) {
            AIAgentCard(
                name: "swift-ai-xhigh",
                role: "UI Architect",
                modelName: "Nova 4",
                status: .working,
                currentTask: "Building interactive DAG workflow canvas and sub-agent execution cards.",
                metrics: AIAgentMetrics(toolCallCount: 14, tokenCount: 12_400, elapsedSeconds: 42.5),
                handoffs: [AIAgentHandoff(targetAgent: "ci-verifier", reason: "iOS + macOS build")],
                onInspect: {},
                onStop: {}
            )
            AIAgentCard(
                name: "doc-auditor",
                role: "Verifier",
                modelName: "Atlas Reason",
                status: .completed,
                currentTask: "Verified VoiceOver traits and 44 pt touch targets.",
                metrics: AIAgentMetrics(toolCallCount: 5, tokenCount: 3_200, elapsedSeconds: 9.4),
                onInspect: {}
            )
        }
    }
}

struct CheckpointSample: View {
    var body: some View {
        let now = Date()
        return VStack(alignment: .leading, spacing: 16) {
            AICheckpoint(
                label: "Before API refactor",
                detail: "3 files modified, all unit tests passing",
                timestamp: now.addingTimeInterval(-180),
                messageCount: 14,
                branchName: "main",
                status: .saved,
                referenceDate: now,
                onRestore: { _ in },
                onBranch: { _ in },
                onInspect: { _ in }
            )
            AICheckpoint(
                label: "Current conversation tip",
                timestamp: now.addingTimeInterval(-20),
                messageCount: 18,
                branchName: "feat/auth",
                status: .current,
                referenceDate: now,
                onRestore: { _ in },
                onBranch: { _ in },
                onInspect: { _ in }
            )
            AICheckpoint(
                label: "Restored snapshot",
                timestamp: now.addingTimeInterval(-7200),
                messageCount: 1,
                status: .restored,
                referenceDate: now,
                onRestore: { _ in },
                onBranch: { _ in }
            )
            AICheckpoint(
                label: "Experiment: streaming parser",
                timestamp: now.addingTimeInterval(-86400 * 2),
                messageCount: 0,
                branchName: "exp/parser",
                status: .branched,
                referenceDate: now,
                onInspect: { _ in }
            )
        }
    }
}
