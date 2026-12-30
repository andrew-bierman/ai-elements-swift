import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Sandbox output helpers and formatting")
struct AISandboxOutputTests {
    @Test("Statuses expose unique SF Symbols and labels")
    func statusMetadata() {
        let icons = AISandboxStatus.allCases.map(\.iconName)
        #expect(icons.count == Set(icons).count)
        #expect(AISandboxStatus.allCases.allSatisfy { !$0.label.isEmpty })
        #expect(AISandboxStatus.running.isRunning)
        #expect(!AISandboxStatus.idle.isTerminal)
        #expect(AISandboxStatus.succeeded.isTerminal)
        #expect(AISandboxStatus.timedOut.isTerminal)
    }

    @Test("Resolves available tabs and informative default tab by status")
    func tabResolution() {
        let tabs = AISandboxOutputHelper.availableTabs(
            code: "print(1)",
            stdout: "1",
            stderr: nil,
            artifacts: [AISandboxArtifact(name: "chart.png")]
        )
        #expect(tabs == [.code, .stdout, .artifacts])

        let emptyFallback = AISandboxOutputHelper.availableTabs(code: nil, stdout: " ", stderr: nil, artifacts: [])
        #expect(emptyFallback == [.code])

        let failedDefault = AISandboxOutputHelper.defaultTab(
            status: .failed,
            code: "x",
            stdout: "ok",
            stderr: "Traceback",
            artifacts: []
        )
        #expect(failedDefault == .stderr)

        let successDefault = AISandboxOutputHelper.defaultTab(
            status: .succeeded,
            code: "x",
            stdout: "done",
            stderr: nil,
            artifacts: []
        )
        #expect(successDefault == .stdout)
    }

    @Test("Truncates long stdout/stderr output cleanly")
    func truncation() {
        let short = AISandboxOutputHelper.truncate("a\nb", maxLines: 5)
        #expect(!short.isTruncated)
        #expect(short.hiddenLineCount == 0)

        let long = AISandboxOutputHelper.truncate("1\n2\n3\n4\n5", maxLines: 3)
        #expect(long.isTruncated)
        #expect(long.text == "1\n2\n3")
        #expect(long.hiddenLineCount == 2)
        #expect(long.totalLineCount == 5)
    }

    @Test("Formats exit badges, durations, and byte sizes deterministically")
    func badgesAndSizes() {
        #expect(AISandboxOutputHelper.exitBadgeLabel(exitCode: 0, status: .succeeded) == "exit 0")
        #expect(AISandboxOutputHelper.exitBadgeLabel(exitCode: 1, status: .running) == "Running")
        #expect(AISandboxOutputHelper.durationLabel(0.42) == "420ms")
        #expect(AISandboxOutputHelper.durationLabel(3.2) == "3.2s")
        #expect(AISandboxOutputHelper.durationLabel(-1) == nil)
        #expect(AISandboxOutputHelper.formatByteSize(-5) == nil)
        #expect(AISandboxOutputHelper.formatByteSize(512) == "512 B")
        #expect(AISandboxOutputHelper.formatByteSize(2_048) == "2 KB")
        #expect(AISandboxOutputHelper.formatByteSize(1_572_864) == "1.5 MB")
    }
}

@Suite("Nested task list rollup and filtering")
struct AITaskListTests {
    private var tree: [AITaskItem] {
        [
            AITaskItem(
                id: "1",
                title: "Phase 1",
                status: .completed,
                children: [
                    AITaskItem(id: "1.1", title: "Subtask A", status: .completed),
                    AITaskItem(id: "1.2", title: "Subtask B", status: .skipped)
                ]
            ),
            AITaskItem(
                id: "2",
                title: "Phase 2",
                status: .inProgress,
                children: [
                    AITaskItem(id: "2.1", title: "Failing check", status: .failed),
                    AITaskItem(id: "2.2", title: "Queued step", status: .pending)
                ]
            )
        ]
    }

    @Test("Statuses expose unique SF Symbols and labels")
    func taskStatusIcons() {
        let icons = AITaskStatus.allCases.map(\.iconName)
        #expect(icons.count == Set(icons).count)
        #expect(AITaskStatus.allCases.allSatisfy { !$0.label.isEmpty })
    }

    @Test("Flattens nested hierarchy with accurate depths and computes rollup")
    func flattenAndRollup() {
        let rows = AITaskListHelper.flattened(tree)
        #expect(rows.count == 6)
        #expect(rows.map(\.depth) == [0, 1, 1, 0, 1, 1])

        let rollup = AITaskListHelper.rollup(tree)
        #expect(rollup.totalCount == 6)
        #expect(rollup.completedCount == 3)
        #expect(rollup.inProgressCount == 1)
        #expect(rollup.failedCount == 1)
        #expect(rollup.pendingCount == 1)
        #expect(rollup.percentCompleted == 50)
        #expect(rollup.summaryLabel == "3 of 6 completed")

        let empty = AITaskListHelper.rollup([])
        #expect(empty.summaryLabel == "No tasks")
        #expect(empty.fractionCompleted == 0)
    }

    @Test("Filters recursively while keeping parent context for matching subtasks")
    func recursiveFiltering() {
        let failed = AITaskListHelper.filter(tree, by: .failed)
        #expect(failed.count == 1)
        #expect(failed[0].id == "2")
        #expect(failed[0].children.map(\.id) == ["2.1"])

        let done = AITaskListHelper.filter(tree, by: .completed)
        #expect(done.count == 1)
        #expect(done[0].id == "1")
        #expect(done[0].children.count == 2)
    }
}
