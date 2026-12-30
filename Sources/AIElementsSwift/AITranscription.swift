import SwiftUI

/// A single timestamped, speaker-diarized transcript segment.
public struct AITranscriptSegment: Identifiable, Equatable, Sendable {
    public let id: String
    public let speaker: String
    public let startTime: TimeInterval
    public let endTime: TimeInterval?
    public let text: String

    public init(
        id: String = UUID().uuidString,
        speaker: String,
        startTime: TimeInterval,
        endTime: TimeInterval? = nil,
        text: String
    ) {
        self.id = id
        self.speaker = speaker
        self.startTime = max(0, startTime.isFinite ? startTime : 0)
        if let endTime, endTime.isFinite, endTime >= self.startTime {
            self.endTime = endTime
        } else {
            self.endTime = nil
        }
        self.text = text
    }
}

/// Supported export formats for `AITranscriptionFormatter`.
public enum AITranscriptExportFormat: String, Equatable, Hashable, Sendable, CaseIterable {
    case plainText
    case markdown
    case webVTT
    case srt

    public var label: String {
        switch self {
        case .plainText: "Plain text"
        case .markdown: "Markdown"
        case .webVTT: "WebVTT"
        case .srt: "SRT"
        }
    }
}

/// Pure, unit-testable search, active-segment resolution, timestamp, and
/// export formatting helpers for `AITranscription`.
public enum AITranscriptionFormatter {
    /// Formats playback seconds as `MM:SS` or `HH:MM:SS`.
    public static func displayTimestamp(_ seconds: TimeInterval) -> String {
        let clamped = max(0, seconds.isFinite ? seconds : 0)
        let total = Int(clamped.rounded(.down))
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let secs = total % 60
        if hours > 0 {
            return "\(hours):\(twoDigits(minutes)):\(twoDigits(secs))"
        }
        return "\(twoDigits(minutes)):\(twoDigits(secs))"
    }

    /// Formats subtitle cue timestamps (`HH:MM:SS.mmm` for WebVTT, `HH:MM:SS,mmm` for SRT).
    public static func cueTimestamp(_ seconds: TimeInterval, decimalSeparator: Character = ".") -> String {
        let clamped = max(0, seconds.isFinite ? seconds : 0)
        let totalMillis = Int((clamped * 1_000).rounded())
        let millis = totalMillis % 1_000
        let totalSeconds = totalMillis / 1_000
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let secs = totalSeconds % 60
        return "\(twoDigits(hours)):\(twoDigits(minutes)):\(twoDigits(secs))\(decimalSeparator)\(threeDigits(millis))"
    }

    /// Returns unique speaker names in deterministic first-seen order.
    public static func speakers(in segments: [AITranscriptSegment]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for segment in segments {
            let trimmed = segment.speaker.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { continue }
            result.append(trimmed)
        }
        return result
    }

    /// Filters segments by optional search query and optional selected speaker.
    public static func filter(
        _ segments: [AITranscriptSegment],
        query: String = "",
        speaker: String? = nil
    ) -> [AITranscriptSegment] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return segments.filter { segment in
            if let speaker, !speaker.isEmpty, segment.speaker != speaker {
                return false
            }
            guard !trimmedQuery.isEmpty else { return true }
            return segment.text.lowercased().contains(trimmedQuery)
                || segment.speaker.lowercased().contains(trimmedQuery)
        }
    }

    /// Resolves the segment active at `currentTime`, preferring explicit `[start, end)`
    /// intervals and falling back to the last segment whose `startTime <= currentTime`.
    public static func activeSegmentID(
        in segments: [AITranscriptSegment],
        at currentTime: TimeInterval?
    ) -> String? {
        guard let currentTime, currentTime.isFinite, currentTime >= 0, !segments.isEmpty else {
            return nil
        }
        if let exact = segments.first(where: { segment in
            guard let end = segment.endTime else { return false }
            return currentTime >= segment.startTime && currentTime < end
        }) {
            return exact.id
        }
        return segments.last(where: { $0.startTime <= currentTime })?.id
    }

    /// Exports transcript segments into the chosen textual or subtitle format.
    public static func export(
        _ segments: [AITranscriptSegment],
        format: AITranscriptExportFormat
    ) -> String {
        switch format {
        case .plainText:
            return segments.map { segment in
                "[\(displayTimestamp(segment.startTime))] \(segment.speaker): \(segment.text)"
            }
            .joined(separator: "\n")

        case .markdown:
            return segments.map { segment in
                "**\(segment.speaker)** (`\(displayTimestamp(segment.startTime))`): \(segment.text)"
            }
            .joined(separator: "\n\n")

        case .webVTT:
            var lines = ["WEBVTT", ""]
            for (index, segment) in segments.enumerated() {
                let end = inferredEndTime(for: index, in: segments)
                lines.append("\(cueTimestamp(segment.startTime, decimalSeparator: ".")) --> \(cueTimestamp(end, decimalSeparator: "."))")
                lines.append("<v \(segment.speaker)>\(segment.text)")
                lines.append("")
            }
            return lines.joined(separator: "\n").trimmingCharacters(in: .newlines)

        case .srt:
            var blocks: [String] = []
            for (index, segment) in segments.enumerated() {
                let end = inferredEndTime(for: index, in: segments)
                blocks.append("""
                \(index + 1)
                \(cueTimestamp(segment.startTime, decimalSeparator: ",")) --> \(cueTimestamp(end, decimalSeparator: ","))
                \(segment.speaker): \(segment.text)
                """)
            }
            return blocks.joined(separator: "\n\n")
        }
    }

    private static func inferredEndTime(for index: Int, in segments: [AITranscriptSegment]) -> TimeInterval {
        let current = segments[index]
        if let end = current.endTime { return end }
        if index + 1 < segments.count {
            return max(current.startTime + 0.5, segments[index + 1].startTime)
        }
        return current.startTime + 2.0
    }

    private static func twoDigits(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }

    private static func threeDigits(_ value: Int) -> String {
        if value < 10 { return "00\(value)" }
        if value < 100 { return "0\(value)" }
        return "\(value)"
    }
}

/// Searchable, speaker-diarized Liquid Glass transcript view with active
/// playback segment highlight, click-to-seek, speaker filters, and export.
public struct AITranscription: View {
    private let title: String
    private let segments: [AITranscriptSegment]
    private let currentTime: TimeInterval?
    private let showsSearch: Bool
    private let onSeek: ((AITranscriptSegment) -> Void)?

    @State private var query = ""
    @State private var selectedSpeaker: String?
    @State private var exportFormat: AITranscriptExportFormat = .markdown
    @State private var isCopied = false
    @State private var copyTrigger = 0
    @State private var selectTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        title: String = "Transcript",
        segments: [AITranscriptSegment],
        currentTime: TimeInterval? = nil,
        showsSearch: Bool = true,
        onSeek: ((AITranscriptSegment) -> Void)? = nil
    ) {
        self.title = title
        self.segments = segments
        self.currentTime = currentTime
        self.showsSearch = showsSearch
        self.onSeek = onSeek
    }

    private var speakers: [String] {
        AITranscriptionFormatter.speakers(in: segments)
    }

    private var filteredSegments: [AITranscriptSegment] {
        AITranscriptionFormatter.filter(segments, query: query, speaker: selectedSpeaker)
    }

    private var activeID: String? {
        AITranscriptionFormatter.activeSegmentID(in: segments, at: currentTime)
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                if showsSearch || speakers.count > 1 {
                    Divider().overlay(theme.border)
                    controlsBar
                }
                Divider().overlay(theme.border)
                transcriptList
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil, value: isCopied)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .sensoryFeedback(.selection, trigger: selectTrigger)
        .onDisappear { resetTask?.cancel() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title), \(segments.count) segments")
    }

    private var header: some View {
        HStack(spacing: 8) {
            AIIcon(.fileText, size: 13)
                .foregroundStyle(theme.accent)
            Text(title)
                .font(.footnote.weight(.semibold))
            Text("\(filteredSegments.count)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(theme.muted)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(theme.surface, in: Capsule())
            Spacer(minLength: 8)
            if !segments.isEmpty {
                Button(action: copyExport) {
                    HStack(spacing: 4) {
                        AIIcon(isCopied ? .check : .copy, size: 12)
                        Text(isCopied ? "Copied" : "Copy \(exportFormat.label)")
                            .font(.caption2.weight(.medium))
                    }
                    .foregroundStyle(isCopied ? theme.accent : theme.muted)
                    .padding(.horizontal, 8)
                    .frame(minHeight: theme.minimumInteractiveSize)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Copy transcript as \(exportFormat.label)")
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 4)
    }

    private var controlsBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showsSearch {
                HStack(spacing: 8) {
                    AIIcon(.search, size: 12)
                        .foregroundStyle(theme.muted)
                    TextField("Search transcript…", text: $query)
                        .aiPlainTextFieldStyle()
                        .font(.footnote)
                        .accessibilityLabel("Search transcript")
                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            AIIcon(.x, size: 11)
                                .foregroundStyle(theme.muted)
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear transcript search")
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
            }

            if speakers.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        speakerChip(title: "All speakers", isSelected: selectedSpeaker == nil) {
                            selectTrigger += 1
                            selectedSpeaker = nil
                        }
                        ForEach(speakers, id: \.self) { speaker in
                            speakerChip(title: speaker, isSelected: selectedSpeaker == speaker) {
                                selectTrigger += 1
                                selectedSpeaker = selectedSpeaker == speaker ? nil : speaker
                            }
                        }
                    }
                }
            }
        }
        .padding(10)
    }

    private func speakerChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption2.weight(isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? theme.accent : theme.muted)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isSelected ? theme.accent.opacity(0.14) : theme.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    private var transcriptList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 6) {
                if filteredSegments.isEmpty {
                    Text(segments.isEmpty ? "No transcript segments" : "No matching transcript segments")
                        .font(.footnote)
                        .foregroundStyle(theme.muted)
                        .padding(12)
                } else {
                    ForEach(filteredSegments) { segment in
                        segmentRow(segment, isActive: segment.id == activeID)
                    }
                }
            }
            .padding(10)
        }
        .frame(maxHeight: 340)
    }

    private func segmentRow(_ segment: AITranscriptSegment, isActive: Bool) -> some View {
        let timestamp = AITranscriptionFormatter.displayTimestamp(segment.startTime)
        let rowContent = HStack(alignment: .top, spacing: 10) {
            Text(timestamp)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(isActive ? theme.accent : theme.muted)
                .frame(minWidth: 42, alignment: .leading)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 3) {
                Text(segment.speaker)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isActive ? theme.accent : .primary)
                Text(segment.text)
                    .font(.footnote)
                    .foregroundStyle(.primary)
                    .aiTextSelectionEnabled()
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .frame(minHeight: theme.minimumInteractiveSize)
        .background(
            isActive ? theme.accent.opacity(0.12) : theme.surface,
            in: RoundedRectangle(cornerRadius: 10)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isActive ? theme.accent.opacity(0.4) : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())

        return Group {
            if let onSeek {
                Button {
                    selectTrigger += 1
                    onSeek(segment)
                } label: {
                    rowContent
                }
                .buttonStyle(.plain)
                .accessibilityHint("Seek audio to \(timestamp)")
            } else {
                rowContent
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(segment.speaker) at \(timestamp): \(segment.text)")
    }

    private func copyExport() {
        let payload = AITranscriptionFormatter.export(filteredSegments, format: exportFormat)
        AIPasteboard.copy(payload)
        copyTrigger += 1
        isCopied = true
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            isCopied = false
        }
    }
}

#if DEBUG
#Preview("Speaker-diarized transcript") {
    AITranscription(
        title: "Design review",
        segments: [
            AITranscriptSegment(id: "1", speaker: "Alex", startTime: 0, endTime: 14, text: "Let's review the Liquid Glass fallback when Reduce Transparency is enabled."),
            AITranscriptSegment(id: "2", speaker: "Sam", startTime: 14, endTime: 29, text: "It switches cleanly to regular material on both macOS 26 and iOS 26."),
            AITranscriptSegment(id: "3", speaker: "Alex", startTime: 29, endTime: 44, text: "Great, let's ship it once the Swift Testing suite is green.")
        ],
        currentTime: 18,
        onSeek: { _ in }
    )
    .padding(24)
    .frame(width: 520)
}
#endif
