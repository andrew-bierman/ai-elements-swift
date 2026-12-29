import Foundation

/// Explicit lifecycle state of a structured tool call supplied by the host.
public enum AIToolCallStatus: String, Equatable, Sendable, CaseIterable {
    case queued
    case running
    case awaitingApproval
    case completed
    case failed
    case cancelled

    /// Bridges from the foundational `AIToolState` type.
    public init(toolState: AIToolState) {
        switch toolState {
        case .pending: self = .queued
        case .running: self = .running
        case .completed: self = .completed
        case .failed: self = .failed
        case .cancelled: self = .cancelled
        }
    }

    /// Short human-readable label rendered in status pills and VoiceOver.
    public var label: String {
        switch self {
        case .queued: "Queued"
        case .running: "Running"
        case .awaitingApproval: "Awaiting approval"
        case .completed: "Completed"
        case .failed: "Failed"
        case .cancelled: "Cancelled"
        }
    }

    /// Semantic icon case representing each execution state.
    public var iconName: AIIconName {
        switch self {
        case .queued: .circle
        case .running: .loaderCircle
        case .awaitingApproval: .circleAlert
        case .completed: .circleCheckBig
        case .failed: .circleX
        case .cancelled: .x
        }
    }

    /// True while the tool is in progress or waiting for user consent.
    public var isActive: Bool {
        self == .running || self == .awaitingApproval
    }

    /// True once the invocation has finished.
    public var isTerminal: Bool {
        self == .completed || self == .failed || self == .cancelled
    }
}

/// Semantic category for visual iconography on a tool call card.
public enum AIToolCallCategory: String, Equatable, Sendable, CaseIterable {
    case general
    case search
    case code
    case file
    case web
    case shell
    case mcp

    public var label: String {
        switch self {
        case .general: "Tool"
        case .search: "Search"
        case .code: "Code"
        case .file: "File"
        case .web: "Web"
        case .shell: "Shell"
        case .mcp: "MCP"
        }
    }

    public var iconName: AIIconName {
        switch self {
        case .general: .wrench
        case .search: .search
        case .code: .cpu
        case .file: .fileText
        case .web: .globe
        case .shell: .monitor
        case .mcp: .slidersHorizontal
        }
    }
}

/// A structured argument passed to a tool call.
public struct AIToolCallArgument: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let value: String
    /// Masks the displayed value so secrets are never shown on screen.
    public let isSensitive: Bool

    public init(id: String? = nil, name: String, value: String, isSensitive: Bool = false) {
        self.id = id ?? name
        self.name = name
        self.value = value
        self.isSensitive = isSensitive
    }

    /// The safe display representation of `value`.
    public var displayValue: String {
        isSensitive ? "••••••" : value
    }
}

/// Truncated preview result for long tool outputs.
public struct AIToolCallPreview: Equatable, Sendable {
    public let text: String
    public let isTruncated: Bool
    public let hiddenLineCount: Int
    public let totalLineCount: Int

    public init(text: String, isTruncated: Bool, hiddenLineCount: Int, totalLineCount: Int) {
        self.text = text
        self.isTruncated = isTruncated
        self.hiddenLineCount = hiddenLineCount
        self.totalLineCount = totalLineCount
    }
}

/// Aggregate summary for a group of tool calls.
public struct AIToolCallGroupSummary: Equatable, Sendable {
    public let totalCount: Int
    public let completedCount: Int
    public let runningCount: Int
    public let failedCount: Int
    public let pendingCount: Int
    public let totalDuration: TimeInterval?

    public init(
        totalCount: Int,
        completedCount: Int,
        runningCount: Int,
        failedCount: Int,
        pendingCount: Int,
        totalDuration: TimeInterval?
    ) {
        self.totalCount = totalCount
        self.completedCount = completedCount
        self.runningCount = runningCount
        self.failedCount = failedCount
        self.pendingCount = pendingCount
        self.totalDuration = totalDuration
    }

    public var headline: String {
        switch totalCount {
        case 0: "No tool calls"
        case 1: "1 tool call"
        default: "\(totalCount) tool calls"
        }
    }

    public var statusSummary: String {
        guard totalCount > 0 else { return "Idle" }
        if completedCount == totalCount {
            return totalCount == 1 ? "Completed" : "All completed"
        }
        var parts: [String] = []
        if runningCount > 0 { parts.append("\(runningCount) running") }
        if completedCount > 0 { parts.append("\(completedCount) completed") }
        if failedCount > 0 { parts.append("\(failedCount) failed") }
        if pendingCount > 0 { parts.append("\(pendingCount) pending") }
        return parts.isEmpty ? "\(totalCount) calls" : parts.joined(separator: " · ")
    }
}

/// Pure, testable formatting and inspection helpers for `AIToolCall`.
public enum AIToolCallFormatter {
    /// Formats a host-supplied duration, rejecting negative or non-finite values.
    public static func durationLabel(_ seconds: TimeInterval?) -> String? {
        guard let seconds, seconds.isFinite, seconds >= 0 else { return nil }
        let clamped = min(seconds, 31_536_000)
        let tenths = Int((clamped * 10).rounded())
        if tenths < 10 {
            return "\(Int((clamped * 1000).rounded()))ms"
        }
        let wholeSeconds = tenths / 10
        if wholeSeconds < 60 {
            return "\(wholeSeconds).\(tenths % 10)s"
        }
        return "\(wholeSeconds / 60)m \(wholeSeconds % 60)s"
    }

    /// Pretty-prints valid JSON objects or arrays with deterministic sorted keys.
    /// Returns `nil` for plain text or invalid JSON.
    public static func prettyPrintedJSON(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("{") || trimmed.hasPrefix("["),
              let data = trimmed.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data, options: []),
              JSONSerialization.isValidJSONObject(object),
              let pretty = try? JSONSerialization.data(
                  withJSONObject: object,
                  options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
              ),
              let output = String(data: pretty, encoding: .utf8)
        else {
            return nil
        }
        return output
    }

    /// Detects whether content can be syntax-highlighted as JSON.
    public static func detectLanguage(for content: String) -> AICodeLanguage {
        prettyPrintedJSON(content) != nil ? .json : .plainText
    }

    /// Produces a bounded line preview for large tool outputs.
    public static func truncatedPreview(_ text: String, maxLines: Int = 8) -> AIToolCallPreview {
        let limit = max(maxLines, 1)
        guard !text.isEmpty else {
            return AIToolCallPreview(text: "", isTruncated: false, hiddenLineCount: 0, totalLineCount: 0)
        }
        let lines = text.components(separatedBy: .newlines)
        guard lines.count > limit else {
            return AIToolCallPreview(
                text: text,
                isTruncated: false,
                hiddenLineCount: 0,
                totalLineCount: lines.count
            )
        }
        let visible = lines.prefix(limit).joined(separator: "\n")
        return AIToolCallPreview(
            text: visible,
            isTruncated: true,
            hiddenLineCount: lines.count - limit,
            totalLineCount: lines.count
        )
    }

    /// Summarizes a sequence of tool call statuses and optional durations.
    public static func summarize(
        _ statuses: [AIToolCallStatus],
        durations: [TimeInterval?] = []
    ) -> AIToolCallGroupSummary {
        var completed = 0
        var running = 0
        var failed = 0
        var pending = 0
        for status in statuses {
            switch status {
            case .completed: completed += 1
            case .running: running += 1
            case .failed, .cancelled: failed += 1
            case .queued, .awaitingApproval: pending += 1
            }
        }

        let validDurations = durations.compactMap { duration -> TimeInterval? in
            guard let duration, duration.isFinite, duration >= 0 else { return nil }
            return min(duration, 31_536_000)
        }
        let totalDuration = validDurations.isEmpty ? nil : validDurations.reduce(0, +)

        return AIToolCallGroupSummary(
            totalCount: statuses.count,
            completedCount: completed,
            runningCount: running,
            failedCount: failed,
            pendingCount: pending,
            totalDuration: totalDuration
        )
    }

    /// Builds a concise VoiceOver summary for a tool call header.
    public static func accessibilitySummary(
        name: String,
        category: AIToolCallCategory,
        status: AIToolCallStatus,
        summary: String?,
        duration: TimeInterval?
    ) -> String {
        var parts = ["\(category.label): \(name)"]
        if let summary, !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parts.append(summary)
        }
        parts.append(status.label)
        if let durationText = durationLabel(duration) {
            parts.append("Duration \(durationText)")
        }
        return parts.joined(separator: ", ")
    }
}
