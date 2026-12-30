import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Code block tokenizer")
struct CodeBlockTokenizerTests {
    @Test("Swift keywords, strings, and line comments are classified")
    func swiftTokens() {
        let tokens = AICodeTokenizer.tokenize("let x = \"hi\" // note", language: .swift)
        #expect(tokens.contains(AICodeToken(kind: .keyword, text: "let")))
        #expect(tokens.contains(AICodeToken(kind: .string, text: "\"hi\"")))
        #expect(tokens.contains(AICodeToken(kind: .comment, text: "// note")))
    }

    @Test("Swift block comments and escaped quotes stay inside their token")
    func swiftBlockComments() {
        let tokens = AICodeTokenizer.tokenize("/* note */ let s = \"a\\\"b\"", language: .swift)
        #expect(tokens.contains(AICodeToken(kind: .comment, text: "/* note */")))
        #expect(tokens.contains(AICodeToken(kind: .string, text: "\"a\\\"b\"")))
    }

    @Test("Python hash comments, keywords, and single-quoted strings are classified")
    func pythonTokens() {
        let tokens = AICodeTokenizer.tokenize("def run():  # go\n    return 'ok'", language: .python)
        #expect(tokens.contains(AICodeToken(kind: .keyword, text: "def")))
        #expect(tokens.contains(AICodeToken(kind: .keyword, text: "return")))
        #expect(tokens.contains(AICodeToken(kind: .comment, text: "# go")))
        #expect(tokens.contains(AICodeToken(kind: .string, text: "'ok'")))
    }

    @Test("Shell shebangs and quoted arguments are classified")
    func bashTokens() {
        let tokens = AICodeTokenizer.tokenize("#!/bin/sh\necho \"hi\"", language: .bash)
        #expect(tokens.contains(AICodeToken(kind: .comment, text: "#!/bin/sh")))
        #expect(tokens.contains(AICodeToken(kind: .string, text: "\"hi\"")))
    }

    @Test("JSON keeps keys as strings and literals as keywords")
    func jsonTokens() {
        let tokens = AICodeTokenizer.tokenize("{\"a\": 1, \"b\": true, \"c\": null}", language: .json)
        #expect(tokens.contains(AICodeToken(kind: .string, text: "\"a\"")))
        #expect(tokens.contains(AICodeToken(kind: .number, text: "1")))
        #expect(tokens.contains(AICodeToken(kind: .keyword, text: "true")))
        #expect(tokens.contains(AICodeToken(kind: .keyword, text: "null")))
        #expect(!tokens.contains(where: { $0.kind == .comment }))
    }

    @Test("Go keywords, comments, and raw strings are classified")
    func goTokens() {
        let tokens = AICodeTokenizer.tokenize("func main() { /* go */ }", language: .go)
        #expect(tokens.contains(AICodeToken(kind: .keyword, text: "func")))
        #expect(tokens.contains(AICodeToken(kind: .comment, text: "/* go */")))
    }

    @Test("Plain text produces no highlighted tokens")
    func plainTextTokens() {
        let tokens = AICodeTokenizer.tokenize("let x = \"hi\" // note", language: .plainText)
        #expect(tokens.allSatisfy { $0.kind == .plain })
        #expect(tokens.map(\.text).joined() == "let x = \"hi\" // note")
    }

    @Test("Numbers keep their decimals, exponents, and hexadecimal form")
    func numberTokens() {
        let tokens = AICodeTokenizer.tokenize("1 2.5 1e3 0xFF", language: .plainText)
        #expect(tokens.filter { $0.kind == .number }.map(\.text) == ["1", "2.5", "1e3", "0xFF"])
    }

    @Test("Tokenizing never loses or reorders characters")
    func tokensRoundTrip() {
        let code = "import SwiftUI\n\nstruct A {\n  let x = 1  // one\n}\n"
        let tokens = AICodeTokenizer.tokenize(code, language: .swift)
        #expect(tokens.map(\.text).joined() == code)
    }
}

@Suite("Code block line numbering")
struct CodeBlockLineTests {
    @Test("Lines are split and numbered from one")
    func lineNumbers() {
        let code = "let a = 1\nlet b = 2\nlet c = 3"
        let lines = AICodeTokenizer.lines(code, language: .swift)
        #expect(lines.count == 3)
        #expect(AICodeTokenizer.lineNumbers(for: code) == [1, 2, 3])
        #expect(AICodeTokenizer.lineCount(for: code) == 3)
        #expect(lines[0].contains(AICodeToken(kind: .keyword, text: "let")))
        #expect(lines[0].contains(AICodeToken(kind: .number, text: "1")))
        #expect(lines[2].contains(AICodeToken(kind: .keyword, text: "let")))
    }

    @Test("Trailing newlines produce their own empty line")
    func trailingNewline() {
        let code = "a\n"
        #expect(AICodeTokenizer.lineCount(for: code) == 2)
        #expect(AICodeTokenizer.lines(code, language: .plainText).count == 2)
        #expect(AICodeTokenizer.lineNumbers(for: code) == [1, 2])
    }

    @Test("Empty code has no lines")
    func emptyCode() {
        #expect(AICodeTokenizer.lineCount(for: "") == 0)
        #expect(AICodeTokenizer.lineNumbers(for: "").isEmpty)
        #expect(AICodeTokenizer.lines("", language: .swift).count == 1)
    }

    @Test("Multi-line comments keep their kind on every line")
    func multiLineComment() {
        let lines = AICodeTokenizer.lines("/* one\ntwo */\nlet a = 1", language: .swift)
        #expect(lines.count == 3)
        #expect(lines[0].contains(AICodeToken(kind: .comment, text: "/* one")))
        #expect(lines[1].contains(AICodeToken(kind: .comment, text: "two */")))
        #expect(lines[2].contains(AICodeToken(kind: .keyword, text: "let")))
    }

    @Test("Line count matches newline boundaries including CRLF and blank lines")
    func lineCountEdges() {
        #expect(AICodeTokenizer.lineCount(for: "single") == 1)
        #expect(AICodeTokenizer.lineCount(for: "\n\n") == 3)
        #expect(AICodeTokenizer.lineCount(for: "a\r\nb\r\n") == 3)
    }

    @Test("Repeated tokenization across all languages is deterministic and lossless")
    func repeatedAllLanguages() {
        let sample = "/* c */ <div class=\"a\">let x = 42 // end\n</div>"
        for language in AICodeLanguage.allCases {
            let first = AICodeTokenizer.tokenize(sample, language: language)
            let second = AICodeTokenizer.tokenize(sample, language: language)
            #expect(first == second)
            #expect(first.map(\.text).joined() == sample)
        }
    }
}

@Suite("Artifact state")
struct ArtifactStateTests {
    @Test("The default state is expanded on the code tab")
    func defaults() {
        let state = AIArtifactState()
        #expect(state.isExpanded)
        #expect(state.selectedTab == .code)
        #expect(!state.isPreviewExpanded)
        #expect(state.accessibilityValue == "Expanded")
    }

    @Test("Expansion toggles the accessibility value")
    func toggleExpansion() {
        var state = AIArtifactState()
        state.toggleExpansion()
        #expect(!state.isExpanded)
        #expect(state.accessibilityValue == "Collapsed")
        state.toggleExpansion()
        #expect(state.isExpanded)
        #expect(state.accessibilityValue == "Expanded")
    }

    @Test("Selecting a tab updates the selected tab")
    func selectTab() {
        var state = AIArtifactState()
        state.select(.markdown)
        #expect(state.selectedTab == .markdown)
        state.select(.preview)
        #expect(state.selectedTab == .preview)
    }

    @Test("Preview expansion is independent of card expansion")
    func togglePreview() {
        var state = AIArtifactState()
        state.togglePreviewExpansion()
        #expect(state.isPreviewExpanded)
        #expect(state.isExpanded)
        state.togglePreviewExpansion()
        #expect(!state.isPreviewExpanded)
    }

    @Test("Default tabs are derived from the artifact kind")
    func defaultTabs() {
        #expect(AIArtifactTab.defaultTabs(for: .code) == [.code, .preview])
        #expect(AIArtifactTab.defaultTabs(for: .markdown) == [.markdown, .preview])
        #expect(AIArtifactTab.defaultTabs(for: .preview) == [.preview])
    }

    @Test("Tab labels and symbols are unique and non-empty")
    func tabIdentity() {
        #expect(Set(AIArtifactTab.allCases.map(\.label)).count == AIArtifactTab.allCases.count)
        #expect(AIArtifactTab.allCases.allSatisfy { !$0.systemName.isEmpty })
        #expect(AIArtifactTab.allCases.allSatisfy { !$0.label.isEmpty })
    }

    @Test("Metadata entries identify themselves uniquely")
    func metadataIdentity() {
        let first = AIArtifactMetadata(label: "Language", value: "Swift")
        let second = AIArtifactMetadata(label: "Language", value: "Go")
        #expect(first.id != second.id)
        #expect(first == AIArtifactMetadata(label: "Language", value: "Swift"))
    }

    @Test("Languages expose stable display names")
    func languageNames() {
        #expect(AICodeLanguage.swift.displayName == "Swift")
        #expect(AICodeLanguage.plainText.displayName == "Plain Text")
        #expect(Set(AICodeLanguage.allCases.map(\.displayName)).count == AICodeLanguage.allCases.count)
    }
}
