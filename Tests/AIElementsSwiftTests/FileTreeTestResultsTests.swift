import Foundation
import Testing
@testable import AIElementsSwift

@Suite("AIFileTree helpers and icon mapping")
struct AIFileTreeTests {
    @Test("Maps file extensions and directories to SF Symbols")
    func iconMapping() {
        #expect(AIFileIcon.systemName(for: "Sources", isDirectory: true, isExpanded: false) == "folder")
        #expect(AIFileIcon.systemName(for: "Sources", isDirectory: true, isExpanded: true) == "folder.fill")
        #expect(AIFileIcon.systemName(for: "AIFileTree.swift", isDirectory: false) == "swift")
        #expect(AIFileIcon.systemName(for: "package.json", isDirectory: false) == "curlybraces")
        #expect(AIFileIcon.systemName(for: "README.md", isDirectory: false) == "doc.text")
        #expect(AIFileIcon.systemName(for: "logo.png", isDirectory: false) == "photo")
        #expect(AIFileIcon.systemName(for: ".gitignore", isDirectory: false) == "lock.doc")
        #expect(AIFileIcon.systemName(for: "unknown.xyz", isDirectory: false) == "doc")
    }

    @Test("Extracts file extensions while ignoring leading dotfiles")
    func extensions() {
        #expect(AIFileIcon.fileExtension(for: "Main.SWIFT") == "swift")
        #expect(AIFileIcon.fileExtension(for: "archive.tar.gz") == "gz")
        #expect(AIFileIcon.fileExtension(for: ".gitignore") == "")
        #expect(AIFileIcon.fileExtension(for: "Makefile") == "")
    }

    @Test("Builds a sorted hierarchy from flat POSIX paths")
    func buildTree() {
        let tree = AIFileTreeHelper.buildTree(from: [
            "README.md",
            "Sources/App/Model.swift",
            "Sources/App/App.swift",
            "Tests/AppTests.swift",
            "Package.swift"
        ])

        #expect(tree.map(\.name) == ["Sources", "Tests", "Package.swift", "README.md"])
        #expect(tree[0].isDirectory)
        #expect(tree[0].children.map(\.name) == ["App"])
        #expect(tree[0].children[0].children.map(\.name) == ["App.swift", "Model.swift"])
        #expect(tree[0].children[0].children[0].path == "Sources/App/App.swift")
    }

    @Test("Filters tree by query while preserving matching ancestor directories")
    func filterTree() {
        let tree = AIFileTreeHelper.buildTree(from: [
            "Sources/AIFileTree.swift",
            "Sources/AITestResults.swift",
            "Tests/FileTreeTests.swift",
            "README.md"
        ])

        let unfiltered = AIFileTreeHelper.filter(tree, query: "   ")
        #expect(unfiltered == tree)

        let filtered = AIFileTreeHelper.filter(tree, query: "testresults")
        #expect(filtered.count == 1)
        #expect(filtered[0].name == "Sources")
        #expect(filtered[0].children.map(\.name) == ["AITestResults.swift"])

        let dirMatch = AIFileTreeHelper.filter(tree, query: "Tests")
        #expect(dirMatch.map(\.name) == ["Tests"])
        #expect(dirMatch[0].children.map(\.name) == ["FileTreeTests.swift"])
    }

    @Test("Flattens tree respecting expanded IDs and forceExpandAll")
    func flattenTree() {
        let tree = AIFileTreeHelper.buildTree(from: [
            "Sources/App.swift",
            "Tests/AppTests.swift"
        ])

        let collapsed = AIFileTreeHelper.flatten(tree, expandedIDs: [])
        #expect(collapsed.map(\.node.name) == ["Sources", "Tests"])
        #expect(collapsed.allSatisfy { !$0.isExpanded && $0.depth == 0 })

        let oneExpanded = AIFileTreeHelper.flatten(tree, expandedIDs: ["Sources"])
        #expect(oneExpanded.map(\.node.name) == ["Sources", "App.swift", "Tests"])
        #expect(oneExpanded[1].depth == 1)

        let allExpanded = AIFileTreeHelper.flatten(tree, expandedIDs: [], forceExpandAll: true)
        #expect(allExpanded.map(\.node.name) == ["Sources", "App.swift", "Tests", "AppTests.swift"])
    }

    @Test("Counts files and directories recursively")
    func countNodes() {
        let tree = AIFileTreeHelper.buildTree(from: [
            "Sources/Core/A.swift",
            "Sources/Core/B.swift",
            "README.md"
        ])
        let counts = AIFileTreeHelper.countNodes(tree)
        #expect(counts.files == 3)
        #expect(counts.directories == 2)
        #expect(AIFileTreeHelper.allDirectoryIDs(in: tree) == ["Sources", "Sources/Core"])
    }
}

@Suite("AITestResults summary, filtering, and formatting")
struct AITestResultsTests {
    private var sampleSuites: [AITestSuiteResult] {
        [
            AITestSuiteResult(
                name: "ParserTests",
                cases: [
                    AITestCaseResult(name: "parses tokens", status: .passed, duration: 0.12),
                    AITestCaseResult(
                        name: "handles invalid UTF-8",
                        status: .failed,
                        duration: 0.28,
                        failureMessage: "Expected nil",
                        fileLocation: "ParserTests.swift:24"
                    )
                ]
            ),
            AITestSuiteResult(
                name: "ThemeTests",
                cases: [
                    AITestCaseResult(name: "resolves colors", status: .passed, duration: 0.10),
                    AITestCaseResult(name: "skips legacy check", status: .skipped, duration: 0.0)
                ]
            )
        ]
    }

    @Test("Summarizes empty, all-passed, running, and mixed suites")
    func summarize() {
        let empty = AITestResultsHelper.summarize([])
        #expect(empty.total == 0)
        #expect(empty.headline == "No tests")
        #expect(empty.passRate == 0)

        let allPassed = AITestResultsHelper.summarize(cases: [
            AITestCaseResult(name: "a", status: .passed, duration: 0.25),
            AITestCaseResult(name: "b", status: .passed, duration: 0.75)
        ])
        #expect(allPassed.overallStatus == .passed)
        #expect(allPassed.headline == "All 2 passed")
        #expect(allPassed.passRate == 1.0)
        #expect(allPassed.totalDuration == 1.0)

        let mixed = AITestResultsHelper.summarize(sampleSuites)
        #expect(mixed.total == 4)
        #expect(mixed.passed == 2)
        #expect(mixed.failed == 1)
        #expect(mixed.skipped == 1)
        #expect(mixed.overallStatus == .failed)
        #expect(mixed.headline == "2/4 passed")
        #expect(mixed.passRate == 0.5)
        #expect(abs((mixed.totalDuration ?? 0) - 0.5) < 0.0001)

        let running = AITestResultsHelper.summarize(cases: [
            AITestCaseResult(name: "a", status: .passed),
            AITestCaseResult(name: "b", status: .running)
        ])
        #expect(running.overallStatus == .running)
        #expect(running.headline == "Running 2 tests")
    }

    @Test("Filters suites by status and query")
    func filterSuites() {
        let failedOnly = AITestResultsHelper.filter(sampleSuites, by: .failed)
        #expect(failedOnly.count == 1)
        #expect(failedOnly[0].name == "ParserTests")
        #expect(failedOnly[0].cases.map(\.name) == ["handles invalid UTF-8"])

        let queried = AITestResultsHelper.filter(sampleSuites, by: .all, query: "Expected nil")
        #expect(queried.count == 1)
        #expect(queried[0].cases.count == 1)

        let suiteMatch = AITestResultsHelper.filter(sampleSuites, by: .passed, query: "Theme")
        #expect(suiteMatch.count == 1)
        #expect(suiteMatch[0].cases.map(\.name) == ["resolves colors"])

        let allWithWhitespace = AITestResultsHelper.filter(sampleSuites, by: .all, query: "   ")
        #expect(allWithWhitespace == sampleSuites)

        let withEmptySuite = sampleSuites + [AITestSuiteResult(name: "EmptySuite", cases: [])]
        let filteredEmpty = AITestResultsHelper.filter(withEmptySuite, by: .all, query: "")
        #expect(filteredEmpty == sampleSuites)
    }

    @Test("Formats valid durations and rejects invalid values")
    func durationFormatting() {
        #expect(AITestResultsHelper.formatDuration(nil) == nil)
        #expect(AITestResultsHelper.formatDuration(-0.1) == nil)
        #expect(AITestResultsHelper.formatDuration(.nan) == nil)
        #expect(AITestResultsHelper.formatDuration(.infinity) == nil)
        #expect(AITestResultsHelper.formatDuration(0.042) == "42ms")
        #expect(AITestResultsHelper.formatDuration(1.5) == "1.50s")
        #expect(AITestResultsHelper.formatDuration(125.0) == "2m 5s")
    }

    @Test("Builds readable VoiceOver summary")
    func accessibilitySummary() {
        let summary = AITestResultsHelper.summarize(sampleSuites)
        let text = AITestResultsHelper.accessibilitySummary(for: summary)
        #expect(text == "Test results: 2 passed, 1 failed, 1 skipped, Duration 500ms")
    }
}
