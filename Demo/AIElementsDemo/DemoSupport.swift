import SwiftUI
import AIElementsSwift

extension View {
    /// Keeps showcase content readable on iPad and Mac without stretching edge to edge.
    func demoReadableWidth(_ maxWidth: CGFloat = 760) -> some View {
        frame(maxWidth: maxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
    }
}

enum DemoData {
    static let repoURL = URL(string: "https://github.com/andrew-bierman/ai-elements-swift")!

    static let models: [AIModelOption] = [
        AIModelOption(
            id: "nova-4",
            name: "Nova 4",
            provider: "Northwind",
            subtitle: "Balanced everyday model",
            contextWindowTokens: 256_000,
            capabilities: [.reasoning, .tools, .code, .vision, .fast],
            badge: "Default",
            isRecommended: true
        ),
        AIModelOption(
            id: "atlas-reason",
            name: "Atlas Reason",
            provider: "Northwind",
            subtitle: "Extended reasoning for hard problems",
            contextWindowTokens: 1_000_000,
            capabilities: [.reasoning, .tools, .code, .longContext],
            badge: "Deep"
        ),
        AIModelOption(
            id: "lumen-mini",
            name: "Lumen Mini",
            provider: "Solstice",
            subtitle: "Low-latency drafting",
            contextWindowTokens: 128_000,
            capabilities: [.fast, .tools, .vision]
        ),
        AIModelOption(
            id: "echo-voice",
            name: "Echo Voice",
            provider: "Solstice",
            subtitle: "Speech-first assistant",
            contextWindowTokens: 64_000,
            capabilities: [.audio, .fast],
            disabledReason: "Requires an audio entitlement"
        )
    ]

    static let sources: [AICitationSource] = [
        AICitationSource(
            title: "Lisbon offsite playbook",
            url: URL(string: "https://example.com/lisbon-playbook")!,
            snippet: "Book the studio in Alfama for two mornings and keep afternoons for workshops."
        ),
        AICitationSource(
            title: "Launch readiness checklist",
            url: URL(string: "https://example.org/launch-checklist")!,
            snippet: "Confirm rollback owners, release notes, and support rotation before the offsite."
        ),
        AICitationSource(
            title: "Team travel notes",
            url: URL(string: "https://example.net/travel-notes")!,
            snippet: "Eight travellers arrive Sunday; the studio is a short walk from the hotel."
        )
    ]
}

/// One row in the demo conversation. Mirrors what a host app would keep per turn.
struct ChatTurn: Identifiable, Equatable {
    let id: UUID
    let role: AIMessageRole
    var text: String
    var isStreaming: Bool
    var modelName: String?
    var reasoning: String?
    var reasoningState: AIReasoningState
    var reasoningSeconds: TimeInterval?
    var tools: [AIToolCallStep]
    var expandedToolIDs: Set<String>
    var sources: [AICitationSource]
    let timestamp: Date

    init(
        id: UUID = UUID(),
        role: AIMessageRole,
        text: String,
        isStreaming: Bool = false,
        modelName: String? = nil,
        reasoning: String? = nil,
        reasoningState: AIReasoningState = .waiting,
        reasoningSeconds: TimeInterval? = nil,
        tools: [AIToolCallStep] = [],
        expandedToolIDs: Set<String> = [],
        sources: [AICitationSource] = [],
        timestamp: Date = Date()
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.isStreaming = isStreaming
        self.modelName = modelName
        self.reasoning = reasoning
        self.reasoningState = reasoningState
        self.reasoningSeconds = reasoningSeconds
        self.tools = tools
        self.expandedToolIDs = expandedToolIDs
        self.sources = sources
        self.timestamp = timestamp
    }

    static func seed(now: Date = Date()) -> [ChatTurn] {
        let steps = [
            AIToolCallStep(
                id: "seed-1",
                title: "Search launch notes",
                state: .completed,
                startedAt: now.addingTimeInterval(-9),
                finishedAt: now.addingTimeInterval(-6.8),
                input: "Lisbon offsite constraints",
                output: "3 notes matched"
            ),
            AIToolCallStep(
                id: "seed-2",
                title: "Read readiness checklist",
                state: .completed,
                startedAt: now.addingTimeInterval(-6.8),
                finishedAt: now.addingTimeInterval(-5.1),
                input: "launch checklist",
                output: "12 checklist items"
            ),
            AIToolCallStep(
                id: "seed-3",
                title: "Draft agenda",
                state: .completed,
                startedAt: now.addingTimeInterval(-5.1),
                finishedAt: now.addingTimeInterval(-1.4),
                input: "3 days · 8 people",
                output: "Agenda with owners"
            )
        ]
        return [
            ChatTurn(
                role: .user,
                text: "We're running a three-day launch offsite in Lisbon for eight people. Draft an agenda and a readiness checklist.",
                timestamp: now.addingTimeInterval(-70)
            ),
            ChatTurn(
                role: .assistant,
                text: seedBody,
                modelName: "Atlas Reason",
                reasoning: "Reviewing the launch goals, team constraints, and travel notes before drafting the agenda.",
                reasoningState: .completed,
                reasoningSeconds: 3.4,
                tools: steps,
                expandedToolIDs: ["seed-2"],
                sources: Array(DemoData.sources.prefix(2)),
                timestamp: now.addingTimeInterval(-40)
            )
        ]
    }

    private static let seedBody = """
    ### Three-day launch offsite

    **Goal:** leave Lisbon with a tested launch plan, named owners, and agreed rollback steps.

    | Day | Morning | Afternoon |
    | --- | --- | --- |
    | 1 | Launch goals and success metrics | Draft the release narrative |
    | 2 | Demo review and feedback | Workstream deep dives |
    | 3 | Launch-day dry run | Owners, risks, and next steps |

    **Readiness checklist**
    - Confirm the rollback owner and support rotation
    - Freeze scope and publish release notes
    - Book the studio for two mornings

    > Keep afternoons open for workshops so decisions land the same day.
    """
}

/// Deterministic offline replies so the demo streams real components without a model provider.
struct ScriptedReply {
    let reasoning: String
    let toolPlan: [(title: String, input: String, output: String)]
    let body: String
    let sources: [AICitationSource]

    func tools(now: Date) -> [AIToolCallStep] {
        var steps: [AIToolCallStep] = []
        var cursor = now.addingTimeInterval(-2.4)
        for (index, item) in toolPlan.enumerated() {
            let start = cursor
            let end = start.addingTimeInterval(0.7)
            steps.append(
                AIToolCallStep(
                    id: "step-\(index + 1)",
                    title: item.title,
                    state: .completed,
                    startedAt: start,
                    finishedAt: end,
                    input: item.input,
                    output: item.output
                )
            )
            cursor = end
        }
        return steps
    }

    static func reply(for prompt: String) -> ScriptedReply {
        let query = prompt.lowercased()
        if query.contains("code") || query.contains("swift") || query.contains("sample") {
            return .codeSample
        }
        if query.contains("risk") || query.contains("summar") {
            return .risks
        }
        return .agenda
    }

    static let agenda = ScriptedReply(
        reasoning: "Checking the team notes and the launch checklist for anything the agenda has to cover.",
        toolPlan: [
            ("Search launch notes", "lisbon offsite agenda", "3 notes matched"),
            ("Read readiness checklist", "launch checklist", "12 items reviewed")
        ],
        body: """
        ### Launch offsite agenda

        Here is a working draft for the three days in Lisbon:

        1. **Day 1 — Align.** Goals, success metrics, and the release narrative.
        2. **Day 2 — Build.** Demo review, feedback rounds, and workstream deep dives.
        3. **Day 3 — Rehearse.** Launch-day dry run, rollback owners, and next steps.

        > Keep mornings in the studio and afternoons open for workshops.

        | Session | Owner | Output |
        | --- | --- | --- |
        | Goals | Product | Success metrics |
        | Demo review | Engineering | Prioritised fixes |
        | Dry run | Release | Runbook and owners |
        """,
        sources: Array(DemoData.sources.prefix(2))
    )

    static let codeSample = ScriptedReply(
        reasoning: "Choosing a small, self-contained example that shows a message with reasoning and streaming text.",
        toolPlan: [
            ("Search components", "AIMessage AIStreamingText", "2 components matched"),
            ("Read API docs", "AIMessage.swift", "role and metadata parameters")
        ],
        body: """
        Here is a compact SwiftUI view built with **AI Elements Swift**:

        ```swift
        AIMessage(role: .assistant) {
            VStack(alignment: .leading, spacing: 10) {
                AIReasoning(summary: "Thinking…", state: .completed)
                AIStreamingText("Hello from **Liquid Glass**.", state: .streaming)
            }
        }
        ```

        It composes cleanly with `AISources` and `AIPromptComposer`, and the package has no external dependencies.
        """,
        sources: [DemoData.sources[0]]
    )

    static let risks = ScriptedReply(
        reasoning: "Weighing the launch checklist and travel notes to surface the risks that need an owner.",
        toolPlan: [
            ("Read readiness checklist", "risks and owners", "3 open items"),
            ("Search team notes", "support rotation", "1 passage matched")
        ],
        body: """
        ### Top three launch risks

        - **Rollback ownership is unconfirmed.** Name a single owner and rehearse the rollback during the day-three dry run.
        - **Scope can still move.** Freeze the release scope before the offsite and route new requests to a follow-up list.
        - **Support coverage over launch week.** Publish the rotation before travel days and confirm backups for every shift.

        Each risk has a named owner in the readiness checklist, so the offsite can close with decisions instead of open questions.
        """,
        sources: DemoData.sources
    )
}
