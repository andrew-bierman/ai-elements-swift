import Testing
@testable import AIElementsSwift

private func texts(_ kind: AICodeTokenKind, in tokens: [AICodeToken]) -> [String] {
    tokens.filter { $0.kind == kind }.map(\.text)
}

@Suite("Fence language resolution")
struct FenceLanguageResolutionTests {
    static let aliases: [AICodeLanguage: [String]] = [
        .swift: ["swift"],
        .typescript: ["ts", "tsx", "typescript", "js", "jsx", "javascript"],
        .python: ["py", "python", "python3"],
        .json: ["json", "jsonc", "jsonl"],
        .bash: ["sh", "bash", "zsh", "shell"],
        .go: ["go", "golang"],
        .rust: ["rust", "rs"],
        .java: ["java"],
        .kotlin: ["kotlin", "kt", "kts"],
        .c: ["c", "h"],
        .cpp: ["cpp", "c++", "cc", "hpp", "cxx"],
        .csharp: ["csharp", "cs", "c#"],
        .ruby: ["ruby", "rb"],
        .php: ["php"],
        .sql: ["sql", "psql", "mysql", "sqlite"],
        .yaml: ["yaml", "yml"],
        .html: ["html", "htm"],
        .xml: ["xml", "svg", "plist"],
        .css: ["css", "scss", "less"]
    ]

    @Test("Every alias resolves to its language", arguments: AICodeLanguage.allCases.filter { $0 != .plainText })
    func resolvesAliases(language: AICodeLanguage) throws {
        for alias in try #require(Self.aliases[language]) {
            #expect(AICodeLanguage.resolve(fenceInfo: alias) == language, "\(alias)")
            #expect(AIStreamingMarkdown.resolveLanguage(alias) == language, "\(alias)")
        }
    }

    @Test("Only the first token of the info string is read, ignoring case")
    func infoStrings() {
        #expect(AICodeLanguage.resolve(fenceInfo: "rust title=\"main.rs\"") == .rust)
        #expect(AICodeLanguage.resolve(fenceInfo: "  C++\tshowLineNumbers\n") == .cpp)
        #expect(AICodeLanguage.resolve(fenceInfo: "YAML") == .yaml)
    }

    @Test("Missing and unknown languages are plain text", arguments: [nil, "", "   ", "cobol", "text rust"])
    func unknown(info: String?) {
        #expect(AICodeLanguage.resolve(fenceInfo: info) == .plainText)
    }

    @Test("Every language has a unique, non-empty display name")
    func displayNames() {
        let names = AICodeLanguage.allCases.map(\.displayName)
        #expect(names.allSatisfy { !$0.isEmpty })
        #expect(Set(names).count == names.count)
    }
}

@Suite("Code language coverage")
struct CodeLanguageCoverageTests {
    struct Sample: Sendable {
        let language: AICodeLanguage
        let code: String
        let keyword: String
        let string: String
        let comment: String
    }

    /// Every sample also contains the number `42`.
    static let samples: [Sample] = [
        Sample(language: .rust, code: "fn main() { let s = \"hi\"; let n = 42; } // note",
               keyword: "fn", string: "\"hi\"", comment: "// note"),
        Sample(language: .java, code: "public int n = 42; String s = \"hi\"; /* note */",
               keyword: "public", string: "\"hi\"", comment: "/* note */"),
        Sample(language: .kotlin, code: "fun main() { val s = \"hi\"; val n = 42 } // note",
               keyword: "fun", string: "\"hi\"", comment: "// note"),
        Sample(language: .c, code: "unsigned n = 42; char *s = \"hi\"; /* note */",
               keyword: "unsigned", string: "\"hi\"", comment: "/* note */"),
        Sample(language: .cpp, code: "constexpr int n = 42; auto s = \"hi\"; // note",
               keyword: "constexpr", string: "\"hi\"", comment: "// note"),
        Sample(language: .csharp, code: "namespace App; var n = 42; var s = \"hi\"; // note",
               keyword: "namespace", string: "\"hi\"", comment: "// note"),
        Sample(language: .ruby, code: "def run # note\n  puts 'hi', 42\nend",
               keyword: "def", string: "'hi'", comment: "# note"),
        Sample(language: .php, code: "<?php echo 'hi' . 42; // note",
               keyword: "echo", string: "'hi'", comment: "// note"),
        Sample(language: .sql, code: "SELECT 'hi', 42 FROM users -- note",
               keyword: "SELECT", string: "'hi'", comment: "-- note"),
        Sample(language: .yaml, code: "enabled: true # note\nname: \"hi\"\nport: 42",
               keyword: "true", string: "\"hi\"", comment: "# note"),
        Sample(language: .html, code: "<!-- note --><a href=\"hi\">42</a>",
               keyword: "a", string: "\"hi\"", comment: "<!-- note -->"),
        Sample(language: .xml, code: "<!-- note --><key id='hi'>42</key>",
               keyword: "key", string: "'hi'", comment: "<!-- note -->"),
        Sample(language: .css, code: "@media print { a { width: 42px; content: \"hi\"; } } /* note */",
               keyword: "media", string: "\"hi\"", comment: "/* note */")
    ]

    @Test("Each new language classifies keywords, strings, comments, and numbers", arguments: CodeLanguageCoverageTests.samples)
    func classifies(sample: Sample) {
        let tokens = AICodeTokenizer.tokenize(sample.code, language: sample.language)
        #expect(texts(.keyword, in: tokens).contains(sample.keyword))
        #expect(texts(.string, in: tokens) == [sample.string])
        #expect(texts(.comment, in: tokens) == [sample.comment])
        #expect(texts(.number, in: tokens) == ["42"])
        #expect(tokens.map(\.text).joined() == sample.code)
    }

    @Test("Every language added after the original set has a sample")
    func samplesAreComplete() {
        let original: Set<AICodeLanguage> = [.swift, .typescript, .python, .json, .bash, .go, .plainText]
        #expect(Set(Self.samples.map(\.language)) == Set(AICodeLanguage.allCases).subtracting(original))
    }

    @Test("SQL keywords match in any letter case")
    func sqlKeywordCase() {
        let tokens = AICodeTokenizer.tokenize("select id From users", language: .sql)
        #expect(texts(.keyword, in: tokens) == ["select", "From"])
    }

    @Test("Keywords stay case-sensitive elsewhere")
    func keywordCaseElsewhere() {
        let tokens = AICodeTokenizer.tokenize("Return return", language: .java)
        #expect(texts(.keyword, in: tokens) == ["return"])
    }

    @Test("Markup comments are one token, even when unterminated", arguments: [AICodeLanguage.html, .xml])
    func markupComments(language: AICodeLanguage) {
        #expect(AICodeTokenizer.tokenize("<!-- x -->", language: language)
            == [AICodeToken(kind: .comment, text: "<!-- x -->")])
        #expect(AICodeTokenizer.tokenize("<!-- x\n<p>", language: language)
            == [AICodeToken(kind: .comment, text: "<!-- x\n<p>")])
    }

    @Test("Markup colours element names but not the same words in text")
    func markupTagNames() {
        let tokens = AICodeTokenizer.tokenize("<my-card>card a</my-card><br/>", language: .html)
        #expect(texts(.keyword, in: tokens) == ["my-card", "my-card", "br"])
    }

    @Test("Apostrophes in prose do not open strings", arguments: [
        (AICodeLanguage.html, "<p>Don't stop</p>"),
        (AICodeLanguage.xml, "<note>Don't stop</note>"),
        (AICodeLanguage.yaml, "title: Don't stop"),
        (AICodeLanguage.css, "// don't stop")
    ])
    func proseApostrophes(language: AICodeLanguage, code: String) {
        let tokens = AICodeTokenizer.tokenize(code, language: language)
        #expect(texts(.string, in: tokens).isEmpty)
        #expect(tokens.map(\.text).joined() == code)
    }

    @Test("A YAML comment needs whitespace before its marker")
    func yamlFragments() {
        let tokens = AICodeTokenizer.tokenize("url: /docs/#setup # note", language: .yaml)
        #expect(texts(.comment, in: tokens) == ["# note"])
    }

    @Test("Rust lifetimes do not open strings")
    func rustLifetimes() {
        let tokens = AICodeTokenizer.tokenize("fn f<'a>(s: &'a str) -> &'a str", language: .rust)
        #expect(texts(.string, in: tokens).isEmpty)
        #expect(texts(.keyword, in: tokens) == ["fn"])
    }

    @Test("PHP attributes are not comments")
    func phpAttributes() {
        let tokens = AICodeTokenizer.tokenize("#[Route('/x')]\n# note", language: .php)
        #expect(texts(.comment, in: tokens) == ["# note"])
        #expect(texts(.string, in: tokens) == ["'/x'"])
    }

    @Test("PHP variables named like keywords stay plain")
    func phpVariables() {
        let code = "function f($array) { return $array; }"
        let tokens = AICodeTokenizer.tokenize(code, language: .php)
        #expect(texts(.keyword, in: tokens) == ["function", "return"])
        #expect(tokens.map(\.text).joined() == code)
    }

    @Test("CSS keywords inside longer names stay plain")
    func cssNames() {
        let code = "@media print { .media { transition-timing-function: ease; cursor: not-allowed; "
            + "--from: var(--to); margin: auto !important; } }"
        let tokens = AICodeTokenizer.tokenize(code, language: .css)
        #expect(texts(.keyword, in: tokens) == ["media", "var", "auto", "important"])
        #expect(tokens.map(\.text).joined() == code)
    }

    @Test("Python docstrings are one string with either delimiter", arguments: [
        "'''doc'''", "\"\"\"doc\"\"\"", "'''it's\n\"two\" lines'''", "'''open\nended"
    ])
    func pythonDocstrings(code: String) {
        #expect(AICodeTokenizer.tokenize(code, language: .python) == [AICodeToken(kind: .string, text: code)])
    }
}

@Suite("Original language regression")
struct OriginalLanguageRegressionTests {
    @Test("Swift output is unchanged")
    func swift() {
        let code = "let s = \"\"\"\nhi \"x\"\n\"\"\" /* n */ + 0xFF // end"
        #expect(AICodeTokenizer.tokenize(code, language: .swift) == [
            AICodeToken(kind: .keyword, text: "let"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .plain, text: "s"),
            AICodeToken(kind: .plain, text: " = "),
            AICodeToken(kind: .string, text: "\"\"\"\nhi \"x\"\n\"\"\""),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .comment, text: "/* n */"),
            AICodeToken(kind: .plain, text: " + "),
            AICodeToken(kind: .number, text: "0xFF"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .comment, text: "// end")
        ])
    }

    @Test("TypeScript output is unchanged")
    func typescript() {
        let code = "const s = `a` /* b */; // c\nreturn null"
        #expect(AICodeTokenizer.tokenize(code, language: .typescript) == [
            AICodeToken(kind: .keyword, text: "const"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .plain, text: "s"),
            AICodeToken(kind: .plain, text: " = "),
            AICodeToken(kind: .string, text: "`a`"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .comment, text: "/* b */"),
            AICodeToken(kind: .plain, text: "; "),
            AICodeToken(kind: .comment, text: "// c"),
            AICodeToken(kind: .plain, text: "\n"),
            AICodeToken(kind: .keyword, text: "return"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .keyword, text: "null")
        ])
    }

    @Test("Python output is unchanged")
    func python() {
        let code = "def f(x):  # c\n    return \"\"\"a\nb\"\"\" if x else None"
        #expect(AICodeTokenizer.tokenize(code, language: .python) == [
            AICodeToken(kind: .keyword, text: "def"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .plain, text: "f"),
            AICodeToken(kind: .plain, text: "("),
            AICodeToken(kind: .plain, text: "x"),
            AICodeToken(kind: .plain, text: "):  "),
            AICodeToken(kind: .comment, text: "# c"),
            AICodeToken(kind: .plain, text: "\n    "),
            AICodeToken(kind: .keyword, text: "return"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .string, text: "\"\"\"a\nb\"\"\""),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .keyword, text: "if"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .plain, text: "x"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .keyword, text: "else"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .keyword, text: "None")
        ])
    }

    @Test("Shell output is unchanged")
    func bash() {
        let code = "if [ -f \"$HOME/.x\" ]; then echo 'ok' # done\nfi"
        #expect(AICodeTokenizer.tokenize(code, language: .bash) == [
            AICodeToken(kind: .keyword, text: "if"),
            AICodeToken(kind: .plain, text: " [ -"),
            AICodeToken(kind: .plain, text: "f"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .string, text: "\"$HOME/.x\""),
            AICodeToken(kind: .plain, text: " ]; "),
            AICodeToken(kind: .keyword, text: "then"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .plain, text: "echo"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .string, text: "'ok'"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .comment, text: "# done"),
            AICodeToken(kind: .plain, text: "\n"),
            AICodeToken(kind: .keyword, text: "fi")
        ])
    }

    @Test("Go output is unchanged")
    func go() {
        let code = "func main() { s := `a`; n := 0x1F /* c */ } // d"
        #expect(AICodeTokenizer.tokenize(code, language: .go) == [
            AICodeToken(kind: .keyword, text: "func"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .plain, text: "main"),
            AICodeToken(kind: .plain, text: "() { "),
            AICodeToken(kind: .plain, text: "s"),
            AICodeToken(kind: .plain, text: " := "),
            AICodeToken(kind: .string, text: "`a`"),
            AICodeToken(kind: .plain, text: "; "),
            AICodeToken(kind: .plain, text: "n"),
            AICodeToken(kind: .plain, text: " := "),
            AICodeToken(kind: .number, text: "0x1F"),
            AICodeToken(kind: .plain, text: " "),
            AICodeToken(kind: .comment, text: "/* c */"),
            AICodeToken(kind: .plain, text: " } "),
            AICodeToken(kind: .comment, text: "// d")
        ])
    }

    @Test("JSON output is unchanged")
    func json() {
        let code = "{\"a\": [1.5, true], \"b\": null}"
        #expect(AICodeTokenizer.tokenize(code, language: .json) == [
            AICodeToken(kind: .plain, text: "{"),
            AICodeToken(kind: .string, text: "\"a\""),
            AICodeToken(kind: .plain, text: ": ["),
            AICodeToken(kind: .number, text: "1.5"),
            AICodeToken(kind: .plain, text: ", "),
            AICodeToken(kind: .keyword, text: "true"),
            AICodeToken(kind: .plain, text: "], "),
            AICodeToken(kind: .string, text: "\"b\""),
            AICodeToken(kind: .plain, text: ": "),
            AICodeToken(kind: .keyword, text: "null"),
            AICodeToken(kind: .plain, text: "}")
        ])
    }
}
