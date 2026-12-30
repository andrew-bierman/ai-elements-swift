import Foundation
import Testing
@testable import AIElementsSwift

private func exportMessages() -> [AIConversationExportMessage] {
    [
        AIConversationExportMessage(
            id: "1",
            role: .user,
            text: "Summarise the launch plan.",
            timestamp: Date(timeIntervalSince1970: 1_767_225_600)
        ),
        AIConversationExportMessage(
            id: "2",
            role: .assistant,
            text: "The team agreed to launch on Friday.",
            timestamp: Date(timeIntervalSince1970: 1_767_225_660),
            title: "Summary"
        ),
        AIConversationExportMessage(
            id: "3",
            role: .system,
            text: "Two sources were used."
        )
    ]
}

@Suite("Conversation export formatting")
struct AIConversationExportTests {

    @Test("Markdown renders a heading per message")
    func markdownStructure() {
        let markdown = AIConversationExporter.markdown(exportMessages(), title: "Launch plan")
        #expect(markdown.hasPrefix("# Launch plan"))
        #expect(markdown.contains("## You"))
        #expect(markdown.contains("## Assistant"))
        #expect(markdown.contains("### Summary"))
        #expect(markdown.contains("The team agreed to launch on Friday."))
        #expect(markdown.contains("*2026-01-01T00:00:00Z*"))
    }

    @Test("Markdown without a title starts with the first message")
    func markdownWithoutTitle() {
        let markdown = AIConversationExporter.markdown(exportMessages())
        #expect(markdown.hasPrefix("## You"))
    }

    @Test("Transcript renders role prefixed lines with clock timestamps")
    func transcriptStructure() {
        let transcript = AIConversationExporter.transcript(exportMessages())
        let lines = transcript.split(separator: "\n")
        #expect(lines.count == 3)
        #expect(lines[0].hasPrefix("["))
        #expect(lines[0].contains("] You: Summarise the launch plan."))
        #expect(lines[1].contains("Assistant: The team agreed to launch on Friday."))
        #expect(lines[2] == "System: Two sources were used.")
    }

    @Test("JSON export is valid and carries the messages and stats")
    func jsonStructure() throws {
        let json = AIConversationExporter.json(exportMessages(), title: "Launch plan")
        let data = try #require(json.data(using: .utf8))
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object["title"] as? String == "Launch plan")

        let messages = try #require(object["messages"] as? [[String: Any]])
        #expect(messages.count == 3)
        #expect(messages[0]["role"] as? String == "user")
        #expect(messages[0]["text"] as? String == "Summarise the launch plan.")
        #expect(messages[1]["timestamp"] as? String == "2026-01-01T00:01:00Z")
        #expect(messages[2]["timestamp"] == nil)

        let stats = try #require(object["stats"] as? [String: Any])
        #expect(stats["messageCount"] as? Int == 3)
        #expect(stats["userMessageCount"] as? Int == 1)
        #expect(stats["assistantMessageCount"] as? Int == 1)
    }

    @Test("Statistics count messages, roles, words and characters")
    func statistics() {
        let stats = AIConversationExporter.stats(for: exportMessages())
        #expect(stats.messageCount == 3)
        #expect(stats.userMessageCount == 1)
        #expect(stats.assistantMessageCount == 1)
        #expect(stats.characterCount == 84)
        #expect(stats.wordCount == 15)
        #expect(stats.estimatedTokenCount == 21)
    }

    @Test("Statistics report the span between the first and last timestamp")
    func statisticsDuration() {
        let stats = AIConversationExporter.stats(for: exportMessages())
        #expect(stats.duration == 60)
        #expect(stats.formattedDuration == "1m 0s")
    }

    @Test("An empty conversation has zeroed statistics and no duration")
    func emptyStatistics() {
        let stats = AIConversationExporter.stats(for: [])
        #expect(stats.messageCount == 0)
        #expect(stats.characterCount == 0)
        #expect(stats.estimatedTokenCount == 0)
        #expect(stats.duration == nil)
        #expect(stats.formattedDuration == nil)
        #expect(stats.summary == "0 messages · 0 characters · ~0 tokens")
    }

    @Test("The export entry point dispatches to the requested format")
    func exportDispatch() {
        let messages = exportMessages()
        #expect(AIConversationExporter.export(messages, format: .markdown) == AIConversationExporter.markdown(messages))
        #expect(AIConversationExporter.export(messages, format: .transcript) == AIConversationExporter.transcript(messages))
        #expect(AIConversationExporter.export(messages, format: .json) == AIConversationExporter.json(messages))
    }

    @Test("Formats expose a label, an extension and a content type")
    func formatMetadata() {
        #expect(AIConversationExportFormat.markdown.label == "Markdown")
        #expect(AIConversationExportFormat.markdown.fileExtension == "md")
        #expect(AIConversationExportFormat.json.fileExtension == "json")
        #expect(AIConversationExportFormat.transcript.fileExtension == "txt")
        #expect(AIConversationExportFormat.json.contentType == "public.json")
        #expect(AIConversationExportFormat.allCases.count == 3)
    }

    @Test("Roles carry export labels")
    func roleLabels() {
        #expect(AIConversationExportRole.user.label == "You")
        #expect(AIConversationExportRole.assistant.label == "Assistant")
        #expect(AIConversationExportRole.system.label == "System")
        #expect(AIConversationExportRole.tool.label == "Tool")
    }

    @Test("UTC timestamps format leap days, epoch, pre-1970, and year boundaries deterministically")
    func utcTimestampFormattingEdges() {
        let cases: [(TimeInterval, String, String)] = [
            (0, "1970-01-01T00:00:00Z", "00:00:00"),
            (-1, "1969-12-31T23:59:59Z", "23:59:59"),
            (951_782_400, "2000-02-29T00:00:00Z", "00:00:00"),
            (1_709_251_199, "2024-02-29T23:59:59Z", "23:59:59"),
            (1_798_761_599, "2026-12-31T23:59:59Z", "23:59:59"),
            (1_798_761_600, "2027-01-01T00:00:00Z", "00:00:00")
        ]
        for (epoch, expectedISO, expectedClock) in cases {
            let msg = [AIConversationExportMessage(
                id: "edge",
                role: .user,
                text: "ping",
                timestamp: Date(timeIntervalSince1970: epoch)
            )]
            #expect(AIConversationExporter.markdown(msg).contains("*\(expectedISO)*"))
            #expect(AIConversationExporter.transcript(msg) == "[\(expectedClock)] You: ping")
        }
    }

    @Test("Single-pass statistics handle irregular whitespace and unordered timestamps")
    func statisticsEdgeCases() {
        let messages = [
            AIConversationExportMessage(
                id: "late",
                role: .assistant,
                text: "   \t two \n  words  ",
                timestamp: Date(timeIntervalSince1970: 1_767_225_720)
            ),
            AIConversationExportMessage(
                id: "empty",
                role: .user,
                text: "   \n\t  ",
                timestamp: Date(timeIntervalSince1970: 1_767_225_600)
            )
        ]
        let stats = AIConversationExporter.stats(for: messages)
        #expect(stats.messageCount == 2)
        #expect(stats.userMessageCount == 1)
        #expect(stats.assistantMessageCount == 1)
        #expect(stats.wordCount == 2)
        #expect(stats.duration == 120)
    }

    @MainActor
    @Test("Export sheet exposes precomputed stats and builds its body cleanly")
    func exportSheetConstruction() {
        let sheet = AIConversationExportSheet(
            messages: exportMessages(),
            title: "Launch plan",
            format: .markdown,
            maximumPreviewCharacters: 40,
            onDismiss: {}
        )
        #expect(sheet.stats.messageCount == 3)
        #expect(sheet.exportedText.hasPrefix("# Launch plan"))
        _ = sheet.body
    }
}
