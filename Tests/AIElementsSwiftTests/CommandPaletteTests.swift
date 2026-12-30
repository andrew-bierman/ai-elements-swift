import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Command trigger detection and replacement")
struct AICommandTriggerParserTests {
    @Test("Detects slash and mention triggers at start or after whitespace")
    func detectsValidTriggers() {
        let slashStart = AICommandTriggerParser.detectTrigger(in: "/sum")
        #expect(slashStart?.kind == .slash)
        #expect(slashStart?.query == "sum")
        #expect(slashStart?.characterRange == 0..<4)
        #expect(slashStart?.rawToken == "/sum")

        let mentionMid = AICommandTriggerParser.detectTrigger(in: "Compare @launch", cursorOffset: 15)
        #expect(mentionMid?.kind == .mention)
        #expect(mentionMid?.query == "launch")
        #expect(mentionMid?.characterRange == 8..<15)

        let barePrefix = AICommandTriggerParser.detectTrigger(in: "Ask @")
        #expect(barePrefix?.kind == .mention)
        #expect(barePrefix?.query == "")
        #expect(barePrefix?.characterRange == 4..<5)

        let afterNewline = AICommandTriggerParser.detectTrigger(in: "Line one\n/rev")
        #expect(afterNewline?.kind == .slash)
        #expect(afterNewline?.query == "rev")
        #expect(afterNewline?.characterRange == 9..<13)
    }

    @Test("Ignores URLs, email addresses, double slashes, and closed tokens")
    func ignoresFalseTriggers() {
        #expect(AICommandTriggerParser.detectTrigger(in: "") == nil)
        #expect(AICommandTriggerParser.detectTrigger(in: "https://example.com/docs") == nil)
        #expect(AICommandTriggerParser.detectTrigger(in: "email alex@example.com") == nil)
        #expect(AICommandTriggerParser.detectTrigger(in: "// comment") == nil)
        #expect(AICommandTriggerParser.detectTrigger(in: "/sum ") == nil)
        #expect(AICommandTriggerParser.detectTrigger(in: "@launch ", enabledKinds: [.mention]) == nil)
        #expect(AICommandTriggerParser.detectTrigger(in: "/sum", enabledKinds: [.mention]) == nil)
    }

    @Test("Detects trigger at an interior cursor offset")
    func interiorCursorOffset() {
        let text = "Check @plan before Friday"
        let match = AICommandTriggerParser.detectTrigger(in: text, cursorOffset: 11)
        #expect(match?.kind == .mention)
        #expect(match?.query == "plan")
        #expect(match?.characterRange == 6..<11)
    }

    @Test("Replaces exact trigger range and computes resulting cursor offset")
    func appliesReplacement() {
        let text = "Please /sum this thread"
        guard let match = AICommandTriggerParser.detectTrigger(in: text, cursorOffset: 11) else {
            Issue.record("Expected slash match at cursor 11")
            return
        }
        let item = AICommandItem(kind: .slash, trigger: "summarize", title: "Summarize")
        let replacement = AICommandTriggerParser.apply(item, to: text, replacing: match)
        #expect(replacement.text == "Please /summarize  this thread")
        #expect(replacement.cursorOffset == 18)
    }
}

@Suite("Command palette fuzzy ranking and selection")
struct AICommandPaletteRankingTests {
    private var items: [AICommandItem] {
        [
            AICommandItem(kind: .slash, trigger: "summarize", title: "Summarize thread", subtitle: "Condense messages", category: "Writing"),
            AICommandItem(kind: .slash, trigger: "search", title: "Search workspace", subtitle: "Find symbols", category: "Tools"),
            AICommandItem(kind: .slash, trigger: "share", title: "Share summary", subtitle: "Export link", category: "Sharing", isDisabled: true),
            AICommandItem(kind: .mention, trigger: "roadmap", title: "Q4 Roadmap", subtitle: "Product notes", category: "Docs")
        ]
    }

    @Test("Ranks exact and prefix matches above substring and subsequence matches")
    func fuzzyRankingOrder() {
        let exact = AICommandTriggerParser.fuzzyScore(query: "search", candidate: "search")
        let prefix = AICommandTriggerParser.fuzzyScore(query: "sea", candidate: "search")
        let wordBoundary = AICommandTriggerParser.fuzzyScore(query: "work", candidate: "Search workspace")
        let subseq = AICommandTriggerParser.fuzzyScore(query: "smz", candidate: "summarize")
        let miss = AICommandTriggerParser.fuzzyScore(query: "xyz", candidate: "summarize")

        #expect(exact != nil && prefix != nil && wordBoundary != nil && subseq != nil)
        #expect(miss == nil)
        #expect((exact ?? 0) > (prefix ?? 0))
        #expect((prefix ?? 0) > (wordBoundary ?? 0))
        #expect((wordBoundary ?? 0) > (subseq ?? 0))
    }

    @Test("Filters by trigger kind, fuzzy query, and disabled toggle")
    func filtersByKindAndQuery() {
        guard let slashMatch = AICommandTriggerParser.detectTrigger(in: "/sum") else {
            Issue.record("Expected slash match")
            return
        }
        let all = AICommandTriggerParser.filter(items, match: slashMatch)
        #expect(all.first?.item.trigger == "summarize")
        #expect(all.allSatisfy { $0.item.kind == .slash })

        let enabledOnly = AICommandTriggerParser.filter(items, match: slashMatch, includeDisabled: false)
        #expect(!enabledOnly.contains { $0.item.isDisabled })

        guard let mentionMatch = AICommandTriggerParser.detectTrigger(in: "@road") else {
            Issue.record("Expected mention match")
            return
        }
        let mentions = AICommandTriggerParser.filter(items, match: mentionMatch)
        #expect(mentions.map { $0.item.trigger } == ["roadmap"])
    }

    @Test("Keyboard selection state wraps cleanly and clamps to bounds")
    func keyboardSelectionWrapAndClamp() {
        var state = AICommandSelectionState()
        #expect(state.selectedIndex == 0)

        state.moveUp(count: 3)
        #expect(state.selectedIndex == 2)

        state.moveDown(count: 3)
        #expect(state.selectedIndex == 0)

        state.moveDown(count: 3)
        #expect(state.selectedIndex == 1)

        state.clamp(count: 1)
        #expect(state.selectedIndex == 0)

        state.clamp(count: 0)
        #expect(state.selectedIndex == 0)
        #expect(state.selectedItem(in: [String]()) == nil)
    }

    @Test("Trigger kinds expose distinct prefixes, labels, and icons")
    func triggerKindMetadata() {
        #expect(AICommandTriggerKind.slash.prefix == "/")
        #expect(AICommandTriggerKind.mention.prefix == "@")
        #expect(AICommandTriggerKind.slash.iconName != AICommandTriggerKind.mention.iconName)
        #expect(AICommandTriggerKind.allCases.allSatisfy { !$0.label.isEmpty })
    }

    @Test("Detect trigger handles negative, clamped, and Unicode cursor offsets cleanly")
    func cursorBoundaryEdges() {
        #expect(AICommandTriggerParser.detectTrigger(in: "/sum", cursorOffset: 0) == nil)
        #expect(AICommandTriggerParser.detectTrigger(in: "/sum", cursorOffset: -3) == nil)
        let clamped = AICommandTriggerParser.detectTrigger(in: "Hi /sum", cursorOffset: 99)
        #expect(clamped?.query == "sum")
        #expect(clamped?.characterRange == 3..<7)

        let emoji = AICommandTriggerParser.detectTrigger(in: "🚀 @plan")
        #expect(emoji?.kind == .mention)
        #expect(emoji?.query == "plan")
        #expect(emoji?.characterRange == 2..<7)
    }

    @MainActor
    @Test("Command palette precomputes scored items and builds body cleanly")
    func commandPaletteViewConstruction() throws {
        let match = try #require(AICommandTriggerParser.detectTrigger(in: "/sum"))
        let view = AICommandPalette(match: match, items: items, onSelect: { _ in }, onDismiss: {})
        _ = view.body
    }
}
