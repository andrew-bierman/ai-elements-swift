import SwiftUI

/// Which message authors a conversation search should consider.
public enum AIConversationSearchFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case user
    case assistant
    case tools

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .all: "All"
        case .user: "You"
        case .assistant: "Assistant"
        case .tools: "Tools"
        }
    }

    func includes(_ author: AIConversationSearchAuthor) -> Bool {
        switch self {
        case .all: true
        case .user: author == .user
        case .assistant: author == .assistant
        case .tools: author == .tool
        }
    }
}

/// Author role of a searchable conversation message entry.
public enum AIConversationSearchAuthor: String, Sendable, Equatable {
    case user
    case assistant
    case tool
}

/// A message reduced to the text a search can look at.
public struct AISearchableMessage: Identifiable, Equatable, Sendable {
    public let id: String
    public let author: AIConversationSearchAuthor
    public let text: String

    public init(id: String, author: AIConversationSearchAuthor, text: String) {
        self.id = id
        self.author = author
        self.text = text
    }
}

/// A single case-insensitive match produced by `AIConversationSearch`.
public struct AIConversationSearchMatch: Equatable, Sendable {
    public let messageID: String
    /// Number of occurrences of the query inside the message.
    public let occurrences: Int
}

/// Pure search + navigation logic, kept separate from the view so it can be
/// tested without a renderer.
public enum AIConversationSearch {
    /// Case- and diacritic-insensitive match of every message that contains
    /// the trimmed query. An empty query matches nothing.
    public static func matches(
        in messages: [AISearchableMessage],
        query: String,
        filter: AIConversationSearchFilter = .all
    ) -> [AIConversationSearchMatch] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return [] }
        var result: [AIConversationSearchMatch] = []
        for message in messages where filter.includes(message.author) {
            let count = occurrences(of: needle, in: message.text)
            if count > 0 { result.append(.init(messageID: message.id, occurrences: count)) }
        }
        return result
    }

    static func occurrences(of needle: String, in text: String) -> Int {
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        var count = 0
        var searchRange = text.startIndex..<text.endIndex
        while let found = text.range(of: needle, options: options, range: searchRange) {
            count += 1
            searchRange = found.upperBound..<text.endIndex
        }
        return count
    }

    /// Wrapping next index. `nil` current starts at the first match.
    public static func next(after current: Int?, count: Int) -> Int? {
        guard count > 0 else { return nil }
        guard let current else { return 0 }
        return (current + 1) % count
    }

    /// Wrapping previous index. `nil` current starts at the last match.
    public static func previous(before current: Int?, count: Int) -> Int? {
        guard count > 0 else { return nil }
        guard let current else { return count - 1 }
        return (current - 1 + count) % count
    }

    /// "2 of 7", "No results", or an empty string before the user types.
    public static func counterLabel(query: String, current: Int?, count: Int) -> String {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return "" }
        guard count > 0, let current else { return count > 0 ? "\(count) results" : "No results" }
        return "\(min(current, count - 1) + 1) of \(count)"
    }
}

/// Liquid Glass search field with filter pills, a match counter and
/// previous / next navigation for a conversation.
public struct AIConversationSearchBar: View {
    @Binding private var query: String
    @Binding private var filter: AIConversationSearchFilter
    private let matchCount: Int
    private let currentIndex: Int?
    private let onPrevious: () -> Void
    private let onNext: () -> Void
    private let onClose: (() -> Void)?
    @Environment(\.aiElementsTheme) private var theme
    @FocusState private var fieldFocused: Bool

    public init(
        query: Binding<String>,
        filter: Binding<AIConversationSearchFilter>,
        matchCount: Int,
        currentIndex: Int?,
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onClose: (() -> Void)? = nil
    ) {
        _query = query
        _filter = filter
        self.matchCount = matchCount
        self.currentIndex = currentIndex
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onClose = onClose
    }

    private var counter: String {
        AIConversationSearch.counterLabel(query: query, current: currentIndex, count: matchCount)
    }

    public var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                AIIcon(.search, size: 14).foregroundStyle(theme.muted).accessibilityHidden(true)
                TextField("Search conversation", text: $query)
                    .aiPlainTextFieldStyle()
                    .focused($fieldFocused)
                    .onSubmit(onNext)
                    .accessibilityLabel("Search conversation")
                if !counter.isEmpty {
                    Text(counter)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(theme.muted)
                        .accessibilityLabel("Search results")
                        .accessibilityValue(counter)
                }
                navButton(.chevronUp, label: "Previous match", action: onPrevious)
                navButton(.chevronDown, label: "Next match", action: onNext)
                if let onClose {
                    navButton(.x, label: "Close search", enabled: true, action: onClose)
                }
            }
            HStack(spacing: 6) {
                ForEach(AIConversationSearchFilter.allCases) { option in
                    pill(option)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(12)
        .liquidGlassSurface(style: .regular, cornerRadius: theme.glassCornerRadius)
        .onAppear { fieldFocused = true }
    }

    private func navButton(_ icon: AIIconName, label: String, enabled: Bool? = nil,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            AIIcon(icon, size: 14)
                .frame(minWidth: 28, minHeight: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!(enabled ?? (matchCount > 0)))
        .accessibilityLabel(label)
    }

    private func pill(_ option: AIConversationSearchFilter) -> some View {
        let selected = option == filter
        return Button { filter = option } label: {
            Text(option.label)
                .font(.caption.weight(selected ? .semibold : .regular))
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(selected ? theme.accent.opacity(0.2) : theme.surface, in: Capsule())
                .overlay(Capsule().stroke(selected ? theme.accent : theme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : [.isButton])
        .accessibilityLabel("Filter: \(option.label)")
    }
}

#if DEBUG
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
        .padding(24).frame(width: 460)
    }
}

#Preview("Conversation search bar") { AIConversationSearchBarPreviewHost() }
#endif
