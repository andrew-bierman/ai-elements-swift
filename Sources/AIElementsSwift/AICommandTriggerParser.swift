import Foundation

/// Trigger character category supported by `AICommandPalette`.
public enum AICommandTriggerKind: String, Equatable, Hashable, Sendable, CaseIterable {
    case slash
    case mention

    /// Leading trigger character (`/` or `@`).
    public var prefix: Character {
        switch self {
        case .slash: "/"
        case .mention: "@"
        }
    }

    /// String form of `prefix`.
    public var prefixString: String { String(prefix) }

    /// Section heading shown in the palette header and VoiceOver.
    public var label: String {
        switch self {
        case .slash: "Commands"
        case .mention: "Mentions"
        }
    }

    /// Semantic icon representing the trigger kind.
    public var iconName: AIIconName {
        switch self {
        case .slash: .slidersHorizontal
        case .mention: .atSign
        }
    }
}

/// Host-supplied command or mention candidate shown in `AICommandPalette`.
public struct AICommandItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let kind: AICommandTriggerKind
    public let trigger: String
    public let title: String
    public let subtitle: String?
    public let category: String?
    public let icon: AIIconName
    public let badge: String?
    public let insertText: String
    public let isDisabled: Bool

    public init(
        id: String? = nil,
        kind: AICommandTriggerKind,
        trigger: String,
        title: String,
        subtitle: String? = nil,
        category: String? = nil,
        icon: AIIconName? = nil,
        badge: String? = nil,
        insertText: String? = nil,
        isDisabled: Bool = false
    ) {
        self.id = id ?? "\(kind.rawValue):\(trigger)"
        self.kind = kind
        self.trigger = trigger
        self.title = title
        self.subtitle = subtitle
        self.category = category
        self.icon = icon ?? kind.iconName
        self.badge = badge
        self.insertText = insertText ?? "\(kind.prefixString)\(trigger) "
        self.isDisabled = isDisabled
    }

    /// Canonical trigger display token (e.g. `"/summarize"` or `"@launch"`).
    public var displayTrigger: String {
        "\(kind.prefixString)\(trigger)"
    }
}

/// Active trigger token detected at or before the cursor inside a draft string.
public struct AICommandTriggerMatch: Equatable, Sendable {
    public let kind: AICommandTriggerKind
    public let query: String
    public let range: Range<String.Index>
    public let characterRange: Range<Int>

    public init(
        kind: AICommandTriggerKind,
        query: String,
        range: Range<String.Index>,
        characterRange: Range<Int>
    ) {
        self.kind = kind
        self.query = query
        self.range = range
        self.characterRange = characterRange
    }

    /// Display text including the leading trigger prefix (e.g. `"/sum"`).
    public var rawToken: String {
        "\(kind.prefixString)\(query)"
    }
}

/// Ranked candidate produced by `AICommandTriggerParser.filter(_:match:)`.
public struct AICommandScoredItem: Identifiable, Equatable, Sendable {
    public let item: AICommandItem
    public let score: Int

    public var id: String { item.id }

    public init(item: AICommandItem, score: Int) {
        self.item = item
        self.score = score
    }
}

/// Updated draft text and resulting cursor offset after accepting a palette item.
public struct AICommandReplacement: Equatable, Sendable {
    public let text: String
    public let cursorOffset: Int

    public init(text: String, cursorOffset: Int) {
        self.text = text
        self.cursorOffset = cursorOffset
    }
}

/// Pure keyboard/highlight selection state for `AICommandPalette`.
public struct AICommandSelectionState: Equatable, Sendable {
    public var selectedIndex: Int

    public init(selectedIndex: Int = 0) {
        self.selectedIndex = max(0, selectedIndex)
    }

    /// Moves selection up with wrap-around when `count > 0`.
    public mutating func moveUp(count: Int) {
        guard count > 0 else {
            selectedIndex = 0
            return
        }
        let normalized = min(max(selectedIndex, 0), count - 1)
        selectedIndex = (normalized - 1 + count) % count
    }

    /// Moves selection down with wrap-around when `count > 0`.
    public mutating func moveDown(count: Int) {
        guard count > 0 else {
            selectedIndex = 0
            return
        }
        let normalized = min(max(selectedIndex, 0), count - 1)
        selectedIndex = (normalized + 1) % count
    }

    /// Clamps `selectedIndex` into `0 ..< count` (or `0` when empty).
    public mutating func clamp(count: Int) {
        guard count > 0 else {
            selectedIndex = 0
            return
        }
        selectedIndex = min(max(selectedIndex, 0), count - 1)
    }

    /// Returns the currently highlighted element if in bounds.
    public func selectedItem<T>(in items: [T]) -> T? {
        guard items.indices.contains(selectedIndex) else { return nil }
        return items[selectedIndex]
    }
}

/// Pure trigger detection, fuzzy ranking, and text replacement engine for
/// slash commands (`/`) and mentions (`@`).
public enum AICommandTriggerParser {
    /// Detects an active `/` or `@` token immediately ending at `cursorOffset`
    /// (defaults to the end of `text`).
    ///
    /// Trigger characters embedded inside words, URLs (`https://a/b`), or email
    /// addresses (`alex@example.com`) are ignored because a trigger must appear
    /// at the start of the text or immediately after whitespace/newline.
    public static func detectTrigger(
        in text: String,
        cursorOffset: Int? = nil,
        enabledKinds: Set<AICommandTriggerKind> = [.slash, .mention]
    ) -> AICommandTriggerMatch? {
        guard !text.isEmpty, !enabledKinds.isEmpty else { return nil }
        let endIndex: String.Index
        if let cursorOffset {
            guard cursorOffset > 0 else { return nil }
            endIndex = text.index(text.startIndex, offsetBy: cursorOffset, limitedBy: text.endIndex) ?? text.endIndex
        } else {
            endIndex = text.endIndex
        }
        guard endIndex > text.startIndex else { return nil }

        // Walk backward only through the active non-whitespace token before the cursor.
        var startIndex = endIndex
        while startIndex > text.startIndex {
            let previous = text.index(before: startIndex)
            if text[previous].isWhitespace { break }
            startIndex = previous
        }
        guard startIndex < endIndex else { return nil }

        let leading = text[startIndex]
        let matchedKind: AICommandTriggerKind
        if leading == "/" && enabledKinds.contains(.slash) {
            matchedKind = .slash
        } else if leading == "@" && enabledKinds.contains(.mention) {
            matchedKind = .mention
        } else {
            return nil
        }

        // Reject double-slash comments like `//note`.
        let queryStart = text.index(after: startIndex)
        if matchedKind == .slash, queryStart < endIndex, text[queryStart] == "/" {
            return nil
        }

        let tokenStartOffset = text.distance(from: text.startIndex, to: startIndex)
        let tokenLength = text.distance(from: startIndex, to: endIndex)
        return AICommandTriggerMatch(
            kind: matchedKind,
            query: String(text[queryStart..<endIndex]),
            range: startIndex..<endIndex,
            characterRange: tokenStartOffset..<(tokenStartOffset + tokenLength)
        )
    }

    /// Computes a deterministic fuzzy match score for `query` against `candidate`.
    /// Higher scores represent stronger matches; returns `nil` if `query` does
    /// not match `candidate`.
    public static func fuzzyScore(query: String, candidate: String) -> Int? {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return 100 }
        return scoreNormalizedQuery(q, queryChars: Array(q), candidate: candidate)
    }

    private static func scoreNormalizedQuery(
        _ q: String,
        queryChars: [Character],
        candidate: String
    ) -> Int? {
        let c = candidate.lowercased()
        guard !c.isEmpty else { return nil }

        if c == q {
            return 1_000
        }
        if c.hasPrefix(q) {
            return max(650, 850 - (c.count - q.count) * 4)
        }
        if let range = c.range(of: q) {
            let offset = c.distance(from: c.startIndex, to: range.lowerBound)
            let isWordBoundary: Bool
            if range.lowerBound == c.startIndex {
                isWordBoundary = true
            } else {
                let prev = c[c.index(before: range.lowerBound)]
                isWordBoundary = prev.isWhitespace || prev == "-" || prev == "_" || prev == "."
            }
            let base = isWordBoundary ? 600 : 480
            return max(300, base - offset * 5)
        }

        // Ordered fuzzy subsequence match with consecutive-character bonus.
        var qIndex = 0
        var lastMatchIndex: Int?
        var consecutiveBonus = 0
        var totalGap = 0
        var cIndex = 0

        for ch in c {
            if ch == queryChars[qIndex] {
                if let last = lastMatchIndex {
                    if cIndex == last + 1 {
                        consecutiveBonus += 1
                    } else {
                        totalGap += (cIndex - last - 1)
                    }
                }
                lastMatchIndex = cIndex
                qIndex += 1
                if qIndex == queryChars.count { break }
            }
            cIndex += 1
        }

        guard qIndex == queryChars.count else { return nil }
        return max(50, 220 + consecutiveBonus * 25 - totalGap * 4)
    }

    /// Filters and ranks host-supplied items matching `match.kind` and `match.query`.
    /// Preserves host ordering for equal scores.
    public static func filter(
        _ items: [AICommandItem],
        match: AICommandTriggerMatch,
        includeDisabled: Bool = true
    ) -> [AICommandScoredItem] {
        let normalizedQuery = match.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let queryChars = Array(normalizedQuery)
        let isEmptyQuery = normalizedQuery.isEmpty

        var ranked: [(offset: Int, scored: AICommandScoredItem)] = []
        ranked.reserveCapacity(items.count)

        for (offset, item) in items.enumerated() {
            guard item.kind == match.kind else { continue }
            if !includeDisabled && item.isDisabled { continue }

            let bestScore: Int?
            if isEmptyQuery {
                bestScore = 180
            } else {
                var candidateBest: Int?
                if let s = scoreNormalizedQuery(normalizedQuery, queryChars: queryChars, candidate: item.trigger) {
                    candidateBest = max(candidateBest ?? 0, s + 80)
                }
                if let s = scoreNormalizedQuery(normalizedQuery, queryChars: queryChars, candidate: item.title) {
                    candidateBest = max(candidateBest ?? 0, s + 30)
                }
                if let subtitle = item.subtitle,
                   let s = scoreNormalizedQuery(normalizedQuery, queryChars: queryChars, candidate: subtitle) {
                    candidateBest = max(candidateBest ?? 0, s)
                }
                if let category = item.category,
                   let s = scoreNormalizedQuery(normalizedQuery, queryChars: queryChars, candidate: category) {
                    candidateBest = max(candidateBest ?? 0, s)
                }
                bestScore = candidateBest
            }

            if let score = bestScore {
                ranked.append((offset, AICommandScoredItem(item: item, score: score)))
            }
        }

        ranked.sort { lhs, rhs in
            if lhs.scored.score != rhs.scored.score {
                return lhs.scored.score > rhs.scored.score
            }
            return lhs.offset < rhs.offset
        }
        return ranked.map(\.scored)
    }

    /// Replaces `match.range` in `text` with `item.insertText` and returns the
    /// updated draft along with the new character cursor offset.
    public static func apply(
        _ item: AICommandItem,
        to text: String,
        replacing match: AICommandTriggerMatch
    ) -> AICommandReplacement {
        var updated = text
        updated.replaceSubrange(match.range, with: item.insertText)
        let newCursor = match.characterRange.lowerBound + item.insertText.count
        return AICommandReplacement(text: updated, cursorOffset: newCursor)
    }
}
