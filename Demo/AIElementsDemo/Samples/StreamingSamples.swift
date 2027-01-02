import AIElementsSwift
import SwiftUI

// One sample per component file, with the kind of content an app would show.

struct StreamingTextSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            AIStreamingText(
                "## Streaming overview\n\nHere is a **bold phrase**, then a code block that is still being written:\n\n```swift\nfunc greet(_ name: String) -> String {\n    \"Hello, \\(name)!\"",
                state: .streaming,
                cursorStyle: .bar,
                metrics: AIStreamingMetrics(tokenCount: 142, tokensPerSecond: 68.4, elapsedSeconds: 2.1),
                showsMetrics: true
            )
            Divider()
            AIStreamingText(
                "The final migration plan is **ready** with [release notes](https://example.com) and zero breaking changes.",
                state: .completed,
                metrics: AIStreamingMetrics(tokenCount: 1_240, tokensPerSecond: 74.0, elapsedSeconds: 16.8),
                showsMetrics: true
            )
            Divider()
            AIStreamingText(
                "Release checklist\n\n- [x] Update the changelog\n- [ ] Tag the build\n  - [ ] Notify the **beta** group\n\n---\n\nEverything below the rule is optional.",
                state: .completed
            )
            Divider()
            AIStreamingText("", state: .streaming)
        }
    }
}

struct ResponseSample: View {
    var body: some View {
        AIResponse(
            """
            ## Launch plan

            We agreed to launch **Friday**, after the final review. Three things are left:

            1. Confirm the rollback owner
            2. Rehearse the launch on staging
            3. Publish the release notes

            | Task | Owner | Status | Notes |
            | --- | --- | --- | --- |
            | Rollback plan | Alex | Done | Tested on staging twice |
            | Release notes | Sam | In review | Waiting for legal |

            > Ship it when the checklist is green.
            """
        )
    }
}

struct StreamingIndicatorSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            AIStreamingIndicator(phase: .thinking, startedAt: Date().addingTimeInterval(-7))
            AIStreamingIndicator(phase: .usingTool, startedAt: Date().addingTimeInterval(-65), detail: "Search meetings")
            AIStreamingIndicator(phase: .streaming, startedAt: Date().addingTimeInterval(-20))
            AIStreamingIndicator(phase: .completed, startedAt: Date().addingTimeInterval(-42), finishedAt: Date().addingTimeInterval(-2))
        }
    }
}

struct ShimmerSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AIShimmer("Analyzing SwiftUI view hierarchy…")
                .font(.callout.weight(.medium))
            AIShimmer("Searching documentation…")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

struct MarkdownTableSample: View {
    var body: some View {
        AIMarkdownTable(
            rows: [
                ["Plan", "Seats", "What it includes"],
                ["Starter", "3", "Chat, file search and a shared workspace"],
                ["Team", "25", "Everything in Starter, plus approvals, scheduled runs and usage reports"],
                ["Enterprise", "Unlimited", "Single sign-on, audit logs and a named contact"]
            ],
            alignments: [.leading, .trailing, .leading]
        )
    }
}
