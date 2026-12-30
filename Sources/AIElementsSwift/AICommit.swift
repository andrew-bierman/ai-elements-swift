import SwiftUI

/// Change status of a single file inside `AICommit`.
public enum AICommitFileStatus: String, Equatable, Hashable, Sendable, CaseIterable {
    case added
    case modified
    case deleted
    case renamed

    public var badge: String {
        switch self {
        case .added: "A"
        case .modified: "M"
        case .deleted: "D"
        case .renamed: "R"
        }
    }

    public var label: String {
        switch self {
        case .added: "Added"
        case .modified: "Modified"
        case .deleted: "Deleted"
        case .renamed: "Renamed"
        }
    }

    public var iconName: AIIconName {
        switch self {
        case .added: .plus
        case .modified: .squarePen
        case .deleted: .trash
        case .renamed: .arrowRight
        }
    }
}

/// A file-level diff entry shown in `AICommit`.
public struct AICommitFileChange: Identifiable, Equatable, Sendable {
    public let id: String
    public let path: String
    public let status: AICommitFileStatus
    public let additions: Int
    public let deletions: Int

    public init(
        id: String? = nil,
        path: String,
        status: AICommitFileStatus = .modified,
        additions: Int = 0,
        deletions: Int = 0
    ) {
        self.id = id ?? path
        self.path = path
        self.status = status
        self.additions = max(0, additions)
        self.deletions = max(0, deletions)
    }
}

/// Aggregate file-change statistics computed by `AICommitFormatter`.
public struct AICommitStats: Equatable, Sendable {
    public let fileCount: Int
    public let totalAdditions: Int
    public let totalDeletions: Int

    public init(fileCount: Int, totalAdditions: Int, totalDeletions: Int) {
        self.fileCount = max(0, fileCount)
        self.totalAdditions = max(0, totalAdditions)
        self.totalDeletions = max(0, totalDeletions)
    }

    /// Share of changed lines that are additions (`0...1`).
    public var additionFraction: Double {
        let total = totalAdditions + totalDeletions
        guard total > 0 else { return 0 }
        return Double(totalAdditions) / Double(total)
    }

    public var summaryLabel: String {
        let fileNoun = fileCount == 1 ? "1 file" : "\(fileCount) files"
        return "\(fileNoun) · +\(totalAdditions) -\(totalDeletions)"
    }
}

/// Pure formatting helpers for `AICommit`.
public enum AICommitFormatter {
    /// Returns a normalized short SHA prefix (default 7 characters).
    public static func shortSHA(_ sha: String, length: Int = 7) -> String {
        let cleaned = sha.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return "" }
        return String(cleaned.prefix(max(length, 1)))
    }

    /// Aggregates file counts, additions, and deletions across `files`.
    public static func stats(for files: [AICommitFileChange]) -> AICommitStats {
        AICommitStats(
            fileCount: files.count,
            totalAdditions: files.reduce(0) { $0 + $1.additions },
            totalDeletions: files.reduce(0) { $0 + $1.deletions }
        )
    }

    /// Formats a deterministic relative timestamp relative to `now`.
    public static func relativeDate(_ date: Date, relativeTo now: Date = Date()) -> String {
        let delta = now.timeIntervalSince(date)
        if delta >= 0 && delta < 60 { return "Just now" }
        if delta >= 60 && delta < 3_600 { return "\(Int(delta / 60))m ago" }
        if delta >= 3_600 && delta < 86_400 { return "\(Int(delta / 3_600))h ago" }
        if delta >= 86_400 && delta < 604_800 { return "\(Int(delta / 86_400))d ago" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }
}

/// Structured Liquid Glass Git commit card with copyable short SHA, subject
/// and optional body, author/date metadata, visual stat bar, and collapsible
/// changed-files list.
public struct AICommit: View {
    private let sha: String
    private let subject: String
    private let commitBody: String?
    private let author: String?
    private let date: Date?
    private let branch: String?
    private let files: [AICommitFileChange]
    private let onSelectFile: ((AICommitFileChange) -> Void)?

    @State private var isFilesExpanded: Bool
    @State private var isCopied = false
    @State private var copyTrigger = 0
    @State private var selectTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var chevronSize: CGFloat = 12

    public init(
        sha: String,
        subject: String,
        body: String? = nil,
        author: String? = nil,
        date: Date? = nil,
        branch: String? = nil,
        files: [AICommitFileChange] = [],
        initiallyExpanded: Bool = false,
        onSelectFile: ((AICommitFileChange) -> Void)? = nil
    ) {
        self.sha = sha
        self.subject = subject
        self.commitBody = body
        self.author = author
        self.date = date
        self.branch = branch
        self.files = files
        self.onSelectFile = onSelectFile
        _isFilesExpanded = State(initialValue: initiallyExpanded)
    }

    private var stats: AICommitStats {
        AICommitFormatter.stats(for: files)
    }

    private var shortHash: String {
        AICommitFormatter.shortSHA(sha)
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                headerRow
                if let commitBody, !commitBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(commitBody)
                        .font(.footnote)
                        .foregroundStyle(theme.muted)
                        .aiTextSelectionEnabled()
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !files.isEmpty {
                    statSummaryBar
                    if isFilesExpanded {
                        fileList
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.18) : nil, value: isFilesExpanded)
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.18) : nil, value: isCopied)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .sensoryFeedback(.selection, trigger: isFilesExpanded)
        .sensoryFeedback(.selection, trigger: selectTrigger)
        .onDisappear { resetTask?.cancel() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Commit \(shortHash): \(subject)")
    }

    private var headerRow: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(subject)
                    .font(.subheadline.weight(.semibold))
                    .aiTextSelectionEnabled()
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    if let author, !author.isEmpty {
                        Text(author)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary)
                    }
                    if let date {
                        Text(AICommitFormatter.relativeDate(date))
                            .font(.caption)
                            .foregroundStyle(theme.muted)
                    }
                    if let branch, !branch.isEmpty {
                        Text(branch)
                            .font(.caption2.monospaced())
                            .foregroundStyle(theme.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(theme.accent.opacity(0.12), in: Capsule())
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !shortHash.isEmpty {
                Button(action: copySHA) {
                    HStack(spacing: 5) {
                        AIIcon(isCopied ? .check : .copy, size: 11)
                        Text(isCopied ? "Copied" : shortHash)
                            .font(.caption.monospaced())
                    }
                    .foregroundStyle(isCopied ? theme.accent : theme.muted)
                    .padding(.horizontal, 10)
                    .frame(minHeight: theme.minimumInteractiveSize)
                    .background(theme.surface, in: Capsule())
                    .overlay(Capsule().stroke(theme.border, lineWidth: 0.75))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Copy commit SHA \(shortHash)")
                .accessibilityValue(isCopied ? "Copied" : "Not copied")
            }
        }
    }

    private var statSummaryBar: some View {
        Button {
            isFilesExpanded.toggle()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(stats.summaryLabel)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(theme.muted)
                    Spacer()
                    AIIcon(.chevronDown, size: chevronSize)
                        .foregroundStyle(theme.muted)
                        .rotationEffect(.degrees(isFilesExpanded ? 180 : 0))
                }
                if stats.totalAdditions + stats.totalDeletions > 0 {
                    GeometryReader { proxy in
                        HStack(spacing: 1) {
                            if stats.totalAdditions > 0 {
                                Rectangle()
                                    .fill(Color.green)
                                    .frame(width: proxy.size.width * stats.additionFraction)
                            }
                            if stats.totalDeletions > 0 {
                                Rectangle()
                                    .fill(Color.red)
                            }
                        }
                        .clipShape(Capsule())
                    }
                    .frame(height: 4)
                    .accessibilityHidden(true)
                }
            }
            .frame(minHeight: theme.minimumInteractiveSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(stats.summaryLabel)
        .accessibilityValue(isFilesExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Toggle changed files")
    }

    private var fileList: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(files) { file in
                let row = HStack(spacing: 8) {
                    Text(file.status.badge)
                        .font(.caption2.weight(.bold).monospaced())
                        .foregroundStyle(tint(for: file.status))
                        .frame(width: 20, height: 20)
                        .background(tint(for: file.status).opacity(0.14), in: RoundedRectangle(cornerRadius: 5))
                    Text(file.path)
                        .font(.caption.monospaced())
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 4) {
                        if file.additions > 0 {
                            Text("+\(file.additions)")
                                .foregroundStyle(.green)
                        }
                        if file.deletions > 0 {
                            Text("-\(file.deletions)")
                                .foregroundStyle(.red)
                        }
                    }
                    .font(.caption2.monospacedDigit())
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .frame(minHeight: theme.minimumInteractiveSize)
                .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())

                if let onSelectFile {
                    Button {
                        selectTrigger += 1
                        onSelectFile(file)
                    } label: {
                        row
                    }
                    .buttonStyle(.plain)
                } else {
                    row
                }
            }
        }
    }

    private func tint(for status: AICommitFileStatus) -> Color {
        switch status {
        case .added: .green
        case .modified: theme.accent
        case .deleted: .red
        case .renamed: .orange
        }
    }

    private func copySHA() {
        AIPasteboard.copy(sha)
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
#Preview("Git commit card") {
    AICommit(
        sha: "bc6e14bad8ae1f65e743ed09b558bcb3dc8538da",
        subject: "✨ feat(components): add AICommit and AISchemaDisplay",
        body: "Adds native Liquid Glass Git commit cards and recursive JSON Schema inspectors.",
        author: "Andrew Bierman",
        date: Date().addingTimeInterval(-900),
        branch: "main",
        files: [
            AICommitFileChange(path: "Sources/AIElementsSwift/AICommit.swift", status: .added, additions: 260, deletions: 0),
            AICommitFileChange(path: "Sources/AIElementsSwift/AISchemaDisplay.swift", status: .added, additions: 290, deletions: 0),
            AICommitFileChange(path: "README.md", status: .modified, additions: 4, deletions: 1)
        ],
        initiallyExpanded: true,
        onSelectFile: { _ in }
    )
    .padding(24)
    .frame(width: 540)
}
#endif
