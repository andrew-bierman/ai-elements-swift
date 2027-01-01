import AIElementsSwift
import SwiftUI

// One sample per component file, with the kind of content an app would show.

struct PromptInputSample: View {
    var body: some View {
        VStack(spacing: 16) {
            AIPromptInput(isFocused: true, surfaceStyle: .glass) {
                Text("Ask anything about your codebase…")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            AIPromptInput(isFocused: false, surfaceStyle: .bordered) {
                Text("A composer inside other content")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

private struct AIPromptComposerPreviewHost: View {
    @State private var draft = "Summarize the SwiftUI Liquid Glass changes in this PR."
    @State private var attachments = [
        AIPromptAttachmentItem(id: "1", title: "AILiquidGlass.swift"),
        AIPromptAttachmentItem(id: "2", title: "Package.swift")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AIPromptComposer(
                text: $draft,
                attachments: attachments,
                maxCharacters: 500,
                onRemoveAttachment: { item in
                    attachments.removeAll { $0.id == item.id }
                },
                onAttach: {},
                onSubmit: { _ in draft = "" }
            )
            AIPromptComposer(
                text: .constant(""),
                state: .streaming,
                onSubmit: { _ in },
                onStop: {}
            )
            AIPromptComposer(
                text: .constant(""),
                state: .disabled("Sign in to start a conversation."),
                onSubmit: { _ in }
            )
        }
    }
}

struct PromptComposerSample: View {
    var body: some View {
        AIPromptComposerPreviewHost()
    }
}

struct PromptTemplatePickerSample: View {
    var body: some View {
        AIPromptTemplatePicker(
            templates: [
                AIPromptTemplate(
                    id: "swift-review",
                    title: "SwiftUI HIG Review",
                    summary: "Audit a view for Dynamic Type, Reduce Motion, and 44 pt hit targets.",
                    body: "Review {{file}} for {{focus}} and list concrete fixes.",
                    category: .review,
                    tags: ["swiftui", "hig"],
                    defaultValues: ["focus": "Liquid Glass & VoiceOver"]
                ),
                AIPromptTemplate(
                    id: "perf-audit",
                    title: "Hot-Path Performance Audit",
                    summary: "Find redundant allocations and SwiftUI body recomputations.",
                    body: "Profile {{module}} and propose zero-regression optimizations.",
                    category: .coding,
                    tags: ["perf"]
                )
            ],
            onInsert: { _, _ in }
        )
    }
}

private struct AICommandPalettePreviewHost: View {
    @State private var draft = "Please /sum"
    @State private var selection = AICommandSelectionState()

    private let catalog: [AICommandItem] = [
        AICommandItem(kind: .slash, trigger: "summarize", title: "Summarize thread", subtitle: "Condense recent messages into bullets", category: "Writing", icon: .fileText, badge: "⌘⇧S"),
        AICommandItem(kind: .slash, trigger: "search", title: "Search workspace", subtitle: "Find symbols and docs", category: "Tools", icon: .search),
        AICommandItem(kind: .slash, trigger: "review", title: "Review changes", subtitle: "Audit staged diff for bugs", category: "Code", icon: .check),
        AICommandItem(kind: .mention, trigger: "launch-plan", title: "Launch planning", subtitle: "Meeting notes · Oct 12", category: "Notes", icon: .bookmark),
        AICommandItem(kind: .mention, trigger: "liquid-glass", title: "AILiquidGlass.swift", subtitle: "Sources/AIElementsSwift", category: "Files", icon: .fileText)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let match = AICommandTriggerParser.detectTrigger(in: draft) {
                AICommandPalette(
                    match: match,
                    items: catalog,
                    selection: $selection,
                    onSelect: { item in
                        let updated = AICommandTriggerParser.apply(item, to: draft, replacing: match)
                        draft = updated.text
                    },
                    onDismiss: {}
                )
            }
            Text("Draft: \(draft)")
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)
        }
    }
}

struct CommandPaletteSample: View {
    var body: some View {
        AICommandPalettePreviewHost()
    }
}

struct CommandMenuSample: View {
    var body: some View {
        AICommandMenu(
            kind: .slash,
            categories: [
                AICommandMenuCategory(id: "writing", title: "Writing", symbol: .squarePen),
                AICommandMenuCategory(id: "analysis", title: "Analysis", symbol: .slidersHorizontal)
            ],
            items: [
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
            ],
            onSelect: { _ in }
        )
    }
}

struct AttachmentSample: View {
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                AIAttachment(title: "DesignSystem.swift") {}
                AIAttachment(title: "architecture-notes.md") {}
            }
            .fixedSize()
        }
    }
}

struct AttachmentGallerySample: View {
    var body: some View {
        AIAttachmentGallery(
            items: [
                AIAttachmentEntry(id: "1", title: "architecture.png", byteSize: 482_000, subtitle: "1920×1080"),
                AIAttachmentEntry(id: "2", title: "AILiquidGlass.swift", byteSize: 3_420, subtitle: "101 lines"),
                AIAttachmentEntry(id: "3", title: "standup-recording.m4a", byteSize: 2_350_000, uploadState: .uploading(0.65)),
                AIAttachmentEntry(id: "4", title: "demo-capture.mp4", byteSize: 14_200_000, uploadState: .failed("Exceeds 10 MB limit"))
            ],
            onInspect: { _ in },
            onRemove: { _ in }
        )
    }
}

struct QuestionSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            AIQuestion(
                title: "Which target should I deploy to?",
                prompt: "Staging runs smoke tests before promoting to production.",
                options: [
                    AIQuestionOption(id: "staging", title: "Staging", detail: "Deploy and run automated checks"),
                    AIQuestionOption(id: "prod", title: "Production", detail: "Promote directly to live traffic")
                ],
                policy: AIQuestionSelectionPolicy(mode: .single, allowsFreeform: false, allowsSkip: true)
            )
            AIQuestion(
                title: "Which platforms should be included?",
                options: [
                    AIQuestionOption(id: "ios", title: "iOS 17+"),
                    AIQuestionOption(id: "macos", title: "macOS 14.2+"),
                    AIQuestionOption(id: "visionos", title: "visionOS")
                ],
                policy: AIQuestionSelectionPolicy(
                    mode: .multiple,
                    allowsFreeform: true,
                    allowsSkip: true,
                    minSelections: 1,
                    maxSelections: 2
                ),
                initialSelectedIDs: ["ios"]
            )
            AIQuestion(
                title: "Database migration strategy",
                options: [
                    AIQuestionOption(id: "expand", title: "Expand & contract")
                ],
                initialStatus: .submitted,
                initialSelectedIDs: ["expand"]
            )
            AIQuestion(
                title: "Optional release notes",
                initialStatus: .skipped
            )
        }
    }
}
