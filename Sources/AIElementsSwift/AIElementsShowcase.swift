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
                    .aiPlainTextFieldStyle().padding(.vertical, 8)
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
                "{\"name\": \"ai-elements-swift\", \"stars\": 42, \"private\": true}",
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
#Preview("Context meter and citations") {
    ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            AIContextMeter(system: 2_000, history: 18_000, tools: 4_000, output: 1_000, capacity: 128_000)
            AIContextMeter(system: 2_000, history: 92_000, tools: 8_000, output: 3_000, capacity: 128_000)
            AIContextMeter(system: 2_000, history: 118_000, tools: 6_000, output: 4_000, capacity: 128_000)
            HStack(spacing: 8) {
                AICitation(number: 1, title: "Launch planning — meeting notes",
                            url: URL(string: "https://www.example.com/launch-planning")!,
                            snippet: "Let's launch Friday once the final review is complete.", onOpen: { _ in })
                AICitation(number: 2, title: "Release checklist",
                            url: URL(string: "https://docs.example.org/checklist")!,
                            snippet: "Confirm the rollback plan before tagging the release.", onOpen: { _ in })
            }
        }.padding(24)
    }.frame(width: 520, height: 560)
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
                    input: "owner: andrew-bierman\nrepo: ai-elements-swift",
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
#Preview("Tool timeline and streaming status") {
    let now = Date()
    return ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            AIStreamingIndicator(phase: .usingTool, startedAt: now.addingTimeInterval(-9), detail: "Search meetings")
            AIToolCallTimeline(
                steps: [
                    .init(id: "1", title: "Search meetings", state: .completed, startedAt: now.addingTimeInterval(-9), finishedAt: now.addingTimeInterval(-6), input: "launch plan", output: "2 passages returned"),
                    .init(id: "2", title: "Summarize passages", state: .running, startedAt: now.addingTimeInterval(-6)),
                    .init(id: "3", title: "Draft answer", state: .pending)
                ],
                initiallyExpanded: ["1"]
            )
        }.padding(24)
    }.frame(width: 520, height: 420)
}
#endif

#if DEBUG
#Preview("Terminal and web preview") {
    ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            AITerminalOutput("\u{1B}[32m✔\u{1B}[0m Build complete", command: "swift build", exitCode: 0)
            AITerminalOutput("\u{1B}[1;31merror:\u{1B}[0m missing symbol", command: "swift test", exitCode: 1)
            AIWebPreview(url: URL(string: "https://example.com/preview"))
                .frame(height: 320)
        }.padding(24)
    }.frame(width: 560, height: 720)
}
#endif

#if DEBUG
private struct ConversationShowcaseMessage: Identifiable {
    let id: Int
    let text: String
}

private struct ConversationShowcase: View {
    @State private var messages = (1...20).map { ConversationShowcaseMessage(id: $0, text: "Showcase message \($0)") }

    var body: some View {
        VStack(spacing: 12) {
            AIConversation(items: messages) { message in
                Text(message.text)
                    .padding(10)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
            }
            .frame(height: 320)
            Button("Add message") {
                messages.append(.init(id: messages.count + 1, text: "Showcase message \(messages.count + 1)"))
            }
            AIConversationScrollButton(unreadCount: 3, action: {})
        }
        .padding(24)
        .frame(width: 480)
    }
}

#Preview("Conversation and scroll pill") {
    ConversationShowcase()
}
#endif

#if DEBUG
#Preview("Message toolbar and feedback") {
    VStack(alignment: .leading, spacing: 20) {
        AIMessage(role: .assistant) {
            Text("The team agreed to launch Friday after the final review.").font(.system(size: 14))
        }
        AIMessageToolbar(text: "The team agreed to launch Friday after the final review.", visibility: .always)
        AIFeedbackControl(initialValue: .down)
    }
    .padding(24)
    .frame(width: 520)
}
#endif

#if DEBUG
private struct CommandMenuShowcase: View {
    @State private var lastSelection = "None"

    private let categories: [AICommandMenuCategory] = [
        AICommandMenuCategory(id: "writing", title: "Writing", symbol: .squarePen),
        AICommandMenuCategory(id: "analysis", title: "Analysis", symbol: .slidersHorizontal)
    ]

    private let commands: [AICommandMenuItem] = [
        AICommandMenuItem(id: "summarize", title: "Summarize", detail: "Condense the conversation",
                           categoryID: "writing", shortcut: "⌘S", symbol: .fileText),
        AICommandMenuItem(id: "rewrite", title: "Rewrite", detail: "Improve the last reply",
                           categoryID: "writing", shortcut: "⌘R", symbol: .squarePen),
        AICommandMenuItem(id: "translate", title: "Translate", detail: "Translate to another language",
                           categoryID: "writing", symbol: .globe),
        AICommandMenuItem(id: "analyze", title: "Analyze", detail: "Break the request into steps",
                           categoryID: "analysis", shortcut: "⌘A", symbol: .slidersHorizontal),
        AICommandMenuItem(id: "plan", title: "Plan", detail: "Draft a multi-step plan",
                           categoryID: "analysis", symbol: .check),
        AICommandMenuItem(id: "research", title: "Research", detail: "Search the sources",
                           categoryID: "analysis", isEnabled: false)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            AICommandMenu(
                kind: .slash,
                categories: categories,
                items: commands
            ) { item in
                lastSelection = item.insertionText(for: .slash)
            }

            AICommandMenuPopover(
                kind: .mention,
                categories: [AICommandMenuCategory(id: "people", title: "People", symbol: .atSign)],
                items: [
                    AICommandMenuItem(id: "ada", title: "Ada Lovelace", detail: "Engineering",
                                       categoryID: "people", symbol: .atSign),
                    AICommandMenuItem(id: "grace", title: "Grace Hopper", detail: "Compilers",
                                       categoryID: "people", symbol: .atSign)
                ],
                onSelect: { item in
                    lastSelection = item.insertionText(for: .mention)
                }
            ) {
                Label("Mention someone", systemImage: "at")
            }

            Text("Last selection: \(lastSelection)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 420)
    }
}

#Preview("Command menu") {
    CommandMenuShowcase()
}
#endif

#if DEBUG
private struct ConversationExportShowcase: View {
    @State private var isPresented = false

    private let messages: [AIConversationExportMessage] = [
        AIConversationExportMessage(
            id: "1",
            role: .user,
            text: "Summarise the launch plan for the team.",
            timestamp: Date(timeIntervalSince1970: 1_767_225_600)
        ),
        AIConversationExportMessage(
            id: "2",
            role: .assistant,
            text: "The team agreed to launch on Friday after the final review.",
            timestamp: Date(timeIntervalSince1970: 1_767_225_660),
            title: "Summary"
        ),
        AIConversationExportMessage(
            id: "3",
            role: .system,
            text: "Sources: 2 passages, 1 document."
        )
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button {
                isPresented = true
            } label: {
                Label("Export conversation", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.bordered)

            AIConversationExportSheet(messages: messages, title: "Launch plan")
                .frame(height: 420)
        }
        .padding(24)
        .frame(width: 620)
        .sheet(isPresented: $isPresented) {
            AIConversationExportSheet(messages: messages, title: "Launch plan") {
                isPresented = false
            }
        }
    }
}

#Preview("Conversation export sheet") {
    ConversationExportShowcase()
}
#endif

#if DEBUG
#Preview("Voice input") {
    VStack(spacing: 16) {
        AIVoiceInputBar(state: .recording, levels: (0..<40).map { Float(abs(sin(Double($0) / 5))) },
                        elapsed: 65, onStart: {}, onCancel: {}, onSend: {})
        AIVoiceInputBar(state: .idle, onStart: {}, onCancel: {}, onSend: {})
        AIAudioWaveform(levels: [0.1, 0.4, 0.8, 0.3])
    }
    .padding(24)
    .frame(width: 420)
}
#endif

#if DEBUG
#Preview("Conversation search and model capabilities") {
    VStack(spacing: 24) {
        AIConversationSearchBarShowcase()
        AIModelCapabilitySheetShowcase()
    }
    .padding(24)
    .frame(width: 560)
}

private struct AIConversationSearchBarShowcase: View {
    @State private var query = "friday"
    @State private var filter = AIConversationSearchFilter.assistant
    var body: some View {
        AIConversationSearchBar(query: $query, filter: $filter, matchCount: 3, currentIndex: 1,
                                onPrevious: {}, onNext: {}, onClose: {})
    }
}

private struct AIModelCapabilitySheetShowcase: View {
    var body: some View {
        AIModelCapabilitySheet(
            models: [
                AIModelCapabilityProfile(id: "a", name: "Fast", provider: "Acme", contextWindow: 128_000,
                                         inputPricePerMillion: 0.5, outputPricePerMillion: 1.5),
                AIModelCapabilityProfile(id: "b", name: "Deep", provider: "Acme", contextWindow: 2_000_000,
                                         inputPricePerMillion: 5, outputPricePerMillion: 20,
                                         inputModalities: [.text, .image, .audio], supportsReasoning: true),
            ],
            selectedID: "b", onSelect: { _ in }
        )
        .frame(height: 260)
    }
}
#endif
