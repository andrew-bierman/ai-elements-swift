import Foundation
import Testing
@testable import AIElementsSwift

@Suite("JSON inspector parser, JSONPath, and tree flattener")
struct AIJSONInspectorTests {
    @Test("Distinguishes booleans from numbers and sorts object keys deterministically")
    func parsesTypesAndSortsKeys() throws {
        let json = """
        {"z": 1, "a": true, "b": false, "c": 0, "d": null, "e": "hi", "f": [10, 20]}
        """
        let root = try #require(AIJSONInspectorEngine.parse(json))
        guard case .object(let pairs) = root else {
            Issue.record("Expected root object")
            return
        }
        #expect(pairs.map { $0.key } == ["a", "b", "c", "d", "e", "f", "z"])
        #expect(pairs[0].value == .bool(true))
        #expect(pairs[1].value == .bool(false))
        #expect(pairs[2].value == .number("0"))
        #expect(pairs[3].value == .null)
        #expect(pairs[4].value == .string("hi"))
        #expect(pairs[5].value == .array([.number("10"), .number("20")]))
        #expect(pairs[6].value == .number("1"))
    }

    @Test("Builds valid dot and bracket JSONPath expressions")
    func buildsJSONPaths() {
        #expect(AIJSONInspectorEngine.childPath(parent: "$", key: "usage") == "$.usage")
        #expect(AIJSONInspectorEngine.childPath(parent: "$.usage", key: "input_tokens") == "$.usage.input_tokens")
        #expect(AIJSONInspectorEngine.childPath(parent: "$", key: "first name") == "$[\"first name\"]")
        #expect(AIJSONInspectorEngine.childPath(parent: "$", key: "0leading") == "$[\"0leading\"]")
        #expect(AIJSONInspectorEngine.childPath(parent: "$.tools", index: 2) == "$.tools[2]")
    }

    @Test("Flattens trees respecting expansion state, search auto-expansion, and statistics")
    func flattenAndStatistics() throws {
        let json = """
        {"meta": {"version": 2, "tags": ["swift", "glass"]}, "ok": true}
        """
        let root = try #require(AIJSONInspectorEngine.parse(json))
        let stats = AIJSONInspectorEngine.statistics(of: root)
        #expect(stats.totalNodes == 7)
        #expect(stats.maxDepth == 3)
        #expect(stats.containerCount == 3)
        #expect(stats.leafCount == 4)

        let collapsed = AIJSONInspectorEngine.flatten(root, expandedPaths: [])
        #expect(collapsed.count == 1)
        #expect(collapsed[0].path == "$")
        #expect(!collapsed[0].isExpanded)

        let rootOnly = AIJSONInspectorEngine.flatten(root, expandedPaths: ["$"])
        #expect(rootOnly.map { $0.path } == ["$", "$.meta", "$.ok"])

        let searched = AIJSONInspectorEngine.flatten(root, expandedPaths: [], query: "glass")
        #expect(searched.map { $0.path } == ["$", "$.meta", "$.meta.tags", "$.meta.tags[1]"])
        #expect(searched.first?.isExpanded == true)
    }

    @Test("Rejects empty and malformed JSON cleanly")
    func rejectsInvalidJSON() {
        #expect(AIJSONInspectorEngine.parse("") == nil)
        #expect(AIJSONInspectorEngine.parse("   ") == nil)
        #expect(AIJSONInspectorEngine.parse("{not valid") == nil)
    }
}
