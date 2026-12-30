import Foundation
import Testing
@testable import AIElementsSwift

@Suite("ANSI parser")
struct AIANSIParserTests {
    @Test("Plain text is one unstyled segment")
    func plain() {
        let lines = AIANSIParser.parseLines("hello")
        #expect(lines == [[AIANSISegment(text: "hello")]])
    }

    @Test("SGR colors and reset split segments")
    func colors() {
        let lines = AIANSIParser.parseLines("\u{1B}[31mred\u{1B}[0m plain")
        #expect(lines.count == 1)
        #expect(lines[0][0] == AIANSISegment(text: "red", style: AIANSIStyle(foreground: .red)))
        #expect(lines[0][1] == AIANSISegment(text: " plain"))
    }

    @Test("Bright colors, bold and underline")
    func attributes() {
        let lines = AIANSIParser.parseLines("\u{1B}[1;4;92mgo\u{1B}[22;24m!")
        #expect(lines[0][0].style == AIANSIStyle(foreground: .brightGreen, isBold: true, isUnderlined: true))
        #expect(lines[0][1].style == AIANSIStyle(foreground: .brightGreen))
    }

    @Test("Style carries across lines")
    func carries() {
        let lines = AIANSIParser.parseLines("\u{1B}[33mone\ntwo")
        #expect(lines[1][0].style.foreground == .yellow)
    }

    @Test("Extended colors are consumed, not misread")
    func extended() {
        let lines = AIANSIParser.parseLines("\u{1B}[38;5;196mx\u{1B}[38;2;1;2;3my")
        #expect(lines[0].map(\.text) == ["x", "y"])
        #expect(lines[0][0].style.foreground == nil)
    }

    @Test("Cursor and OSC sequences are dropped")
    func dropsOthers() {
        #expect(AIANSIParser.strip("a\u{1B}[2Kb\u{1B}]0;title\u{07}c\u{1B}[1Ad") == "abcd")
    }

    @Test("Carriage returns keep the last write; CRLF is a newline")
    func carriageReturn() {
        #expect(AIANSIParser.strip("10%\r50%\r100%") == "100%")
        #expect(AIANSIParser.strip("a\r\nb") == "a\nb")
    }

    @Test("A truncated escape sequence does not crash")
    func truncated() {
        #expect(AIANSIParser.strip("ok\u{1B}") == "ok")
        #expect(AIANSIParser.strip("ok\u{1B}[3") == "ok")
    }

    @Test("SGR color set before a carriage return persists into the overwritten tail")
    func stylePersistsAcrossCarriageReturn() {
        let lines = AIANSIParser.parseLines("\u{1B}[32m50%\r100%")
        #expect(lines.count == 1)
        #expect(lines[0] == [AIANSISegment(text: "100%", style: AIANSIStyle(foreground: .green))])
    }

    @Test("plainText(from:) matches strip() and handles plain multi-line fast paths")
    func plainTextFromParsedLines() {
        let sample = "plain line 1\n\u{1B}[31merr\u{1B}[0m line 2\nplain line 3\n"
        let parsed = AIANSIParser.parseLines(sample)
        #expect(AIANSIParser.plainText(from: parsed) == AIANSIParser.strip(sample))
        #expect(AIANSIParser.plainText(from: parsed) == "plain line 1\nerr line 2\nplain line 3\n")

        let fastPath = AIANSIParser.parseLines("alpha\nbeta\ngamma")
        #expect(fastPath.count == 3)
        #expect(AIANSIParser.plainText(from: fastPath) == "alpha\nbeta\ngamma")
    }
}

@Suite("Terminal output helpers")
struct AITerminalOutputTests {
    @Test("Exit status labels")
    func status() {
        #expect(AITerminalExitStatus(exitCode: 0) == .succeeded)
        #expect(AITerminalExitStatus(exitCode: 2) == .failed(2))
        #expect(AITerminalExitStatus(exitCode: nil) == .running)
        #expect(AITerminalExitStatus(exitCode: 0, isRunning: true) == .running)
        #expect(AITerminalExitStatus.failed(127).label == "Exit 127")
        #expect(AITerminalExitStatus.succeeded.accessibilityLabel == "Command succeeded")
    }

    @Test("Collapse math shows the tail and counts hidden lines")
    func collapse() {
        #expect(AITerminalCollapse.visibleLineCount(total: 30, limit: 12, isExpanded: false) == 12)
        #expect(AITerminalCollapse.visibleLineCount(total: 30, limit: 12, isExpanded: true) == 30)
        #expect(AITerminalCollapse.visibleLineCount(total: 5, limit: 12, isExpanded: false) == 5)
        #expect(AITerminalCollapse.hiddenLineCount(total: 30, limit: 12, isExpanded: false) == 18)
        #expect(AITerminalCollapse.hiddenLineCount(total: 30, limit: 12, isExpanded: true) == 0)
    }

    @Test("A trailing newline is not an extra line")
    func lineCount() {
        #expect(AITerminalCollapse.lineCount(of: AIANSIParser.parseLines("a\nb\n")) == 2)
        #expect(AITerminalCollapse.lineCount(of: AIANSIParser.parseLines("a\nb")) == 2)
        #expect(AITerminalCollapse.lineCount(of: AIANSIParser.parseLines("")) == 0)
    }
}

@Suite("Web preview helpers")
struct AIWebPreviewTests {
    @Test("Viewport widths clamp to the available space")
    func widths() {
        #expect(AIWebPreviewViewport.desktop.resolvedWidth(available: 900) == 900)
        #expect(AIWebPreviewViewport.tablet.resolvedWidth(available: 900) == 768)
        #expect(AIWebPreviewViewport.mobile.resolvedWidth(available: 300) == 300)
        #expect(AIWebPreviewViewport.allCases.count == 3)
    }

    @Test("Address display strips scheme, www and trailing slash")
    func display() {
        #expect(AIWebPreviewAddress.displayString(for: URL(string: "https://www.example.com/")) == "example.com")
        #expect(AIWebPreviewAddress.displayString(for: URL(string: "http://localhost:3000/app?x=1")) == "localhost:3000/app?x=1")
        #expect(AIWebPreviewAddress.displayString(for: nil) == "No page")
    }

    @Test("Only http(s) URLs are secure/openable as appropriate")
    func schemes() {
        #expect(AIWebPreviewAddress.isSecure(URL(string: "https://a.com")))
        #expect(!AIWebPreviewAddress.isSecure(URL(string: "http://a.com")))
        #expect(AIWebPreviewAddress.canOpen(URL(string: "http://a.com")))
        #expect(!AIWebPreviewAddress.canOpen(URL(string: "file:///etc/passwd")))
        #expect(!AIWebPreviewAddress.canOpen(nil))
    }
}
