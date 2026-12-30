import Foundation

/// The trigger family a command menu presents.
public enum AICommandMenuKind: String, CaseIterable, Equatable, Sendable {
    case slash
    case mention

    /// The trigger character a composer uses to open this menu.
    public var trigger: String {
        switch self {
        case .slash: "/"
        case .mention: "@"
        }
    }

    /// A human readable name for the trigger family.
    public var label: String {
        switch self {
        case .slash: "Slash commands"
        case .mention: "Mentions"
        }
    }

    /// The SF Symbol that stands for this trigger family.
    public var symbol: AIIconName {
        switch self {
        case .slash: .squarePen
        case .mention: .atSign
        }
    }
}

/// A titled grouping of commands, rendered as a section header in the menu.
public struct AICommandMenuCategory: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let symbol: AIIconName?

    public init(id: String, title: String, symbol: AIIconName? = nil) {
        self.id = id
        self.title = title
        self.symbol = symbol
    }
}

/// A single selectable command, mention, or prompt snippet.
public struct AICommandMenuItem: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let detail: String?
    public let categoryID: String
    public let keywords: [String]
    public let shortcut: String?
    public let symbol: AIIconName?
    /// Overrides the text a composer inserts. When `nil` the trigger and the
    /// title are used instead.
    public let insertionText: String?
    public let isEnabled: Bool

    public init(
        id: String,
        title: String,
        detail: String? = nil,
        categoryID: String,
        keywords: [String] = [],
        shortcut: String? = nil,
        symbol: AIIconName? = nil,
        insertionText: String? = nil,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.categoryID = categoryID
        self.keywords = keywords
        self.shortcut = shortcut
        self.symbol = symbol
        self.insertionText = insertionText
        self.isEnabled = isEnabled
    }

    /// The text a composer should insert when this item is chosen.
    public func insertionText(for kind: AICommandMenuKind) -> String {
        insertionText ?? (kind.trigger + title)
    }
}

/// Which field of an item satisfied the search query.
public enum AICommandMenuMatchField: String, Equatable, Sendable {
    case title
    case keyword
    case detail
}

/// A scored search result for one menu item.
public struct AICommandMenuMatch: Identifiable, Equatable, Sendable {
    public let item: AICommandMenuItem
    public let score: Int
    /// Character offsets inside `item.title` that the query matched.
    public let matchedIndices: [Int]
    public let field: AICommandMenuMatchField

    public var id: String { item.id }

    public init(item: AICommandMenuItem, score: Int, matchedIndices: [Int] = [], field: AICommandMenuMatchField = .title) {
        self.item = item
        self.score = score
        self.matchedIndices = matchedIndices
        self.field = field
    }
}

/// A titled group of search results.
public struct AICommandMenuSection: Identifiable, Equatable, Sendable {
    public let category: AICommandMenuCategory
    public let matches: [AICommandMenuMatch]

    public var id: String { category.id }

    public init(category: AICommandMenuCategory, matches: [AICommandMenuMatch]) {
        self.category = category
        self.matches = matches
    }
}

/// Deterministic fuzzy matching and menu selection state.
///
/// The matcher is pure so hosts can reuse the exact ranking the menu renders,
/// and so the behaviour is unit-testable without a view hierarchy.
public enum AICommandMenuMatcher {

    private struct PreparedQuery {
        let trimmed: String
        let lowered: String
        let asciiBytes: [UInt8]?
        let foldedChars: [String]

        init?(_ query: String) {
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            self.trimmed = trimmed
            self.lowered = trimmed.lowercased()
            if AICommandMenuMatcher.isPureASCIIWithoutCR(trimmed) {
                self.asciiBytes = trimmed.utf8.map(AICommandMenuMatcher.asciiLowercased)
            } else {
                self.asciiBytes = nil
            }
            self.foldedChars = AICommandMenuMatcher.foldedCharacters(trimmed)
        }
    }

    /// Scores `query` against `candidate` and returns the matched offsets.
    ///
    /// Returns `nil` when the query is not a subsequence of the candidate.
    public static func score(candidate: String, query: String) -> (score: Int, indices: [Int])? {
        guard !query.isEmpty else { return nil }
        if isPureASCIIWithoutCR(candidate), isPureASCIIWithoutCR(query) {
            let queryBytes = query.utf8.map(asciiLowercased)
            return scoreASCII(candidate: candidate, queryBytes: queryBytes)
        }
        return scoreUnicode(
            candidate: candidate,
            loweredQuery: query.lowercased(),
            foldedQuery: foldedCharacters(query)
        )
    }

    /// Matches `query` against a single item, preferring title hits over
    /// keyword and detail hits.
    public static func match(query: String, item: AICommandMenuItem) -> AICommandMenuMatch? {
        guard let prepared = PreparedQuery(query) else { return nil }
        return match(prepared: prepared, item: item)
    }

    /// Filters and ranks items for `query`.
    ///
    /// An empty query keeps every item in the original order with a zero
    /// score; otherwise the results are ordered by descending score, then by
    /// title, then by identifier so the ranking is fully deterministic.
    public static func filter(items: [AICommandMenuItem], query: String) -> [AICommandMenuMatch] {
        guard let prepared = PreparedQuery(query) else {
            return items.map { AICommandMenuMatch(item: $0, score: 0) }
        }
        var ranked: [(match: AICommandMenuMatch, loweredTitle: String)] = []
        ranked.reserveCapacity(items.count)
        for item in items {
            if let hit = match(prepared: prepared, item: item) {
                ranked.append((hit, item.title.lowercased()))
            }
        }
        ranked.sort { lhs, rhs in
            if lhs.match.score != rhs.match.score { return lhs.match.score > rhs.match.score }
            if lhs.loweredTitle != rhs.loweredTitle { return lhs.loweredTitle < rhs.loweredTitle }
            return lhs.match.item.id < rhs.match.item.id
        }
        return ranked.map(\.match)
    }

    /// Groups ranked matches into the ordered sections the menu renders.
    ///
    /// Items whose category is not listed are collected into a trailing
    /// "Other" section so no command silently disappears.
    public static func sections(matches: [AICommandMenuMatch], categories: [AICommandMenuCategory]) -> [AICommandMenuSection] {
        var known: Set<String> = []
        known.reserveCapacity(categories.count)
        for category in categories {
            known.insert(category.id)
        }

        var grouped: [String: [AICommandMenuMatch]] = [:]
        var orphans: [AICommandMenuMatch] = []
        for match in matches {
            let categoryID = match.item.categoryID
            if known.contains(categoryID) {
                grouped[categoryID, default: []].append(match)
            } else {
                orphans.append(match)
            }
        }

        var result: [AICommandMenuSection] = []
        result.reserveCapacity(categories.count + (orphans.isEmpty ? 0 : 1))
        for category in categories {
            if let section = grouped[category.id], !section.isEmpty {
                result.append(AICommandMenuSection(category: category, matches: section))
            }
        }
        if !orphans.isEmpty {
            let fallback = AICommandMenuCategory(id: "other", title: "Other")
            result.append(AICommandMenuSection(category: fallback, matches: orphans))
        }
        return result
    }

    private static func match(prepared: PreparedQuery, item: AICommandMenuItem) -> AICommandMenuMatch? {
        if let title = score(candidate: item.title, prepared: prepared) {
            return AICommandMenuMatch(item: item, score: title.score + 40,
                                      matchedIndices: title.indices, field: .title)
        }
        for keyword in item.keywords {
            if let hit = score(candidate: keyword, prepared: prepared) {
                return AICommandMenuMatch(item: item, score: hit.score / 2, field: .keyword)
            }
        }
        if let detail = item.detail, let hit = score(candidate: detail, prepared: prepared) {
            return AICommandMenuMatch(item: item, score: hit.score / 3, field: .detail)
        }
        return nil
    }

    private static func score(candidate: String, prepared: PreparedQuery) -> (score: Int, indices: [Int])? {
        if let queryBytes = prepared.asciiBytes, isPureASCIIWithoutCR(candidate) {
            return scoreASCII(candidate: candidate, queryBytes: queryBytes)
        }
        return scoreUnicode(
            candidate: candidate,
            loweredQuery: prepared.lowered,
            foldedQuery: prepared.foldedChars
        )
    }

    private static func scoreASCII(candidate: String, queryBytes: [UInt8]) -> (score: Int, indices: [Int])? {
        let utf8 = candidate.utf8
        let candidateCount = utf8.count
        guard !queryBytes.isEmpty, queryBytes.count <= candidateCount else { return nil }

        var indices: [Int] = []
        indices.reserveCapacity(queryBytes.count)
        var queryPos = 0
        var offset = 0
        var prevBeforeFirst: UInt8 = 0
        var lastByte: UInt8 = 0

        for byte in utf8 {
            if asciiLowercased(byte) == queryBytes[queryPos] {
                if queryPos == 0 { prevBeforeFirst = lastByte }
                indices.append(offset)
                queryPos += 1
                if queryPos == queryBytes.count { break }
            }
            lastByte = byte
            offset += 1
        }
        guard queryPos == queryBytes.count else { return nil }

        var score = 100
        var run = 0
        for (i, index) in indices.enumerated() {
            if i > 0 && index == indices[i - 1] + 1 {
                run += 1
            } else {
                run = 0
            }
            score += run * 12
        }

        let start = indices[0]
        if start == 0 {
            score += 60
        } else if !isASCIIAlphanumeric(prevBeforeFirst) {
            score += 35
        }
        score -= min(start, 20)
        score += max(0, 24 - candidateCount)

        if start == 0 && indices[indices.count - 1] == queryBytes.count - 1 {
            if candidateCount == queryBytes.count {
                score += 200
            } else {
                score += 80
            }
        }
        return (score, indices)
    }

    private static func scoreUnicode(
        candidate: String,
        loweredQuery: String,
        foldedQuery: [String]
    ) -> (score: Int, indices: [Int])? {
        guard !foldedQuery.isEmpty else { return nil }
        let foldedCandidate = foldedCharacters(candidate)

        var indices: [Int] = []
        indices.reserveCapacity(foldedQuery.count)
        var cursor = 0
        for needle in foldedQuery {
            var found = false
            while cursor < foldedCandidate.count {
                if foldedCandidate[cursor] == needle {
                    indices.append(cursor)
                    cursor += 1
                    found = true
                    break
                }
                cursor += 1
            }
            if !found { return nil }
        }

        var score = 100
        var run = 0
        for (offset, index) in indices.enumerated() {
            if offset > 0 && index == indices[offset - 1] + 1 {
                run += 1
            } else {
                run = 0
            }
            score += run * 12
        }

        let start = indices[0]
        if start == 0 {
            score += 60
        } else if isWordBoundary(candidate, at: start) {
            score += 35
        }
        score -= min(start, 20)
        score += max(0, 24 - candidate.count)

        let loweredCandidate = candidate.lowercased()
        if loweredCandidate == loweredQuery {
            score += 200
        } else if loweredCandidate.hasPrefix(loweredQuery) {
            score += 80
        }
        return (score, indices)
    }

    private static func isPureASCIIWithoutCR(_ string: String) -> Bool {
        string.utf8.allSatisfy { $0 < 0x80 && $0 != 0x0D }
    }

    private static func asciiLowercased(_ byte: UInt8) -> UInt8 {
        (byte >= 0x41 && byte <= 0x5A) ? (byte &+ 32) : byte
    }

    private static func isASCIIAlphanumeric(_ byte: UInt8) -> Bool {
        (byte >= 0x41 && byte <= 0x5A)
            || (byte >= 0x61 && byte <= 0x7A)
            || (byte >= 0x30 && byte <= 0x39)
    }

    private static func foldedCharacters(_ string: String) -> [String] {
        string.map { String($0).lowercased() }
    }

    private static func isWordBoundary(_ string: String, at index: Int) -> Bool {
        guard index > 0, index < string.count else { return false }
        let previous = string[string.index(string.startIndex, offsetBy: index - 1)]
        return !previous.isLetter && !previous.isNumber
    }
}

/// The keyboard / VoiceOver highlight state of a command menu.
///
/// The state is a pure value: it never reads the environment and never
/// mutates the menu items, so hosts can drive the same behaviour from tests.
public struct AICommandMenuSelection: Equatable, Sendable {
    public private(set) var itemIDs: [String]
    public private(set) var highlightedIndex: Int

    public init(itemIDs: [String], highlightedIndex: Int = 0) {
        self.itemIDs = itemIDs
        self.highlightedIndex = itemIDs.isEmpty ? 0 : min(max(0, highlightedIndex), itemIDs.count - 1)
    }

    /// The identifier of the highlighted item, if any.
    public var highlightedID: String? {
        guard itemIDs.indices.contains(highlightedIndex) else { return nil }
        return itemIDs[highlightedIndex]
    }

    /// Moves the highlight one item down, wrapping around at the end.
    public mutating func moveDown() {
        guard !itemIDs.isEmpty else { return }
        highlightedIndex = (highlightedIndex + 1) % itemIDs.count
    }

    /// Moves the highlight one item up, wrapping around at the start.
    public mutating func moveUp() {
        guard !itemIDs.isEmpty else { return }
        highlightedIndex = (highlightedIndex - 1 + itemIDs.count) % itemIDs.count
    }

    /// Highlights a specific item by identifier when it is present.
    public mutating func highlight(_ id: String) {
        guard let index = itemIDs.firstIndex(of: id) else { return }
        highlightedIndex = index
    }

    /// Re-syncs the highlight after the visible list changed.
    ///
    /// The highlighted item is kept when it is still visible, otherwise the
    /// highlight resets to the first item.
    public mutating func sync(itemIDs: [String]) {
        let previous = highlightedID
        self.itemIDs = itemIDs
        if let previous, let index = itemIDs.firstIndex(of: previous) {
            highlightedIndex = index
            return
        }
        highlightedIndex = 0
    }
}
