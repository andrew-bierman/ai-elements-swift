import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Transcription timestamps, search, active lookup, and export")
struct AITranscriptionTests {
    private var segments: [AITranscriptSegment] {
        [
            AITranscriptSegment(id: "1", speaker: "Alex", startTime: 0, endTime: 12.5, text: "Welcome everyone."),
            AITranscriptSegment(id: "2", speaker: "Sam", startTime: 12.5, endTime: 25, text: "Let's verify Liquid Glass."),
            AITranscriptSegment(id: "3", speaker: "Alex", startTime: 25, endTime: 38, text: "All tests are passing.")
        ]
    }

    @Test("Formats display and WebVTT/SRT cue timestamps accurately")
    func timestampFormatting() {
        #expect(AITranscriptionFormatter.displayTimestamp(0) == "00:00")
        #expect(AITranscriptionFormatter.displayTimestamp(65) == "01:05")
        #expect(AITranscriptionFormatter.displayTimestamp(3_661) == "1:01:01")
        #expect(AITranscriptionFormatter.displayTimestamp(-5) == "00:00")

        #expect(AITranscriptionFormatter.cueTimestamp(12.5, decimalSeparator: ".") == "00:00:12.500")
        #expect(AITranscriptionFormatter.cueTimestamp(3_661.045, decimalSeparator: ",") == "01:01:01,045")
    }

    @Test("Extracts deterministic unique speakers and filters by query and speaker")
    func speakerAndQueryFiltering() {
        #expect(AITranscriptionFormatter.speakers(in: segments) == ["Alex", "Sam"])

        let bySpeaker = AITranscriptionFormatter.filter(segments, speaker: "Alex")
        #expect(bySpeaker.map(\.id) == ["1", "3"])

        let byQuery = AITranscriptionFormatter.filter(segments, query: "liquid glass")
        #expect(byQuery.map(\.id) == ["2"])
    }

    @Test("Resolves active playback segment ID for timestamps")
    func activeSegmentLookup() {
        #expect(AITranscriptionFormatter.activeSegmentID(in: segments, at: nil) == nil)
        #expect(AITranscriptionFormatter.activeSegmentID(in: segments, at: -1) == nil)
        #expect(AITranscriptionFormatter.activeSegmentID(in: segments, at: 5) == "1")
        #expect(AITranscriptionFormatter.activeSegmentID(in: segments, at: 12.5) == "2")
        #expect(AITranscriptionFormatter.activeSegmentID(in: segments, at: 40) == "3")
    }

    @Test("Exports plain text, Markdown, WebVTT, and SRT cleanly")
    func exportFormats() {
        let plain = AITranscriptionFormatter.export(segments, format: .plainText)
        #expect(plain.contains("[00:00] Alex: Welcome everyone."))

        let markdown = AITranscriptionFormatter.export(segments, format: .markdown)
        #expect(markdown.contains("**Sam** (`00:12`): Let's verify Liquid Glass."))

        let vtt = AITranscriptionFormatter.export(segments, format: .webVTT)
        #expect(vtt.hasPrefix("WEBVTT\n"))
        #expect(vtt.contains("00:00:00.000 --> 00:00:12.500"))
        #expect(vtt.contains("<v Alex>Welcome everyone."))

        let srt = AITranscriptionFormatter.export(segments, format: .srt)
        #expect(srt.contains("00:00:12,500 --> 00:00:25,000"))
    }
}

@Suite("Voice catalog filtering and persona states")
struct AIVoicePersonaTests {
    private var voices: [AIVoiceOption] {
        [
            AIVoiceOption(id: "nova", name: "Nova", accent: "US", styleTags: ["Warm", "Clear"], description: "Conversational"),
            AIVoiceOption(id: "cedar", name: "Cedar", accent: "UK", styleTags: ["Calm", "clear"], description: "Editorial")
        ]
    }

    @Test("Extracts deduplicated style tags and filters voices accurately")
    func catalogFiltering() {
        let tags = AIVoiceCatalog.availableTags(in: voices)
        #expect(tags == ["Warm", "Clear", "Calm"])

        let warm = AIVoiceCatalog.filter(voices, tag: "warm")
        #expect(warm.map(\.id) == ["nova"])

        let uk = AIVoiceCatalog.filter(voices, query: "editorial")
        #expect(uk.map(\.id) == ["cedar"])
    }

    @Test("Persona states expose readable labels and animation flags")
    func personaStateFlags() {
        #expect(!AIPersonaState.idle.isAnimated)
        #expect(AIPersonaState.listening.isAnimated)
        #expect(AIPersonaState.thinking.isAnimated)
        #expect(AIPersonaState.speaking.isAnimated)
        #expect(AIPersonaState.allCases.allSatisfy { !$0.label.isEmpty })
    }
}
