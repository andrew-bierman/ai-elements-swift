import SwiftUI

#if DEBUG
#Preview("Conversation components") {
    ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            AIMessage(role: .user) {
                Text("What did we decide about the launch?").font(.system(size: 14))
            }
            AIMessage(role: .assistant) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("The team agreed to launch Friday after the final review. [1]")
                        .font(.system(size: 14))
                    AIDisclosure(title: "Research activity", icon: .search, initiallyExpanded: true) {
                        VStack(alignment: .leading, spacing: 10) {
                            AIActivityRow(title: "Search meetings", detail: "Launch planning", state: .completed)
                            AIActivityRow(title: "Check source references", state: .running)
                        }
                    }
                    AIDisclosure(title: "1 source", icon: .bookOpen, initiallyExpanded: true) {
                        AISourcePassage(number: 1, metadata: "Planning · Transcript · 12:30",
                                        preview: "Let's launch Friday once the final review is complete.", action: {})
                    }
                }
            }
            AIPromptInput(isFocused: true) {
                AIAttachment(title: "Launch planning", onRemove: {})
            } editor: {
                TextField("Ask a follow-up…", text: .constant(""))
                    .textFieldStyle(.plain).padding(.vertical, 8)
            } footer: {
                HStack {
                    Text("Model · Thinking level").font(.system(size: 11)).foregroundStyle(.secondary)
                    Spacer()
                    Button(action: {}) { AIIcon(.arrowUp, size: 14) }
                        .accessibilityLabel("Send question")
                }
            }
        }.padding(24)
    }.frame(width: 560, height: 620)
}
#endif

#if DEBUG
#Preview("Code and artifact components") {
    ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            AICodeBlock(
                """
                import SwiftUI

                struct Greeting: View {
                    let name: String  // Shown in the header

                    var body: some View {
                        Text("Hello, \\(name)!")
                    }
                }
                """,
                language: .swift,
                title: "Greeting.swift"
            )
            AICodeBlock(
                "{\"name\": \"swift-ai-elements\", \"stars\": 42, \"private\": true}",
                language: .json,
                title: "package.json"
            )
            AIArtifact(
                title: "Release checklist",
                kind: .markdown,
                content: """
                # Release checklist

                - [x] Freeze the schema
                - [ ] Publish the package
                - [ ] Announce the release
                """,
                metadata: [AIArtifactMetadata(label: "Language", value: "Markdown")],
                onExport: { _ in }
            )
        }.padding(24)
    }.frame(width: 620, height: 760)
}
#endif

#if DEBUG
#Preview("Core chat states") {
    ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            AIShimmer("Thinking…")
            AIModelSelector(choices: [.init(id: "fast", title: "Fast model"), .init(id: "deep", title: "Reasoning model")], selectedID: "deep", onSelect: { _ in })
            AIThinkingSlider(choices: [.init(id: "low", title: "Low"), .init(id: "medium", title: "Medium"), .init(id: "high", title: "High")], selectedID: "medium", onSelect: { _ in })
            AIResponse("## Next steps\n- Review the proposal\n\n| Task | Owner |\n| --- | --- |\n| Review | Alex |")
            AITool(title: "Search meetings", state: .completed, input: "launch plan", output: "2 passages returned", initiallyExpanded: true)
            AITool(title: "Read source", state: .failed, error: "Source is no longer available", initiallyExpanded: true)
            AIReasoning(summary: "Comparing the supplied passages before answering.", state: .streaming, initiallyExpanded: true)
        }.padding(24)
    }.frame(width: 520, height: 720)
}
#endif

#if DEBUG
#Preview("Plan and workflow steps") {
    ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            AIPlan(
                title: "Launch checklist",
                steps: [
                    .init(id: "1", title: "Finalize release notes", status: .completed),
                    .init(id: "2", title: "Verify test matrix", detail: "macOS 26", status: .completed),
                    .init(id: "3", title: "Publish build", status: .running),
                    .init(id: "4", title: "Update website", status: .pending),
                    .init(id: "5", title: "Legacy migration", status: .skipped)
                ],
                initiallyExpanded: true
            )
            VStack(spacing: 0) {
                AIWorkflowStep(
                    title: "Fetch repository metadata",
                    status: .completed,
                    summary: "Read package manifest and branch",
                    duration: 0.42,
                    input: "owner: andrew-bierman\nrepo: swift-ai-elements",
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
        }.padding(24)
    }.frame(width: 560, height: 820)
}
#endif

#if DEBUG
private struct BranchSuggestionsShowcase: View {
    @State private var branchSelection = 1
    @State private var lastSuggestion = "None"

    private let summaries: [AIBranchSummary] = [
        AIBranchSummary(title: "Initial plan", detail: "Launch on Thursday"),
        AIBranchSummary(title: "Review feedback", detail: "Launch on Friday"),
        AIBranchSummary(title: "Final", detail: "Friday after review")
    ]

    private let suggestions: [AISuggestion] = [
        AISuggestion(title: "Summarize decisions", icon: .fileText),
        AISuggestion(title: "Find action items", icon: .check),
        AISuggestion(title: "Compare options", icon: .slidersHorizontal),
        AISuggestion(title: "Draft a follow-up", icon: .squarePen)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AIBranch(count: 3, selection: $branchSelection)
            AIBranch(count: 3, selection: $branchSelection, summaries: summaries)
            AISuggestions(suggestions: suggestions, layout: .horizontal) { suggestion in
                lastSuggestion = suggestion.title
            }
            AISuggestions(suggestions: suggestions, layout: .wrapping) { suggestion in
                lastSuggestion = suggestion.title
            }
            Text("Selected suggestion: \(lastSuggestion)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 520)
    }
}

#Preview("Branch and suggestions") {
    BranchSuggestionsShowcase()
}
#endif

#if DEBUG
#Preview("Approval and queue") {
    ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            AIConfirmation(
                toolName: "delete_file",
                parameters: [
                    AIConfirmationParameter(name: "path", value: "/Users/me/Notes/roadmap.md"),
                    AIConfirmationParameter(name: "token", value: "sk-live-9f3", isSensitive: true)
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
            AIQueue(
                items: [
                    AIQueueItem(id: "1", title: "Summarize the launch plan", detail: "Meeting notes"),
                    AIQueueItem(id: "2", title: "Draft the announcement email", detail: "To the launch group"),
                    AIQueueItem(id: "3", title: "Publish the release notes", status: .running)
                ],
                initiallyExpanded: true
            )
        }.padding(24)
    }.frame(width: 560, height: 720)
}
#endif

#if DEBUG
private struct StreamingMessageShowcase: View {
    @State private var feedback: AIMessageFeedback = .none

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                AIMessage(
                    role: .user,
                    metadata: AIMessageMetadata(author: "You", timestamp: Date().addingTimeInterval(-90))
                ) {
                    Text("Show a live streaming Markdown answer with Liquid Glass actions.")
                }
                AIMessage(
                    role: .assistant,
                    metadata: AIMessageMetadata(author: "Assistant", modelName: "Gemini Neon", timestamp: Date()),
                    surfaceStyle: .glass,
                    actionBar: AIMessageActionBar(
                        copyText: "Streaming Markdown stabilizes unclosed syntax while tokens arrive.",
                        onRegenerate: {},
                        feedback: $feedback
                    )
                ) {
                    AIStreamingText(
                        "Streaming Markdown stabilizes **unclosed emphasis and code fences while tokens arrive:\n\n```swift\nstruct Answer: View {\n    var body: some View { Text(\"Hello\") }",
                        phase: .streaming,
                        metrics: AIStreamingMetrics(tokenCount: 128, tokensPerSecond: 64.2, elapsedSeconds: 2.0),
                        showsMetrics: true
                    )
                }
                HStack {
                    Spacer()
                    AIConversationScrollButton(unreadCount: 2, label: "Jump to latest") {}
                }
            }
            .padding(24)
        }
        .frame(width: 560, height: 560)
    }
}

#Preview("Streaming text and message actions") {
    StreamingMessageShowcase()
}
#endif
