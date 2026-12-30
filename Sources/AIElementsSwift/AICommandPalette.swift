import SwiftUI

/// Liquid Glass autocomplete tray for slash commands (`/`) and `@`-mentions.
///
/// The host owns the item catalog and text insertion callback; the palette
/// renders ranked matches, category badges, keyboard selection highlight, and
/// HIG-compliant touch targets.
public struct AICommandPalette: View {
    private let match: AICommandTriggerMatch
    private let items: [AICommandItem]
    private let scoredItems: [AICommandScoredItem]
    private let scoredItemIDs: [String]
    private let maxVisibleRows: Int
    private let externalSelection: Binding<AICommandSelectionState>?
    private let onSelect: (AICommandItem) -> Void
    private let onDismiss: (() -> Void)?

    @State private var internalSelection = AICommandSelectionState()
    @State private var selectTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var headerIconSize: CGFloat = 13
    @ScaledMetric(relativeTo: .footnote) private var rowIconSize: CGFloat = 14

    /// Creates a command palette with internal highlight state.
    public init(
        match: AICommandTriggerMatch,
        items: [AICommandItem],
        maxVisibleRows: Int = 6,
        onSelect: @escaping (AICommandItem) -> Void,
        onDismiss: (() -> Void)? = nil
    ) {
        self.match = match
        self.items = items
        let precomputed = AICommandTriggerParser.filter(items, match: match)
        self.scoredItems = precomputed
        self.scoredItemIDs = precomputed.map(\.id)
        self.maxVisibleRows = max(maxVisibleRows, 1)
        self.externalSelection = nil
        self.onSelect = onSelect
        self.onDismiss = onDismiss
    }

    /// Creates a command palette whose keyboard highlight state is owned by the host.
    public init(
        match: AICommandTriggerMatch,
        items: [AICommandItem],
        selection: Binding<AICommandSelectionState>,
        maxVisibleRows: Int = 6,
        onSelect: @escaping (AICommandItem) -> Void,
        onDismiss: (() -> Void)? = nil
    ) {
        self.match = match
        self.items = items
        let precomputed = AICommandTriggerParser.filter(items, match: match)
        self.scoredItems = precomputed
        self.scoredItemIDs = precomputed.map(\.id)
        self.maxVisibleRows = max(maxVisibleRows, 1)
        self.externalSelection = selection
        self.onSelect = onSelect
        self.onDismiss = onDismiss
    }

    private var activeSelection: AICommandSelectionState {
        var state = externalSelection?.wrappedValue ?? internalSelection
        state.clamp(count: scoredItems.count)
        return state
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                Divider().overlay(theme.border)
                if scoredItems.isEmpty {
                    emptyState
                } else {
                    resultsList
                }
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil, value: scoredItemIDs)
        .sensoryFeedback(.selection, trigger: selectTrigger)
        .onChange(of: match.query) { _, _ in
            resetSelection()
        }
        .onChange(of: match.kind) { _, _ in
            resetSelection()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(match.kind.label) autocomplete")
    }

    // MARK: - Subviews

    private var header: some View {
        HStack(spacing: 8) {
            AIIcon(match.kind.iconName, size: headerIconSize)
                .foregroundStyle(theme.accent)
            Text(match.kind.label)
                .font(.caption.weight(.semibold))
            Text(verbatim: match.rawToken)
                .font(.caption.monospaced())
                .foregroundStyle(theme.muted)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(theme.surface, in: Capsule())
            Spacer(minLength: 8)
            Text("\(scoredItems.count)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(theme.muted)
                .accessibilityLabel("\(scoredItems.count) matches")
            if let onDismiss {
                Button {
                    onDismiss()
                } label: {
                    AIIcon(.x, size: 12)
                        .foregroundStyle(theme.muted)
                        .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss \(match.kind.label.lowercased())")
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, onDismiss == nil ? 12 : 4)
        .frame(minHeight: theme.minimumInteractiveSize)
    }

    private var emptyState: some View {
        HStack(spacing: 8) {
            AIIcon(.search, size: 14)
                .foregroundStyle(theme.muted)
            Text("No matching \(match.kind.label.lowercased()) for \"\(match.rawToken)\"")
                .font(.footnote)
                .foregroundStyle(theme.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var resultsList: some View {
        let listMaxHeight = CGFloat(maxVisibleRows) * 52
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(Array(scoredItems.enumerated()), id: \.element.id) { index, scored in
                    itemRow(scored.item, index: index, isHighlighted: index == activeSelection.selectedIndex)
                }
            }
            .padding(6)
        }
        .frame(maxHeight: listMaxHeight)
    }

    private func itemRow(_ item: AICommandItem, index: Int, isHighlighted: Bool) -> some View {
        Button {
            guard !item.isDisabled else { return }
            updateSelection(index)
            selectTrigger += 1
            onSelect(item)
        } label: {
            HStack(spacing: 10) {
                AIIcon(item.icon, size: rowIconSize)
                    .foregroundStyle(isHighlighted ? theme.accent : theme.muted)
                    .frame(width: 26, height: 26)
                    .background(theme.surface, in: RoundedRectangle(cornerRadius: 7))

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(item.title)
                            .font(.callout.weight(isHighlighted ? .semibold : .medium))
                            .lineLimit(1)
                        Text(verbatim: item.displayTrigger)
                            .font(.caption.monospaced())
                            .foregroundStyle(theme.muted)
                            .lineLimit(1)
                    }
                    if let subtitle = item.subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(theme.muted)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let category = item.category, !category.isEmpty {
                    Text(category)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(theme.muted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(theme.surface, in: Capsule())
                }

                if let badge = item.badge, !badge.isEmpty {
                    Text(badge)
                        .font(.caption2.monospaced())
                        .foregroundStyle(theme.muted)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: theme.minimumInteractiveSize)
            .background(
                isHighlighted ? theme.accent.opacity(0.12) : Color.clear,
                in: RoundedRectangle(cornerRadius: 10)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isHighlighted ? theme.accent.opacity(0.35) : Color.clear, lineWidth: 1)
            )
            .opacity(item.isDisabled ? 0.45 : 1.0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(item.isDisabled)
        .accessibilityLabel("\(item.title), \(item.displayTrigger)")
        .accessibilityHint(item.subtitle ?? "Insert \(item.displayTrigger)")
        .accessibilityAddTraits(isHighlighted ? [.isButton, .isSelected] : [.isButton])
    }

    // MARK: - Helpers

    private func updateSelection(_ index: Int) {
        if let externalSelection {
            externalSelection.wrappedValue.selectedIndex = index
        } else {
            internalSelection.selectedIndex = index
        }
    }

    private func resetSelection() {
        updateSelection(0)
    }
}

#if DEBUG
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
        .padding(24)
        .frame(width: 480)
    }
}

#Preview("Command palette — slash and mentions") {
    AICommandPalettePreviewHost()
}
#endif
