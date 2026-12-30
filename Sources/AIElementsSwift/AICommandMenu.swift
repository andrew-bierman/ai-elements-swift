import SwiftUI

/// A Liquid Glass picker for slash commands and `@` mentions.
///
/// The menu owns only the presentation: the host supplies the commands, the
/// categories, and the selection handler. Fuzzy filtering, ranking, and the
/// keyboard highlight live in `AICommandMenuMatcher` and
/// `AICommandMenuSelection` so they can be unit-tested and reused.
public struct AICommandMenu: View {
    private let kind: AICommandMenuKind
    private let categories: [AICommandMenuCategory]
    private let items: [AICommandMenuItem]
    private let onSelect: (AICommandMenuItem) -> Void
    private let onDismiss: (() -> Void)?
    @State private var query: String
    @State private var selection: AICommandMenuSelection
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var minimumRowHeight: CGFloat = 44

    public init(
        kind: AICommandMenuKind,
        categories: [AICommandMenuCategory],
        items: [AICommandMenuItem],
        query: String = "",
        onSelect: @escaping (AICommandMenuItem) -> Void,
        onDismiss: (() -> Void)? = nil
    ) {
        self.kind = kind
        self.categories = categories
        self.items = items
        self.onSelect = onSelect
        self.onDismiss = onDismiss
        _query = State(initialValue: query)
        _selection = State(initialValue: AICommandMenuSelection(itemIDs: items.map(\.id)))
    }

    /// The ranked results for the current query.
    private var matches: [AICommandMenuMatch] {
        AICommandMenuMatcher.filter(items: items, query: query)
    }

    public var body: some View {
        let currentMatches = matches
        let currentSections = AICommandMenuMatcher.sections(matches: currentMatches, categories: categories)
        VStack(alignment: .leading, spacing: 0) {
            header(matchCount: currentMatches.count)
            searchField
            Divider().opacity(0.35)
            content(sections: currentSections)
        }
        .frame(width: 320)
        .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
        .onAppear { syncSelection() }
        .onChange(of: query) { _, _ in syncSelection() }
        .aiNavigationKeyHandlers(
            onDown: { moveSelection(by: 1) },
            onUp: { moveSelection(by: -1) },
            onEscape: { onDismiss?() }
        )
        .sensoryFeedback(.selection, trigger: selection.highlightedID)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(kind.label)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: moveSelection(by: 1)
            case .decrement: moveSelection(by: -1)
            @unknown default: break
            }
        }
    }

    // MARK: - Sections

    private func header(matchCount: Int) -> some View {
        HStack(spacing: 8) {
            AIIcon(kind.symbol, size: 14)
            Text(kind.label).font(.headline)
            Spacer(minLength: 8)
            Text("\(matchCount)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(theme.muted)
                .accessibilityLabel("\(matchCount) results")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            AIIcon(.search, size: 13)
            TextField("Search \(kind.label.lowercased())", text: $query)
                .aiPlainTextFieldStyle()
                .font(.callout)
                .autocorrectionDisabled()
                .onSubmit { selectHighlighted() }
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    AIIcon(.x, size: 12)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 34)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private func content(sections: [AICommandMenuSection]) -> some View {
        if sections.isEmpty {
            VStack(spacing: 6) {
                AIIcon(.search, size: 20)
                Text("No matches").font(.callout)
                Text("Try a different search term.").font(.caption).foregroundStyle(theme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .accessibilityElement(children: .combine)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(sections) { section in
                        VStack(alignment: .leading, spacing: 2) {
                            sectionHeader(section.category)
                            ForEach(section.matches) { match in
                                row(match)
                            }
                        }
                    }
                }
                .padding(8)
            }
            .frame(maxHeight: 320)
        }
    }

    private func sectionHeader(_ category: AICommandMenuCategory) -> some View {
        HStack(spacing: 6) {
            if let symbol = category.symbol {
                AIIcon(symbol, size: 11)
            }
            Text(category.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.muted)
                .textCase(.uppercase)
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .accessibilityAddTraits(.isHeader)
    }

    private func row(_ match: AICommandMenuMatch) -> some View {
        let item = match.item
        let isHighlighted = selection.highlightedID == item.id
        return Button {
            guard item.isEnabled else { return }
            onSelect(item)
        } label: {
            HStack(spacing: 10) {
                if let symbol = item.symbol {
                    AIIcon(symbol, size: 15)
                }
                VStack(alignment: .leading, spacing: 2) {
                    highlightedTitle(match).font(.callout)
                    if let detail = item.detail {
                        Text(detail).font(.caption).foregroundStyle(theme.muted)
                    }
                }
                Spacer(minLength: 8)
                if let shortcut = item.shortcut {
                    Text(shortcut)
                        .font(.caption.monospaced())
                        .foregroundStyle(theme.muted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(theme.surface, in: RoundedRectangle(cornerRadius: 6))
                }
            }
            .padding(.horizontal, 10)
            .frame(minHeight: minimumRowHeight)
            .contentShape(Rectangle())
            .background(
                isHighlighted ? theme.surface : Color.clear,
                in: RoundedRectangle(cornerRadius: 10)
            )
        }
        .buttonStyle(.plain)
        .disabled(!item.isEnabled)
        .opacity(item.isEnabled ? 1 : 0.45)
        .accessibilityLabel(item.title)
        .accessibilityValue(item.detail ?? "")
        .accessibilityHint(item.isEnabled
            ? "Inserts \(item.insertionText(for: kind))"
            : "Unavailable")
        .accessibilityAddTraits(isHighlighted ? [.isSelected, .isButton] : [.isButton])
    }

    // MARK: - Helpers

    /// Renders the item title with the matched characters emphasised.
    private func highlightedTitle(_ match: AICommandMenuMatch) -> Text {
        let title = match.item.title
        let matched = match.matchedIndices
        guard !matched.isEmpty else { return Text(title) }

        var attributed = AttributedString()
        var matchCursor = 0
        var runStart = title.startIndex
        var runHighlighted = false
        var hasRun = false
        var offset = 0
        var index = title.startIndex

        while index < title.endIndex {
            while matchCursor < matched.count && matched[matchCursor] < offset {
                matchCursor += 1
            }
            let isMatched = matchCursor < matched.count && matched[matchCursor] == offset
            if !hasRun {
                runStart = index
                runHighlighted = isMatched
                hasRun = true
            } else if isMatched != runHighlighted {
                var piece = AttributedString(title[runStart..<index])
                if runHighlighted {
                    piece[AttributeScopes.SwiftUIAttributes.FontAttribute.self] = .callout.weight(.semibold)
                    piece[AttributeScopes.SwiftUIAttributes.BackgroundColorAttribute.self] = theme.accent.opacity(0.18)
                }
                attributed.append(piece)
                runStart = index
                runHighlighted = isMatched
            }
            index = title.index(after: index)
            offset += 1
        }
        if hasRun, runStart < title.endIndex {
            var piece = AttributedString(title[runStart..<title.endIndex])
            if runHighlighted {
                piece[AttributeScopes.SwiftUIAttributes.FontAttribute.self] = .callout.weight(.semibold)
                piece[AttributeScopes.SwiftUIAttributes.BackgroundColorAttribute.self] = theme.accent.opacity(0.18)
            }
            attributed.append(piece)
        }
        return Text(attributed)
    }

    private func syncSelection() {
        selection.sync(itemIDs: matches.map(\.item.id))
    }

    private func moveSelection(by offset: Int) {
        syncSelection()
        if offset > 0 {
            selection.moveDown()
        } else if offset < 0 {
            selection.moveUp()
        }
    }

    private func selectHighlighted() {
        guard let id = selection.highlightedID,
              let match = matches.first(where: { $0.item.id == id }),
              match.item.isEnabled else { return }
        onSelect(match.item)
    }
}

/// A button that presents `AICommandMenu` inside a Liquid Glass popover.
public struct AICommandMenuPopover<Label: View>: View {
    private let kind: AICommandMenuKind
    private let categories: [AICommandMenuCategory]
    private let items: [AICommandMenuItem]
    private let onSelect: (AICommandMenuItem) -> Void
    private let label: () -> Label
    @State private var isPresented = false

    public init(
        kind: AICommandMenuKind,
        categories: [AICommandMenuCategory],
        items: [AICommandMenuItem],
        onSelect: @escaping (AICommandMenuItem) -> Void,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.kind = kind
        self.categories = categories
        self.items = items
        self.onSelect = onSelect
        self.label = label
    }

    public var body: some View {
        Button {
            isPresented = true
        } label: {
            label()
        }
        .aiPopover(isPresented: $isPresented, arrowEdge: .top) {
            AICommandMenu(
                kind: kind,
                categories: categories,
                items: items,
                onSelect: { item in
                    isPresented = false
                    onSelect(item)
                },
                onDismiss: { isPresented = false }
            )
        }
    }
}

#if DEBUG
#Preview("Command menu component") {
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
    .padding(40)
    .frame(width: 420, height: 520)
}
#endif
