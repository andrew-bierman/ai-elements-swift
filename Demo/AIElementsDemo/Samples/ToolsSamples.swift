import AIElementsSwift
import SwiftUI

// One sample per component file, with the kind of content an app would show.

struct ToolCallSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AIToolCall(
                name: "search_workspace",
                status: .completed,
                category: .search,
                summary: "4 matching files in Sources/",
                duration: 0.34,
                arguments: [
                    AIToolCallArgument(name: "query", value: "liquidGlassSurface"),
                    AIToolCallArgument(name: "api_key", value: "sk-secret", isSensitive: true)
                ],
                output: "{\"matches\": 4, \"files\": [\"AILiquidGlass.swift\", \"AIMessage.swift\"]}",
                initiallyExpanded: true
            )
            AIToolCall(
                name: "run_swift_test",
                status: .running,
                category: .shell,
                summary: "Executing Swift Testing suite",
                duration: 4.2,
                onCancel: {}
            )
            AIToolCall(
                name: "fetch_release_notes",
                status: .failed,
                category: .web,
                summary: "HTTP 503 upstream timeout",
                duration: 1.8,
                error: "The upstream documentation host timed out after 1.8s.",
                initiallyExpanded: true,
                onRetry: {}
            )
            AIToolCallGroup(
                items: [
                    AIToolCallItem(id: "1", name: "read_manifest", status: .completed, category: .file, duration: 0.12),
                    AIToolCallItem(id: "2", name: "query_mcp", status: .running, category: .mcp, duration: 0.85)
                ],
                initiallyExpanded: true
            )
        }
    }
}

struct ToolSample: View {
    var body: some View {
        VStack(spacing: 12) {
            AITool(
                title: "Read Package.swift",
                state: .completed,
                input: "{\"path\": \"Package.swift\"}",
                output: "swift-tools-version: 5.9",
                initiallyExpanded: true
            )
            AITool(
                title: "Run Swift tests",
                state: .running,
                input: "swift test"
            )
        }
    }
}

struct ToolCallTimelineSample: View {
    var body: some View {
        let now = Date()
        return AIToolCallTimeline(
            steps: [
                .init(id: "1", title: "Search meetings", state: .completed, startedAt: now.addingTimeInterval(-14), finishedAt: now.addingTimeInterval(-12), input: "{\"query\": \"launch plan\"}", output: "2 passages returned"),
                .init(id: "2", title: "Read source", state: .failed, startedAt: now.addingTimeInterval(-12), finishedAt: now.addingTimeInterval(-11), error: "Source is no longer available"),
                .init(id: "3", title: "Summarize passages", state: .running, startedAt: now.addingTimeInterval(-4), input: "2 passages"),
                .init(id: "4", title: "Draft answer", state: .pending)
            ],
            initiallyExpanded: ["1"]
        ).padding(24).frame(width: 460)
    }
}

struct ActivityRowSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AIActivityRow(title: "Queued search", state: .pending)
            AIActivityRow(title: "Indexing workspace", detail: "Scanning 142 Swift files", state: .running)
            AIActivityRow(title: "Tests passed", detail: "48 suites in 1.9 s", state: .completed)
            AIActivityRow(title: "Upload failed", detail: "Connection timed out", state: .failed)
        }
    }
}

struct ConfirmationSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            AIConfirmation(
                toolName: "delete_file",
                parameters: [
                    AIConfirmationParameter(name: "path", value: "/Users/me/Notes/roadmap.md"),
                    AIConfirmationParameter(name: "token", value: "example-9f3", isSensitive: true)
                ],
                risk: .high,
                riskSummary: "Deletes a document from disk. This cannot be undone.",
                proposedInput: "/Users/me/Notes/roadmap.md",
                isEditable: true
            )
            AIConfirmation(
                toolName: "send_email",
                parameters: [AIConfirmationParameter(name: "to", value: "team@example.com")],
                risk: .medium,
                initialState: .approved
            )
            AIConfirmation(
                toolName: "run_shell",
                parameters: [AIConfirmationParameter(name: "command", value: "rm -rf build")],
                risk: .high,
                initialState: .denied
            )
        }
    }
}

struct QueueSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            AIQueue(
                items: [
                    AIQueueItem(id: "1", title: "Summarize the launch plan", detail: "Meeting notes", status: .queued),
                    AIQueueItem(id: "2", title: "Draft the announcement email", detail: "To the launch group", status: .queued),
                    AIQueueItem(id: "3", title: "Publish the release notes", status: .running)
                ],
                initiallyExpanded: true
            )
            AIQueue(items: [
                AIQueueItem(id: "4", title: "Archive old screenshots", status: .completed),
                AIQueueItem(id: "5", title: "Sync the analytics dashboard", status: .failed)
            ], initiallyExpanded: true)
            AIQueue(items: [], initiallyExpanded: true)
        }
    }
}

struct MCPServerCardSample: View {
    var body: some View {
        AIMCPServerList(
            servers: [
                AIMCPServerDescriptor(
                    id: "github",
                    name: "GitHub",
                    endpoint: "https://api.githubcopilot.com/mcp/",
                    transport: .streamableHTTP,
                    state: .connected,
                    latencyMs: 84,
                    tools: [
                        AIMCPToolDescriptor(name: "list_pull_requests", summary: "List open pull requests", risk: .readOnly),
                        AIMCPToolDescriptor(name: "merge_pull_request", summary: "Squash merge a PR", risk: .write),
                        AIMCPToolDescriptor(name: "delete_branch", summary: "Delete remote ref", risk: .destructive, isEnabled: false)
                    ]
                ),
                AIMCPServerDescriptor(
                    id: "linear",
                    name: "Linear",
                    endpoint: "https://mcp.linear.app/sse",
                    transport: .sse,
                    state: .authRequired,
                    statusDetail: "OAuth token expired — re-authenticate to restore issue tools."
                )
            ],
            onReconnect: { _ in },
            onToggleTool: { _, _ in }
        )
    }
}
