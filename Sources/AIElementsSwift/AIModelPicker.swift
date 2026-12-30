import SwiftUI

/// Capabilities advertised by a host-supplied model option.
public enum AIModelCapability: String, Equatable, Hashable, Sendable, CaseIterable, Identifiable {
    case reasoning
    case vision
    case tools
    case code
    case fast
    case audio
    case longContext

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .reasoning: "Reasoning"
        case .vision: "Vision"
        case .tools: "Tools"
        case .code: "Code"
        case .fast: "Fast"
        case .audio: "Audio"
        case .longContext: "Long context"
        }
    }

    public var systemName: String {
        switch self {
        case .reasoning: "brain"
        case .vision: "eye"
        case .tools: "wrench"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .fast: "bolt.fill"
        case .audio: "waveform"
        case .longContext: "doc.text.magnifyingglass"
        }
    }
}

/// Rich model entry for `AIModelPicker`.
///
/// The host controls which models are authorized and enabled; disabled models
/// remain visible with an explanation rather than silently disappearing.
public struct AIModelOption: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let provider: String
    public let subtitle: String?
    public let contextWindowTokens: Int?
    public let capabilities: [AIModelCapability]
    public let badge: String?
    public let isRecommended: Bool
    public let disabledReason: String?

    public init(
        id: String,
        name: String,
        provider: String,
        subtitle: String? = nil,
        contextWindowTokens: Int? = nil,
        capabilities: [AIModelCapability] = [],
        badge: String? = nil,
        isRecommended: Bool = false,
        disabledReason: String? = nil
    ) {
        self.id = id
        self.name = name
        self.provider = provider
        self.subtitle = subtitle
        self.contextWindowTokens = contextWindowTokens
        self.capabilities = capabilities
        self.badge = badge
        self.isRecommended = isRecommended
        self.disabledReason = disabledReason
    }

    public var isAvailable: Bool { disabledReason == nil }
}

/// Deterministic provider section produced by `AIModelCatalog.groupedByProvider(_:)`.
public struct AIModelProviderGroup: Identifiable, Equatable, Sendable {
    public let provider: String
    public let models: [AIModelOption]

    public var id: String { provider }

    public init(provider: String, models: [AIModelOption]) {
        self.provider = provider
        self.models = models
    }
}

/// Pure, unit-testable filtering, grouping, and formatting logic for `AIModelPicker`.
public enum AIModelCatalog {
    /// Formats a positive context-window token capacity (e.g. `200_000` -> `"200K"`,
    /// `1_500_000` -> `"1.5M"`). Rejects non-positive values.
    public static func formatContextWindow(_ tokens: Int?) -> String? {
        guard let tokens, tokens > 0 else { return nil }
        if tokens >= 1_000_000 {
            let tenths = (tokens + 50_000) / 100_000
            let whole = tenths / 10
            let frac = tenths % 10
            return frac == 0 ? "\(whole)M" : "\(whole).\(frac)M"
        }
        if tokens >= 1_000 {
            return "\(tokens / 1_000)K"
        }
        return "\(tokens)"
    }

    /// Filters models by multi-term search query, required capability set, and availability.
    public static func filter(
        _ models: [AIModelOption],
        query: String = "",
        requiredCapabilities: Set<AIModelCapability> = [],
        includeDisabled: Bool = true
    ) -> [AIModelOption] {
        let terms = query
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        return models.filter { model in
            if !includeDisabled && !model.isAvailable {
                return false
            }
            if !requiredCapabilities.isEmpty {
                let modelCaps = Set(model.capabilities)
                if !requiredCapabilities.isSubset(of: modelCaps) {
                    return false
                }
            }
            guard !terms.isEmpty else { return true }
            let haystack = [
                model.name,
                model.provider,
                model.subtitle ?? "",
                model.badge ?? "",
                model.capabilities.map(\.label).joined(separator: " ")
            ]
            .joined(separator: " ")
            .lowercased()

            return terms.allSatisfy { haystack.contains($0) }
        }
    }

    /// Groups models by `provider` while preserving first-seen provider order.
    public static func groupedByProvider(_ models: [AIModelOption]) -> [AIModelProviderGroup] {
        var order: [String] = []
        var buckets: [String: [AIModelOption]] = [:]
        for model in models {
            if buckets[model.provider] == nil {
                order.append(model.provider)
            }
            buckets[model.provider, default: []].append(model)
        }
        return order.map { provider in
            AIModelProviderGroup(provider: provider, models: buckets[provider] ?? [])
        }
    }

    /// Resolves recent model IDs to available catalog models in recency order,
    /// deduplicated and skipping unknown or disabled entries.
    public static func pinnedRecents(
        _ models: [AIModelOption],
        recentIDs: [String]
    ) -> [AIModelOption] {
        let lookup = Dictionary(models.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<String>()
        var result: [AIModelOption] = []
        for id in recentIDs {
            guard seen.insert(id).inserted,
                  let model = lookup[id],
                  model.isAvailable
            else { continue }
            result.append(model)
        }
        return result
    }

    /// Returns the catalog option matching `selectedID`, if present.
    public static func selectedOption(in models: [AIModelOption], selectedID: String) -> AIModelOption? {
        models.first(where: { $0.id == selectedID })
    }

    /// True when `selectedID` is non-empty and not in the host-supplied catalog.
    public static func isUnknownSelection(in models: [AIModelOption], selectedID: String) -> Bool {
        !selectedID.isEmpty && selectedOption(in: models, selectedID: selectedID) == nil
    }
}

/// Flagship Liquid Glass model picker pill that presents a searchable,
/// provider-grouped catalog popover with capability filters and context badges.
public struct AIModelPicker: View {
    private let models: [AIModelOption]
    private let selectedID: String
    private let currentTitle: String?
    private let recentIDs: [String]
    private let showsSearch: Bool
    private let showsCapabilityFilters: Bool
    private let onSelect: (String) -> Void

    @State private var isPresented = false
    @State private var tapTrigger = 0
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 14
    @ScaledMetric(relativeTo: .body) private var pillCornerRadius: CGFloat = 22

    public init(
        models: [AIModelOption],
        selectedID: String,
        currentTitle: String? = nil,
        recentIDs: [String] = [],
        showsSearch: Bool = true,
        showsCapabilityFilters: Bool = true,
        onSelect: @escaping (String) -> Void
    ) {
        self.models = models
        self.selectedID = selectedID
        self.currentTitle = currentTitle
        self.recentIDs = recentIDs
        self.showsSearch = showsSearch
        self.showsCapabilityFilters = showsCapabilityFilters
        self.onSelect = onSelect
    }

    private var selectedOption: AIModelOption? {
        AIModelCatalog.selectedOption(in: models, selectedID: selectedID)
    }

    private var triggerTitle: String {
        selectedOption?.name ?? currentTitle ?? (selectedID.isEmpty ? "Choose model" : selectedID)
    }

    public var body: some View {
        Button {
            tapTrigger += 1
            isPresented.toggle()
        } label: {
            HStack(spacing: 8) {
                AIIcon(.cpu, size: iconSize)
                    .foregroundStyle(theme.accent)
                VStack(alignment: .leading, spacing: 1) {
                    Text(triggerTitle)
                        .font(.footnote.weight(.semibold))
                        .lineLimit(1)
                    if let provider = selectedOption?.provider {
                        Text(provider)
                            .font(.caption2)
                            .foregroundStyle(theme.muted)
                            .lineLimit(1)
                    }
                }
                if let contextBadge = AIModelCatalog.formatContextWindow(selectedOption?.contextWindowTokens) {
                    Text(contextBadge)
                        .font(.caption2.weight(.medium).monospacedDigit())
                        .foregroundStyle(theme.muted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(theme.surface, in: Capsule())
                }
                AIIcon(.chevronsUpDown, size: 12)
                    .foregroundStyle(theme.muted)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: theme.minimumInteractiveSize)
            .liquidGlassSurface(style: .interactive, cornerRadius: pillCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: pillCornerRadius)
                    .stroke(theme.border, lineWidth: 0.75)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: tapTrigger)
        .accessibilityLabel("Model picker")
        .accessibilityValue(triggerTitle)
        .accessibilityHint("Choose an AI model")
        .aiPopover(isPresented: $isPresented) {
            AIModelPickerCatalog(
                models: models,
                selectedID: selectedID,
                currentTitle: currentTitle,
                recentIDs: recentIDs,
                showsSearch: showsSearch,
                showsCapabilityFilters: showsCapabilityFilters
            ) { chosenID in
                onSelect(chosenID)
                isPresented = false
            }
            .frame(minWidth: 320, idealWidth: 360, maxHeight: 440)
            .padding(12)
        }
    }
}

/// Embeddable, searchable, provider-grouped model catalog view.
public struct AIModelPickerCatalog: View {
    private let models: [AIModelOption]
    private let selectedID: String
    private let currentTitle: String?
    private let recentIDs: [String]
    private let showsSearch: Bool
    private let showsCapabilityFilters: Bool
    private let onSelect: (String) -> Void

    @State private var query = ""
    @State private var requiredCapabilities: Set<AIModelCapability> = []
    @State private var filterTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var searchIconSize: CGFloat = 13

    public init(
        models: [AIModelOption],
        selectedID: String,
        currentTitle: String? = nil,
        recentIDs: [String] = [],
        showsSearch: Bool = true,
        showsCapabilityFilters: Bool = true,
        onSelect: @escaping (String) -> Void
    ) {
        self.models = models
        self.selectedID = selectedID
        self.currentTitle = currentTitle
        self.recentIDs = recentIDs
        self.showsSearch = showsSearch
        self.showsCapabilityFilters = showsCapabilityFilters
        self.onSelect = onSelect
    }

    private var availableCapabilities: [AIModelCapability] {
        let present = Set(models.flatMap(\.capabilities))
        return AIModelCapability.allCases.filter { present.contains($0) }
    }

    private var filteredModels: [AIModelOption] {
        AIModelCatalog.filter(models, query: query, requiredCapabilities: requiredCapabilities)
    }

    private var providerGroups: [AIModelProviderGroup] {
        AIModelCatalog.groupedByProvider(filteredModels)
    }

    private var recents: [AIModelOption] {
        guard query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              requiredCapabilities.isEmpty
        else { return [] }
        return AIModelCatalog.pinnedRecents(models, recentIDs: recentIDs)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showsSearch {
                searchBar
            }
            if showsCapabilityFilters && !availableCapabilities.isEmpty {
                capabilityStrip
            }
            modelList
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil, value: requiredCapabilities)
        .sensoryFeedback(.selection, trigger: selectedID)
        .sensoryFeedback(.selection, trigger: filterTrigger)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            AIIcon(.search, size: searchIconSize)
                .foregroundStyle(theme.muted)
            TextField("Search models or providers…", text: $query)
                .aiPlainTextFieldStyle()
                .font(.callout)
                .accessibilityLabel("Search models")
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
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.border, lineWidth: 1))
    }

    private var capabilityStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            AILiquidGlassContainer(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(availableCapabilities) { capability in
                        let isSelected = requiredCapabilities.contains(capability)
                        Button {
                            filterTrigger += 1
                            if isSelected {
                                requiredCapabilities.remove(capability)
                            } else {
                                requiredCapabilities.insert(capability)
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: capability.systemName)
                                    .font(.system(size: 11, weight: .medium))
                                    .accessibilityHidden(true)
                                Text(capability.label)
                                    .font(.caption.weight(.medium))
                            }
                            .foregroundStyle(isSelected ? theme.accent : theme.muted)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? theme.accent.opacity(0.14) : theme.surface,
                                in: Capsule()
                            )
                            .overlay(
                                Capsule().stroke(isSelected ? theme.accent.opacity(0.5) : theme.border, lineWidth: 0.75)
                            )
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Filter by \(capability.label)")
                        .accessibilityValue(isSelected ? "Active" : "Inactive")
                        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                    }
                }
            }
        }
    }

    private var modelList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                if AIModelCatalog.isUnknownSelection(in: models, selectedID: selectedID) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Current custom model")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.muted)
                            .padding(.horizontal, 8)
                        HStack {
                            Text(currentTitle ?? selectedID)
                                .font(.callout.weight(.medium))
                            Spacer()
                            AIIcon(.check, size: 12)
                                .foregroundStyle(theme.accent)
                        }
                        .padding(.horizontal, 10)
                        .frame(minHeight: theme.minimumInteractiveSize)
                        .background(theme.surface, in: RoundedRectangle(cornerRadius: 10))
                    }
                }

                if !recents.isEmpty {
                    sectionHeader("Recent")
                    ForEach(recents) { model in
                        modelRow(model)
                    }
                }

                if providerGroups.isEmpty {
                    VStack(spacing: 6) {
                        AIIcon(.search, size: 20)
                            .foregroundStyle(theme.muted)
                        Text("No matching models")
                            .font(.callout.weight(.medium))
                        Text("Try clearing your search or capability filters.")
                            .font(.caption)
                            .foregroundStyle(theme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                } else {
                    ForEach(providerGroups) { group in
                        sectionHeader(group.provider)
                        ForEach(group.models) { model in
                            modelRow(model)
                        }
                    }
                }
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(theme.muted)
            .padding(.horizontal, 8)
            .padding(.top, 2)
            .accessibilityAddTraits(.isHeader)
    }

    private func modelRow(_ model: AIModelOption) -> some View {
        let isSelected = model.id == selectedID
        return Button {
            guard model.isAvailable else { return }
            onSelect(model.id)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(model.name)
                            .font(.callout.weight(isSelected ? .semibold : .medium))
                            .lineLimit(1)
                        if model.isRecommended {
                            Text("Recommended")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(theme.accent)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(theme.accent.opacity(0.12), in: Capsule())
                        }
                        if let badge = model.badge, !badge.isEmpty {
                            Text(badge)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(theme.muted)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(theme.surface, in: Capsule())
                        }
                    }

                    if let subtitle = model.subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(theme.muted)
                            .lineLimit(1)
                    }

                    if let disabledReason = model.disabledReason, !disabledReason.isEmpty {
                        Text(disabledReason)
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    } else if !model.capabilities.isEmpty || model.contextWindowTokens != nil {
                        HStack(spacing: 6) {
                            if let context = AIModelCatalog.formatContextWindow(model.contextWindowTokens) {
                                Text("\(context) ctx")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(theme.muted)
                            }
                            ForEach(model.capabilities.prefix(4)) { capability in
                                HStack(spacing: 2) {
                                    Image(systemName: capability.systemName)
                                        .font(.system(size: 9))
                                        .accessibilityHidden(true)
                                    Text(capability.label)
                                        .font(.caption2)
                                }
                                .foregroundStyle(theme.muted)
                            }
                        }
                    }
                }
                Spacer(minLength: 8)
                if isSelected {
                    AIIcon(.check, size: 13)
                        .foregroundStyle(theme.accent)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(minHeight: theme.minimumInteractiveSize)
            .background(isSelected ? theme.surface : Color.clear, in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? theme.accent.opacity(0.35) : Color.clear, lineWidth: 1)
            )
            .opacity(model.isAvailable ? 1.0 : 0.55)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!model.isAvailable)
        .aiTooltip(model.disabledReason ?? model.subtitle ?? model.name)
        .accessibilityLabel("\(model.name), \(model.provider)")
        .accessibilityHint(model.disabledReason ?? "Select \(model.name)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }
}

#if DEBUG
private struct AIModelPickerPreviewHost: View {
    @State private var selectedID = "gemini-neon"

    private let catalog: [AIModelOption] = [
        AIModelOption(
            id: "gemini-neon",
            name: "Gemini Neon",
            provider: "Google",
            subtitle: "Deep reasoning and flagship code generation",
            contextWindowTokens: 1_000_000,
            capabilities: [.reasoning, .code, .vision, .tools, .longContext],
            badge: "XHigh",
            isRecommended: true
        ),
        AIModelOption(
            id: "claude-sonnet",
            name: "Claude Sonnet",
            provider: "Anthropic",
            subtitle: "Balanced coding and everyday chat",
            contextWindowTokens: 200_000,
            capabilities: [.reasoning, .code, .tools, .vision]
        ),
        AIModelOption(
            id: "gpt-mini",
            name: "GPT Mini",
            provider: "OpenAI",
            subtitle: "Low-latency utility tasks",
            contextWindowTokens: 128_000,
            capabilities: [.fast, .tools]
        ),
        AIModelOption(
            id: "local-mlx",
            name: "Local MLX 32B",
            provider: "On-Device",
            subtitle: "Offline private inference",
            contextWindowTokens: 32_768,
            capabilities: [.code],
            disabledReason: "Requires Apple Silicon with 32 GB RAM"
        )
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AIModelPicker(
                models: catalog,
                selectedID: selectedID,
                recentIDs: ["claude-sonnet", "gemini-neon"]
            ) { selectedID = $0 }

            AIModelPickerCatalog(
                models: catalog,
                selectedID: selectedID,
                recentIDs: ["claude-sonnet"]
            ) { selectedID = $0 }
            .padding(12)
            .liquidGlassSurface(cornerRadius: 16)
        }
        .padding(24)
        .frame(width: 460, height: 560)
    }
}

#Preview("Model picker and catalog") {
    AIModelPickerPreviewHost()
}
#endif
