import Foundation

/// Completion state of a GFM task-list item.
enum AIMarkdownTaskState: Equatable, Sendable, CaseIterable {
    case checked
    case unchecked

    /// SF Symbol drawn in place of the raw `[x]` / `[ ]` marker.
    var symbolName: String {
        switch self {
        case .checked: "checkmark.square.fill"
        case .unchecked: "square"
        }
    }

    /// VoiceOver label for the symbol.
    var accessibilityLabel: String {
        switch self {
        case .checked: "Completed"
        case .unchecked: "Not completed"
        }
    }
}

/// Pure line-level Markdown rules shared by `AIStreamingText`, `AIStreamingMarkdown`,
/// `AIMarkdownBlock`, and `AIResponse`, so every renderer classifies lines, headings,
/// lists, tables, dividers, and task items identically without per-line regex overhead.
enum AIMarkdownLineRules {
    /// Splits `markdown` into lines on any newline character (handling `\r\n` as a
    /// single break) without bridging through `NSString`.
    static func splitLines(_ markdown: String) -> [String] {
        var lines: [String] = []
        var lineStart = markdown.startIndex
        var index = lineStart
        while index < markdown.endIndex {
            if markdown[index].isNewline {
                lines.append(String(markdown[lineStart..<index]))
                index = markdown.index(after: index)
                lineStart = index
            } else {
                index = markdown.index(after: index)
            }
        }
        lines.append(String(markdown[lineStart..<markdown.endIndex]))
        return lines
    }

    /// Parses an ATX heading prefix (`#`..`######` followed by whitespace) from an
    /// already-trimmed line.
    static func parseHeading(_ trimmed: String) -> (level: Int, content: String)? {
        var index = trimmed.startIndex
        var level = 0
        while index < trimmed.endIndex, trimmed[index] == "#" {
            level += 1
            if level > 6 { return nil }
            index = trimmed.index(after: index)
        }
        guard level >= 1, index < trimmed.endIndex, trimmed[index].isWhitespace else {
            return nil
        }
        while index < trimmed.endIndex, trimmed[index].isWhitespace {
            index = trimmed.index(after: index)
        }
        return (level, String(trimmed[index...]))
    }

    /// Parses an unordered bullet, GFM task-list marker, or ordered list prefix from
    /// an already-trimmed line, returning the normalized display marker and item text.
    static func parseListItem(_ trimmed: String) -> (marker: String, text: String)? {
        guard let first = trimmed.first else { return nil }
        if first == "-" || first == "*" || first == "+" {
            let afterBullet = trimmed.index(after: trimmed.startIndex)
            guard afterBullet < trimmed.endIndex, trimmed[afterBullet] == " " else {
                return nil
            }
            let afterSpace = trimmed.index(after: afterBullet)
            if afterSpace < trimmed.endIndex, trimmed[afterSpace] == "[" {
                let stateIndex = trimmed.index(after: afterSpace)
                if stateIndex < trimmed.endIndex {
                    let stateChar = trimmed[stateIndex]
                    if stateChar == " " || stateChar == "x" || stateChar == "X" {
                        let closeIndex = trimmed.index(after: stateIndex)
                        if closeIndex < trimmed.endIndex, trimmed[closeIndex] == "]" {
                            let trailingSpace = trimmed.index(after: closeIndex)
                            if trailingSpace < trimmed.endIndex, trimmed[trailingSpace] == " " {
                                let contentStart = trimmed.index(after: trailingSpace)
                                return ("\(first) [\(stateChar)]", String(trimmed[contentStart...]))
                            }
                        }
                    }
                }
            }
            return ("•", String(trimmed[afterSpace...]))
        }

        if first.isASCII && first.isNumber {
            var index = trimmed.index(after: trimmed.startIndex)
            while index < trimmed.endIndex, trimmed[index].isASCII && trimmed[index].isNumber {
                index = trimmed.index(after: index)
            }
            guard index < trimmed.endIndex, trimmed[index] == "." || trimmed[index] == ")" else {
                return nil
            }
            let afterPunct = trimmed.index(after: index)
            guard afterPunct < trimmed.endIndex, trimmed[afterPunct].isWhitespace else {
                return nil
            }
            var contentStart = afterPunct
            while contentStart < trimmed.endIndex, trimmed[contentStart].isWhitespace {
                contentStart = trimmed.index(after: contentStart)
            }
            return (String(trimmed[..<afterPunct]), String(trimmed[contentStart...]))
        }

        return nil
    }

    /// Whether a trimmed GFM table delimiter cell matches `^:?-{3,}:?$`.
    static func isTableSeparatorCell(_ cell: String) -> Bool {
        let utf8 = cell.utf8
        guard utf8.count >= 3 else { return false }
        var start = utf8.startIndex
        var end = utf8.endIndex
        if utf8[start] == 0x3A { // ':'
            start = utf8.index(after: start)
        }
        if start < end {
            let beforeEnd = utf8.index(before: end)
            if utf8[beforeEnd] == 0x3A { // ':'
                end = beforeEnd
            }
        }
        var dashes = 0
        var index = start
        while index < end {
            guard utf8[index] == 0x2D else { return false } // '-'
            dashes += 1
            index = utf8.index(after: index)
        }
        return dashes >= 3
    }

    /// Whether a line is a thematic break: three or more of the same `-`, `*`,
    /// or `_`, optionally separated by whitespace, and nothing else.
    static func isThematicBreak(_ line: String) -> Bool {
        var symbol: Character?
        var count = 0
        for character in line where !character.isWhitespace {
            if let existing = symbol {
                guard character == existing else { return false }
            } else {
                guard character == "-" || character == "*" || character == "_" else { return false }
                symbol = character
            }
            count += 1
        }
        return count >= 3
    }

    /// Whether a parsed bullet item was really a spaced break such as `- - -`
    /// or `* * *`, whose first symbol the list rule consumes as a bullet.
    ///
    /// Every remaining symbol must stand alone. `- **` is therefore still a
    /// list item: it is how a bold bullet looks partway through streaming.
    static func isThematicBreak(marker: String, text: String) -> Bool {
        guard marker == "•" else { return false }
        let symbols = text.split(whereSeparator: \.isWhitespace)
        guard symbols.count >= 2, let first = symbols.first, first == "-" || first == "*" else { return false }
        return symbols.allSatisfy { $0 == first }
    }

    /// The task state encoded in a list marker such as `- [x]`, or `nil` for
    /// ordinary bullets and numbers.
    static func taskState(forMarker marker: String) -> AIMarkdownTaskState? {
        if marker.hasSuffix("[x]") || marker.hasSuffix("[X]") { return .checked }
        if marker.hasSuffix("[ ]") { return .unchecked }
        return nil
    }
}
