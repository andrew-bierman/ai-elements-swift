import SwiftUI

/// Classification for a host-stored AI memory entry rendered by `AIMemoryCard` / `AIMemoryList`.
public enum AIMemoryCategory: String, CaseIterable, Equatable, Hashable, Sendable {
    case preference
    case fact
    case instruction
    case context
    case episode

    public var label: String {
        switch self {
        case .preference: "Preference"
        case .fact: "Fact"
        case .instruction: "Instruction"
        case .context: "Context"
        case .episode: "Episode"
        }
    }

    public var systemImage: String {
        switch self {
        case .preference: "slider.horizontal.3"
        case .fact: "bookmark"
        case .instruction: "checklist"
        case .context: "doc.text"
        case .episode: "clock.arrow.circlepath"
        }
    }
}

/// Host-supplied confidence band for a learned or extracted memory.
public enum AIMemoryConfidence: String, CaseIterable, Equatable, Hashable, Sendable {
    case high
    case medium
    case low

    public var label: String {
        switch self {
        case .high: "High confidence"
        case .medium: "Medium confidence"
        case .low: "Tentative"
        }
    }
}

/// A single AI memory entry supplied by the host app.
public struct AIMemoryItem: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let content: String
    public let category: AIMemoryCategory
    public let confidence: AIMemoryConfidence
    public let source: String?
    public let tags: [String]
    public let isPinned: Bool
    public let updatedLabel: String?

    public init(
        id: String,
        title: String,
        content: String,
        category: AIMemoryCategory = .fact,
        confidence: AIMemoryConfidence = .high,
        source: String? = nil,
        tags: [String] = [],
        isPinned: Bool = false,
        updatedLabel: String? = nil
    ) {
        self.id = id
        self.title = title
        self.content = content
        self.category = category
        self.confidence = confidence
        self.source = source
        self.tags = tags
        self.isPinned = isPinned
        self.updatedLabel = updatedLabel
    }
}

/// Aggregated memory counts across categories and pin status.
public struct AIMemorySummary: Equatable, Sendable {
    public let total: Int
    public let pinned: Int
    public let countsByCategory: [AIMemoryCategory: Int]

    public init(total: Int, pinned: Int, countsByCategory: [AIMemoryCategory: Int]) {
        self.total = total
        self.pinned = pinned
        self.countsByCategory = countsByCategory
    }

    public func count(for category: AIMemoryCategory) -> Int {
        countsByCategory[category] ?? 0
    }
}

/// Pure, unit-testable filtering, sorting, and summary helpers for `AIMemoryList`.
public enum AIMemoryFilter {
    /// Summarizes memory counts in a single pass.
    public static func summarize(_ items: [AIMemoryItem]) -> AIMemorySummary {
        var pinned = 0
        var byCategory: [AIMemoryCategory: Int] = [:]
        for item in items {
            if item.isPinned { pinned += 1 }
            byCategory[item.category, default: 0] += 1
        }
        return AIMemorySummary(
            total: items.count,
            pinned: pinned,
            countsByCategory: byCategory
        )
    }

    /// Filters memories by optional category, pinned-only toggle, and case-insensitive search query,
    /// placing pinned items first while preserving deterministic relative order.
    public static func filter(
        _ items: [AIMemoryItem],
        category: AIMemoryCategory? = nil,
        pinnedOnly: Bool = false,
        query: String = ""
    ) -> [AIMemoryItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let matched = items.filter { item in
            if let category, item.category != category { return false }
            if pinnedOnly && !item.isPinned { return false }
            guard !trimmed.isEmpty else { return true }
            if item.title.lowercased().contains(trimmed) { return true }
            if item.content.lowercased().contains(trimmed) { return true }
            if item.category.label.lowercased().contains(trimmed) { return true }
            if let source = item.source?.lowercased(), source.contains(trimmed) { return true }
            return item.tags.contains { $0.lowercased().contains(trimmed) }
        }

        return matched.enumerated().sorted { lhs, rhs in
            if lhs.element.isPinned != rhs.element.isPinned {
                return lhs.element.isPinned
            }
            return lhs.offset < rhs.offset
        }.map { $0.element }
    }
}

/// Liquid Glass card displaying a single host-managed AI memory with pin, copy, and forget actions.
public struct AIMemoryCard: View {
    private let item: AIMemoryItem
    private let onTogglePin: ((AIMemoryItem) -> Void)?
    private let onEdit: ((AIMemoryItem) -> Void)?
    private let onForget: ((AIMemoryItem) -> Void)?

    @State private var isCopied = false
    @State private var actionTrigger = 0
    @State private var copyTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 12
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 13

    public init(
        _ item: AIMemoryItem,
        onTogglePin: ((AIMemoryItem) -> Void)? = nil,
        onEdit: ((AIMemoryItem) -> Void)? = nil,
        onForget: ((AIMemoryItem) -> Void)? = nil
    ) {
        self.item = item
        self.onTogglePin = onTogglePin
        self.onEdit = onEdit
        self.onForget = onForget
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: item.category.systemImage)
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(theme.accent)
                    .frame(width: 20)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(item.title)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                        if item.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(theme.accent)
                                .accessibilityLabel("Pinned")
                        }
                    }

                    HStack(spacing: 6) {
                        Text(item.category.label)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(theme.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(theme.accent.opacity(0.12), in: Capsule())

                        if item.confidence != .high {
                            Text(item.confidence.label)
                                .font(.caption2)
                                .foregroundStyle(theme.muted)
                        }

                        if let updated = item.updatedLabel, !updated.isEmpty {
                            Text(updated)
                                .font(.caption2)
                                .foregroundStyle(theme.muted)
                        }
                    }
                }

                Spacer(minLength: 4)

                actionButtons
            }

            Text(item.content)
                .font(.footnote)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .aiTextSelectionEnabled()

            if !item.tags.isEmpty || (item.source != nil && !(item.source?.isEmpty ?? true)) {
                HStack(spacing: 6) {
                    if let source = item.source, !source.isEmpty {
                        Text(source)
                            .font(.caption2)
                            .foregroundStyle(theme.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    ForEach(item.tags.prefix(3), id: \.self) { tag in
                        Text("#\(tag)")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(theme.muted)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(theme.surface, in: Capsule())
                    }
                }
            }
        }
        .padding(padding)
        .liquidGlassSurface(cornerRadius: 12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(item.isPinned ? theme.accent.opacity(0.35) : theme.border, lineWidth: 1)
        )
        .sensoryFeedback(.selection, trigger: actionTrigger)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .onDisappear { resetTask?.cancel() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(item.category.label): \(item.title)")
    }

    private var actionButtons: some View {
        HStack(spacing: 0) {
            if let onTogglePin {
                Button {
                    actionTrigger += 1
                    onTogglePin(item)
                } label: {
                    Image(systemName: item.isPinned ? "pin.slash" : "pin")
                        .font(.system(size: iconSize, weight: .medium))
                        .foregroundStyle(item.isPinned ? theme.accent : theme.muted)
                        .frame(
                            minWidth: theme.minimumInteractiveSize,
                            minHeight: theme.minimumInteractiveSize
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.isPinned ? "Unpin memory" : "Pin memory")
            }

            if let onEdit {
                Button {
                    actionTrigger += 1
                    onEdit(item)
                } label: {
                    AIIcon(.squarePen, size: iconSize)
                        .foregroundStyle(theme.muted)
                        .frame(
                            minWidth: theme.minimumInteractiveSize,
                            minHeight: theme.minimumInteractiveSize
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Edit memory")
            }

            Button(action: copyMemory) {
                AIIcon(isCopied ? .check : .copy, size: iconSize)
                    .foregroundStyle(isCopied ? .green : theme.muted)
                    .frame(
                        minWidth: theme.minimumInteractiveSize,
                        minHeight: theme.minimumInteractiveSize
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isCopied ? "Memory copied" : "Copy memory")

            if let onForget {
                Button {
                    actionTrigger += 1
                    onForget(item)
                } label: {
                    AIIcon(.trash, size: iconSize)
                        .foregroundStyle(.red.opacity(0.85))
                        .frame(
                            minWidth: theme.minimumInteractiveSize,
                            minHeight: theme.minimumInteractiveSize
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Forget memory")
            }
        }
    }

    private func copyMemory() {
        AIPasteboard.copy("\(item.title): \(item.content)")
        copyTrigger += 1
        isCopied = true
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            isCopied = false
        }
    }
}

/// Searchable, filterable Liquid Glass list of host-managed AI memories.
public struct AIMemoryList: View {
    private let title: String
    private let items: [AIMemoryItem]
    private let summary: AIMemorySummary
    private let onTogglePin: ((AIMemoryItem) -> Void)?
    private let onEdit: ((AIMemoryItem) -> Void)?
    private let onForget: ((AIMemoryItem) -> Void)?

    @State private var selectedCategory: AIMemoryCategory?
    @State private var pinnedOnly = false
    @State private var searchQuery = ""
    @State private var filterTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 12

    public init(
        title: String = "Memory",
        items: [AIMemoryItem],
        onTogglePin: ((AIMemoryItem) -> Void)? = nil,
        onEdit: ((AIMemoryItem) -> Void)? = nil,
        onForget: ((AIMemoryItem) -> Void)? = nil
    ) {
        self.title = title
        self.items = items
        self.summary = AIMemoryFilter.summarize(items)
        self.onTogglePin = onTogglePin
        self.onEdit = onEdit
        self.onForget = onForget
    }

    private var filteredItems: [AIMemoryItem] {
        AIMemoryFilter.filter(
            items,
            category: selectedCategory,
            pinnedOnly: pinnedOnly,
            query: searchQuery
        )
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 10) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title)
                        .font(.headline)
                    Spacer()
                    Text("\(summary.total) saved")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(theme.muted)
                }

                HStack(spacing: 8) {
                    AIIcon(.search, size: 13)
                        .foregroundStyle(theme.muted)
                        .accessibilityHidden(true)
                    TextField("Search memories…", text: $searchQuery)
                        .aiPlainTextFieldStyle()
                        .font(.footnote)
                    if !searchQuery.isEmpty {
                        Button {
                            searchQuery = ""
                        } label: {
                            AIIcon(.x, size: 12)
                                .foregroundStyle(theme.muted)
                                .frame(
                                    minWidth: theme.minimumInteractiveSize,
                                    minHeight: theme.minimumInteractiveSize
                                )
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear search")
                    }
                }
                .padding(.horizontal, 12)
                .frame(minHeight: theme.minimumInteractiveSize)
                .liquidGlassSurface(cornerRadius: 12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        filterPill(label: "All (\(summary.total))", isSelected: selectedCategory == nil && !pinnedOnly) {
                            selectedCategory = nil
                            pinnedOnly = false
                        }
                        if summary.pinned > 0 {
                            filterPill(label: "Pinned (\(summary.pinned))", isSelected: pinnedOnly) {
                                pinnedOnly.toggle()
                            }
                        }
                        ForEach(AIMemoryCategory.allCases, id: \.self) { category in
                            let count = summary.count(for: category)
                            if count > 0 {
                                filterPill(
                                    label: "\(category.label) (\(count))",
                                    isSelected: selectedCategory == category
                                ) {
                                    selectedCategory = selectedCategory == category ? nil : category
                                }
                            }
                        }
                    }
                }

                if filteredItems.isEmpty {
                    Text(items.isEmpty ? "No saved memories" : "No memories match this filter")
                        .font(.footnote)
                        .foregroundStyle(theme.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredItems) { item in
                            AIMemoryCard(
                                item,
                                onTogglePin: onTogglePin,
                                onEdit: onEdit,
                                onForget: onForget
                            )
                        }
                    }
                }
            }
            .padding(padding)
        }
        .sensoryFeedback(.selection, trigger: filterTrigger)
    }

    private func filterPill(label: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            filterTrigger += 1
            action()
        } label: {
            Text(label)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 10)
                .frame(minHeight: theme.minimumInteractiveSize)
                .foregroundStyle(isSelected ? theme.accent : theme.muted)
                .background(
                    isSelected ? theme.accent.opacity(0.14) : theme.surface,
                    in: Capsule()
                )
                .overlay(
                    Capsule().stroke(isSelected ? theme.accent.opacity(0.45) : theme.border, lineWidth: 1)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

#if DEBUG
#Preview("Memory list") {
    ScrollView {
        AIMemoryList(
            items: [
                AIMemoryItem(
                    id: "1",
                    title: "Zero-dependency Swift packages",
                    content: "Keep AIElementsSwift free of third-party package dependencies and support iOS 17+ and macOS 14.2+.",
                    category: .instruction,
                    source: "Workspace rules",
                    tags: ["swift", "spm"],
                    isPinned: true,
                    updatedLabel: "2h ago"
                ),
                AIMemoryItem(
                    id: "2",
                    title: "Concise replies",
                    content: "Prefer concise bullet summaries with clickable file links.",
                    category: .preference,
                    confidence: .medium,
                    tags: ["style"],
                    updatedLabel: "Yesterday"
                )
            ],
            onTogglePin: { _ in },
            onEdit: { _ in },
            onForget: { _ in }
        )
    }
    .frame(width: 440, height: 520)
}
#endif
