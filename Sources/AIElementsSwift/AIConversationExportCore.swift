import Foundation

/// The role of an exported message.
public enum AIConversationExportRole: String, CaseIterable, Equatable, Sendable {
    case user
    case assistant
    case system
    case tool

    /// A human readable label used in the exported transcript.
    public var label: String {
        switch self {
        case .user: "You"
        case .assistant: "Assistant"
        case .system: "System"
        case .tool: "Tool"
        }
    }
}

/// A single message that can be exported.
public struct AIConversationExportMessage: Identifiable, Equatable, Sendable {
    public let id: String
    public let role: AIConversationExportRole
    public let text: String
    public let timestamp: Date?
    /// An optional per-message heading (a branch name, a tool call title…).
    public let title: String?

    public init(
        id: String,
        role: AIConversationExportRole,
        text: String,
        timestamp: Date? = nil,
        title: String? = nil
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.timestamp = timestamp
        self.title = title
    }
}

/// The supported export formats.
public enum AIConversationExportFormat: String, CaseIterable, Equatable, Sendable {
    case markdown
    case json
    case transcript

    /// A human readable name for the format.
    public var label: String {
        switch self {
        case .markdown: "Markdown"
        case .json: "JSON"
        case .transcript: "Transcript"
        }
    }

    /// The file extension used when the export is written to disk.
    public var fileExtension: String {
        switch self {
        case .markdown: "md"
        case .json: "json"
        case .transcript: "txt"
        }
    }

    /// A uniform type identifier for the exported payload.
    public var contentType: String {
        switch self {
        case .markdown: "net.daringfireball.markdown"
        case .json: "public.json"
        case .transcript: "public.plain-text"
        }
    }

    /// The SF Symbol that stands for the format.
    public var systemImageName: String {
        switch self {
        case .markdown: "doc.richtext"
        case .json: "curlybraces"
        case .transcript: "text.alignleft"
        }
    }
}

/// Summary statistics for an exported conversation.
public struct AIConversationExportStats: Equatable, Sendable {
    public let messageCount: Int
    public let userMessageCount: Int
    public let assistantMessageCount: Int
    public let characterCount: Int
    public let wordCount: Int
    /// A four-characters-per-token estimate, documented as an approximation.
    public let estimatedTokenCount: Int
    /// The span between the first and the last timestamp, when both exist.
    public let duration: TimeInterval?

    public init(
        messageCount: Int,
        userMessageCount: Int,
        assistantMessageCount: Int,
        characterCount: Int,
        wordCount: Int,
        estimatedTokenCount: Int,
        duration: TimeInterval?
    ) {
        self.messageCount = messageCount
        self.userMessageCount = userMessageCount
        self.assistantMessageCount = assistantMessageCount
        self.characterCount = characterCount
        self.wordCount = wordCount
        self.estimatedTokenCount = estimatedTokenCount
        self.duration = duration
    }

    /// A one line summary suitable for a share sheet or a preview header.
    public var summary: String {
        var parts = ["\(messageCount) \(messageCount == 1 ? "message" : "messages")"]
        parts.append("\(characterCount) \(characterCount == 1 ? "character" : "characters")")
        parts.append("~\(estimatedTokenCount) tokens")
        return parts.joined(separator: " · ")
    }

    /// A human readable duration, when the messages carry timestamps.
    public var formattedDuration: String? {
        guard let duration else { return nil }
        let total = Int(duration.rounded())
        let minutes = total / 60
        let seconds = total % 60
        if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        }
        return "\(seconds)s"
    }
}

/// Pure formatting for exported conversations.
///
/// The exporters never touch the view hierarchy, so hosts can reuse the exact
/// payloads the export sheet renders and unit-test them without SwiftUI.
public enum AIConversationExporter {

    /// Renders the conversation in the requested format.
    public static func export(
        _ messages: [AIConversationExportMessage],
        format: AIConversationExportFormat,
        title: String? = nil
    ) -> String {
        switch format {
        case .markdown: markdown(messages, title: title)
        case .json: json(messages, title: title)
        case .transcript: transcript(messages)
        }
    }

    /// Renders the conversation as Markdown.
    public static func markdown(_ messages: [AIConversationExportMessage], title: String? = nil) -> String {
        var lines: [String] = []
        if let title, !title.isEmpty {
            lines.append("# \(title)")
            lines.append("")
        }
        for message in messages {
            lines.append("## \(message.role.label)")
            if let heading = message.title, !heading.isEmpty {
                lines.append("### \(heading)")
            }
            if let timestamp = message.timestamp {
                lines.append("*\(iso8601(timestamp))*")
            }
            lines.append("")
            lines.append(message.text)
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    /// Renders the conversation as a plain transcript.
    public static func transcript(_ messages: [AIConversationExportMessage]) -> String {
        messages.map { message in
            if let timestamp = message.timestamp {
                return "[\(clock(timestamp))] \(message.role.label): \(message.text)"
            }
            return "\(message.role.label): \(message.text)"
        }.joined(separator: "\n")
    }

    /// Renders the conversation as JSON.
    ///
    /// The payload is produced with `JSONSerialization` so the escaping is
    /// always valid JSON; the keys are sorted to keep the output stable.
    public static func json(_ messages: [AIConversationExportMessage], title: String? = nil) -> String {
        let payload: [String: Any] = [
            "title": title ?? "",
            "messages": messages.map { message -> [String: Any] in
                var entry: [String: Any] = [
                    "id": message.id,
                    "role": message.role.rawValue,
                    "text": message.text
                ]
                if let heading = message.title {
                    entry["title"] = heading
                }
                if let timestamp = message.timestamp {
                    entry["timestamp"] = iso8601(timestamp)
                }
                return entry
            },
            "stats": statsPayload(stats(for: messages))
        ]

        guard let data = try? JSONSerialization.data(
            withJSONObject: payload,
            options: [.prettyPrinted, .sortedKeys]
        ), let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }

    /// Computes the summary statistics of a conversation.
    public static func stats(for messages: [AIConversationExportMessage]) -> AIConversationExportStats {
        let characterCount = messages.reduce(0) { $0 + $1.text.count }
        let wordCount = messages.reduce(0) { $0 + countWords(in: $1.text) }
        let timestamps = messages.compactMap(\.timestamp)
        let duration: TimeInterval?
        if let first = timestamps.min(), let last = timestamps.max() {
            duration = last.timeIntervalSince(first)
        } else {
            duration = nil
        }
        return AIConversationExportStats(
            messageCount: messages.count,
            userMessageCount: messages.filter { $0.role == .user }.count,
            assistantMessageCount: messages.filter { $0.role == .assistant }.count,
            characterCount: characterCount,
            wordCount: wordCount,
            estimatedTokenCount: Int(ceil(Double(characterCount) / 4.0)),
            duration: duration
        )
    }

    private static func countWords(in text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace }).count
    }

    private static func statsPayload(_ stats: AIConversationExportStats) -> [String: Any] {
        var payload: [String: Any] = [
            "messageCount": stats.messageCount,
            "userMessageCount": stats.userMessageCount,
            "assistantMessageCount": stats.assistantMessageCount,
            "characterCount": stats.characterCount,
            "wordCount": stats.wordCount,
            "estimatedTokenCount": stats.estimatedTokenCount
        ]
        if let duration = stats.duration {
            payload["duration"] = duration
        }
        return payload
    }

    private static func iso8601(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.string(from: date)
    }

    private static func clock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}
