import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Streaming phase and cursor state")
struct AIStreamingPhaseTests {
    @Test("Every phase has a non-empty label and expected activity flags")
    func phaseProperties() {
        #expect(AIStreamingPhase.idle.label == "Ready")
        #expect(AIStreamingPhase.streaming.label == "Streaming")
        #expect(AIStreamingPhase.paused.label == "Paused")
        #expect(AIStreamingPhase.completed.label == "Completed")
        #expect(AIStreamingPhase.failed.label == "Failed")

        #expect(AIStreamingPhase.streaming.isActive)
        #expect(AIStreamingPhase.streaming.showsCursor)
        #expect(!AIStreamingPhase.paused.isActive)
        #expect(!AIStreamingPhase.completed.showsCursor)

        #expect(AIStreamingPhase.completed.isTerminal)
        #expect(AIStreamingPhase.failed.isTerminal)
        #expect(!AIStreamingPhase.idle.isTerminal)
        #expect(!AIStreamingPhase.streaming.isTerminal)
        #expect(!AIStreamingPhase.paused.isTerminal)
    }

    @Test("Cursor styles expose expected inline glyphs")
    func cursorGlyphs() {
        #expect(!AIStreamingCursorStyle.bar.inlineGlyph.isEmpty)
        #expect(!AIStreamingCursorStyle.block.inlineGlyph.isEmpty)
        #expect(!AIStreamingCursorStyle.dot.inlineGlyph.isEmpty)
        #expect(AIStreamingCursorStyle.none.inlineGlyph.isEmpty)
    }
}

@Suite("Streaming metrics formatting")
struct AIStreamingMetricsTests {
    @Test("Formats valid token counts, throughput, and elapsed durations")
    func validFormatting() {
        let small = AIStreamingMetrics(tokenCount: 1, tokensPerSecond: 42.5, elapsedSeconds: 0.45)
        #expect(small.formattedTokenCount == "1 token")
        #expect(small.formattedRate == "42.5 tok/s")
        #expect(small.formattedElapsed == "450ms")
        #expect(small.summaryText == "1 token · 42.5 tok/s · 450ms")

        let large = AIStreamingMetrics(tokenCount: 1_240, tokensPerSecond: 80.0, elapsedSeconds: 15.5)
        #expect(large.formattedTokenCount == "1.2K tokens")
        #expect(large.formattedRate == "80 tok/s")
        #expect(large.formattedElapsed == "15.5s")

        let minutes = AIStreamingMetrics(tokenCount: 2_000, tokensPerSecond: nil, elapsedSeconds: 125.0)
        #expect(minutes.formattedTokenCount == "2K tokens")
        #expect(minutes.formattedElapsed == "2m 5s")
        #expect(minutes.summaryText == "2K tokens · 2m 5s")
    }

    @Test("Invalid, negative, or non-finite values are ignored")
    func rejectsInvalidValues() {
        let invalid = AIStreamingMetrics(tokenCount: -5, tokensPerSecond: .nan, elapsedSeconds: -1)
        #expect(invalid.formattedTokenCount == nil)
        #expect(invalid.formattedRate == nil)
        #expect(invalid.formattedElapsed == nil)
        #expect(invalid.summaryText == nil)

        let zeroRate = AIStreamingMetrics(tokenCount: nil, tokensPerSecond: 0, elapsedSeconds: .infinity)
        #expect(zeroRate.formattedRate == nil)
        #expect(zeroRate.formattedElapsed == nil)
    }
}

@Suite("Streaming Markdown stabilizer and block parser")
struct AIStreamingMarkdownTests {
    @Test("Resolves common fence language aliases")
    func languageResolution() {
        #expect(AIStreamingMarkdown.resolveLanguage("swift") == .swift)
        #expect(AIStreamingMarkdown.resolveLanguage("SWIFT title=\"App.swift\"") == .swift)
        #expect(AIStreamingMarkdown.resolveLanguage("tsx") == .typescript)
        #expect(AIStreamingMarkdown.resolveLanguage("javascript") == .typescript)
        #expect(AIStreamingMarkdown.resolveLanguage("py") == .python)
        #expect(AIStreamingMarkdown.resolveLanguage("jsonc") == .json)
        #expect(AIStreamingMarkdown.resolveLanguage("zsh") == .bash)
        #expect(AIStreamingMarkdown.resolveLanguage("golang") == .go)
        #expect(AIStreamingMarkdown.resolveLanguage("unknown") == .plainText)
        #expect(AIStreamingMarkdown.resolveLanguage(nil) == .plainText)
    }

    @Test("Stabilizes partial inline emphasis, code spans, and truncated links")
    func inlineStabilization() {
        #expect(AIStreamingMarkdown.stabilizeInline("") == "")
        #expect(AIStreamingMarkdown.stabilizeInline("Hello **wor") == "Hello **wor**")
        #expect(AIStreamingMarkdown.stabilizeInline("Hello **") == "Hello ")
        #expect(AIStreamingMarkdown.stabilizeInline("Use `swift tes") == "Use `swift tes`")
        #expect(AIStreamingMarkdown.stabilizeInline("Use `") == "Use ")
        #expect(AIStreamingMarkdown.stabilizeInline("Strike ~~old") == "Strike ~~old~~")
        #expect(AIStreamingMarkdown.stabilizeInline("Bold **and *nested") == "Bold **and *nested***")
        #expect(AIStreamingMarkdown.stabilizeInline("See [release notes](https://example.c") == "See release notes")
    }

    @Test("Preserves valid citations, arithmetic stars, and balanced syntax")
    func preservesValidInlineSyntax() {
        #expect(AIStreamingMarkdown.stabilizeInline("Confirmed in source [1] and [2].") == "Confirmed in source [1] and [2].")
        #expect(AIStreamingMarkdown.stabilizeInline("Compute 2 * 3 = 6") == "Compute 2 * 3 = 6")
        #expect(AIStreamingMarkdown.stabilizeInline("Code `a * b` stays intact") == "Code `a * b` stays intact")
        #expect(AIStreamingMarkdown.stabilizeInline("Read [docs](https://example.com) now") == "Read [docs](https://example.com) now")
        #expect(AIStreamingMarkdown.stabilizeInline("**done** and *italic*") == "**done** and *italic*")
    }

    @Test("Tracks finalized blocks vs active streaming tail including unclosed fences")
    func streamingBlockParsing() {
        let streaming = """
        # Plan

        - First step
        > Important note

        ```swift
        let answer = 42
        """
        let blocks = AIStreamingMarkdown.parse(streaming, isStreaming: true)
        #expect(blocks.count == 6)
        #expect(blocks[0] == AIStreamingBlock(id: 0, kind: .heading(level: 1, text: "Plan"), isFinalized: true))
        #expect(blocks[1] == AIStreamingBlock(id: 1, kind: .blank, isFinalized: true))
        #expect(blocks[2] == AIStreamingBlock(id: 2, kind: .listItem(marker: "•", indent: 0, text: "First step"), isFinalized: true))
        #expect(blocks[3] == AIStreamingBlock(id: 3, kind: .quote("Important note"), isFinalized: true))
        #expect(blocks[4] == AIStreamingBlock(id: 4, kind: .blank, isFinalized: true))
        #expect(blocks[5] == AIStreamingBlock(
            id: 5,
            kind: .code(language: .swift, infoString: "swift", code: "let answer = 42", isClosed: false),
            isFinalized: false
        ))

        let completed = AIStreamingMarkdown.parse(streaming, isStreaming: false)
        #expect(completed.allSatisfy(\.isFinalized))
        if case .code(_, _, _, let isClosed) = completed[5].kind {
            #expect(isClosed)
        } else {
            Issue.record("Expected final block to be a code block")
        }
    }

    @Test("Parses GFM tables cleanly while streaming")
    func streamingTables() {
        let md = "| Key | Value |\n| --- | --- |\n| Speed | Fast |"
        let blocks = AIStreamingMarkdown.parse(md, isStreaming: false)
        #expect(blocks == [
            AIStreamingBlock(id: 0, kind: .table([["Key", "Value"], ["Speed", "Fast"]]), isFinalized: true)
        ])
    }
}

@Suite("Message metadata, actions, feedback, and scroll button")
struct AIMessageActionsTests {
    @Test("Feedback toggles cleanly between active and none")
    func feedbackToggle() {
        #expect(AIMessageFeedback.none.toggling(.positive) == .positive)
        #expect(AIMessageFeedback.positive.toggling(.positive) == .none)
        #expect(AIMessageFeedback.positive.toggling(.negative) == .negative)
        #expect(AIMessageFeedback.negative.toggling(.negative) == .none)
    }

    @Test("Metadata detects empty vs populated fields")
    func metadataEmptiness() {
        #expect(AIMessageMetadata().isEmpty)
        #expect(AIMessageMetadata(author: "   ", modelName: "").isEmpty)
        #expect(!AIMessageMetadata(author: "Assistant").isEmpty)
        #expect(!AIMessageMetadata(modelName: "Gemini Neon").isEmpty)
        #expect(!AIMessageMetadata(isEdited: true).isEmpty)
    }

    @Test("Relative timestamps format deterministically")
    func relativeTimestamps() {
        let now = Date(timeIntervalSince1970: 1_750_000_000)
        #expect(AIMessageMetadata.formattedTimestamp(now.addingTimeInterval(-15), relativeTo: now) == "Just now")
        #expect(AIMessageMetadata.formattedTimestamp(now.addingTimeInterval(-300), relativeTo: now) == "5m ago")
        #expect(AIMessageMetadata.formattedTimestamp(now.addingTimeInterval(-7_200), relativeTo: now) == "2h ago")
        let older = AIMessageMetadata.formattedTimestamp(now.addingTimeInterval(-172_800), relativeTo: now)
        #expect(!older.isEmpty && older != "Just now")
    }

    @Test("Message surface styles carry distinct HIG corner radii")
    func surfaceStyleRadii() {
        #expect(AIMessageSurfaceStyle.standard.cornerRadius == 14)
        #expect(AIMessageSurfaceStyle.glass.cornerRadius == 16)
        #expect(AIMessageSurfaceStyle.compact.cornerRadius == 12)
    }

    @Test("Conversation scroll button formats badges and accessibility labels")
    func scrollButtonFormatting() {
        #expect(AIConversationScrollState.badgeText(for: 0) == nil)
        #expect(AIConversationScrollState.badgeText(for: -3) == nil)
        #expect(AIConversationScrollState.badgeText(for: 4) == "4")
        #expect(AIConversationScrollState.badgeText(for: 99) == "99")
        #expect(AIConversationScrollState.badgeText(for: 140) == "99+")

        #expect(AIConversationScrollState.accessibilityLabel(unreadCount: 0) == "Scroll to latest message")
        #expect(AIConversationScrollState.accessibilityLabel(unreadCount: 1) == "Scroll to latest message, 1 new message")
        #expect(AIConversationScrollState.accessibilityLabel(unreadCount: 5) == "Scroll to latest message, 5 new messages")
    }

    @Test("Custom message actions default their identifier to the title")
    func actionDefaults() {
        let action = AIMessageAction(title: "Bookmark", icon: .bookmark)
        #expect(action.id == "Bookmark")
        #expect(!action.isProminent)
        #expect(!action.isDisabled)
    }
}
