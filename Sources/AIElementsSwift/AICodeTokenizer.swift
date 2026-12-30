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
    case rust
    case java
    case kotlin
    case c
    case cpp
    case csharp
    case ruby
    case php
    case sql
    case yaml
    case html
    case xml
    case css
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
        case .rust: "Rust"
        case .java: "Java"
        case .kotlin: "Kotlin"
        case .c: "C"
        case .cpp: "C++"
        case .csharp: "C#"
        case .ruby: "Ruby"
        case .php: "PHP"
        case .sql: "SQL"
        case .yaml: "YAML"
        case .html: "HTML"
        case .xml: "XML"
        case .css: "CSS"
        case .plainText: "Plain Text"
        }
    }

    /// SF Symbol used to identify a code surface.
    public var systemName: String { "chevron.left.forwardslash.chevron.right" }

    /// Resolves a Markdown fence info string (such as `rust`, `c++`, or
    /// `python title="app.py"`) to a supported language.
    ///
    /// Only the first whitespace-separated token is read, ignoring case.
    /// Missing and unknown languages resolve to `plainText`.
    public static func resolve(fenceInfo: String?) -> AICodeLanguage {
        let token = fenceInfo?.split(whereSeparator: { $0.isWhitespace }).first?.lowercased() ?? ""
        switch token {
        case "swift": return .swift
        case "ts", "tsx", "typescript", "js", "jsx", "javascript": return .typescript
        case "py", "python", "python3": return .python
        case "json", "jsonc", "jsonl": return .json
        case "sh", "bash", "zsh", "shell": return .bash
        case "go", "golang": return .go
        case "rust", "rs": return .rust
        case "java": return .java
        case "kotlin", "kt", "kts": return .kotlin
        case "c", "h": return .c
        case "cpp", "c++", "cc", "hpp", "cxx": return .cpp
        case "csharp", "cs", "c#": return .csharp
        case "ruby", "rb": return .ruby
        case "php": return .php
        case "sql", "psql", "mysql", "sqlite": return .sql
        case "yaml", "yml": return .yaml
        case "html", "htm": return .html
        case "xml", "svg", "plist": return .xml
        case "css", "scss", "less": return .css
        default: return .plainText
        }
    }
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
            if let tagName = matchTagName(characters, at: index, rules: rules) {
                flushPlain()
                tokens.append(tagName.token)
                index = tagName.nextIndex
                continue
            }
            if isIdentifierStart(character), let word = matchIdentifier(characters, at: index, rules: rules) {
                flushPlain()
                let isName = index > 0 && rules.namePrefixes.contains(characters[index - 1])
                let kind: AICodeTokenKind = !isName && rules.isKeyword(word.token.text) ? .keyword : .plain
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
                let lineIndex = result.count - 1
                if token.kind == .plain,
                   let lastIndex = result[lineIndex].indices.last,
                   result[lineIndex][lastIndex].kind == .plain {
                    var merged = result[lineIndex][lastIndex].text
                    merged.append(contentsOf: part)
                    result[lineIndex][lastIndex] = AICodeToken(kind: .plain, text: merged)
                } else {
                    result[lineIndex].append(AICodeToken(kind: token.kind, text: String(part)))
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
        guard !code.isEmpty else { return 0 }
        var count = 1
        for byte in code.utf8 where byte == 0x0A {
            count += 1
        }
        return count
    }

    // MARK: - Scanning helpers

    private static func matchComment(_ characters: [Character], at index: Int,
                                     rules: AICodeLanguageRules) -> (token: AICodeToken, nextIndex: Int)? {
        let isGluedToText = rules.containsProse && index > 0 && !characters[index - 1].isWhitespace
        for prefix in rules.lineCommentPrefixes where !isGluedToText && matches(characters, at: index, prefix) {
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
        if rules.containsProse, index > 0, isIdentifierPart(characters[index - 1]) { return nil }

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

    private static func matchIdentifier(_ characters: [Character], at index: Int,
                                        rules: AICodeLanguageRules) -> (token: AICodeToken, nextIndex: Int)? {
        var end = index
        while end < characters.count,
              isIdentifierPart(characters[end]) || rules.identifierJoiners.contains(characters[end]) { end += 1 }
        return (AICodeToken(kind: .plain, text: String(characters[index..<end])), end)
    }

    /// Matches an element name directly after `<`, `</`, `<!` or `<?`.
    private static func matchTagName(_ characters: [Character], at index: Int,
                                     rules: AICodeLanguageRules) -> (token: AICodeToken, nextIndex: Int)? {
        guard rules.highlightsTagNames, index > 0, isIdentifierStart(characters[index]) else { return nil }
        var opener = index - 1
        if opener > 0 {
            let previous = characters[opener]
            if previous == "/" || previous == "!" || previous == "?" {
                opener -= 1
            }
        }
        guard characters[opener] == "<" else { return nil }
        var end = index
        while end < characters.count {
            let character = characters[end]
            if isIdentifierPart(character) || character == "-" || character == ":" || character == "." {
                end += 1
            } else {
                break
            }
        }
        return (AICodeToken(kind: .keyword, text: String(characters[index..<end])), end)
    }

    private static func matches(_ characters: [Character], at index: Int, _ candidate: [Character]) -> Bool {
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

    private struct BlockCommentDelimiter: Sendable {
        let open: [Character]
        let close: [Character]

        init(open: String, close: String) {
            self.open = Array(open)
            self.close = Array(close)
        }
    }

    private struct AICodeLanguageRules: Sendable {
        let keywords: Set<String>
        /// Matches keywords in any letter case. `keywords` must then be lowercase.
        let caseInsensitiveKeywords: Bool
        let lineCommentPrefixes: [[Character]]
        let blockComments: [BlockCommentDelimiter]
        let stringDelimiters: Set<Character>
        /// Multi-line string delimiters. Each must start with a member of `stringDelimiters`.
        let tripleQuoteDelimiters: [[Character]]
        /// Colours markup element names as keywords, whatever the name is.
        let highlightsTagNames: Bool
        /// Characters that continue an identifier once it has started, so a keyword
        /// inside a longer name (`function` in `transition-timing-function`) stays plain.
        let identifierJoiners: Set<Character>
        /// An identifier directly after one of these is a name, never a keyword
        /// (`$class` in PHP; `--from`, `$none` and `.media` in CSS).
        let namePrefixes: Set<Character>
        /// The source holds unquoted prose, so a quote inside a word (`don't`) and
        /// a line comment marker with no whitespace before it (`/docs#setup`) are text.
        let containsProse: Bool

        init(
            keywords: Set<String> = [],
            caseInsensitiveKeywords: Bool = false,
            lineCommentPrefixes: [String] = [],
            blockComments: [BlockCommentDelimiter] = [],
            stringDelimiters: Set<Character> = ["\""],
            tripleQuoteDelimiters: [String] = [],
            highlightsTagNames: Bool = false,
            identifierJoiners: Set<Character> = [],
            namePrefixes: Set<Character> = [],
            containsProse: Bool = false
        ) {
            self.keywords = keywords
            self.caseInsensitiveKeywords = caseInsensitiveKeywords
            self.lineCommentPrefixes = lineCommentPrefixes.map(Array.init)
            self.blockComments = blockComments
            self.stringDelimiters = stringDelimiters
            self.tripleQuoteDelimiters = tripleQuoteDelimiters.map(Array.init)
            self.highlightsTagNames = highlightsTagNames
            self.identifierJoiners = identifierJoiners
            self.namePrefixes = namePrefixes
            self.containsProse = containsProse
        }

        func isKeyword(_ word: String) -> Bool {
            keywords.contains(caseInsensitiveKeywords ? word.lowercased() : word)
        }
    }

    private static let cStyleBlockComments: [BlockCommentDelimiter] = [
        BlockCommentDelimiter(open: "/*", close: "*/")
    ]

    private static let markupBlockComments: [BlockCommentDelimiter] = [
        BlockCommentDelimiter(open: "<!--", close: "-->")
    ]

    /// Keywords and preprocessor directives shared by C and C++.
    private static let cFamilyKeywords: Set<String> = [
        "auto", "bool", "break", "case", "char", "const", "continue", "default", "define", "do",
        "double", "elif", "else", "endif", "enum", "extern", "false", "float", "for", "goto", "if",
        "ifdef", "ifndef", "include", "inline", "int", "long", "pragma", "return", "short", "signed",
        "sizeof", "static", "struct", "switch", "true", "typedef", "undef", "union", "unsigned",
        "void", "volatile", "while"
    ]

    private static let swiftRules = AICodeLanguageRules(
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

    private static let typescriptRules = AICodeLanguageRules(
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

    private static let pythonRules = AICodeLanguageRules(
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

    private static let jsonRules = AICodeLanguageRules(
        keywords: ["true", "false", "null"],
        lineCommentPrefixes: [],
        stringDelimiters: ["\""]
    )

    private static let bashRules = AICodeLanguageRules(
        keywords: [
            "alias", "case", "declare", "do", "done", "elif", "else", "esac", "exit", "export",
            "fi", "for", "function", "if", "in", "local", "return", "select", "set", "shift",
            "source", "then", "trap", "unset", "until", "while"
        ],
        lineCommentPrefixes: ["#"],
        stringDelimiters: ["\"", "'"]
    )

    private static let goRules = AICodeLanguageRules(
        keywords: [
            "break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough",
            "false", "for", "func", "go", "goto", "if", "import", "interface", "map", "nil",
            "package", "range", "return", "select", "struct", "switch", "true", "type", "var"
        ],
        lineCommentPrefixes: ["//"],
        blockComments: cStyleBlockComments,
        stringDelimiters: ["\"", "`"]
    )

    private static let rustRules = AICodeLanguageRules(
        // `'` is not a delimiter: it would open a string at every lifetime (`&'a str`).
        keywords: [
            "as", "async", "await", "break", "const", "continue", "crate", "dyn", "else", "enum",
            "extern", "false", "fn", "for", "if", "impl", "in", "let", "loop", "match", "mod",
            "move", "mut", "pub", "ref", "return", "self", "Self", "static", "struct", "super",
            "trait", "true", "type", "union", "unsafe", "use", "where", "while"
        ],
        lineCommentPrefixes: ["//"],
        blockComments: cStyleBlockComments,
        stringDelimiters: ["\""]
    )

    private static let javaRules = AICodeLanguageRules(
        keywords: [
            "abstract", "assert", "boolean", "break", "byte", "case", "catch", "char", "class",
            "continue", "default", "do", "double", "else", "enum", "extends", "false", "final",
            "finally", "float", "for", "if", "implements", "import", "instanceof", "int",
            "interface", "long", "native", "new", "null", "package", "permits", "private",
            "protected", "public", "record", "return", "sealed", "short", "static", "super",
            "switch", "synchronized", "this", "throw", "throws", "transient", "true", "try", "var",
            "void", "volatile", "while", "yield"
        ],
        lineCommentPrefixes: ["//"],
        blockComments: cStyleBlockComments,
        stringDelimiters: ["\"", "'"],
        tripleQuoteDelimiters: ["\"\"\""]
    )

    private static let kotlinRules = AICodeLanguageRules(
        keywords: [
            "abstract", "as", "break", "by", "catch", "class", "companion", "const", "constructor",
            "continue", "data", "do", "else", "enum", "false", "final", "finally", "for", "fun",
            "if", "import", "in", "init", "inline", "interface", "internal", "is", "lateinit",
            "null", "object", "open", "operator", "out", "override", "package", "private",
            "protected", "public", "return", "sealed", "super", "suspend", "this", "throw", "true",
            "try", "typealias", "val", "var", "vararg", "when", "where", "while"
        ],
        lineCommentPrefixes: ["//"],
        blockComments: cStyleBlockComments,
        stringDelimiters: ["\"", "'"],
        tripleQuoteDelimiters: ["\"\"\""]
    )

    private static let cRules = AICodeLanguageRules(
        keywords: cFamilyKeywords.union([
            "NULL", "register", "restrict"
        ]),
        lineCommentPrefixes: ["//"],
        blockComments: cStyleBlockComments,
        stringDelimiters: ["\"", "'"]
    )

    private static let cppRules = AICodeLanguageRules(
        keywords: cFamilyKeywords.union([
            "catch", "class", "co_await", "co_return", "co_yield", "concept", "consteval",
            "constexpr", "constinit", "const_cast", "decltype", "delete", "dynamic_cast",
            "explicit", "final", "friend", "mutable", "namespace", "new", "noexcept", "nullptr",
            "operator", "override", "private", "protected", "public", "reinterpret_cast",
            "requires", "static_assert", "static_cast", "template", "this", "throw", "try",
            "typeid", "typename", "using", "virtual"
        ]),
        lineCommentPrefixes: ["//"],
        blockComments: cStyleBlockComments,
        stringDelimiters: ["\"", "'"]
    )

    private static let csharpRules = AICodeLanguageRules(
        keywords: [
            "abstract", "as", "async", "await", "base", "bool", "break", "byte", "case", "catch",
            "char", "checked", "class", "const", "continue", "decimal", "default", "delegate", "do",
            "double", "else", "enum", "event", "explicit", "extern", "false", "finally", "fixed",
            "float", "for", "foreach", "get", "if", "implicit", "in", "init", "int", "interface",
            "internal", "is", "lock", "long", "namespace", "new", "null", "object", "operator",
            "out", "override", "params", "private", "protected", "public", "readonly", "record",
            "ref", "return", "sealed", "set", "short", "sizeof", "static", "string", "struct",
            "switch", "this", "throw", "true", "try", "typeof", "uint", "ulong", "unsafe", "using",
            "var", "virtual", "void", "volatile", "when", "where", "while", "yield"
        ],
        lineCommentPrefixes: ["//"],
        blockComments: cStyleBlockComments,
        stringDelimiters: ["\"", "'"],
        tripleQuoteDelimiters: ["\"\"\""]
    )

    private static let rubyRules = AICodeLanguageRules(
        keywords: [
            "alias", "and", "begin", "break", "case", "class", "def", "defined", "do", "else",
            "elsif", "end", "ensure", "extend", "false", "for", "if", "in", "include", "module",
            "next", "nil", "not", "or", "private", "protected", "public", "raise", "redo",
            "require", "require_relative", "rescue", "retry", "return", "self", "super", "then",
            "true", "undef", "unless", "until", "when", "while", "yield"
        ],
        lineCommentPrefixes: ["#"],
        stringDelimiters: ["\"", "'", "`"]
    )

    private static let phpRules = AICodeLanguageRules(
        // `#` alone would also match attributes such as `#[Route]`.
        keywords: [
            "abstract", "array", "as", "break", "callable", "case", "catch", "class", "clone",
            "const", "continue", "declare", "default", "do", "echo", "else", "elseif", "enum",
            "extends", "false", "FALSE", "final", "finally", "fn", "for", "foreach", "function",
            "global", "if", "implements", "include", "include_once", "instanceof", "insteadof",
            "interface", "isset", "match", "namespace", "new", "null", "NULL", "print", "private",
            "protected", "public", "readonly", "require", "require_once", "return", "static",
            "switch", "throw", "trait", "true", "TRUE", "try", "unset", "use", "var", "while",
            "yield"
        ],
        lineCommentPrefixes: ["//", "# ", "#!"],
        blockComments: cStyleBlockComments,
        stringDelimiters: ["\"", "'", "`"],
        namePrefixes: ["$"]
    )

    private static let sqlRules = AICodeLanguageRules(
        keywords: [
            "add", "all", "alter", "and", "as", "asc", "begin", "between", "by", "cascade", "case",
            "check", "commit", "constraint", "create", "cross", "database", "default", "delete",
            "desc", "distinct", "drop", "else", "end", "except", "exists", "false", "foreign",
            "from", "full", "function", "grant", "group", "having", "if", "in", "index", "inner",
            "insert", "intersect", "into", "is", "join", "key", "left", "like", "limit", "not",
            "null", "offset", "on", "or", "order", "outer", "over", "partition", "primary",
            "procedure", "recursive", "references", "replace", "returning", "revoke", "right",
            "rollback", "select", "set", "table", "then", "transaction", "trigger", "true",
            "truncate", "union", "unique", "update", "using", "values", "view", "when", "where",
            "with"
        ],
        caseInsensitiveKeywords: true,
        lineCommentPrefixes: ["--"],
        blockComments: cStyleBlockComments,
        stringDelimiters: ["\"", "'", "`"]
    )

    private static let yamlRules = AICodeLanguageRules(
        keywords: ["true", "false", "null"],
        caseInsensitiveKeywords: true,
        lineCommentPrefixes: ["#"],
        stringDelimiters: ["\"", "'"],
        containsProse: true
    )

    private static let markupRules = AICodeLanguageRules(
        blockComments: markupBlockComments,
        stringDelimiters: ["\"", "'"],
        highlightsTagNames: true,
        containsProse: true
    )

    private static let cssRules = AICodeLanguageRules(
        // No `//` comments: SCSS and Less allow them, but they would match `url(https://...)`.
        keywords: [
            "and", "auto", "calc", "charset", "each", "else", "extend", "for", "forward", "from",
            "function", "if", "import", "important", "include", "inherit", "initial", "keyframes",
            "media", "mixin", "none", "not", "only", "or", "return", "revert", "supports", "to",
            "unset", "use", "var", "while"
        ],
        blockComments: cStyleBlockComments,
        stringDelimiters: ["\"", "'"],
        identifierJoiners: ["-"],
        namePrefixes: ["-", "$", ".", "#"],
        containsProse: true
    )

    private static let plainTextRules = AICodeLanguageRules(
        keywords: [],
        lineCommentPrefixes: [],
        stringDelimiters: []
    )

    private static func rules(for language: AICodeLanguage) -> AICodeLanguageRules {
        switch language {
        case .swift: swiftRules
        case .typescript: typescriptRules
        case .python: pythonRules
        case .json: jsonRules
        case .bash: bashRules
        case .go: goRules
        case .rust: rustRules
        case .java: javaRules
        case .kotlin: kotlinRules
        case .c: cRules
        case .cpp: cppRules
        case .csharp: csharpRules
        case .ruby: rubyRules
        case .php: phpRules
        case .sql: sqlRules
        case .yaml: yamlRules
        case .html, .xml: markupRules
        case .css: cssRules
        case .plainText: plainTextRules
        }
    }
}
