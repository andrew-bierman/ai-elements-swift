import AIElementsSwift
import SwiftUI

// One sample per component file, with the kind of content an app would show.

private struct AIMessagePreviewHost: View {
    @State private var feedback: AIMessageFeedback = .positive

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AIMessage(
                role: .user,
                metadata: AIMessageMetadata(author: "You", timestamp: Date().addingTimeInterval(-120))
            ) {
                Text("Stream a SwiftUI Liquid Glass summary with a code snippet.")
            }
            AIMessage(
                role: .assistant,
                metadata: AIMessageMetadata(author: "Assistant", modelName: "Nova 4", timestamp: Date()),
                actionBar: AIMessageActionBar(
                    copyText: "Here is the summary.",
                    onRegenerate: {},
                    feedback: $feedback
                )
            ) {
                AIStreamingText(
                    "Here is a **streaming** example:\n\n```swift\nText(\"Liquid Glass\")\n    .liquidGlassSurface()\n```",
                    state: .streaming,
                    metrics: AIStreamingMetrics(tokenCount: 84, tokensPerSecond: 62.5, elapsedSeconds: 1.3),
                    showsMetrics: true
                )
            }
        }
    }
}

struct MessageSample: View {
    var body: some View {
        AIMessagePreviewHost()
    }
}

struct MessageActionsSample: View {
    var body: some View {
        AIMessageActionBar(
            copyText: "Here is the SwiftUI Liquid Glass implementation.",
            onRegenerate: {},
            onEdit: {},
            feedback: .constant(.positive),
            customActions: [
                AIMessageAction(title: "Bookmark", icon: .bookmark, isProminent: true)
            ],
            onCustomAction: { _ in }
        )
    }
}

struct MessageToolbarSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AIMessageToolbar(text: "Hello", visibility: .always)
            AIMessageToolbar(text: "Hello", actions: [.copy, .regenerate], visibility: .always)
        }
    }
}

struct FeedbackControlSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AIFeedbackControl()
            AIFeedbackControl(initialValue: .down)
        }
    }
}

private struct AIConversationPreviewMessage: Identifiable {
    let id: Int
    let text: String
}

private struct AIConversationPreview: View {
    @State private var messages = (1...30).map { AIConversationPreviewMessage(id: $0, text: "Message \($0)") }

    var body: some View {
        VStack(spacing: 8) {
            AIConversation(items: messages) { message in
                Text(message.text)
            }
            Button("Add message") {
                messages.append(.init(id: messages.count + 1, text: "Message \(messages.count + 1)"))
            }
        }
    }
}

struct ConversationSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            AIConversationPreview()
            VStack(spacing: 16) {
                AIConversationScrollButton(action: {})
                AIConversationScrollButton(unreadCount: 3, action: {})
                AIConversationScrollButton(unreadCount: 120, action: {})
            }
        }
    }
}

private struct AIConversationSearchBarPreviewHost: View {
    @State private var query = "launch"
    @State private var filter = AIConversationSearchFilter.all
    @State private var current: Int? = 0
    private let messages = [
        AISearchableMessage(id: "1", author: .user, text: "When is the launch?"),
        AISearchableMessage(id: "2", author: .assistant, text: "Launch is Friday. The launch review is Thursday."),
        AISearchableMessage(id: "3", author: .tool, text: "calendar.search → launch planning"),
    ]

    var body: some View {
        let found = AIConversationSearch.matches(in: messages, query: query, filter: filter)
        AIConversationSearchBar(
            query: $query, filter: $filter, matchCount: found.count, currentIndex: current,
            onPrevious: { current = AIConversationSearch.previous(before: current, count: found.count) },
            onNext: { current = AIConversationSearch.next(after: current, count: found.count) },
            onClose: {}
        )
    }
}

struct ConversationSearchBarSample: View {
    var body: some View {
        AIConversationSearchBarPreviewHost()
    }
}

private struct AIConversationExportPreviewHost: View {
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
        AIConversationExportSheet(messages: messages, title: "Launch plan")
    }
}

struct ConversationExportSheetSample: View {
    var body: some View {
        AIConversationExportPreviewHost()
    }
}

private struct AIBranchPreview: View {
    @State private var selection = 1

    private let summaries: [AIBranchSummary] = [
        AIBranchSummary(title: "Initial plan", detail: "Launch on Thursday"),
        AIBranchSummary(title: "Review feedback", detail: "Launch on Friday"),
        AIBranchSummary(title: "Final", detail: "Friday after review")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AIBranch(count: 3, selection: $selection)
            AIBranch(count: 3, selection: $selection, summaries: summaries)
            AIBranch(count: 1, selection: .constant(0))
        }
    }
}

struct BranchSample: View {
    var body: some View {
        AIBranchPreview()
    }
}

private struct AISuggestionsPreview: View {
    @State private var lastSuggestion = "None"

    private let suggestions: [AISuggestion] = [
        AISuggestion(title: "Summarize decisions", icon: .fileText),
        AISuggestion(title: "Find action items", icon: .check),
        AISuggestion(title: "Compare options", icon: .slidersHorizontal),
        AISuggestion(title: "Draft a follow-up", icon: .squarePen),
        AISuggestion(title: "Cite sources", icon: .bookOpen)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Horizontal")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            AISuggestions(suggestions: suggestions, layout: .horizontal) { suggestion in
                lastSuggestion = suggestion.title
            }
            Text("Wrapping")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            AISuggestions(suggestions: suggestions, layout: .wrapping) { suggestion in
                lastSuggestion = suggestion.title
            }
            Text("Selected: \(lastSuggestion)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

struct SuggestionsSample: View {
    var body: some View {
        AISuggestionsPreview()
    }
}

struct OpenInChatSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AIOpenInChat(
                prompt: "Review this Liquid Glass implementation for accessibility.",
                targets: [
                    AIChatHandoffTarget(
                        name: "Claude",
                        baseURL: URL(string: "https://claude.ai/new")!,
                        subtitle: "Continue in Claude"
                    ),
                    AIChatHandoffTarget(
                        name: "ChatGPT",
                        baseURL: URL(string: "https://chatgpt.com/")!,
                        subtitle: "Continue in ChatGPT"
                    )
                ],
                onOpen: { _, _ in }
            )
            AIOpenInChat(
                prompt: "Summarize this snippet.",
                targets: [
                    AIChatHandoffTarget(
                        name: "Perplexity",
                        baseURL: URL(string: "https://www.perplexity.ai/search")!
                    )
                ],
                onOpen: { _, _ in }
            )
        }
    }
}

struct SystemBannerSample: View {
    var body: some View {
        VStack(spacing: 12) {
            AISystemBanner(
                severity: .rateLimited,
                title: "Model quota reached",
                message: "Switch to a lighter model or retry automatically once the window resets.",
                resetDate: Date().addingTimeInterval(265),
                primaryAction: AISystemBannerAction(title: "Switch model", icon: .slidersHorizontal),
                onPrimaryAction: {},
                onDismiss: {}
            )
            AISystemBanner(
                severity: .warning,
                title: "Offline mode",
                message: "Local prompts will queue until network connectivity returns.",
                primaryAction: AISystemBannerAction(title: "Retry", icon: .rotateCcw),
                onPrimaryAction: {}
            )
            AISystemBanner(
                severity: .error,
                title: "Provider authentication failed",
                message: "API key was rejected with HTTP 401.",
                onDismiss: {}
            )
        }
    }
}
