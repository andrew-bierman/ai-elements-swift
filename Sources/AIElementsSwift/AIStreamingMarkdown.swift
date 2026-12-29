import Foundation

/// Explicit streaming lifecycle supplied by the host.
///
/// The package never owns network streams or infers completion from text
/// pauses; callers drive this state directly from their provider events.
public enum AIStreamingTextState: String, Equatable, Sendable, CaseIterable {
    case idle
    case streaming
    case paused
    case completed
    case failed

    /// Short human-readable label for status badges and VoiceOver.
    public var label: String {
        switch self {
        case .idle: "Ready"
        case .streaming: "Streaming"
        case .paused: "Paused"
        case .completed: "Completed"
        case .failed: "Failed"
        }
    }

    /// Whether tokens are actively arriving.
    public var isActive: Bool { self == .streaming }

    /// Whether the stream has reached a final state.
    public var isTerminal: Bool { self == .completed || self == .failed }

    /// Whether a live streaming cursor should be shown.
    public var showsCursor: Bool { self == .streaming }
}

/// Visual style of the inline streaming cursor rendered while `.streaming`.
public enum AIStreamingCursorStyle: String, Equatable, Sendable, CaseIterable {
    case bar
    case block
    case dot
    case none

    /// The inline character appended to active streaming text.
    var inlineGlyph: String {
        switch self {
        case .bar: "▎"
        case .block: "▍"
        case .dot: "●"
        case .none: ""
        }
    }
}

/// Optional host-supplied streaming telemetry.
///
/// Metrics are never estimated or fabricated by the view; negative or
/// non-finite values are ignored cleanly.
public struct AIStreamingMetrics: Equatable, Sendable {
    public let tokenCount: Int?
    public let tokensPerSecond: Double?
    public let elapsedSeconds: TimeInterval?

    public init(
        tokenCount: Int? = nil,
        tokensPerSecond: Double? = nil,
        elapsedSeconds: TimeInterval? = nil
    ) {
        self.tokenCount = tokenCount
        self.tokensPerSecond = tokensPerSecond
        self.elapsedSeconds = elapsedSeconds
    }

    /// Formats a non-negative token count without locale variance.
    public var formattedTokenCount: String? {
        guard let tokenCount, tokenCount >= 0 else { return nil }
        if tokenCount == 1 { return "1 token" }
        if tokenCount < 1_000 { return "\(tokenCount) tokens" }
        let tenths = (tokenCount + 50) / 100
        let whole = tenths / 10
        let frac = tenths % 10
        return frac == 0 ? "\(whole)K tokens" : "\(whole).\(frac)K tokens"
    }

    /// Formats a positive, finite throughput in tokens per second.
    public var formattedRate: String? {
        guard let tokensPerSecond, tokensPerSecond.isFinite, tokensPerSecond > 0 else { return nil }
        let clamped = min(tokensPerSecond, 1_000_000)
        let tenths = Int((clamped * 10).rounded())
        if tenths < 10 {
            return "0.\(max(tenths, 1)) tok/s"
        }
        let whole = tenths / 10
        let frac = tenths % 10
        return frac == 0 ? "\(whole) tok/s" : "\(whole).\(frac) tok/s"
    }

    /// Formats a non-negative, finite elapsed duration.
    public var formattedElapsed: String? {
        guard let elapsedSeconds, elapsedSeconds.isFinite, elapsedSeconds >= 0 else { return nil }
        let clamped = min(elapsedSeconds, 31_536_000)
        let tenths = Int((clamped * 10).rounded())
        if tenths < 10 {
            return "\(Int((clamped * 1000).rounded()))ms"
        }
        let wholeSeconds = tenths / 10
        if wholeSeconds < 60 {
            return "\(wholeSeconds).\(tenths % 10)s"
        }
        return "\(wholeSeconds / 60)m \(wholeSeconds % 60)s"
    }

    /// Joins all valid formatted metrics with a middle dot separator.
    public var summaryText: String? {
        let parts = [formattedTokenCount, formattedRate, formattedElapsed].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// Structural block kinds emitted by `AIStreamingMarkdown`.
public enum AIStreamingBlockKind: Equatable, Sendable {
    case blank
    case heading(level: Int, text: String)
    case listItem(marker: String, indent: Int, text: String)
    case quote(String)
    case paragraph(String)
    case code(language: AICodeLanguage, infoString: String?, code: String, isClosed: Bool)
    case table([[String]])
}

/// A parsed block with stable positional identity and completion status.
///
/// Committed blocks before the active tail stay marked `isFinalized == true`
/// while streaming so SwiftUI can avoid re-stabilizing finished content.
public struct AIStreamingBlock: Identifiable, Equatable, Sendable {
    public let id: Int
    public let kind: AIStreamingBlockKind
    public let isFinalized: Bool

    public init(id: Int, kind: AIStreamingBlockKind, isFinalized: Bool) {
        self.id = id
        self.kind = kind
        self.isFinalized = isFinalized
    }
}

/// Pure, streaming-safe Markdown parser and inline stabilizer.
///
/// Handles partial fences, incomplete inline formatting markers (`**`, `*`,
/// `~~`, `` ` ``), and truncated `[label](url` links while tokens stream in so
/// users do not see raw syntax flicker before the closing delimiter arrives.
public enum AIStreamingMarkdown {
    /// Resolves a Markdown fence info string (such as `swift`, `tsx`, or
    /// `python title="app.py"`) to a supported `AICodeLanguage`.
    public static func resolveLanguage(_ infoString: String?) -> AICodeLanguage {
        guard let infoString else { return .plainText }
        let token = infoString
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace })
            .first
            .map { $0.lowercased() } ?? ""
        switch token {
        case "swift": return .swift
        case "ts", "tsx", "typescript", "js", "jsx", "javascript": return .typescript
        case "py", "python", "python3": return .python
        case "json", "jsonc", "jsonl": return .json
        case "sh", "bash", "zsh", "shell": return .bash
        case "go", "golang": return .go
        default: return .plainText
        }
    }

    /// Stabilizes partial inline Markdown at the end of a streaming buffer.
    ///
    /// - Removes incomplete trailing `[label](partial-url` syntax while keeping
    ///   `label` readable (and preserving numbered `[1]` citations).
    /// - Closes unclosed inline code spans (or trims bare dangling backticks).
    /// - Closes unclosed `**`, `~~`, and `*` spans in LIFO order (or trims
    ///   bare trailing `**` / `~~` markers that have no content yet).
    public static func stabilizeInline(_ text: String) -> String {
        guard !text.isEmpty else { return text }

        // 1. Strip incomplete trailing markdown link `[label](partial` outside code spans.
        let linkCleaned = stripIncompleteTrailingLink(text)

        // 2. Balance unclosed inline code spans (`...`).
        let codeBalanced = balanceInlineCode(linkCleaned)

        // 3. Balance unclosed emphasis/strong/strikethrough outside code spans.
        return balanceEmphasisMarkers(codeBalanced)
    }

    /// Parses Markdown into streaming-aware blocks.
    public static func parse(_ markdown: String, isStreaming: Bool) -> [AIStreamingBlock] {
        guard !markdown.isEmpty else { return [] }
        let lines = markdown.components(separatedBy: .newlines)
        var rawBlocks: [AIStreamingBlockKind] = []
        var index = 0

        while index < lines.count {
            let line = lines[index]

            if let fence = openingFence(line) {
                index += 1
                var codeLines: [String] = []
                var closed = false
                while index < lines.count {
                    if closesFence(lines[index], character: fence.character, length: fence.length) {
                        closed = true
                        index += 1
                        break
                    }
                    codeLines.append(lines[index])
                    index += 1
                }
                let language = resolveLanguage(fence.info)
                rawBlocks.append(.code(
                    language: language,
                    infoString: fence.info,
                    code: codeLines.joined(separator: "\n"),
                    isClosed: closed || !isStreaming
                ))
                continue
            }

            if index + 1 < lines.count, line.contains("|"),
               let header = tableCells(line), let separators = tableCells(lines[index + 1]),
               header.count == separators.count,
               separators.allSatisfy({ $0.range(of: #"^:?-{3,}:?$"#, options: .regularExpression) != nil }) {
                var rows = [header]
                index += 2
                while index < lines.count, lines[index].contains("|"),
                      let cells = tableCells(lines[index]), cells.count == header.count {
                    rows.append(cells)
                    index += 1
                }
                rawBlocks.append(.table(rows))
                continue
            }

            rawBlocks.append(classifyLine(line))
            index += 1
        }

        let lastIndex = rawBlocks.count - 1
        return rawBlocks.enumerated().map { offset, kind in
            let isLast = offset == lastIndex
            let blockFinalized: Bool
            if !isStreaming {
                blockFinalized = true
            } else if case .code(_, _, _, let isClosed) = kind {
                blockFinalized = isClosed && !isLast
            } else {
                blockFinalized = !isLast
            }
            return AIStreamingBlock(id: offset, kind: kind, isFinalized: blockFinalized)
        }
    }

    /// Converts inline Markdown to an `AttributedString`, optionally applying
    /// streaming stabilization first.
    public static func attributedInline(_ text: String, stabilize: Bool = false) -> AttributedString {
        let processed = stabilize ? stabilizeInline(text) : text
        return (try? AttributedString(
            markdown: processed,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(processed)
    }

    // MARK: - Block classification

    private static func classifyLine(_ raw: String) -> AIStreamingBlockKind {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            return .blank
        }
        let indent = min(raw.prefix { $0 == " " }.count / 2, 4)

        if let heading = trimmed.range(of: #"^#{1,6}\s+"#, options: .regularExpression) {
            let level = trimmed.prefix { $0 == "#" }.count
            let content = String(trimmed[heading.upperBound...])
            return .heading(level: level, text: content)
        }

        if let list = trimmed.range(of: #"^(?:[-*+] \[[ xX]\] |[-*+] |\d+[.)]\s+)"#, options: .regularExpression) {
            let marker = String(trimmed[..<list.upperBound]).trimmingCharacters(in: .whitespaces)
            let normalizedMarker = marker.count == 1 ? "•" : marker
            return .listItem(marker: normalizedMarker, indent: indent, text: String(trimmed[list.upperBound...]))
        }

        if trimmed.hasPrefix("> ") {
            return .quote(String(trimmed.dropFirst(2)))
        }
        if trimmed == ">" {
            return .quote("")
        }

        return .paragraph(raw)
    }

    private static func openingFence(_ line: String) -> (character: Character, length: Int, info: String?)? {
        let text = line.trimmingCharacters(in: .whitespaces)
        guard let first = text.first, first == "`" || first == "~" else { return nil }
        let length = text.prefix(while: { $0 == first }).count
        guard length >= 3 else { return nil }
        let rest = String(text.dropFirst(length)).trimmingCharacters(in: .whitespaces)
        // Per CommonMark, backtick fence info strings cannot contain backticks.
        if first == "`", rest.contains("`") { return nil }
        return (first, length, rest.isEmpty ? nil : rest)
    }

    private static func closesFence(_ line: String, character: Character, length: Int) -> Bool {
        let text = line.trimmingCharacters(in: .whitespaces)
        let count = text.prefix(while: { $0 == character }).count
        return count >= length && text.dropFirst(count).trimmingCharacters(in: .whitespaces).isEmpty
    }

    private static func tableCells(_ line: String) -> [String]? {
        let text = line.trimmingCharacters(in: .whitespaces)
        let characters = Array(text)
        var cells: [String] = []
        var cell = ""
        var index = 0
        var inlineFence: Int?
        var delimiters = 0
        while index < characters.count {
            let character = characters[index]
            if character == "\\", index + 1 < characters.count {
                let next = characters[index + 1]
                if next != "|" { cell.append("\\") }
                cell.append(next)
                index += 2
                continue
            }
            if character == "`" {
                var count = 1
                while index + count < characters.count && characters[index + count] == "`" { count += 1 }
                if inlineFence == count { inlineFence = nil }
                else if inlineFence == nil { inlineFence = count }
                cell += String(repeating: "`", count: count)
                index += count
                continue
            }
            if character == "|", inlineFence == nil {
                cells.append(cell.trimmingCharacters(in: .whitespaces))
                cell = ""
                delimiters += 1
            } else {
                cell.append(character)
            }
            index += 1
        }
        cells.append(cell.trimmingCharacters(in: .whitespaces))
        guard delimiters > 0 else { return nil }
        if text.hasPrefix("|"), cells.first == "" { cells.removeFirst() }
        if text.hasSuffix("|"), cells.last == "", cells.count > 1 { cells.removeLast() }
        return cells.isEmpty ? nil : cells
    }

    // MARK: - Inline stabilization helpers

    private static func stripIncompleteTrailingLink(_ text: String) -> String {
        let chars = Array(text)
        let count = chars.count
        var index = 0
        var openCodeLen: Int?
        var lastOpenBracket: Int?
        var openLinkLabelStart: Int?
        var openLinkLabelEnd: Int?

        while index < count {
            let ch = chars[index]
            if openCodeLen == nil, ch == "\\", index + 1 < count {
                index += 2
                continue
            }
            if ch == "`" {
                var run = 1
                while index + run < count && chars[index + run] == "`" { run += 1 }
                if openCodeLen == run { openCodeLen = nil }
                else if openCodeLen == nil { openCodeLen = run }
                index += run
                continue
            }
            guard openCodeLen == nil else {
                index += 1
                continue
            }
            if ch == "[" {
                lastOpenBracket = index
                openLinkLabelStart = nil
                openLinkLabelEnd = nil
            } else if ch == "]", let bracket = lastOpenBracket, index + 1 < count, chars[index + 1] == "(" {
                openLinkLabelStart = bracket
                openLinkLabelEnd = index
                lastOpenBracket = nil
                index += 2
                continue
            } else if ch == ")", openLinkLabelStart != nil {
                openLinkLabelStart = nil
                openLinkLabelEnd = nil
            }
            index += 1
        }

        if let labelStart = openLinkLabelStart, let labelEnd = openLinkLabelEnd {
            let prefix = String(chars[..<labelStart])
            let label = String(chars[(labelStart + 1)..<labelEnd])
            return prefix + label
        }
        return text
    }

    private static func balanceInlineCode(_ text: String) -> String {
        let chars = Array(text)
        let count = chars.count
        var index = 0
        var openCodeLen: Int?
        var openCodeStart = 0

        while index < count {
            let ch = chars[index]
            if openCodeLen == nil, ch == "\\", index + 1 < count {
                index += 2
                continue
            }
            if ch == "`" {
                var run = 1
                while index + run < count && chars[index + run] == "`" { run += 1 }
                if openCodeLen == run {
                    openCodeLen = nil
                } else if openCodeLen == nil {
                    openCodeLen = run
                    openCodeStart = index
                }
                index += run
                continue
            }
            index += 1
        }

        guard let unclosedLen = openCodeLen else { return text }
        if openCodeStart + unclosedLen == count {
            return String(chars[..<openCodeStart])
        }
        return text + String(repeating: "`", count: unclosedLen)
    }

    private enum InlineDelimiter: Equatable {
        case bold
        case strike
        case italic

        var marker: String {
            switch self {
            case .bold: "**"
            case .strike: "~~"
            case .italic: "*"
            }
        }

        var length: Int { marker.count }
    }

    private static func balanceEmphasisMarkers(_ text: String) -> String {
        let chars = Array(text)
        let count = chars.count
        var index = 0
        var openCodeLen: Int?
        var stack: [(delimiter: InlineDelimiter, start: Int)] = []

        while index < count {
            let ch = chars[index]
            if openCodeLen == nil, ch == "\\", index + 1 < count {
                index += 2
                continue
            }
            if ch == "`" {
                var run = 1
                while index + run < count && chars[index + run] == "`" { run += 1 }
                if openCodeLen == run { openCodeLen = nil }
                else if openCodeLen == nil { openCodeLen = run }
                index += run
                continue
            }
            guard openCodeLen == nil else {
                index += 1
                continue
            }

            if ch == "*", index + 1 < count, chars[index + 1] == "*" {
                if let matchIndex = stack.lastIndex(where: { $0.delimiter == .bold }) {
                    stack.removeSubrange(matchIndex...)
                } else {
                    stack.append((.bold, index))
                }
                index += 2
                continue
            }

            if ch == "~", index + 1 < count, chars[index + 1] == "~" {
                if let matchIndex = stack.lastIndex(where: { $0.delimiter == .strike }) {
                    stack.removeSubrange(matchIndex...)
                } else {
                    stack.append((.strike, index))
                }
                index += 2
                continue
            }

            if ch == "*" {
                let prevIsSpace = index == 0 || chars[index - 1].isWhitespace
                let nextIsSpace = index + 1 >= count || chars[index + 1].isWhitespace
                if let matchIndex = stack.lastIndex(where: { $0.delimiter == .italic }) {
                    if !prevIsSpace {
                        stack.removeSubrange(matchIndex...)
                    }
                } else if !nextIsSpace {
                    stack.append((.italic, index))
                }
                index += 1
                continue
            }

            index += 1
        }

        guard !stack.isEmpty else { return text }

        // Trim bare trailing opening delimiters that have no content after them yet.
        var endTrim = count
        var remaining = stack
        while let top = remaining.last, top.start + top.delimiter.length == endTrim {
            endTrim = top.start
            remaining.removeLast()
        }

        var result = endTrim == count ? text : String(chars[..<endTrim])
        for entry in remaining.reversed() {
            result += entry.delimiter.marker
        }
        return result
    }
}
