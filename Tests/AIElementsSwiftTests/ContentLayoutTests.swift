import CoreGraphics
import SwiftUI
import Testing
@testable import AIElementsSwift

#if os(macOS)
/// Measures real views at a narrow width: content must wrap or scroll inside it, never push past it.
@MainActor
@Suite("Content fits the width it is given")
struct ContentLayoutTests {
    private let longWord = String(repeating: "Initialization", count: 12)

    /// The measured width, less the half point that rounding up to whole pixels can add.
    private func width(of view: some View, offered: CGFloat) -> CGFloat {
        NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: offered, height: 4_000)).width - 0.5
    }

    @Test("Suggestions wrap long text")
    func suggestions() {
        let view = AISuggestions(
            suggestions: [AISuggestion(title: "Compare the three release plans and tell me which one carries the least risk")],
            layout: .wrapping, onSelect: { _ in })
        #expect(width(of: view, offered: 240) <= 240)
    }

    @Test("Tools, tables, code and terminal output stay inside")
    func groups() {
        #expect(width(of: AITool(title: longWord, state: .completed, output: longWord, initiallyExpanded: true), offered: 300) <= 300)
        #expect(width(of: AIResponse("| A | B |\n| --- | --- |\n| \(longWord) | \(longWord) |"), offered: 300) <= 300)
        #expect(width(of: AICodeBlock(longWord + longWord), offered: 300) <= 300)
        #expect(width(of: AITerminalOutput(longWord + longWord, command: longWord, exitCode: 0), offered: 300) <= 300)
    }

    @Test("A table cell wraps at the column limit instead of being clipped")
    func tableCell() {
        let text = Text("Mirroring a Core Data store with CloudKit, including schema initialization")
        let size = NSHostingController(rootView: AIMaximumWidthLayout(width: 120) { text })
            .sizeThatFits(in: CGSize(width: 1_000, height: 1_000))
        let line = NSHostingController(rootView: Text("M")).sizeThatFits(in: CGSize(width: 1_000, height: 1_000))
        #expect(size.width <= 120)
        #expect(size.height > line.height * 2)
    }

    @Test("An approval card at a narrow width keeps long values inside")
    func toolInput() {
        let input = "{\"channel\": \"\(longWord)\", \"text\": \"\(longWord)\"}"
        #expect(width(of: AIToolInput(input), offered: 300) <= 300)
    }
}
#endif

@Suite("Tool input rows")
struct ToolInputTests {
    @Test("A flat object becomes labelled rows with every value whole")
    func flatObject() {
        let long = String(repeating: "word ", count: 400) + "end"
        let fields = AIToolInput.fields(in: "{\"text\": \"\(long)\", \"channel_id\": 7, \"notifyAll\": true, \"note\": \"\", \"cc\": null}")
        #expect(fields?.map(\.label) == ["Text", "Channel id", "Notify all", "Note", "Cc"])
        #expect(fields?.map(\.value) == [long, "7", "true", "\"\"", "null"])
    }

    @Test("Nested, plain and ambiguous input stays raw", arguments: [
        "{\"to\": [\"a\"]}", "{\"a\": {\"b\": 1}}", "[1]", "hello", "", "{}", "{\"a_b\": 1, \"a-b\": 2}"
    ])
    func raw(text: String) {
        #expect(AIToolInput.fields(in: text) == nil)
    }

    @Test("Values read as they were written, and text never passes for another type")
    func exactValues() {
        let input = #"{"a": 1.0, "b": 1e2, "c": 123456789012345678901234567890, "d": "7", "e": "null", "f": "line\nline", "g": "👩‍💻 ❤️"}"#
        #expect(AIToolInput.fields(in: input)?.map(\.value)
            == ["1.0", "1e2", "123456789012345678901234567890", "\"7\"", "\"null\"", "line\nline", "👩‍💻 ❤️"])
    }

    @Test("Input that rows could misrepresent stays raw", arguments: [
        #"{"path": "a", "path": "b"}"#, #"{"path": "a", "p\u0061th": "b"}"#, #"{"path": "a", "Path": "b"}"#,
        #"{"path": "a "}"#, #"{"path": "   "}"#, #"{"path": "a\u200bb"}"#, #"{"path": "a\u202eb"}"#,
        #"{"path": "a\u00a0b"}"#, #"{"p\u0430th": "a"}"#, #"{"a": "x", "b": {"c": 1}}"#
    ])
    func misleading(text: String) {
        #expect(AIToolInput.fields(in: text) == nil)
    }

    @Test("Hidden characters are shown as codes")
    func hiddenCharacters() {
        #expect(AIToolInput.revealingHiddenCharacters(in: "a\u{200B}b\u{202E}c") == "a\\u{200B}b\\u{202E}c")
        #expect(AIToolInput.revealingHiddenCharacters(in: "plain text\n👩‍💻") == "plain text\n👩‍💻")
    }
}

@Suite("Approving an edited input")
struct ConfirmationInputTests {
    @Test("An edit is reported only when it changes the proposal")
    func edit() {
        #expect(AIConfirmation.edit("b", of: "a") == "b")
        #expect(AIConfirmation.edit("a", of: "a") == nil)
        #expect(AIConfirmation.edit("", of: nil) == nil)
    }

    @Test("A sensitive value is masked in the input too")
    func masking() {
        let token = AIConfirmationParameter(name: "token", value: "abc", isSensitive: true)
        #expect(AIConfirmation.masking([token], in: "{\"token\": \"abc\"}") == "{\"token\": \"••••••\"}")
    }
}

@Suite("Rows at accessibility text sizes")
struct WrappingRowTests {
    private func shape(_ widths: [CGFloat]) -> [[Int]] {
        AIWrappingRowLayout.lines(widths: widths, available: 300, spacing: 8).map { $0.map(\.index) }
    }

    @Test("Parts that fit share a line")
    func fits() { #expect(shape([20, 100, 100]) == [[0, 1, 2]]) }

    @Test("Long text stays beside its icon, and what follows moves below")
    func iconAndTitle() { #expect(shape([30, 500, 120, 20]) == [[0, 1], [2, 3]]) }

    @Test("Long text after other text starts its own line")
    func titleAndDetails() { #expect(shape([200, 250]) == [[0], [1]]) }

    @Test("No part is wider than the row")
    func widths() {
        for line in AIWrappingRowLayout.lines(widths: [30, 500, 900, 40], available: 300, spacing: 8) {
            for part in line { #expect(part.x + part.width <= 300) }
        }
    }
}
