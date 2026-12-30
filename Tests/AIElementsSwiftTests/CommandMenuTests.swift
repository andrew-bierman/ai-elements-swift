import Foundation
import Testing
@testable import AIElementsSwift

private func makeItem(
    _ id: String,
    _ title: String,
    category: String = "general",
    keywords: [String] = [],
    detail: String? = nil,
    insertionText: String? = nil
) -> AICommandMenuItem {
    AICommandMenuItem(
        id: id,
        title: title,
        detail: detail,
        categoryID: category,
        keywords: keywords,
        insertionText: insertionText
    )
}

@Suite("Command menu fuzzy matcher")
struct AICommandMenuMatcherTests {

    @Test("An empty query keeps every item in the original order")
    func emptyQueryKeepsOrder() {
        let items = [makeItem("b", "Beta"), makeItem("a", "Alpha")]
        let results = AICommandMenuMatcher.filter(items: items, query: "   ")
        #expect(results.map(\.item.id) == ["b", "a"])
        #expect(results.allSatisfy { $0.score == 0 })
    }

    @Test("Queries match as a case-insensitive subsequence")
    func subsequenceMatching() {
        let result = AICommandMenuMatcher.match(query: "smr", item: makeItem("a", "Summarize"))
        #expect(result != nil)
        #expect(result?.field == .title)
        #expect(result?.matchedIndices == [0, 2, 5])
    }

    @Test("A query that is not a subsequence does not match")
    func noSubsequenceNoMatch() {
        #expect(AICommandMenuMatcher.match(query: "zzz", item: makeItem("a", "Summarize")) == nil)
        #expect(AICommandMenuMatcher.match(query: "smrzz", item: makeItem("a", "Summarize")) == nil)
    }

    @Test("Exact matches outrank prefix matches, which outrank loose matches")
    func ranking() {
        let exact = AICommandMenuMatcher.match(query: "plan", item: makeItem("a", "plan"))
        let prefix = AICommandMenuMatcher.match(query: "plan", item: makeItem("b", "planning mode"))
        let loose = AICommandMenuMatcher.match(query: "plan", item: makeItem("c", "replan and plan"))
        let exactScore = try! #require(exact).score
        let prefixScore = try! #require(prefix).score
        let looseScore = try! #require(loose).score
        #expect(exactScore > prefixScore)
        #expect(prefixScore > looseScore)
    }

    @Test("Results are ordered by score, then title, then identifier")
    func deterministicOrdering() {
        let items = [
            makeItem("z", "Zoey", category: "writing"),
            makeItem("a", "Alpha", category: "writing"),
            makeItem("m", "alphabet", category: "writing")
        ]
        let results = AICommandMenuMatcher.filter(items: items, query: "al")
        #expect(results.count == 2)
        #expect(results.map(\.item.id) == ["a", "m"])
        #expect(results[0].score > results[1].score)
    }

    @Test("Keyword hits match but rank below title hits")
    func keywordHitsRankLower() {
        let byTitle = try! #require(AICommandMenuMatcher.match(query: "summ", item: makeItem("a", "Summarize")))
        let byKeyword = try! #require(AICommandMenuMatcher.match(query: "summ", item: makeItem("b", "Rewrite", keywords: ["summarize"])))
        #expect(byKeyword.field == .keyword)
        #expect(byTitle.score > byKeyword.score)
        #expect(byKeyword.matchedIndices.isEmpty)
    }

    @Test("Detail text is the last resort for matching")
    func detailHits() {
        let result = try! #require(AICommandMenuMatcher.match(query: "translate", item: makeItem("a", "Rewrite", detail: "Translate to another language")))
        #expect(result.field == .detail)
    }

    @Test("Sections follow the category order and collect unknown categories last")
    func sectionGrouping() {
        let categories = [
            AICommandMenuCategory(id: "writing", title: "Writing"),
            AICommandMenuCategory(id: "analysis", title: "Analysis")
        ]
        let items = [
            makeItem("a", "Summarize", category: "writing"),
            makeItem("b", "Analyze", category: "analysis"),
            makeItem("c", "Mystery", category: "unknown")
        ]
        let matches = AICommandMenuMatcher.filter(items: items, query: "")
        let sections = AICommandMenuMatcher.sections(matches: matches, categories: categories)
        #expect(sections.map(\.category.id) == ["writing", "analysis", "other"])
        #expect(sections[0].matches.map(\.item.id) == ["a"])
        #expect(sections[2].category.title == "Other")
    }

    @Test("Items without a declared category land in the trailing section")
    func orphanSections() {
        let matches = AICommandMenuMatcher.filter(items: [makeItem("a", "Alpha")], query: "")
        let sections = AICommandMenuMatcher.sections(matches: matches, categories: [])
        #expect(sections.map(\.category.id) == ["other"])
        #expect(sections.first?.matches.map(\.item.id) == ["a"])
    }

    @Test("Insertion text falls back to the trigger plus the title")
    func insertionText() {
        let plain = makeItem("a", "Summarize")
        #expect(plain.insertionText(for: .slash) == "/Summarize")
        #expect(plain.insertionText(for: .mention) == "@Summarize")
        let custom = makeItem("b", "Summarize", insertionText: "/summarize --thread")
        #expect(custom.insertionText(for: .slash) == "/summarize --thread")
    }

    @Test("ASCII word boundaries and Unicode fallback produce exact match offsets")
    func asciiAndUnicodeMatching() throws {
        let boundary = try #require(AICommandMenuMatcher.score(candidate: "auto-deploy", query: "dep"))
        let midWord = try #require(AICommandMenuMatcher.score(candidate: "autodeploy", query: "dep"))
        #expect(boundary.indices == [5, 6, 7])
        #expect(boundary.score > midWord.score)

        let unicode = try #require(AICommandMenuMatcher.score(candidate: "Café résumé", query: "fé"))
        #expect(unicode.indices == [2, 3])
    }

    @MainActor
    @Test("Command menu view renders with coalesced highlight runs")
    func commandMenuViewConstruction() {
        let view = AICommandMenu(
            kind: .slash,
            categories: [AICommandMenuCategory(id: "writing", title: "Writing")],
            items: [makeItem("a", "Summarize thread", category: "writing", detail: "Condense")],
            query: "sum",
            onSelect: { _ in }
        )
        _ = view.body
    }
}

@Suite("Command menu selection state")
struct AICommandMenuSelectionTests {

    @Test("The initial index is clamped to the available items")
    func initialIndexClamped() {
        #expect(AICommandMenuSelection(itemIDs: ["a", "b"]).highlightedID == "a")
        #expect(AICommandMenuSelection(itemIDs: ["a", "b"], highlightedIndex: 9).highlightedIndex == 1)
        #expect(AICommandMenuSelection(itemIDs: ["a", "b"], highlightedIndex: -3).highlightedIndex == 0)
    }

    @Test("An empty list has no highlight and ignores movement")
    func emptyList() {
        var selection = AICommandMenuSelection(itemIDs: [])
        selection.moveDown()
        selection.moveUp()
        #expect(selection.highlightedID == nil)
        #expect(selection.highlightedIndex == 0)
    }

    @Test("Movement wraps around in both directions")
    func wrapAround() {
        var selection = AICommandMenuSelection(itemIDs: ["a", "b", "c"])
        selection.moveDown()
        selection.moveDown()
        #expect(selection.highlightedID == "c")
        selection.moveDown()
        #expect(selection.highlightedID == "a")
        selection.moveUp()
        #expect(selection.highlightedID == "c")
    }

    @Test("Highlighting an unknown identifier is ignored")
    func highlightUnknown() {
        var selection = AICommandMenuSelection(itemIDs: ["a", "b"])
        selection.highlight("zzz")
        #expect(selection.highlightedID == "a")
        selection.highlight("b")
        #expect(selection.highlightedID == "b")
    }

    @Test("Syncing keeps the highlight when the item is still visible")
    func syncKeepsHighlight() {
        var selection = AICommandMenuSelection(itemIDs: ["a", "b", "c"])
        selection.moveDown()
        selection.sync(itemIDs: ["a", "b", "c", "d"])
        #expect(selection.highlightedID == "b")
    }

    @Test("Syncing resets the highlight when the list shrinks")
    func syncResetsToFirst() {
        var selection = AICommandMenuSelection(itemIDs: ["a", "b", "c"])
        selection.moveDown()
        selection.moveDown()
        #expect(selection.highlightedID == "c")
        selection.sync(itemIDs: ["a", "b"])
        #expect(selection.highlightedID == "a")
    }

    @Test("Syncing resets the highlight when the item disappears")
    func syncResets() {
        var selection = AICommandMenuSelection(itemIDs: ["a", "b"])
        selection.moveDown()
        selection.sync(itemIDs: ["x", "y"])
        #expect(selection.highlightedID == "x")
        selection.sync(itemIDs: [])
        #expect(selection.highlightedID == nil)
    }
}
