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

/// Pure line-level Markdown rules shared by `AIStreamingText` and `AIResponse`,
/// so both renderers classify dividers and task items the same way.
enum AIMarkdownLineRules {
    /// Whether a line is a thematic break: three or more of the same `-`, `*`,
    /// or `_`, optionally separated by whitespace, and nothing else.
    static func isThematicBreak(_ line: String) -> Bool {
        let symbols = line.filter { !$0.isWhitespace }
        guard symbols.count >= 3, let first = symbols.first, "-*_".contains(first) else { return false }
        return symbols.allSatisfy { $0 == first }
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
