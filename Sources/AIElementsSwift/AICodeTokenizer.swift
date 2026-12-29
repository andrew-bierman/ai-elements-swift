import Foundation

/// Languages understood by the lightweight tokenizer used by `AICodeBlock`.
///
/// The tokenizer is intentionally small: it recognises keywords, strings,
/// comments, and numbers so code reads clearly without shipping a full
/// grammar. It never executes or evaluates the code it highlights.
public enum AICodeLanguage: String, CaseIterable, Sendable, Equatable, Identifiable {
    case swift
    case typescript
    case python
    case json
    case bash
    case go
    case plainText

    public var id: String { rawValue }

    /// Human-readable name shown in the code block header.
    public var displayName: String {
        switch self {
        case .swift: "Swift"
        case .typescript: "TypeScript"
        case .python: "Python"
        case .json: "JSON"
        case .bash: "Shell"
        case .go: "Go"
        case .plainText: "Plain Text"
        }
    }

    /// SF Symbol used to identify a code surface.
    public var systemName: String { "chevron.left.forwardslash.chevron.right" }
}

/// The kinds of token produced by `AICodeTokenizer`.
public enum AICodeTokenKind: String, CaseIterable, Sendable, Equatable {
    case plain
    case keyword
    case string
    case comment
    case number
}

/// A single highlighted fragment of source code.
public struct AICodeToken: Equatable, Sendable {
    public let kind: AICodeTokenKind
    public let text: String

    public init(kind: AICodeTokenKind, text: String) {
        self.kind = kind
        self.text = text
    }
}

/// Pure, side-effect free tokenizer for the supported languages.
///
/// The tokenizer is a lexical scanner: it never resolves identifiers, and it
/// never executes the code it reads. Every result is derived from the input
/// string alone so it can be unit tested without a view hierarchy.
public enum AICodeTokenizer {
    /// Tokenizes `code` for `language`.
    public static func tokenize(_ code: String, language: AICodeLanguage) -> [AICodeToken] {
        let rules = rules(for: language)
        let characters = Array(code)
        var tokens: [AICodeToken] = []
        var pendingPlain = ""
        var index = 0

        func flushPlain() {
            guard !pendingPlain.isEmpty else { return }
            tokens.append(AICodeToken(kind: .plain, text: pendingPlain))
            pendingPlain = ""
        }

        while index < characters.count {
            let character = characters[index]

            if let comment = matchComment(characters, at: index, rules: rules) {
                flushPlain()
                tokens.append(comment.token)
                index = comment.nextIndex
                continue
            }
            if let string = matchString(characters, at: index, rules: rules) {
                flushPlain()
                tokens.append(string.token)
                index = string.nextIndex
                continue
            }
            if character.isNumber, let number = matchNumber(characters, at: index) {
                flushPlain()
                tokens.append(number.token)
                index = number.nextIndex
                continue
            }
            if isIdentifierStart(character), let word = matchIdentifier(characters, at: index) {
                flushPlain()
                let kind: AICodeTokenKind = rules.keywords.contains(word.token.text) ? .keyword : .plain
                tokens.append(AICodeToken(kind: kind, text: word.token.text))
                index = word.nextIndex
                continue
            }
            pendingPlain.append(character)
            index += 1
        }
        flushPlain()
        return tokens
    }

    /// Splits `code` into per-line token runs, preserving token kinds.
    ///
    /// Multi-line comments and strings keep their kind on every line they span.
    public static func lines(_ code: String, language: AICodeLanguage) -> [[AICodeToken]] {
        var result: [[AICodeToken]] = [[]]
        for token in tokenize(code, language: language) {
            let parts = token.text.split(separator: "\n", omittingEmptySubsequences: false)
            for (offset, part) in parts.enumerated() {
                if offset > 0 { result.append([]) }
                guard !part.isEmpty else { continue }
                let line = result[result.count - 1]
                if let last = line.last, last.kind == token.kind, token.kind == .plain {
                    result[result.count - 1].removeLast()
                    result[result.count - 1].append(AICodeToken(kind: token.kind, text: last.text + String(part)))
                } else {
                    result[result.count - 1].append(AICodeToken(kind: token.kind, text: String(part)))
                }
            }
        }
        return result
    }

    /// The 1-based line numbers rendered beside the code.
    public static func lineNumbers(for code: String) -> [Int] {
        let count = lineCount(for: code)
        guard count > 0 else { return [] }
        return Array(1...count)
    }

    /// Number of rendered lines for `code`.
    public static func lineCount(for code: String) -> Int {
        code.isEmpty ? 0 : code.components(separatedBy: "\n").count
    }

    // MARK: - Scanning helpers

    private static func matchComment(_ characters: [Character], at index: Int,
                                     rules: AICodeLanguageRules) -> (token: AICodeToken, nextIndex: Int)? {
        for prefix in rules.lineCommentPrefixes where matches(characters, at: index, prefix) {
            var end = index
            while end < characters.count, characters[end] != "\n" { end += 1 }
            return (AICodeToken(kind: .comment, text: String(characters[index..<end])), end)
        }
        for block in rules.blockComments where matches(characters, at: index, block.open) {
            var end = index + block.open.count
            while end < characters.count {
                if matches(characters, at: end, block.close) {
                    end += block.close.count
                    return (AICodeToken(kind: .comment, text: String(characters[index..<end])), end)
                }
                end += 1
            }
            return (AICodeToken(kind: .comment, text: String(characters[index...])), characters.count)
        }
        return nil
    }

    private static func matchString(_ characters: [Character], at index: Int,
                                    rules: AICodeLanguageRules) -> (token: AICodeToken, nextIndex: Int)? {
        let delimiter = characters[index]
        guard rules.stringDelimiters.contains(delimiter) else { return nil }

        for triple in rules.tripleQuoteDelimiters where matches(characters, at: index, triple) {
            var end = index + triple.count
            while end < characters.count {
                if matches(characters, at: end, triple) {
                    end += triple.count
                    return (AICodeToken(kind: .string, text: String(characters[index..<end])), end)
                }
                end += 1
            }
            return (AICodeToken(kind: .string, text: String(characters[index...])), characters.count)
        }

        var end = index + 1
        while end < characters.count {
            let character = characters[end]
            if character == "\\", end + 1 < characters.count {
                end += 2
                continue
            }
            if character == delimiter {
                end += 1
                return (AICodeToken(kind: .string, text: String(characters[index..<end])), end)
            }
            if character == "\n" { break }
            end += 1
        }
        return (AICodeToken(kind: .string, text: String(characters[index..<min(end, characters.count)])), min(end, characters.count))
    }

    private static func matchNumber(_ characters: [Character], at index: Int) -> (token: AICodeToken, nextIndex: Int)? {
        var end = index
        if characters[index] == "0", end + 1 < characters.count,
           characters[end + 1] == "x" || characters[end + 1] == "X" {
            end += 2
            while end < characters.count, characters[end].isHexDigit { end += 1 }
        } else {
            while end < characters.count, characters[end].isNumber { end += 1 }
            if end < characters.count, characters[end] == ".", end + 1 < characters.count,
               characters[end + 1].isNumber {
                end += 1
                while end < characters.count, characters[end].isNumber { end += 1 }
            }
            if end < characters.count, characters[end] == "e" || characters[end] == "E" {
                var probe = end + 1
                if probe < characters.count, characters[probe] == "+" || characters[probe] == "-" { probe += 1 }
                if probe < characters.count, characters[probe].isNumber {
                    end = probe
                    while end < characters.count, characters[end].isNumber { end += 1 }
                }
            }
        }
        guard end > index else { return nil }
        return (AICodeToken(kind: .number, text: String(characters[index..<end])), end)
    }

    private static func matchIdentifier(_ characters: [Character], at index: Int) -> (token: AICodeToken, nextIndex: Int)? {
        var end = index
        while end < characters.count, isIdentifierPart(characters[end]) { end += 1 }
        return (AICodeToken(kind: .plain, text: String(characters[index..<end])), end)
    }

    private static func matches(_ characters: [Character], at index: Int, _ text: String) -> Bool {
        let candidate = Array(text)
        guard index + candidate.count <= characters.count else { return false }
        for offset in 0..<candidate.count where characters[index + offset] != candidate[offset] {
            return false
        }
        return true
    }

    private static func isIdentifierStart(_ character: Character) -> Bool {
        character.isLetter || character == "_"
    }

    private static func isIdentifierPart(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "_"
    }

    // MARK: - Language rules

    private struct AICodeLanguageRules {
        var keywords: Set<String> = []
        var lineCommentPrefixes: [String] = []
        var blockComments: [(open: String, close: String)] = []
        var stringDelimiters: Set<Character> = ["\""]
        /// Multi-line string delimiters. Each must start with a member of `stringDelimiters`.
        var tripleQuoteDelimiters: [String] = []
    }

    private static let cStyleBlockComments: [(open: String, close: String)] = [(open: "/*", close: "*/")]

    private static func rules(for language: AICodeLanguage) -> AICodeLanguageRules {
        switch language {
        case .swift:
            return AICodeLanguageRules(
                keywords: [
                    "actor", "any", "as", "associatedtype", "async", "await", "break", "case", "catch",
                    "class", "continue", "convenience", "default", "defer", "deinit", "didSet", "do",
                    "else", "enum", "extension", "fallthrough", "false", "fileprivate", "final", "for",
                    "func", "get", "guard", "if", "import", "in", "indirect", "init", "inout", "internal",
                    "is", "lazy", "let", "mutating", "nil", "nonmutating", "open", "operator", "override",
                    "private", "protocol", "public", "repeat", "required", "rethrows", "return", "self",
                    "set", "some", "static", "struct", "subscript", "super", "switch", "throw", "throws",
                    "true", "try", "typealias", "var", "weak", "where", "while", "willSet"
                ],
                lineCommentPrefixes: ["//"],
                blockComments: cStyleBlockComments,
                stringDelimiters: ["\"", "'", "`"],
                tripleQuoteDelimiters: ["\"\"\""]
            )
        case .typescript:
            return AICodeLanguageRules(
                keywords: [
                    "abstract", "any", "as", "async", "await", "break", "case", "catch", "class",
                    "const", "continue", "declare", "default", "delete", "do", "else", "enum",
                    "export", "extends", "false", "finally", "for", "from", "function", "if", "implements",
                    "import", "in", "infer", "instanceof", "interface", "keyof", "let", "namespace",
                    "new", "null", "of", "private", "protected", "public", "readonly", "return", "satisfies",
                    "static", "super", "switch", "this", "throw", "true", "try", "type", "typeof", "var",
                    "void", "while", "yield"
                ],
                lineCommentPrefixes: ["//"],
                blockComments: cStyleBlockComments,
                stringDelimiters: ["\"", "'", "`"]
            )
        case .python:
            return AICodeLanguageRules(
                keywords: [
                    "and", "as", "assert", "async", "await", "break", "class", "continue", "def", "del",
                    "elif", "else", "except", "False", "finally", "for", "from", "global", "if", "import",
                    "in", "is", "lambda", "None", "nonlocal", "not", "or", "pass", "raise", "return",
                    "True", "try", "while", "with", "yield"
                ],
                lineCommentPrefixes: ["#"],
                stringDelimiters: ["\"", "'"],
                tripleQuoteDelimiters: ["\"\"\"", "'''"]
            )
        case .json:
            return AICodeLanguageRules(
                keywords: ["true", "false", "null"],
                lineCommentPrefixes: [],
                stringDelimiters: ["\""]
            )
        case .bash:
            return AICodeLanguageRules(
                keywords: [
                    "alias", "case", "declare", "do", "done", "elif", "else", "esac", "exit", "export",
                    "fi", "for", "function", "if", "in", "local", "return", "select", "set", "shift",
                    "source", "then", "trap", "unset", "until", "while"
                ],
                lineCommentPrefixes: ["#"],
                stringDelimiters: ["\"", "'"]
            )
        case .go:
            return AICodeLanguageRules(
                keywords: [
                    "break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough",
                    "false", "for", "func", "go", "goto", "if", "import", "interface", "map", "nil",
                    "package", "range", "return", "select", "struct", "switch", "true", "type", "var"
                ],
                lineCommentPrefixes: ["//"],
                blockComments: cStyleBlockComments,
                stringDelimiters: ["\"", "`"]
            )
        case .plainText:
            return AICodeLanguageRules(
                keywords: [],
                lineCommentPrefixes: [],
                stringDelimiters: []
            )
        }
    }
}
