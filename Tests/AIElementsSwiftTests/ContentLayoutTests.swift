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
        let long = String(repeating: "word ", count: 400)
        let fields = AIToolInput.fields(in: "{\"text\": \"\(long)\", \"channel_id\": 7, \"notifyAll\": true, \"note\": \"\", \"cc\": null}")
        #expect(fields?.map(\.label) == ["Cc", "Channel id", "Note", "Notify all", "Text"])
        #expect(fields?.map(\.value) == [nil, "7", nil, "Yes", long])
    }

    @Test("Nested, plain and ambiguous input stays raw", arguments: [
        "{\"to\": [\"a\"]}", "{\"a\": {\"b\": 1}}", "[1]", "hello", "", "{}", "{\"a_b\": 1, \"a-b\": 2}"
    ])
    func raw(text: String) {
        #expect(AIToolInput.fields(in: text) == nil)
    }
}
