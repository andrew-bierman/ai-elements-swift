import SwiftUI

/// Functional grouping for entries in `AIComponentCatalog`.
public enum AIComponentCategory: String, Equatable, Hashable, Sendable, CaseIterable, Identifiable {
    case messages
    case streaming
    case composer
    case models
    case reasoning
    case tools
    case code
    case workflow
    case voice
    case foundation

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .messages: "Messages"
        case .streaming: "Streaming"
        case .composer: "Composer"
        case .models: "Models & Telemetry"
        case .reasoning: "Reasoning & Memory"
        case .tools: "Tools & MCP"
        case .code: "Code & Dev"
        case .workflow: "Plans & Workflows"
        case .voice: "Audio & Voice"
        case .foundation: "Foundation"
        }
    }

    public var iconName: AIIconName {
        switch self {
        case .messages: .squarePen
        case .streaming: .loaderCircle
        case .composer: .paperclip
        case .models: .cpu
        case .reasoning: .brain
        case .tools: .wrench
        case .code: .fileText
        case .workflow: .slidersHorizontal
        case .voice: .music2
        case .foundation: .monitor
        }
    }
}

/// Programmatic descriptor for a component in `AIComponentCatalog`.
public struct AIComponentDescriptor: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let category: AIComponentCategory
    public let summary: String
    public let tags: [String]
    public let usesLiquidGlass: Bool

    public init(
        id: String? = nil,
        name: String,
        category: AIComponentCategory,
        summary: String,
        tags: [String] = [],
        usesLiquidGlass: Bool = true
    ) {
        self.id = id ?? name
        self.name = name
        self.category = category
        self.summary = summary
        self.tags = tags
        self.usesLiquidGlass = usesLiquidGlass
    }
}

/// A deterministic category section produced by `AIComponentCatalogRegistry`.
public struct AIComponentCatalogSection: Identifiable, Equatable, Sendable {
    public let category: AIComponentCategory
    public let components: [AIComponentDescriptor]

    public var id: AIComponentCategory { category }

    public init(category: AIComponentCategory, components: [AIComponentDescriptor]) {
        self.category = category
        self.components = components
    }
}

/// Built-in descriptor registry and pure search/grouping engine for `AIComponentCatalog`.
public enum AIComponentCatalogRegistry {
    /// Curated registry of core AI Elements Swift components.
    public static let allComponents: [AIComponentDescriptor] = [
        // Messages
        AIComponentDescriptor(name: "AIMessage", category: .messages, summary: "Role-aware message bubbles and Liquid Glass assistant cards with metadata headers.", tags: ["chat", "bubble", "glass"]),
        AIComponentDescriptor(name: "AIMessageActionBar", category: .messages, summary: "Liquid Glass copy, regenerate, edit, feedback, and custom action bar.", tags: ["actions", "copy", "feedback"]),
        AIComponentDescriptor(name: "AIMessageToolbar", category: .messages, summary: "Hover- or focus-revealed message action toolbar with confirmations.", tags: ["toolbar", "hover"]),
        AIComponentDescriptor(name: "AIFeedbackControl", category: .messages, summary: "Liquid Glass thumbs up/down rating control with optional structured reason chips.", tags: ["feedback", "rating", "glass"]),
        AIComponentDescriptor(name: "AIConversation", category: .messages, summary: "Auto-following conversation scroll container with floating jump-to-latest pill.", tags: ["scroll", "chat"]),
        AIComponentDescriptor(name: "AIConversationSearchBar", category: .messages, summary: "In-conversation search bar with role filters and match stepping.", tags: ["search", "find", "filter"]),
        AIComponentDescriptor(name: "AIConversationExportSheet", category: .messages, summary: "Export sheet for Markdown, JSON, and plain transcript formats with live preview.", tags: ["export", "share", "json"]),
        AIComponentDescriptor(name: "AIBranch", category: .messages, summary: "Conversation branch switcher with previous/next controls and summary picker.", tags: ["branching", "history"]),
        AIComponentDescriptor(name: "AISuggestions", category: .messages, summary: "Horizontal or wrapping quick-reply suggestion chips.", tags: ["prompts", "chips"]),
        AIComponentDescriptor(name: "AIOpenInChat", category: .messages, summary: "Validated deep-link handoff pill for opening prompts in external AI clients.", tags: ["handoff", "deeplink", "share"]),
        AIComponentDescriptor(name: "AISystemBanner", category: .messages, summary: "Liquid Glass inline status, quota, offline, and live rate-limit countdown banner.", tags: ["banner", "quota", "rate-limit", "alert"]),

        // Streaming
        AIComponentDescriptor(name: "AIStreamingText", category: .streaming, summary: "Incremental Markdown streaming renderer with partial-syntax stabilization and inline cursor.", tags: ["markdown", "cursor", "metrics"]),
        AIComponentDescriptor(name: "AIResponse", category: .streaming, summary: "Native Markdown layout supporting headings, lists, blockquotes, code, and GFM tables.", tags: ["markdown", "tables"]),
        AIComponentDescriptor(name: "AIStreamingIndicator", category: .streaming, summary: "Live status phase badge with active-only elapsed timer and shimmer.", tags: ["status", "shimmer"]),
        AIComponentDescriptor(name: "AIShimmer", category: .streaming, summary: "Reduce-Motion-safe animated highlight sweep for active status text.", tags: ["motion", "status"], usesLiquidGlass: false),

        // Composer
        AIComponentDescriptor(name: "AIPromptInput", category: .composer, summary: "Composable Liquid Glass input chrome with header, editor, and footer slots.", tags: ["input", "composer"]),
        AIComponentDescriptor(name: "AIPromptComposer", category: .composer, summary: "Batteries-included chat composer with multiline editor, attachment tray, budget, and Send/Stop.", tags: ["composer", "attachments"]),
        AIComponentDescriptor(name: "AIPromptTemplatePicker", category: .composer, summary: "Searchable prompt template gallery with inline {{variable}} slot filling and live preview.", tags: ["templates", "variables", "prompts"]),
        AIComponentDescriptor(name: "AICommandPalette", category: .composer, summary: "Liquid Glass slash-command and @-mention autocomplete palette with trigger parsing.", tags: ["slash", "mentions", "autocomplete"]),
        AIComponentDescriptor(name: "AICommandMenu", category: .composer, summary: "Popover command menu with fuzzy ranking, highlighted match ranges, and keyboard navigation.", tags: ["slash", "mentions", "fuzzy"]),
        AIComponentDescriptor(name: "AIAttachment", category: .composer, summary: "Compact removable Liquid Glass document and context chip.", tags: ["chip", "file", "glass"]),
        AIComponentDescriptor(name: "AIAttachmentGallery", category: .composer, summary: "Grid and list attachment gallery with file-type inference, upload progress, and size summaries.", tags: ["attachments", "gallery", "upload"]),
        AIComponentDescriptor(name: "AIQuestion", category: .composer, summary: "Structured clarification prompt with single/multi-select options and free-text input.", tags: ["elicitation", "form"]),

        // Models & Telemetry
        AIComponentDescriptor(name: "AIModelPicker", category: .models, summary: "Liquid Glass picker pill and searchable, provider-grouped catalog with capability filters.", tags: ["picker", "search", "capabilities"]),
        AIComponentDescriptor(name: "AIModelCapabilitySheet", category: .models, summary: "Side-by-side model comparison cards highlighting largest context and lowest pricing.", tags: ["compare", "pricing", "modalities"]),
        AIComponentDescriptor(name: "AIModelSelector", category: .models, summary: "Catalog-driven model rows preserving unknown custom models.", tags: ["list", "selection"], usesLiquidGlass: false),
        AIComponentDescriptor(name: "AIThinkingSlider", category: .models, summary: "Discrete thinking-level slider bound strictly to host-supported options.", tags: ["slider", "reasoning"], usesLiquidGlass: false),
        AIComponentDescriptor(name: "AITokenUsageCard", category: .models, summary: "Expandable token, prompt-cache hit ratio, TTFT/throughput latency, and cost telemetry card.", tags: ["tokens", "cache", "latency", "cost"]),

        // Reasoning & Memory
        AIComponentDescriptor(name: "AIReasoning", category: .reasoning, summary: "Controlled or uncontrolled disclosure for provider-visible reasoning summaries and steps.", tags: ["thinking", "steps", "glass"]),
        AIComponentDescriptor(name: "AIChainOfThought", category: .reasoning, summary: "Structured research chain-of-thought timeline with search queries and cited source pills.", tags: ["research", "chain", "steps"]),
        AIComponentDescriptor(name: "AICitation", category: .reasoning, summary: "Inline numbered citation badge opening a Liquid Glass source detail popover.", tags: ["sources", "popover"]),
        AIComponentDescriptor(name: "AISources", category: .reasoning, summary: "Collapsible grouped sources accordion with domain badges and list/domain view modes.", tags: ["sources", "citations", "domains"]),
        AIComponentDescriptor(name: "AISourcePassage", category: .reasoning, summary: "Cited passage preview row with source number and open action.", tags: ["sources", "passage"], usesLiquidGlass: false),
        AIComponentDescriptor(name: "AIContextMeter", category: .reasoning, summary: "Context window utilization ring and segmented token breakdown.", tags: ["tokens", "meter", "budget"]),
        AIComponentDescriptor(name: "AIMemoryCard", category: .reasoning, summary: "Liquid Glass saved-memory card with category badge, tags, pin, copy, edit, and forget actions.", tags: ["memory", "facts", "pin"]),
        AIComponentDescriptor(name: "AIMemoryList", category: .reasoning, summary: "Searchable, category-filtered list of host-managed AI memories.", tags: ["memory", "search", "filter"]),
        AIComponentDescriptor(name: "AIDisclosure", category: .reasoning, summary: "Reusable collapsible disclosure container with SF Symbol header.", tags: ["collapsible"], usesLiquidGlass: false),

        // Tools & MCP
        AIComponentDescriptor(name: "AIToolCall", category: .tools, summary: "Structured tool invocation card with category icons, JSON pretty-printing, masking, and retry/cancel.", tags: ["json", "group", "glass"]),
        AIComponentDescriptor(name: "AITool", category: .tools, summary: "Foundational stateful disclosure card for tool input, output, and error.", tags: ["tool", "disclosure"]),
        AIComponentDescriptor(name: "AIToolCallTimeline", category: .tools, summary: "Chronological multi-tool timeline with status connectors and active-only live duration timer.", tags: ["timeline", "tools"]),
        AIComponentDescriptor(name: "AIActivityRow", category: .tools, summary: "Compact Equatable execution-state activity row for pending, running, completed, and failed work.", tags: ["activity", "status"], usesLiquidGlass: false),
        AIComponentDescriptor(name: "AIConfirmation", category: .tools, summary: "Tool approval card with risk badge, sensitive parameter redaction, and approve/deny/edit.", tags: ["approval", "safety"]),
        AIComponentDescriptor(name: "AIQueue", category: .tools, summary: "Expandable pending-task queue with promote, reorder, cancel, and clear controls.", tags: ["queue", "tasks"]),
        AIComponentDescriptor(name: "AIMCPServerCard", category: .tools, summary: "Expandable Model Context Protocol server health card with tool risk badges and search.", tags: ["mcp", "tools", "status"]),
        AIComponentDescriptor(name: "AIMCPServerList", category: .tools, summary: "Attention-first filterable fleet overview of connected and degraded MCP servers.", tags: ["mcp", "fleet", "servers"]),

        // Code & Dev
        AIComponentDescriptor(name: "AICodeBlock", category: .code, summary: "Pre-tokenized lazy syntax-highlighted code block with text selection, copy, wrap, and line numbers.", tags: ["syntax", "copy", "glass"]),
        AIComponentDescriptor(name: "AIArtifact", category: .code, summary: "Collapsible code, Markdown, and preview tabbed artifact card with export.", tags: ["artifact", "tabs"]),
        AIComponentDescriptor(name: "AIFileTree", category: .code, summary: "Hierarchical workspace file tree with SF Symbol file icons, search, and selection.", tags: ["files", "tree"]),
        AIComponentDescriptor(name: "AITestResults", category: .code, summary: "Structured test suite summary with pass/fail/skip filters and failure details.", tags: ["testing", "suites"]),
        AIComponentDescriptor(name: "AITerminalOutput", category: .code, summary: "Liquid Glass ANSI-colored terminal output viewer with fast UTF-8 parsing and collapsible logs.", tags: ["terminal", "ansi", "glass"]),
        AIComponentDescriptor(name: "AISandboxOutput", category: .code, summary: "Tabbed stdout/stderr/files execution sandbox card with exit status, duration, and copy.", tags: ["sandbox", "execution", "logs"]),
        AIComponentDescriptor(name: "AIWebPreview", category: .code, summary: "Liquid Glass responsive viewport switcher, copyable address bar, and reload controls.", tags: ["web", "viewport", "glass"]),
        AIComponentDescriptor(name: "AICommit", category: .code, summary: "Git commit card with SHA copy, author metadata, diff stats, and expandable file list.", tags: ["git", "commit", "diff"]),
        AIComponentDescriptor(name: "AISchemaDisplay", category: .code, summary: "Collapsible JSON Schema parameter inspector with required-only filter and type badges.", tags: ["schema", "json", "parameters"]),
        AIComponentDescriptor(name: "AIJSONInspector", category: .code, summary: "Interactive collapsible JSON tree viewer with search auto-expansion and JSONPath copy.", tags: ["json", "tree", "inspector", "path"]),
        AIComponentDescriptor(name: "AIStackTrace", category: .code, summary: "Multi-language stack trace viewer highlighting app frames vs system/library frames.", tags: ["crash", "frames", "debug"]),
        AIComponentDescriptor(name: "AIDiffView", category: .code, summary: "Unified and split code diff viewer with syntax-colored hunks and line numbers.", tags: ["diff", "patch", "code"]),
        AIComponentDescriptor(name: "AIImagePreview", category: .code, summary: "Media image preview card with zoom, metadata badges, loading/error states, and export hooks.", tags: ["image", "media", "preview"]),
        AIComponentDescriptor(name: "AISnippet", category: .code, summary: "Compact copyable command snippet pill with prompt prefix and confirmation state.", tags: ["command", "cli", "copy"]),
        AIComponentDescriptor(name: "AIEnvironmentVariables", category: .code, summary: "Secret-masked environment variable inspector with reveal toggles and .env copy.", tags: ["env", "secrets", "config"]),
        AIComponentDescriptor(name: "AIPackageInfo", category: .code, summary: "Package dependency and SemVer metadata card with outdated/license badges.", tags: ["package", "semver", "dependencies"]),

        // Plans & Workflows
        AIComponentDescriptor(name: "AIPlan", category: .workflow, summary: "Collapsible multi-step execution plan card with progress tracking.", tags: ["plan", "checklist"]),
        AIComponentDescriptor(name: "AITaskList", category: .workflow, summary: "Nested hierarchical agent task checklist with progress bar and status filters.", tags: ["tasks", "checklist", "progress"]),
        AIComponentDescriptor(name: "AIWorkflowStep", category: .workflow, summary: "Expandable workflow step card with connector rail and host-supplied duration.", tags: ["workflow", "step"]),
        AIComponentDescriptor(name: "AIWorkflowCanvas", category: .workflow, summary: "Interactive pan/zoom topological DAG canvas with cycle detection and floating controls.", tags: ["canvas", "dag", "graph", "nodes"]),
        AIComponentDescriptor(name: "AIAgentCard", category: .workflow, summary: "Sub-agent status card with role badge, active tool indicator, progress, and control hooks.", tags: ["agent", "subagent", "status"]),
        AIComponentDescriptor(name: "AICheckpoint", category: .workflow, summary: "Conversation checkpoint divider with restore and branch actions.", tags: ["checkpoint", "restore"]),

        // Audio & Voice
        AIComponentDescriptor(name: "AIMicSelector", category: .voice, summary: "Microphone device picker with permission banner, transport icons, and live VU level meter.", tags: ["mic", "audio", "meter", "devices"]),
        AIComponentDescriptor(name: "AIAudioPlayer", category: .voice, summary: "Audio playback bar with play/pause, scrubbing timeline, and playback rate controls.", tags: ["audio", "player", "playback"]),
        AIComponentDescriptor(name: "AISpeechInput", category: .voice, summary: "Voice dictation control with listening/processing indicators and live transcript hooks.", tags: ["speech", "dictation", "voice"]),
        AIComponentDescriptor(name: "AIAudioWaveform", category: .voice, summary: "Responsive audio level waveform bar visualizer for voice recording and playback.", tags: ["waveform", "levels", "audio"]),
        AIComponentDescriptor(name: "AIVoiceInputBar", category: .voice, summary: "Liquid Glass recording bar combining waveform levels, elapsed clock, cancel, and send.", tags: ["voice", "recording", "input"]),
        AIComponentDescriptor(name: "AITranscription", category: .voice, summary: "Timestamped multi-speaker transcript viewer with search, active segment highlighting, and export.", tags: ["transcript", "speakers", "timestamps"]),
        AIComponentDescriptor(name: "AIVoiceSelector", category: .voice, summary: "Searchable voice catalog with accent/style filtering and preview playback hooks.", tags: ["voice", "tts", "picker"]),
        AIComponentDescriptor(name: "AIPersona", category: .voice, summary: "Animated Reduce-Motion-aware Liquid Glass voice persona orb for idle, listening, thinking, and speaking.", tags: ["persona", "orb", "voice"]),

        // Foundation
        AIComponentDescriptor(name: "AIComponentCatalog", category: .foundation, summary: "Searchable, category-filtered interactive catalog gallery for exploring AIElementsSwift.", tags: ["catalog", "gallery", "showcase"]),
        AIComponentDescriptor(name: "AILiquidGlass", category: .foundation, summary: "iOS 26 / macOS 26 Liquid Glass modifiers and containers with Reduce Transparency fallbacks.", tags: ["glass", "hig"]),
        AIComponentDescriptor(name: "AIElementsDesignTokens", category: .foundation, summary: "Semantic typography, spacing, high-contrast theme presets, and WCAG contrast auditor.", tags: ["theme", "wcag", "tokens"], usesLiquidGlass: false),
        AIComponentDescriptor(name: "AIIcon", category: .foundation, summary: "47 Lucide-audited semantic SF Symbols with VoiceOver labels and Equatable diffing.", tags: ["icons", "sf-symbols"], usesLiquidGlass: false)
    ]

    /// Filters descriptors by multi-term query, optional category, and optional Liquid Glass flag.
    public static func filter(
        _ descriptors: [AIComponentDescriptor] = allComponents,
        query: String = "",
        category: AIComponentCategory? = nil,
        liquidGlassOnly: Bool = false
    ) -> [AIComponentDescriptor] {
        let terms = query
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        return descriptors.filter { item in
            if let category, item.category != category { return false }
            if liquidGlassOnly && !item.usesLiquidGlass { return false }
            guard !terms.isEmpty else { return true }
            let haystack = [
                item.name,
                item.category.label,
                item.summary,
                item.tags.joined(separator: " ")
            ]
            .joined(separator: " ")
            .lowercased()
            return terms.allSatisfy { haystack.contains($0) }
        }
    }

    /// Groups descriptors into deterministic `AIComponentCategory` sections in canonical order.
    public static func groupedSections(
        _ descriptors: [AIComponentDescriptor]
    ) -> [AIComponentCatalogSection] {
        var buckets: [AIComponentCategory: [AIComponentDescriptor]] = [:]
        for item in descriptors {
            buckets[item.category, default: []].append(item)
        }
        return AIComponentCategory.allCases.compactMap { category in
            guard let items = buckets[category], !items.isEmpty else { return nil }
            return AIComponentCatalogSection(category: category, components: items)
        }
    }
}

/// Interactive, searchable, category-grouped gallery view for exploring all
/// AI Elements Swift components and live flagship previews.
public struct AIComponentCatalog: View {
    private let components: [AIComponentDescriptor]
    private let onSelectComponent: ((AIComponentDescriptor) -> Void)?

    @State private var query = ""
    @State private var selectedCategory: AIComponentCategory?
    @State private var liquidGlassOnly = false
    @State private var expandedComponentID: String?
    @State private var sampleDraft = ""
    @State private var sampleModelID = "gemini-neon"
    @State private var actionTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        components: [AIComponentDescriptor] = AIComponentCatalogRegistry.allComponents,
        onSelectComponent: ((AIComponentDescriptor) -> Void)? = nil
    ) {
        self.components = components
        self.onSelectComponent = onSelectComponent
    }

    private var filtered: [AIComponentDescriptor] {
        AIComponentCatalogRegistry.filter(
            components,
            query: query,
            category: selectedCategory,
            liquidGlassOnly: liquidGlassOnly
        )
    }

    private var sections: [AIComponentCatalogSection] {
        AIComponentCatalogRegistry.groupedSections(filtered)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            searchAndFilterHeader
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    if sections.isEmpty {
                        VStack(spacing: 8) {
                            AIIcon(.search, size: 22)
                                .foregroundStyle(theme.muted)
                            Text("No matching components")
                                .font(.callout.weight(.semibold))
                            Text("Try clearing your search or category filter.")
                                .font(.caption)
                                .foregroundStyle(theme.muted)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                    } else {
                        ForEach(sections) { section in
                            sectionView(section)
                        }
                    }
                }
                .padding(.bottom, 16)
            }
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.18) : nil, value: expandedComponentID)
        .sensoryFeedback(.selection, trigger: selectedCategory)
        .sensoryFeedback(.selection, trigger: liquidGlassOnly)
        .sensoryFeedback(.selection, trigger: actionTrigger)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("AI Elements component catalog, \(filtered.count) components")
    }

    private var searchAndFilterHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                AIIcon(.search, size: 13)
                    .foregroundStyle(theme.muted)
                TextField("Search \(components.count) components…", text: $query)
                    .aiPlainTextFieldStyle()
                    .font(.callout)
                    .accessibilityLabel("Search components")
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        AIIcon(.x, size: 12)
                            .foregroundStyle(theme.muted)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear component search")
                }
                Text("\(filtered.count)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.muted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(theme.surface, in: Capsule())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .liquidGlassSurface(cornerRadius: 12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    filterChip("All", isSelected: selectedCategory == nil) {
                        selectedCategory = nil
                    }
                    filterChip("Liquid Glass", isSelected: liquidGlassOnly) {
                        liquidGlassOnly.toggle()
                    }
                    ForEach(AIComponentCategory.allCases) { category in
                        filterChip(category.label, isSelected: selectedCategory == category) {
                            selectedCategory = selectedCategory == category ? nil : category
                        }
                    }
                }
            }
        }
    }

    private func filterChip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? theme.accent : theme.muted)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(isSelected ? theme.accent.opacity(0.14) : theme.surface, in: Capsule())
                .overlay(Capsule().stroke(isSelected ? theme.accent.opacity(0.4) : theme.border, lineWidth: 0.75))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    private func sectionView(_ section: AIComponentCatalogSection) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                AIIcon(section.category.iconName, size: 13)
                    .foregroundStyle(theme.accent)
                Text(section.category.label)
                    .font(.subheadline.weight(.semibold))
                Text("\(section.components.count)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.muted)
            }
            .accessibilityAddTraits(.isHeader)

            AILiquidGlassContainer(spacing: 8) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(section.components) { item in
                        componentCard(item)
                    }
                }
            }
        }
    }

    private func componentCard(_ item: AIComponentDescriptor) -> some View {
        let isExpanded = expandedComponentID == item.id
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                actionTrigger += 1
                expandedComponentID = isExpanded ? nil : item.id
                onSelectComponent?(item)
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(item.name)
                                .font(.footnote.weight(.semibold).monospaced())
                            if item.usesLiquidGlass {
                                Text("Liquid Glass")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(theme.accent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(theme.accent.opacity(0.12), in: Capsule())
                            }
                        }
                        Text(item.summary)
                            .font(.caption)
                            .foregroundStyle(theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    AIIcon(.chevronDown, size: 12)
                        .foregroundStyle(theme.muted)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .padding(.top, 4)
                }
                .padding(12)
                .frame(minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.name), \(item.category.label)")
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

            if isExpanded {
                Divider().overlay(theme.border)
                livePreview(for: item)
                    .padding(12)
            }
        }
        .liquidGlassSurface(cornerRadius: 12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))
    }

    @ViewBuilder private func livePreview(for item: AIComponentDescriptor) -> some View {
        switch item.name {
        case "AIMessage":
            AIMessage(role: .assistant, metadata: AIMessageMetadata(author: "Assistant", modelName: "Gemini Neon"), surfaceStyle: .glass) {
                Text("Native SwiftUI message card with Liquid Glass styling.")
                    .font(.footnote)
            }
        case "AIStreamingText":
            AIStreamingText("Streaming **live tokens** with stabilized Markdown.", state: .streaming)
        case "AIToolCall":
            AIToolCall(name: "search_workspace", status: .completed, category: .search, summary: "4 matches", duration: 0.24)
        case "AIReasoning":
            AIReasoning(summary: "Comparing citations before responding.", state: .completed, elapsedSeconds: 3.0, surfaceStyle: .glass)
        case "AIPromptComposer":
            AIPromptComposer(text: $sampleDraft, placeholder: "Try typing a message…", onSubmit: { _ in sampleDraft = "" })
        case "AIModelPicker":
            AIModelPicker(
                models: [
                    AIModelOption(id: "gemini-neon", name: "Gemini Neon", provider: "Google", contextWindowTokens: 1_000_000, capabilities: [.reasoning, .code]),
                    AIModelOption(id: "claude-sonnet", name: "Claude Sonnet", provider: "Anthropic", contextWindowTokens: 200_000, capabilities: [.code, .tools])
                ],
                selectedID: sampleModelID,
                onSelect: { sampleModelID = $0 }
            )
        case "AICodeBlock":
            AICodeBlock("let greeting = \"Hello, Liquid Glass!\"", language: .swift, title: "Demo.swift", showsLineNumbers: false)
        case "AIShimmer":
            AIShimmer("Thinking…")
        default:
            HStack(spacing: 6) {
                ForEach(item.tags, id: \.self) { tag in
                    Text("#\(tag)")
                        .font(.caption2.monospaced())
                        .foregroundStyle(theme.muted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(theme.surface, in: Capsule())
                }
            }
        }
    }
}

#if DEBUG
#Preview("Interactive component catalog") {
    AIComponentCatalog()
        .padding(16)
        .frame(width: 540, height: 680)
}
#endif
