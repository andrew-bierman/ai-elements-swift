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
    private func lines(_ parts: [AIWrappingRowLayout.Part]) -> [[AIWrappingRowLayout.Placement]] {
        AIWrappingRowLayout.lines(parts, available: 300, spacing: 8)
    }

    private func shape(_ parts: [AIWrappingRowLayout.Part]) -> [[Int]] { lines(parts).map { $0.map(\.index) } }

    @Test("Parts that fit share a line")
    func fits() { #expect(shape([.content(20), .content(100), .content(100)]) == [[0, 1, 2]]) }

    @Test("Long text stays beside its icon, and what follows moves below")
    func iconAndTitle() {
        let placed = lines([.content(30), .content(500), .spacer, .content(120), .content(20)])
        #expect(placed.map { $0.map(\.index) } == [[0, 1, 2], [3, 4]])
        #expect(placed[1][0].x == 0)
    }

    @Test("A spacer pushes what follows it to the end of the line, and adds no line of its own")
    func spacers() {
        #expect(lines([.content(30), .spacer, .content(40)])[0].last == .init(index: 2, x: 260, width: 40))
        #expect(shape([.content(200), .content(250), .spacer]) == [[0], [1, 2]])
    }

    @Test("A part that grows takes the room left")
    func growing() {
        #expect(lines([.content(30), .content(50, grows: true), .content(40)])[0].map(\.x) == [0, 38, 260])
    }

    @Test("A second button is not squeezed beside the first")
    func buttons() { #expect(shape([.content(30), .content(60), .content(250)]) == [[0, 1], [2]]) }

    @Test("A row fits in the width it asked for")
    func rounding() {
        for first in stride(from: CGFloat(10), to: 90, by: 1.0 / 3) {
            for second in stride(from: CGFloat(100), to: 130, by: 1.0 / 3) {
                let parts: [AIWrappingRowLayout.Part] = [.content(first), .content(40), .content(second)]
                let asked = AIWrappingRowLayout.lines(parts, available: .infinity, spacing: 8)[0].last!
                #expect(AIWrappingRowLayout.lines(parts, available: asked.x + asked.width, spacing: 8).count == 1)
            }
        }
    }

    @Test("No part is wider than the row")
    func widths() {
        for parts: [AIWrappingRowLayout.Part] in [
            [.content(30), .content(500), .content(900), .content(40)],
            [.content(30), .content(500), .spacer, .content(120), .spacer],
            [.content(30), .content(500, grows: true), .spacer],
        ] {
            for available: CGFloat in [300, 20, 0] {
                for part in AIWrappingRowLayout.lines(parts, available: available, spacing: 8).joined() {
                    #expect(part.width >= 0 && part.x + part.width <= available)
                }
            }
        }
    }
}

@Suite("Secrets in an input waiting for approval")
struct InputMaskingTests {
    private func masked(_ input: String, name: String = "token", value: String) -> String? {
        AIConfirmation.masking([AIConfirmationParameter(name: name, value: value, isSensitive: true)], in: input)
    }

    @Test("A secret with escapes is hidden")
    func escaped() {
        #expect(masked(#"{"token": "a\"b\/c"}"#, value: #"a"b/c"#) == #"{"token": "••••••"}"#)
        #expect(masked(#"{"header": "Bearer s\u0065cret"}"#, value: "secret") == #"{"header": "Bearer ••••••"}"#)
    }

    @Test("A short secret hides its own field, not every digit")
    func short() { #expect(masked(#"{"token": "1", "page": 10}"#, value: "1") == #"{"token": "••••••", "page": 10}"#) }

    @Test("A named field is hidden whole, also when its value has changed or is nested")
    func named() {
        #expect(masked(#"{"token": {"a": "x", "b": [1]}, "to": "me"}"#, value: "old")
            == #"{"token": {"••••••": "••••••", "••••••": ["••••••"]}, "to": "me"}"#)
    }

    @Test("Only the field itself is hidden, not one of the same name deeper down")
    func nestedName() {
        #expect(masked(#"{"id": "s", "item": {"id": "row 7"}, "count": 1}"#, name: "id", value: "1")
            == #"{"id": "••••••", "item": {"id": "row 7"}, "count": 1}"#)
    }

    @Test("A short secret is hidden in its field at any depth")
    func nestedShort() {
        #expect(masked(#"{"auth": {"pin": "123", "n": "123"}}"#, name: "pin", value: "123")
            == #"{"auth": {"pin": "••••••", "n": "123"}}"#)
    }

    @Test("A secret used as a name is hidden")
    func secretKey() { #expect(masked(#"{"sk-live-1": true}"#, value: "sk-live-1") == #"{"••••••": true}"#) }

    @Test("A mark that joins the opening quote neither crashes nor reveals the field",
          arguments: ["\u{301}", "\u{200D}", "\u{FE0F}"])
    func joinedQuote(mark: String) {
        let braces = "{\"a\": \"\(mark)}}\"}"
        #expect(masked(braces, value: "secret").map { Array($0.utf8) } == Array(braces.utf8))
        #expect(masked("{\"token\": \"\(mark)abc, def\"}", value: "old") == #"{"token": "••••••"}"#)
    }

    @Test("Input that cannot be read safely is not shown", arguments: [
        "{\"token\": \"sec", "\u{FEFF}{\"token\":\"changed\"}", "{\"token\": \"changed\"} {",
    ])
    func unreadable(input: String) {
        let shown = masked(input, value: "old")
        #expect(shown == nil || !shown!.contains("sec") && !shown!.contains("changed"))
    }

    @Test("In plain text the secret itself is hidden")
    func plainText() {
        #expect(masked("curl -H secret https://a.b", value: "secret") == "curl -H •••••• https://a.b")
        #expect(masked("page 1", value: "1") == nil)
    }

    @Test("The longer of two overlapping secrets goes first")
    func overlapping() {
        let parameters = ["abcd", "abcdefgh"].map { AIConfirmationParameter(name: $0, value: $0, isSensitive: true) }
        #expect(AIConfirmation.masking(parameters, in: "use abcdefgh") == "use ••••••")
    }

    @Test("Ordinary line endings and joined scripts are not flagged")
    func ordinaryText() {
        #expect(AIToolInput.revealingHiddenCharacters(in: "a\r\nb") == "a\r\nb")
        #expect(AIToolInput.revealingHiddenCharacters(in: "می\u{200C}خواهم") == "می\u{200C}خواهم")
        #expect(AIToolInput.revealingHiddenCharacters(in: "a\u{200C}b") == "a\\u{200C}b")
    }

    @Test("An edit that only changes how a character is encoded still counts")
    func normalization() { #expect(AIConfirmation.edit("e\u{301}", of: "\u{E9}") != nil) }
}
