import SwiftUI
import AIElementsSwift

struct WorkbenchTab: View {
    @State private var modelID = DemoData.models[0].id
    @State private var thinkingID = "medium"

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                header
                orchestrationSection
                toolsSection
                modelsSection
                reasoningSection
                codeSection
                voiceSection
                streamingSection
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .demoReadableWidth(820)
        }
        .navigationTitle("Workbench")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Component workbench")
                .font(.title2.weight(.semibold))
            Text("Flagship AI Elements rendered with host-supplied data. Everything here is native SwiftUI — no web views.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func section<Content: View>(
        _ title: String,
        _ subtitle: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title3.weight(.semibold))
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            content()
        }
    }

    // MARK: - Sections

    private var orchestrationSection: some View {
        section("Agent orchestration", "Workflow canvas, sub-agent status, plans, and step cards.") {
            VStack(alignment: .leading, spacing: 14) {
                AIWorkflowCanvas(nodes: DemoData.workflowNodes, edges: DemoData.workflowEdges)
                    .frame(height: 300)
                AIAgentCard(
                    name: "Atlas Researcher",
                    role: "Research",
                    modelName: "Atlas Reason",
                    status: .working,
                    currentTask: "Reading the launch checklist and team travel notes",
                    metrics: AIAgentMetrics(toolCallCount: 4, tokenCount: 18_400, elapsedSeconds: 42),
                    handoffs: [AIAgentHandoff(targetAgent: "Draft Writer", reason: "Agenda inputs collected")]
                )
                AIPlan(
                    title: "Launch checklist",
                    steps: [
                        .init(id: "1", title: "Freeze scope", status: .completed),
                        .init(id: "2", title: "Confirm rollback owner", detail: "Release on-call", status: .completed),
                        .init(id: "3", title: "Dry-run launch day", status: .running),
                        .init(id: "4", title: "Publish release notes", status: .pending),
                        .init(id: "5", title: "Legacy announcement", status: .skipped)
                    ],
                    initiallyExpanded: true
                )
                AIWorkflowStep(
                    title: "Fetch repository metadata",
                    status: .completed,
                    summary: "Read package manifest and branch",
                    duration: 0.42,
                    input: "owner: andrew-bierman\nrepo: ai-elements-swift",
                    output: "branch: main\nswift: 6.2",
                    initiallyExpanded: false
                )
                AIWorkflowStep(
                    title: "Run test matrix",
                    status: .running,
                    summary: "Executing swift test on macOS",
                    duration: 18.4
                )
            }
        }
    }

    private var toolsSection: some View {
        section("Tools & approvals", "Invocations, timelines, approvals, and task queues.") {
            VStack(alignment: .leading, spacing: 14) {
                AIToolCall(
                    name: "search_workspace",
                    status: .completed,
                    category: .search,
                    summary: "4 passages matched",
                    duration: 0.24,
                    rawInput: "{\"query\": \"lisbon offsite agenda\", \"limit\": 5}",
                    output: "{\"matches\": 4, \"top\": \"Lisbon offsite playbook\"}",
                    initiallyExpanded: true
                )
                AIToolCallTimeline(
                    steps: timelineSteps(),
                    initiallyExpanded: ["t1"]
                )
                AIConfirmation(
                    toolName: "send_itinerary",
                    parameters: [
                        AIConfirmationParameter(name: "to", value: "team@example.com"),
                        AIConfirmationParameter(name: "draft_id", value: "itn_42", isSensitive: true)
                    ],
                    risk: .medium,
                    riskSummary: "Sends the offsite itinerary to eight recipients.",
                    proposedInput: "team@example.com",
                    isEditable: true
                )
                AIQueue(
                    items: [
                        AIQueueItem(id: "q1", title: "Summarize the launch plan", detail: "Meeting notes"),
                        AIQueueItem(id: "q2", title: "Draft the announcement email", detail: "To the launch group"),
                        AIQueueItem(id: "q3", title: "Publish the release notes", status: .running)
                    ],
                    initiallyExpanded: true
                )
            }
        }
    }

    private func timelineSteps() -> [AIToolCallStep] {
        let now = Date()
        return [
            AIToolCallStep(
                id: "t1",
                title: "Search meetings",
                state: .completed,
                startedAt: now.addingTimeInterval(-9),
                finishedAt: now.addingTimeInterval(-6),
                input: "launch plan",
                output: "2 passages returned"
            ),
            AIToolCallStep(
                id: "t2",
                title: "Summarize passages",
                state: .running,
                startedAt: now.addingTimeInterval(-6)
            ),
            AIToolCallStep(id: "t3", title: "Draft answer", state: .pending)
        ]
    }

    private var modelsSection: some View {
        section("Models & telemetry", "Host-supplied model catalogs, thinking levels, context, and token usage.") {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    AIModelPicker(
                        models: DemoData.models,
                        selectedID: modelID,
                        recentIDs: ["atlas-reason"],
                        onSelect: { modelID = $0 }
                    )
                    Spacer(minLength: 8)
                }
                AIThinkingSlider(
                    choices: DemoData.thinkingChoices,
                    selectedID: thinkingID,
                    onSelect: { thinkingID = $0 }
                )
                AIContextMeter(system: 2_000, history: 92_000, tools: 8_000, output: 3_000, capacity: 128_000)
                AITokenUsageCard(
                    title: "Token usage",
                    modelName: "Atlas Reason",
                    breakdown: AITokenUsageBreakdown(
                        inputTokens: 128_000,
                        cachedInputTokens: 96_000,
                        outputTokens: 12_400,
                        reasoningTokens: 4_100,
                        estimatedCostUSD: 0.42
                    ),
                    latency: AILatencyTelemetry(
                        timeToFirstTokenSeconds: 0.42,
                        totalDurationSeconds: 8.6,
                        measuredTokensPerSecond: 64.2
                    ),
                    initiallyExpanded: true
                )
            }
        }
    }

    private var reasoningSection: some View {
        section("Research & reasoning", "Provider-visible reasoning, chain of thought, citations, and sources.") {
            VStack(alignment: .leading, spacing: 14) {
                AIReasoning(
                    summary: "Comparing the venue options against budget, travel time, and workshop space.",
                    state: .completed,
                    elapsedSeconds: 4.2,
                    initiallyExpanded: true,
                    surfaceStyle: .glass
                )
                AIChainOfThought(
                    title: "How this agenda was researched",
                    steps: [
                        AIChainOfThoughtStep(
                            id: "c1",
                            title: "Search launch notes",
                            detail: "3 notes matched",
                            kind: .search,
                            status: .completed,
                            searchQueries: ["lisbon offsite agenda"],
                            sources: [DemoData.sources[0]],
                            duration: 1.2
                        ),
                        AIChainOfThoughtStep(
                            id: "c2",
                            title: "Read readiness checklist",
                            detail: "12 checklist items",
                            kind: .read,
                            status: .completed,
                            sources: [DemoData.sources[1]],
                            duration: 2.1
                        ),
                        AIChainOfThoughtStep(
                            id: "c3",
                            title: "Draft the three-day plan",
                            detail: "Owners assigned to every session",
                            kind: .note,
                            status: .completed,
                            duration: 3.8
                        )
                    ],
                    initiallyExpanded: true
                )
                AISources(sources: DemoData.sources, initiallyExpanded: true)
                HStack(spacing: 8) {
                    AICitation(
                        number: 1,
                        title: "Lisbon offsite playbook",
                        url: DemoData.sources[0].url,
                        snippet: DemoData.sources[0].snippet,
                        onOpen: { _ in }
                    )
                    AICitation(
                        number: 2,
                        title: "Launch readiness checklist",
                        url: DemoData.sources[1].url,
                        snippet: DemoData.sources[1].snippet,
                        onOpen: { _ in }
                    )
                }
            }
        }
    }

    private var codeSection: some View {
        section("Code & artifacts", "Syntax-highlighted code, diffs, terminals, and artifacts.") {
            VStack(alignment: .leading, spacing: 14) {
                AICodeBlock(
                    """
                    import SwiftUI
                    import AIElementsSwift

                    struct AnswerCard: View {
                        let markdown: String
                        let isStreaming: Bool

                        var body: some View {
                            AIMessage(role: .assistant, surfaceStyle: .glass) {
                                AIStreamingText(markdown, state: isStreaming ? .streaming : .completed)
                            }
                            .padding()
                        }
                    }
                    """,
                    language: .swift,
                    title: "AnswerCard.swift"
                )
                AIDiffView(
                    """
                    --- a/Demo/project.yml
                    +++ b/Demo/project.yml
                    @@ -1,4 +1,5 @@
                     name: AIElementsDemo
                    +  deploymentTarget: "17.0"
                     options:
                       bundleIdPrefix: com.biermancollective.ai-elements
                    """,
                    filePath: "Demo/project.yml"
                )
                AITerminalOutput(
                    "\u{1B}[32m✔\u{1B}[0m swift test — 44 suites passed\n\u{1B}[36m➜\u{1B}[0m xcodebuild -scheme AIElementsDemo build",
                    command: "swift test",
                    exitCode: 0
                )
                AIArtifact(
                    title: "Launch checklist",
                    kind: .markdown,
                    content: "# Launch checklist\n\n- [x] Freeze scope\n- [x] Confirm rollback owner\n- [ ] Dry-run launch day\n- [ ] Publish release notes\n",
                    metadata: [AIArtifactMetadata(label: "Language", value: "Markdown")],
                    onExport: { _ in }
                )
            }
        }
    }

    private var voiceSection: some View {
        section("Voice & presence", "Persona orb, recording bar, and waveform visualizer.") {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    AIPersona(name: "Idle", state: .idle, size: 58)
                    AIPersona(name: "Listening", state: .listening, size: 58, level: 0.4)
                    AIPersona(name: "Speaking", state: .speaking, size: 58, level: 0.7)
                }
                AIVoiceInputBar(
                    state: .recording,
                    levels: (0..<40).map { Float(abs(sin(Double($0) / 5))) },
                    elapsed: 65,
                    onStart: {},
                    onCancel: {},
                    onSend: {}
                )
                AIAudioWaveform(levels: [0.1, 0.4, 0.8, 0.3, 0.65, 0.5, 0.2, 0.9, 0.35, 0.6])
            }
        }
    }

    private var streamingSection: some View {
        section("Streaming & feedback", "Live tokens, status indicators, Markdown, and message actions.") {
            VStack(alignment: .leading, spacing: 14) {
                AIStreamingIndicator(
                    phase: .usingTool,
                    startedAt: Date().addingTimeInterval(-9),
                    detail: "Search launch notes"
                )
                AIStreamingText(
                    """
                    Streaming **live tokens** with a [citation](https://example.com) and a code fence:

                    ```swift
                    AIMessage(role: .assistant) {
                        Text("Hello, Liquid Glass")
                    }
                    ```

                    - Stabilized partial syntax
                    - Inline cursor
                    """,
                    state: .streaming
                )
                AIResponse(
                    """
                    ## Native Markdown

                    Render headings, lists, tables, and quotes without a web view.

                    | Feature | Supported |
                    | --- | --- |
                    | Tables | Yes |
                    | Code fences | Yes |
                    | Streaming | Yes |
                    """
                )
                AIFeedbackControl(initialValue: .up)
                AIMessageToolbar(
                    text: "The team agreed to launch Friday after the final review.",
                    visibility: .always
                )
            }
        }
    }
}
