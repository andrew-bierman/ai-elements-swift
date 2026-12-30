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
        lines.reserveCapacity(messages.count * 5 + (title?.isEmpty == false ? 2 : 0))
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
        var characterCount = 0
        var wordCount = 0
        var userMessageCount = 0
        var assistantMessageCount = 0
        var minTimestamp: Date?
        var maxTimestamp: Date?

        for message in messages {
            characterCount += message.text.count
            wordCount += countWords(in: message.text)
            if message.role == .user {
                userMessageCount += 1
            } else if message.role == .assistant {
                assistantMessageCount += 1
            }
            if let timestamp = message.timestamp {
                if let currentMin = minTimestamp {
                    if timestamp < currentMin { minTimestamp = timestamp }
                } else {
                    minTimestamp = timestamp
                }
                if let currentMax = maxTimestamp {
                    if timestamp > currentMax { maxTimestamp = timestamp }
                } else {
                    maxTimestamp = timestamp
                }
            }
        }

        let duration: TimeInterval?
        if let first = minTimestamp, let last = maxTimestamp {
            duration = last.timeIntervalSince(first)
        } else {
            duration = nil
        }

        return AIConversationExportStats(
            messageCount: messages.count,
            userMessageCount: userMessageCount,
            assistantMessageCount: assistantMessageCount,
            characterCount: characterCount,
            wordCount: wordCount,
            estimatedTokenCount: (characterCount + 3) / 4,
            duration: duration
        )
    }

    private static func countWords(in text: String) -> Int {
        var count = 0
        var inWord = false
        for character in text {
            if character.isWhitespace {
                inWord = false
            } else if !inWord {
                count += 1
                inWord = true
            }
        }
        return count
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

    private static func utcComponents(_ date: Date) -> (year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int) {
        let raw = floor(date.timeIntervalSince1970)
        // Clamp to ISO-8601 4-digit UTC range (0001-01-01T00:00:00Z ... 9999-12-31T23:59:59Z).
        let epochSeconds: Int64
        if raw.isFinite {
            epochSeconds = Int64(min(max(raw, -62_135_596_800), 253_402_300_799))
        } else {
            epochSeconds = 0
        }
        let secondsPerDay: Int64 = 86_400
        var days = epochSeconds / secondsPerDay
        var rem = epochSeconds % secondsPerDay
        if rem < 0 {
            rem += secondsPerDay
            days -= 1
        }
        let hour = Int(rem / 3_600)
        let minute = Int((rem % 3_600) / 60)
        let second = Int(rem % 60)

        // Howard Hinnant's civil-from-days algorithm (proleptic Gregorian, UTC).
        let z = days + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = UInt64(z - era * 146_097)
        let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365
        let y = Int64(yoe) + era * 400
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let day = Int(doy - (153 * mp + 2) / 5 + 1)
        let month = Int(mp < 10 ? mp + 3 : mp - 9)
        let year = Int(y + (month <= 2 ? 1 : 0))
        return (year, month, day, hour, minute, second)
    }

    private static func twoDigits(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }

    private static func fourDigits(_ value: Int) -> String {
        let clamped = max(0, value)
        if clamped < 10 { return "000\(clamped)" }
        if clamped < 100 { return "00\(clamped)" }
        if clamped < 1_000 { return "0\(clamped)" }
        return "\(clamped)"
    }

    private static func iso8601(_ date: Date) -> String {
        let c = utcComponents(date)
        return "\(fourDigits(c.year))-\(twoDigits(c.month))-\(twoDigits(c.day))T\(twoDigits(c.hour)):\(twoDigits(c.minute)):\(twoDigits(c.second))Z"
    }

    private static func clock(_ date: Date) -> String {
        let c = utcComponents(date)
        return "\(twoDigits(c.hour)):\(twoDigits(c.minute)):\(twoDigits(c.second))"
    }
}
