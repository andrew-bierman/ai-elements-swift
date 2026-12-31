import SwiftUI
import AIElementsSwift

struct ChatTab: View {
    @State private var turns: [ChatTurn] = ChatTurn.seed()
    @State private var draft = ""
    @State private var attachments: [AIPromptAttachmentItem] = []
    @State private var feedbacks: [UUID: AIMessageFeedback] = [:]
    @State private var selectedModelID = DemoData.models[0].id
    @State private var streamTick = 0
    @State private var streamTask: Task<Void, Never>?

    private var selectedModel: AIModelOption {
        DemoData.models.first { $0.id == selectedModelID } ?? DemoData.models[0]
    }

    private var isStreaming: Bool { turns.contains { $0.isStreaming } }

    private var composerState: AIPromptSubmissionState {
        isStreaming ? .streaming : .idle
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            if turns.isEmpty {
                welcome
            } else {
                AIConversation(items: turns, scrollTrigger: streamTick) { turn in
                    row(for: turn)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            composer
        }
        .navigationTitle("Chat")
        .onDisappear { streamTask?.cancel() }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            AIModelPicker(
                models: DemoData.models,
                selectedID: selectedModelID,
                recentIDs: ["atlas-reason"],
                onSelect: { selectedModelID = $0 }
            )
            Spacer(minLength: 8)
            if isStreaming {
                Text("Streaming")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            Button {
                newChat()
            } label: {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Start a new chat")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var welcome: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ask the demo assistant")
                            .font(.title2.weight(.semibold))
                        Text("Seeded responses stream locally. No network or API key required.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                AISuggestions(
                    suggestions: [
                        AISuggestion(title: "Draft a launch agenda", icon: .fileText),
                        AISuggestion(title: "Show a SwiftUI code sample", icon: .squarePen),
                        AISuggestion(title: "Summarize launch risks", icon: .check)
                    ],
                    layout: .wrapping
                ) { suggestion in
                    send(suggestion.title)
                }
            }
            .padding(20)
            .demoReadableWidth(680)
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private var composer: some View {
        AIPromptComposer(
            text: $draft,
            placeholder: turns.isEmpty ? "Ask about the launch offsite…" : "Ask a follow-up…",
            state: composerState,
            attachments: attachments,
            maxCharacters: 4000,
            onRemoveAttachment: { item in
                attachments.removeAll { $0.id == item.id }
            },
            onAttach: attachSample,
            onSubmit: { text in send(text) },
            onStop: { stopStreaming() }
        )
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private func row(for turn: ChatTurn) -> some View {
        if turn.role == .user {
            AIMessage(role: .user) {
                Text(turn.text)
                    .font(.callout)
                    .textSelection(.enabled)
            }
        } else {
            AIMessage(
                role: .assistant,
                metadata: AIMessageMetadata(author: "AI Elements", modelName: turn.modelName, timestamp: turn.timestamp),
                surfaceStyle: .glass,
                actionBar: actionBar(for: turn)
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    if let reasoning = turn.reasoning {
                        AIReasoning(
                            summary: reasoning,
                            state: turn.reasoningState,
                            elapsedSeconds: turn.reasoningSeconds,
                            surfaceStyle: .glass
                        )
                    }
                    if !turn.tools.isEmpty {
                        AIToolCallTimeline(steps: turn.tools, initiallyExpanded: turn.expandedToolIDs)
                    }
                    if !turn.text.isEmpty {
                        AIStreamingText(turn.text, state: turn.isStreaming ? .streaming : .completed)
                    } else if turn.isStreaming {
                        AIShimmer(turn.reasoningState == .streaming ? "Reasoning through the request…" : "Writing a response…")
                    }
                    if !turn.sources.isEmpty {
                        AISources(sources: turn.sources)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func actionBar(for turn: ChatTurn) -> AIMessageActionBar? {
        guard !turn.isStreaming, !turn.text.isEmpty else { return nil }
        return AIMessageActionBar(
            copyText: turn.text,
            onRegenerate: { regenerate(turn) },
            feedback: feedbackBinding(for: turn)
        )
    }

    private func feedbackBinding(for turn: ChatTurn) -> Binding<AIMessageFeedback> {
        Binding(
            get: { feedbacks[turn.id] ?? .none },
            set: { newValue in feedbacks[turn.id] = newValue }
        )
    }

    private func attachSample() {
        let samples = [
            AIPromptAttachmentItem(title: "Lisbon brief.pdf", subtitle: "2 pages", icon: .fileText),
            AIPromptAttachmentItem(title: "Team roster.csv", subtitle: "8 travellers", icon: .fileText),
            AIPromptAttachmentItem(title: "Offsite budget.numbers", subtitle: "Draft", icon: .fileText)
        ]
        if let next = samples.first(where: { candidate in !attachments.contains { $0.title == candidate.title } }) {
            attachments.append(next)
        }
    }

    private func send(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isStreaming else { return }
        draft = ""
        attachments.removeAll()
        turns.append(ChatTurn(role: .user, text: text, timestamp: Date()))
        startReply(for: text)
    }

    private func startReply(for prompt: String) {
        streamTask?.cancel()
        let reply = ScriptedReply.reply(for: prompt)
        let now = Date()
        let assistant = ChatTurn(
            role: .assistant,
            text: "",
            isStreaming: true,
            modelName: selectedModel.name,
            reasoning: reply.reasoning,
            reasoningState: .streaming,
            reasoningSeconds: nil,
            tools: reply.tools(now: now),
            expandedToolIDs: [],
            sources: [],
            timestamp: now
        )
        turns.append(assistant)
        let id = assistant.id
        streamTask = Task { @MainActor in
            try? await Task<Never, Never>.sleep(for: .milliseconds(650))
            guard !Task.isCancelled else { return }
            update(id) { turn in
                turn.reasoningState = .completed
                turn.reasoningSeconds = 1.9
                if let first = turn.tools.first { turn.expandedToolIDs = [first.id] }
            }
            let characters = Array(reply.body)
            let chunkSize = max(2, characters.count / 70)
            var index = 0
            while index < characters.count {
                guard !Task.isCancelled else { return }
                index = min(characters.count, index + chunkSize)
                let partial = String(characters[0..<index])
                update(id) { turn in
                    turn.text = partial
                }
                streamTick += 1
                try? await Task<Never, Never>.sleep(for: .milliseconds(22))
            }
            update(id) { turn in
                turn.text = reply.body
                turn.isStreaming = false
                turn.sources = reply.sources
            }
            streamTask = nil
        }
    }

    private func update(_ id: UUID, _ change: (inout ChatTurn) -> Void) {
        guard let index = turns.firstIndex(where: { $0.id == id }) else { return }
        change(&turns[index])
    }

    private func stopStreaming() {
        streamTask?.cancel()
        streamTask = nil
        for index in turns.indices where turns[index].isStreaming {
            turns[index].isStreaming = false
            if turns[index].reasoningState == .streaming {
                turns[index].reasoningState = .completed
            }
            if turns[index].text.isEmpty {
                turns[index].text = "Stopped before the response finished."
            }
        }
    }

    private func regenerate(_ turn: ChatTurn) {
        guard let index = turns.firstIndex(where: { $0.id == turn.id }), index > 0 else { return }
        let previous = turns[index - 1]
        guard previous.role == .user else { return }
        streamTask?.cancel()
        turns.removeSubrange(index...)
        feedbacks[turn.id] = nil
        startReply(for: previous.text)
    }

    private func newChat() {
        streamTask?.cancel()
        streamTask = nil
        turns.removeAll()
        feedbacks.removeAll()
        draft = ""
        attachments.removeAll()
    }
}
