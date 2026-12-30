import Foundation
import Testing
@testable import AIElementsSwift

@Suite("AIToolCallStep timing")
struct AIToolCallStepTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 1_000)

    @Test("Pending and unstarted steps have no duration")
    func pending() {
        #expect(AIToolCallStep(id: "a", title: "A", state: .pending).duration(at: t0) == nil)
        #expect(AIToolCallStep(id: "a", title: "A", state: .running).duration(at: t0) == nil)
    }

    @Test("Running steps measure against now")
    func running() {
        let step = AIToolCallStep(id: "a", title: "A", state: .running, startedAt: t0)
        #expect(step.duration(at: t0.addingTimeInterval(5)) == 5)
    }

    @Test("Finished steps freeze at their end and never go negative")
    func finished() {
        let done = AIToolCallStep(id: "a", title: "A", state: .completed, startedAt: t0, finishedAt: t0.addingTimeInterval(3))
        #expect(done.duration(at: t0.addingTimeInterval(99)) == 3)
        let skewed = AIToolCallStep(id: "a", title: "A", state: .failed, startedAt: t0, finishedAt: t0.addingTimeInterval(-2))
        #expect(skewed.duration(at: t0) == 0)
    }

    @Test("Details exist only when input, output or error is non-empty")
    func details() {
        #expect(AIToolCallStep(id: "a", title: "A", state: .completed).hasDetails == false)
        #expect(AIToolCallStep(id: "a", title: "A", state: .completed, input: "").hasDetails == false)
        #expect(AIToolCallStep(id: "a", title: "A", state: .completed, output: "ok").hasDetails == true)
    }
}

@Suite("AIToolCallTimelineFormat copy")
struct AIToolCallTimelineFormatTests {
    @Test("Duration formatting")
    func duration() {
        #expect(AIToolCallTimelineFormat.duration(nil) == nil)
        #expect(AIToolCallTimelineFormat.duration(-1) == nil)
        #expect(AIToolCallTimelineFormat.duration(.nan) == nil)
        #expect(AIToolCallTimelineFormat.duration(0.45) == "0.4s")
        #expect(AIToolCallTimelineFormat.duration(12.9) == "12s")
        #expect(AIToolCallTimelineFormat.duration(65) == "1m 5s")
    }

    @Test("Summary counts completed and failed steps")
    func summary() {
        let steps = [
            AIToolCallStep(id: "1", title: "a", state: .completed),
            AIToolCallStep(id: "2", title: "b", state: .failed),
            AIToolCallStep(id: "3", title: "c", state: .running)
        ]
        #expect(AIToolCallTimelineFormat.summary(steps) == "1 of 3 steps complete · 1 failed")
        #expect(AIToolCallTimelineFormat.summary([AIToolCallStep(id: "1", title: "a", state: .completed)]) == "1 step complete")
    }

    @Test("Total duration spans first start to last finish, live while running")
    func total() {
        let t0 = Date(timeIntervalSinceReferenceDate: 0)
        let steps = [
            AIToolCallStep(id: "1", title: "a", state: .completed, startedAt: t0, finishedAt: t0.addingTimeInterval(2)),
            AIToolCallStep(id: "2", title: "b", state: .completed, startedAt: t0.addingTimeInterval(2), finishedAt: t0.addingTimeInterval(7))
        ]
        #expect(AIToolCallTimelineFormat.totalDuration(steps, at: t0.addingTimeInterval(100)) == 7)
        let live = steps + [AIToolCallStep(id: "3", title: "c", state: .running, startedAt: t0.addingTimeInterval(7))]
        #expect(AIToolCallTimelineFormat.totalDuration(live, at: t0.addingTimeInterval(10)) == 10)
        #expect(AIToolCallTimelineFormat.totalDuration([], at: t0) == nil)

        #expect(!AIToolCallTimelineFormat.requiresLiveTimer(steps))
        #expect(AIToolCallTimelineFormat.requiresLiveTimer(live))
        #expect(!AIToolCallTimelineFormat.requiresLiveTimer([]))
    }
}

@Suite("AIStreamingIndicator helpers")
struct AIStreamingIndicatorTests {
    @Test("Clock formatting")
    func clock() {
        #expect(AIStreamingElapsed.clock(7) == "0:07")
        #expect(AIStreamingElapsed.clock(65) == "1:05")
        #expect(AIStreamingElapsed.clock(3723) == "1:02:03")
        #expect(AIStreamingElapsed.clock(.nan) == "0:00")
        #expect(AIStreamingElapsed.clock(-3) == "0:00")
    }

    @Test("Spoken duration pluralises")
    func spoken() {
        #expect(AIStreamingElapsed.spoken(1) == "1 second")
        #expect(AIStreamingElapsed.spoken(65) == "1 minute 5 seconds")
        #expect(AIStreamingElapsed.spoken(120) == "2 minutes 0 seconds")
    }

    @Test("Elapsed freezes at finish and clamps clock skew")
    func elapsed() {
        let t0 = Date(timeIntervalSinceReferenceDate: 0)
        #expect(AIStreamingElapsed.seconds(startedAt: t0, finishedAt: nil, now: t0.addingTimeInterval(4)) == 4)
        #expect(AIStreamingElapsed.seconds(startedAt: t0, finishedAt: t0.addingTimeInterval(2), now: t0.addingTimeInterval(50)) == 2)
        #expect(AIStreamingElapsed.seconds(startedAt: t0, finishedAt: nil, now: t0.addingTimeInterval(-5)) == 0)
    }

    @Test("Only the completed phase is inactive")
    func phases() {
        #expect(AIStreamingPhase.allCases.filter { !$0.isActive } == [.completed])
        #expect(AIStreamingPhase.thinking.label == "Thinking")
        #expect(AIStreamingElapsed.requiresLiveTimer(phase: .thinking, finishedAt: nil))
        #expect(!AIStreamingElapsed.requiresLiveTimer(phase: .thinking, finishedAt: Date()))
        #expect(!AIStreamingElapsed.requiresLiveTimer(phase: .completed, finishedAt: nil))
    }
}
