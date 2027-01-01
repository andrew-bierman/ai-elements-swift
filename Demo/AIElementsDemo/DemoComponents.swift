import SwiftUI

/// One page of the component list: a component, with the smaller ones that belong to it.
struct DemoComponent: Identifiable, Hashable {
    let name: String
    let summary: String
    let category: DemoCategory
    var related: [String] = []

    var id: String { name }

    func matches(_ query: String) -> Bool {
        query.isEmpty || ([name, summary, category.title] + related).contains { $0.localizedCaseInsensitiveContains(query) }
    }
}

enum DemoCategory: String, CaseIterable, Identifiable {
    case messages
    case streaming
    case composer
    case models
    case reasoning
    case tools
    case workflow
    case code
    case voice
    case foundation

    var id: String { rawValue }

    var title: String {
        switch self {
        case .messages: "Messages"
        case .streaming: "Streaming"
        case .composer: "Composer"
        case .models: "Models"
        case .reasoning: "Reasoning and Sources"
        case .tools: "Tools"
        case .workflow: "Plans and Agents"
        case .code: "Code"
        case .voice: "Voice"
        case .foundation: "Foundation"
        }
    }
}

extension DemoComponent {
    static let all: [DemoComponent] = [
        DemoComponent(name: "AIMessage", summary: "Role-aware message bubbles and assistant text, with metadata headers.", category: .messages),
        DemoComponent(name: "AIMessageActionBar", summary: "Copy, regenerate, edit, feedback, and custom action bar.", category: .messages),
        DemoComponent(name: "AIMessageToolbar", summary: "Hover- or focus-revealed message action toolbar with confirmations.", category: .messages),
        DemoComponent(name: "AIFeedbackControl", summary: "Thumbs up/down rating control with optional structured reason chips.", category: .messages),
        DemoComponent(name: "AIConversation", summary: "Auto-following conversation scroll container with floating jump-to-latest button.", category: .messages, related: ["AIConversationScrollButton"]),
        DemoComponent(name: "AIConversationSearchBar", summary: "In-conversation search bar with role filters and match stepping.", category: .messages),
        DemoComponent(name: "AIConversationExportSheet", summary: "Export sheet for Markdown, JSON, and plain transcript formats with live preview.", category: .messages),
        DemoComponent(name: "AIBranch", summary: "Conversation branch switcher with previous/next controls and summary picker.", category: .messages),
        DemoComponent(name: "AISuggestions", summary: "Horizontal or wrapping quick-reply suggestion chips.", category: .messages),
        DemoComponent(name: "AIOpenInChat", summary: "Validated deep-link handoff pill for opening prompts in external AI clients.", category: .messages),
        DemoComponent(name: "AISystemBanner", summary: "Inline status, quota, offline, and live rate-limit countdown banner.", category: .messages),
        DemoComponent(name: "AIStreamingText", summary: "Incremental Markdown streaming renderer with partial-syntax stabilization and inline cursor.", category: .streaming),
        DemoComponent(name: "AIResponse", summary: "Native Markdown layout supporting headings, lists, blockquotes, code, and GFM tables.", category: .streaming),
        DemoComponent(name: "AIMarkdownTable", summary: "A table that wraps long cells and scrolls sideways when it is still too wide.", category: .streaming),
        DemoComponent(name: "AIStreamingIndicator", summary: "Live status phase badge with active-only elapsed timer and shimmer.", category: .streaming),
        DemoComponent(name: "AIShimmer", summary: "Reduce-Motion-safe animated highlight sweep for active status text.", category: .streaming),
        DemoComponent(name: "AIPromptInput", summary: "A floating input with header, editor, and footer slots.", category: .composer),
        DemoComponent(name: "AIPromptComposer", summary: "Complete chat composer with multiline editor, attachment tray, budget, and Send/Stop.", category: .composer),
        DemoComponent(name: "AIPromptTemplatePicker", summary: "Searchable prompt template gallery with inline {{variable}} slot filling and live preview.", category: .composer),
        DemoComponent(name: "AICommandPalette", summary: "Slash-command and @-mention autocomplete palette with trigger parsing.", category: .composer),
        DemoComponent(name: "AICommandMenu", summary: "Popover command menu with fuzzy ranking, highlighted match ranges, and keyboard navigation.", category: .composer, related: ["AICommandMenuPopover"]),
        DemoComponent(name: "AIAttachment", summary: "Compact removable document and context chip.", category: .composer),
        DemoComponent(name: "AIAttachmentGallery", summary: "Grid and list attachment gallery with file-type inference, upload progress, and size summaries.", category: .composer),
        DemoComponent(name: "AIQuestion", summary: "Structured clarification prompt with single/multi-select options and free-text input.", category: .composer),
        DemoComponent(name: "AIModelPicker", summary: "Model button and searchable, provider-grouped catalog with capability filters.", category: .models, related: ["AIModelPickerCatalog"]),
        DemoComponent(name: "AIModelCapabilitySheet", summary: "Side-by-side model comparison cards highlighting largest context and lowest pricing.", category: .models),
        DemoComponent(name: "AIModelSelector", summary: "Catalog-driven model rows preserving unknown custom models.", category: .models),
        DemoComponent(name: "AIThinkingSlider", summary: "Discrete thinking-level slider bound strictly to host-supported options.", category: .models),
        DemoComponent(name: "AITokenUsageCard", summary: "Expandable token, prompt-cache hit ratio, TTFT/throughput latency, and cost telemetry card.", category: .models),
        DemoComponent(name: "AIReasoning", summary: "Controlled or uncontrolled disclosure for provider-visible reasoning summaries and steps.", category: .reasoning),
        DemoComponent(name: "AIChainOfThought", summary: "Structured research chain-of-thought timeline with search queries and cited source pills.", category: .reasoning),
        DemoComponent(name: "AICitation", summary: "Inline numbered citation badge opening a source detail popover.", category: .reasoning),
        DemoComponent(name: "AISources", summary: "Collapsible grouped sources accordion with domain badges and list/domain view modes.", category: .reasoning),
        DemoComponent(name: "AISourcePassage", summary: "Cited passage preview row with source number and open action.", category: .reasoning),
        DemoComponent(name: "AIContextMeter", summary: "Context window utilization ring and segmented token breakdown.", category: .reasoning),
        DemoComponent(name: "AIMemoryCard", summary: "Saved-memory card with category badge, tags, pin, copy, edit, and forget actions.", category: .reasoning, related: ["AIMemoryList"]),
        DemoComponent(name: "AIDisclosure", summary: "Reusable collapsible disclosure container with SF Symbol header.", category: .reasoning),
        DemoComponent(name: "AIToolCall", summary: "Structured tool invocation card with category icons, JSON pretty-printing, masking, and retry/cancel.", category: .tools, related: ["AIToolCallGroup"]),
        DemoComponent(name: "AITool", summary: "Foundational stateful disclosure card for tool input, output, and error.", category: .tools),
        DemoComponent(name: "AIToolCallTimeline", summary: "Chronological multi-tool timeline with status connectors and active-only live duration timer.", category: .tools),
        DemoComponent(name: "AIActivityRow", summary: "Compact activity row for pending, running, completed, and failed work.", category: .tools),
        DemoComponent(name: "AIConfirmation", summary: "Tool approval card with risk badge, sensitive parameter redaction, and approve/deny/edit.", category: .tools),
        DemoComponent(name: "AIQueue", summary: "Expandable pending-task queue with promote, reorder, cancel, and clear controls.", category: .tools),
        DemoComponent(name: "AIMCPServerCard", summary: "Expandable Model Context Protocol server health card with tool risk badges and search.", category: .tools, related: ["AIMCPServerList"]),
        DemoComponent(name: "AIPlan", summary: "Collapsible multi-step execution plan card with progress tracking.", category: .workflow),
        DemoComponent(name: "AITaskList", summary: "Nested hierarchical agent task checklist with progress bar and status filters.", category: .workflow),
        DemoComponent(name: "AIWorkflowStep", summary: "Expandable workflow step card with connector rail and host-supplied duration.", category: .workflow),
        DemoComponent(name: "AIWorkflowCanvas", summary: "A workflow graph that scrolls and zooms.", category: .workflow),
        DemoComponent(name: "AIAgentCard", summary: "Sub-agent status card with role badge, active tool indicator, progress, and control hooks.", category: .workflow),
        DemoComponent(name: "AICheckpoint", summary: "Conversation checkpoint divider with restore and branch actions.", category: .workflow),
        DemoComponent(name: "AICodeBlock", summary: "Pre-tokenized lazy syntax-highlighted code block with text selection, copy, wrap, and line numbers.", category: .code),
        DemoComponent(name: "AIArtifact", summary: "Collapsible code, Markdown, and preview tabbed artifact card with export.", category: .code),
        DemoComponent(name: "AIFileTree", summary: "Hierarchical workspace file tree with SF Symbol file icons, search, and selection.", category: .code),
        DemoComponent(name: "AITestResults", summary: "Structured test suite summary with pass/fail/skip filters and failure details.", category: .code),
        DemoComponent(name: "AITerminalOutput", summary: "ANSI-colored terminal output viewer with fast UTF-8 parsing and collapsible logs.", category: .code),
        DemoComponent(name: "AISandboxOutput", summary: "Tabbed stdout/stderr/files execution sandbox card with exit status, duration, and copy.", category: .code),
        DemoComponent(name: "AIWebPreview", summary: "Responsive viewport switcher, copyable address bar, and reload controls.", category: .code, related: ["AIWebPreviewPlaceholder"]),
        DemoComponent(name: "AICommit", summary: "Git commit card with SHA copy, author metadata, diff stats, and expandable file list.", category: .code),
        DemoComponent(name: "AISchemaDisplay", summary: "Collapsible JSON Schema parameter inspector with required-only filter and type badges.", category: .code),
        DemoComponent(name: "AIJSONInspector", summary: "Interactive collapsible JSON tree viewer with search auto-expansion and JSONPath copy.", category: .code),
        DemoComponent(name: "AIStackTrace", summary: "Multi-language stack trace viewer highlighting app frames vs system/library frames.", category: .code),
        DemoComponent(name: "AIDiffView", summary: "Unified and split code diff viewer with syntax-colored hunks and line numbers.", category: .code),
        DemoComponent(name: "AIImagePreview", summary: "Media image preview card with zoom, metadata badges, loading/error states, and export hooks.", category: .code, related: ["AIImagePreviewContent"]),
        DemoComponent(name: "AISnippet", summary: "Compact copyable command snippet pill with prompt prefix and confirmation state.", category: .code),
        DemoComponent(name: "AIEnvironmentVariables", summary: "Secret-masked environment variable inspector with reveal toggles and .env copy.", category: .code),
        DemoComponent(name: "AIPackageInfo", summary: "Package dependency and SemVer metadata card with outdated/license badges.", category: .code),
        DemoComponent(name: "AIMicSelector", summary: "Microphone device picker with permission banner, transport icons, and live VU level meter.", category: .voice),
        DemoComponent(name: "AIAudioPlayer", summary: "Audio playback bar with play/pause, scrubbing timeline, and playback rate controls.", category: .voice),
        DemoComponent(name: "AISpeechInput", summary: "Voice dictation control with listening/processing indicators and live transcript hooks.", category: .voice),
        DemoComponent(name: "AIAudioWaveform", summary: "Responsive audio level waveform bar visualizer for voice recording and playback.", category: .voice),
        DemoComponent(name: "AIVoiceInputBar", summary: "Recording bar combining waveform levels, elapsed clock, cancel, and send.", category: .voice),
        DemoComponent(name: "AITranscription", summary: "Timestamped multi-speaker transcript viewer with search, active segment highlighting, and export.", category: .voice),
        DemoComponent(name: "AIVoiceSelector", summary: "Searchable voice catalog with accent/style filtering and preview playback hooks.", category: .voice, related: ["AIPersona"]),
        DemoComponent(name: "AIIcon", summary: "The SF Symbols the components use.", category: .foundation)
    ]

    @ViewBuilder var sample: some View {
        switch name {
        case "AIMessage": MessageSample()
        case "AIMessageActionBar": MessageActionsSample()
        case "AIMessageToolbar": MessageToolbarSample()
        case "AIFeedbackControl": FeedbackControlSample()
        case "AIConversation": ConversationSample()
        case "AIConversationSearchBar": ConversationSearchBarSample()
        case "AIConversationExportSheet": ConversationExportSheetSample()
        case "AIBranch": BranchSample()
        case "AISuggestions": SuggestionsSample()
        case "AIOpenInChat": OpenInChatSample()
        case "AISystemBanner": SystemBannerSample()
        case "AIStreamingText": StreamingTextSample()
        case "AIResponse": ResponseSample()
        case "AIMarkdownTable": MarkdownTableSample()
        case "AIStreamingIndicator": StreamingIndicatorSample()
        case "AIShimmer": ShimmerSample()
        case "AIPromptInput": PromptInputSample()
        case "AIPromptComposer": PromptComposerSample()
        case "AIPromptTemplatePicker": PromptTemplatePickerSample()
        case "AICommandPalette": CommandPaletteSample()
        case "AICommandMenu": CommandMenuSample()
        case "AIAttachment": AttachmentSample()
        case "AIAttachmentGallery": AttachmentGallerySample()
        case "AIQuestion": QuestionSample()
        case "AIModelPicker": ModelPickerSample()
        case "AIModelCapabilitySheet": ModelCapabilitySheetSample()
        case "AIModelSelector": ModelSelectorSample()
        case "AIThinkingSlider": ThinkingSliderSample()
        case "AITokenUsageCard": TokenUsageCardSample()
        case "AIReasoning": ReasoningSample()
        case "AIChainOfThought": ChainOfThoughtSample()
        case "AICitation": CitationSample()
        case "AISources": SourcesSample()
        case "AISourcePassage": SourcePassageSample()
        case "AIContextMeter": ContextMeterSample()
        case "AIMemoryCard": MemoryCardSample()
        case "AIDisclosure": DisclosureSample()
        case "AIToolCall": ToolCallSample()
        case "AITool": ToolSample()
        case "AIToolCallTimeline": ToolCallTimelineSample()
        case "AIActivityRow": ActivityRowSample()
        case "AIConfirmation": ConfirmationSample()
        case "AIQueue": QueueSample()
        case "AIMCPServerCard": MCPServerCardSample()
        case "AICodeBlock": CodeBlockSample()
        case "AIArtifact": ArtifactSample()
        case "AIFileTree": FileTreeSample()
        case "AITestResults": TestResultsSample()
        case "AITerminalOutput": TerminalOutputSample()
        case "AISandboxOutput": SandboxOutputSample()
        case "AIWebPreview": WebPreviewSample()
        case "AICommit": CommitSample()
        case "AISchemaDisplay": SchemaDisplaySample()
        case "AIJSONInspector": JSONInspectorSample()
        case "AIStackTrace": StackTraceSample()
        case "AIDiffView": DiffViewSample()
        case "AIImagePreview": ImagePreviewSample()
        case "AISnippet": SnippetSample()
        case "AIEnvironmentVariables": EnvironmentVariablesSample()
        case "AIPackageInfo": PackageInfoSample()
        case "AIPlan": PlanSample()
        case "AITaskList": TaskListSample()
        case "AIWorkflowStep": WorkflowStepSample()
        case "AIWorkflowCanvas": WorkflowCanvasSample()
        case "AIAgentCard": AgentCardSample()
        case "AICheckpoint": CheckpointSample()
        case "AIMicSelector": MicSelectorSample()
        case "AIAudioPlayer": AudioPlayerSample()
        case "AISpeechInput": SpeechInputSample()
        case "AIAudioWaveform": AudioWaveformSample()
        case "AIVoiceInputBar": VoiceInputBarSample()
        case "AITranscription": TranscriptionSample()
        case "AIVoiceSelector": VoicePersonaSample()
        case "AIIcon": IconSample()
        default: ContentUnavailableView("No Sample", systemImage: "questionmark.square.dashed")
        }
    }
}
