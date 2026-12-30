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
    case foundation

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .messages: "Messages"
        case .streaming: "Streaming"
        case .composer: "Composer"
        case .models: "Models"
        case .reasoning: "Reasoning & Sources"
        case .tools: "Tools & Approvals"
        case .code: "Code & Dev"
        case .workflow: "Plans & Workflows"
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
        AIComponentDescriptor(name: "AIFeedbackControl", category: .messages, summary: "Thumbs up/down rating control with optional structured reason chips.", tags: ["feedback", "rating"]),
        AIComponentDescriptor(name: "AIConversation", category: .messages, summary: "Auto-following conversation scroll container with floating jump-to-latest pill.", tags: ["scroll", "chat"]),
        AIComponentDescriptor(name: "AIBranch", category: .messages, summary: "Conversation branch switcher with previous/next controls and summary picker.", tags: ["branching", "history"]),
        AIComponentDescriptor(name: "AISuggestions", category: .messages, summary: "Horizontal or wrapping quick-reply suggestion chips.", tags: ["prompts", "chips"]),

        // Streaming
        AIComponentDescriptor(name: "AIStreamingText", category: .streaming, summary: "Incremental Markdown streaming renderer with partial-syntax stabilization and inline cursor.", tags: ["markdown", "cursor", "metrics"]),
        AIComponentDescriptor(name: "AIResponse", category: .streaming, summary: "Native Markdown layout supporting headings, lists, blockquotes, code, and GFM tables.", tags: ["markdown", "tables"]),
        AIComponentDescriptor(name: "AIStreamingIndicator", category: .streaming, summary: "Live status phase badge with optional elapsed time and stop action.", tags: ["status", "shimmer"]),
        AIComponentDescriptor(name: "AIShimmer", category: .streaming, summary: "Reduce-Motion-safe animated highlight sweep for active status text.", tags: ["motion", "status"], usesLiquidGlass: false),

        // Composer
        AIComponentDescriptor(name: "AIPromptInput", category: .composer, summary: "Composable Liquid Glass input chrome with header, editor, and footer slots.", tags: ["input", "composer"]),
        AIComponentDescriptor(name: "AIPromptComposer", category: .composer, summary: "Batteries-included chat composer with multiline editor, attachment tray, budget, and Send/Stop.", tags: ["composer", "attachments"]),
        AIComponentDescriptor(name: "AIAttachment", category: .composer, summary: "Compact removable document and context chip.", tags: ["chip", "file"], usesLiquidGlass: false),
        AIComponentDescriptor(name: "AIQuestion", category: .composer, summary: "Structured clarification prompt with single/multi-select options and free-text input.", tags: ["elicitation", "form"]),

        // Models
        AIComponentDescriptor(name: "AIModelPicker", category: .models, summary: "Liquid Glass picker pill and searchable, provider-grouped catalog with capability filters.", tags: ["picker", "search", "capabilities"]),
        AIComponentDescriptor(name: "AIModelSelector", category: .models, summary: "Catalog-driven model rows preserving unknown custom models.", tags: ["list", "selection"], usesLiquidGlass: false),
        AIComponentDescriptor(name: "AIThinkingSlider", category: .models, summary: "Discrete thinking-level slider bound strictly to host-supported options.", tags: ["slider", "reasoning"], usesLiquidGlass: false),

        // Reasoning & Sources
        AIComponentDescriptor(name: "AIReasoning", category: .reasoning, summary: "Controlled or uncontrolled disclosure for provider-visible reasoning summaries and steps.", tags: ["thinking", "steps", "glass"]),
        AIComponentDescriptor(name: "AICitation", category: .reasoning, summary: "Inline numbered citation badge opening a Liquid Glass source detail popover.", tags: ["sources", "popover"]),
        AIComponentDescriptor(name: "AISourcePassage", category: .reasoning, summary: "Cited passage preview row with source number and open action.", tags: ["sources", "passage"], usesLiquidGlass: false),
        AIComponentDescriptor(name: "AIContextMeter", category: .reasoning, summary: "Context window utilization ring and segmented token/cost breakdown.", tags: ["tokens", "meter", "budget"]),
        AIComponentDescriptor(name: "AIDisclosure", category: .reasoning, summary: "Reusable collapsible disclosure container with SF Symbol header.", tags: ["collapsible"], usesLiquidGlass: false),

        // Tools & Approvals
        AIComponentDescriptor(name: "AIToolCall", category: .tools, summary: "Structured tool invocation card with category icons, JSON pretty-printing, masking, and retry/cancel.", tags: ["json", "group", "glass"]),
        AIComponentDescriptor(name: "AITool", category: .tools, summary: "Foundational stateful disclosure card for tool input, output, and error.", tags: ["tool", "disclosure"]),
        AIComponentDescriptor(name: "AIToolCallTimeline", category: .tools, summary: "Chronological multi-tool timeline with status connectors and durations.", tags: ["timeline", "tools"]),
        AIComponentDescriptor(name: "AIConfirmation", category: .tools, summary: "Tool approval card with risk badge, sensitive parameter redaction, and approve/deny/edit.", tags: ["approval", "safety"]),
        AIComponentDescriptor(name: "AIQueue", category: .tools, summary: "Expandable pending-task queue with promote, reorder, cancel, and clear controls.", tags: ["queue", "tasks"]),

        // Code & Dev
        AIComponentDescriptor(name: "AICodeBlock", category: .code, summary: "Syntax-highlighted code block with copy confirmation, wrap toggle, and line numbers.", tags: ["syntax", "copy", "glass"]),
        AIComponentDescriptor(name: "AIArtifact", category: .code, summary: "Collapsible code, Markdown, and preview tabbed artifact card with export.", tags: ["artifact", "tabs"]),
        AIComponentDescriptor(name: "AIFileTree", category: .code, summary: "Hierarchical workspace file tree with status indicators and selection.", tags: ["files", "tree"]),
        AIComponentDescriptor(name: "AITestResults", category: .code, summary: "Structured test suite summary with pass/fail/skip filters and failure details.", tags: ["testing", "suites"]),
        AIComponentDescriptor(name: "AITerminalOutput", category: .code, summary: "ANSI-colored terminal output viewer with exit status and collapsible logs.", tags: ["terminal", "ansi"]),
        AIComponentDescriptor(name: "AIWebPreview", category: .code, summary: "Responsive viewport switcher and address bar chrome for web previews.", tags: ["web", "viewport"]),

        // Plans & Workflows
        AIComponentDescriptor(name: "AIPlan", category: .workflow, summary: "Collapsible multi-step execution plan card with progress tracking.", tags: ["plan", "checklist"]),
        AIComponentDescriptor(name: "AIWorkflowStep", category: .workflow, summary: "Expandable workflow step card with connector rail and host-supplied duration.", tags: ["workflow", "step"]),
        AIComponentDescriptor(name: "AICheckpoint", category: .workflow, summary: "Conversation checkpoint divider with restore and branch actions.", tags: ["checkpoint", "restore"]),

        // Foundation
        AIComponentDescriptor(name: "AILiquidGlass", category: .foundation, summary: "iOS 26 / macOS 26 Liquid Glass modifiers and containers with Reduce Transparency fallbacks.", tags: ["glass", "hig"]),
        AIComponentDescriptor(name: "AIElementsDesignTokens", category: .foundation, summary: "Semantic typography, spacing, high-contrast theme presets, and WCAG contrast auditor.", tags: ["theme", "wcag", "tokens"], usesLiquidGlass: false),
        AIComponentDescriptor(name: "AIIcon", category: .foundation, summary: "47 Lucide-audited semantic SF Symbols with VoiceOver labels.", tags: ["icons", "sf-symbols"], usesLiquidGlass: false)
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
                    .textFieldStyle(.plain)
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
