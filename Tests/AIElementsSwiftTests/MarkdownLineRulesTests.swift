import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Markdown thematic breaks")
struct MarkdownThematicBreakTests {
    @Test("Accepts three or more matching symbols with optional spaces", arguments: [
        "---", "***", "___", "- - -", "-----", "* * *", "  ---  "
    ])
    func acceptsBreaks(line: String) {
        #expect(AIMarkdownLineRules.isThematicBreak(line))
    }

    @Test("Rejects short, mixed, and text-bearing lines", arguments: [
        "--", "--- text", "-*-", "|---|---|", "--- | ---", "", "   ", "===", "–––"
    ])
    func rejectsOtherLines(line: String) {
        #expect(!AIMarkdownLineRules.isThematicBreak(line))
    }

    @Test("Recognizes spaced breaks that the parser reports as bullets", arguments: ["- - -", "* * *", "- - - -"])
    func spacedBreaksFromParser(line: String) throws {
        let blocks = AIStreamingMarkdown.parse(line, isStreaming: false)
        let block = try #require(blocks.first)
        guard case .listItem(let marker, _, let text) = block.kind else {
            Issue.record("Expected a list item, got \(block.kind)")
            return
        }
        #expect(AIMarkdownLineRules.isThematicBreak(marker: marker, text: text))
    }

    @Test("Keeps real list items, including bold bullets that are still streaming", arguments: [
        ("•", "**"), ("•", "-"), ("•", "- *"), ("•", "- item"), ("•", ""), ("1.", "- -"), ("- [ ]", "- -")
    ])
    func keepsListItems(marker: String, text: String) {
        #expect(!AIMarkdownLineRules.isThematicBreak(marker: marker, text: text))
    }
}

@Suite("Markdown task markers")
struct MarkdownTaskMarkerTests {
    @Test("Reads checked and unchecked markers for every bullet symbol")
    func taskMarkers() {
        #expect(AIMarkdownLineRules.taskState(forMarker: "- [x]") == .checked)
        #expect(AIMarkdownLineRules.taskState(forMarker: "* [X]") == .checked)
        #expect(AIMarkdownLineRules.taskState(forMarker: "+ [ ]") == .unchecked)
    }

    @Test("Ordinary bullets and numbers have no task state", arguments: ["•", "1.", "-", "2)", ""])
    func ordinaryMarkers(marker: String) {
        #expect(AIMarkdownLineRules.taskState(forMarker: marker) == nil)
    }

    @Test("Each state has its own symbol and VoiceOver label")
    func presentation() {
        #expect(AIMarkdownTaskState.checked.symbolName == "checkmark.square.fill")
        #expect(AIMarkdownTaskState.unchecked.symbolName == "square")
        #expect(AIMarkdownTaskState.checked.accessibilityLabel == "Completed")
        #expect(AIMarkdownTaskState.unchecked.accessibilityLabel == "Not completed")
    }
}

@Suite("Markdown parser to line rules")
struct MarkdownParserLineRulesTests {
    @Test("A parsed task item and divider reach the rules intact")
    func taskAndDivider() throws {
        let blocks = AIStreamingMarkdown.parse("- [x] Done\n---", isStreaming: false)
        try #require(blocks.count == 2)

        guard case .listItem(let marker, _, let text) = blocks[0].kind else {
            Issue.record("Expected a list item, got \(blocks[0].kind)")
            return
        }
        #expect(AIMarkdownLineRules.taskState(forMarker: marker) == .checked)
        #expect(text == "Done")

        guard case .paragraph(let raw) = blocks[1].kind else {
            Issue.record("Expected a paragraph, got \(blocks[1].kind)")
            return
        }
        #expect(AIMarkdownLineRules.isThematicBreak(raw))
    }
}

@MainActor
@Suite("Streaming block row equality")
struct StreamingBlockRowEqualityTests {
    private func row(
        _ text: String = "Hello",
        isFinalized: Bool = true,
        isTrailingActive: Bool = false,
        isActive: Bool = true,
        cursorStyle: AIStreamingCursorStyle = .bar,
        showsCodeBlocks: Bool = true,
        inlineContent: ((String) -> AttributedString)? = nil
    ) -> AIStreamingBlockRow {
        AIStreamingBlockRow(
            block: AIStreamingBlock(id: 0, kind: .paragraph(text), isFinalized: isFinalized),
            isTrailingActive: isTrailingActive,
            isActive: isActive,
            cursorStyle: cursorStyle,
            showsCodeBlocks: showsCodeBlocks,
            inlineContent: inlineContent
        )
    }

    @Test("Rows with the same inputs compare equal, so unchanged blocks can be skipped")
    func unchangedRowsAreEqual() {
        let isEqual = row() == row()
        #expect(isEqual)
    }

    @Test("A change to any rendered input makes rows unequal")
    func changedRowsDiffer() {
        let base = row()
        let sameAfterTextChange = base == row("Hello, world")
        let sameAfterFinalizedChange = base == row(isFinalized: false)
        let sameAfterCursorMove = base == row(isTrailingActive: true)
        let sameAfterStreamEnd = base == row(isActive: false)
        let sameAfterCursorStyleChange = base == row(cursorStyle: .dot)
        let sameAfterCodeBlockToggle = base == row(showsCodeBlocks: false)
        #expect(!sameAfterTextChange)
        #expect(!sameAfterFinalizedChange)
        #expect(!sameAfterCursorMove)
        #expect(!sameAfterStreamEnd)
        #expect(!sameAfterCursorStyleChange)
        #expect(!sameAfterCodeBlockToggle)
    }

    @Test("Rows that render through a host closure never compare equal")
    func hostInlineContentDisablesSkip() {
        let render: (String) -> AttributedString = { AttributedString($0) }
        let bothCustom = row(inlineContent: render) == row(inlineContent: render)
        let customThenBuiltIn = row(inlineContent: render) == row()
        let builtInThenCustom = row() == row(inlineContent: render)
        #expect(!bothCustom)
        #expect(!customThenBuiltIn)
        #expect(!builtInThenCustom)
    }
}
