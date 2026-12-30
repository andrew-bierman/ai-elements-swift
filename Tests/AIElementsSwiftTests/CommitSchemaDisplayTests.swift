import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Git commit formatting and file statistics")
struct AICommitTests {
    @Test("Commit file statuses have distinct icons, badges, and labels")
    func fileStatusMetadata() {
        let icons = AICommitFileStatus.allCases.map(\.iconName)
        #expect(icons.count == Set(icons).count)
        let badges = AICommitFileStatus.allCases.map(\.badge)
        #expect(badges.count == Set(badges).count)
        #expect(AICommitFileStatus.allCases.allSatisfy { !$0.label.isEmpty })
    }

    @Test("Shortens SHAs and computes aggregate additions, deletions, and fractions")
    func shaAndStats() {
        #expect(AICommitFormatter.shortSHA("  bc6e14bad8ae1f65  ") == "bc6e14b")
        #expect(AICommitFormatter.shortSHA("") == "")

        let files = [
            AICommitFileChange(path: "A.swift", status: .added, additions: 30, deletions: 0),
            AICommitFileChange(path: "B.swift", status: .modified, additions: 10, deletions: 10),
            AICommitFileChange(path: "C.swift", status: .deleted, additions: -5, deletions: 0)
        ]
        let stats = AICommitFormatter.stats(for: files)
        #expect(stats.fileCount == 3)
        #expect(stats.totalAdditions == 40)
        #expect(stats.totalDeletions == 10)
        #expect(stats.additionFraction == 0.8)
        #expect(stats.summaryLabel == "3 files · +40 -10")
    }

    @Test("Formats deterministic relative commit dates")
    func relativeDates() {
        let now = Date(timeIntervalSince1970: 1_750_000_000)
        #expect(AICommitFormatter.relativeDate(now.addingTimeInterval(-10), relativeTo: now) == "Just now")
        #expect(AICommitFormatter.relativeDate(now.addingTimeInterval(-600), relativeTo: now) == "10m ago")
        #expect(AICommitFormatter.relativeDate(now.addingTimeInterval(-7_200), relativeTo: now) == "2h ago")
        #expect(AICommitFormatter.relativeDate(now.addingTimeInterval(-172_800), relativeTo: now) == "2d ago")
    }
}

@Suite("JSON Schema parser and summary inspector")
struct AISchemaDisplayTests {
    @Test("Parses nested JSON Schema objects with required-first deterministic ordering")
    func parsesNestedSchema() throws {
        let json = """
        {
          "type": "object",
          "required": ["query"],
          "properties": {
            "limit": { "type": "integer", "default": 20 },
            "query": { "type": "string", "description": "Search text" },
            "mode": { "type": "string", "enum": ["fast", "deep"] },
            "filters": {
              "type": "object",
              "required": ["includeArchived"],
              "properties": {
                "includeArchived": { "type": "boolean", "default": false }
              }
            }
          }
        }
        """
        let parsed = try #require(AISchemaParser.parse(json: json))
        #expect(parsed.map(\.name) == ["query", "filters", "limit", "mode"])
        #expect(parsed[0].isRequired)
        #expect(parsed[0].type == .string)
        #expect(parsed[2].defaultValue == "20")
        #expect(parsed[3].enumValues == ["fast", "deep"])
        #expect(parsed[1].children.count == 1)
        #expect(parsed[1].children[0].name == "includeArchived")
        #expect(parsed[1].children[0].defaultValue == "false")

        let summary = AISchemaParser.summarize(parsed)
        #expect(summary.totalFields == 5)
        #expect(summary.requiredCount == 2)
        #expect(summary.optionalCount == 3)
        #expect(summary.maxDepth == 1)
        #expect(summary.headline == "5 fields · 2 required")

        let requiredRows = AISchemaParser.flattened(parsed, requiredOnly: true)
        #expect(requiredRows.map { $0.property.name } == ["query", "filters", "includeArchived"])
    }

    @Test("Returns nil for invalid JSON schema input")
    func rejectsInvalidJSON() {
        #expect(AISchemaParser.parse(json: "not json") == nil)
        #expect(AISchemaParser.summarize([]).headline == "No fields")
    }
}
