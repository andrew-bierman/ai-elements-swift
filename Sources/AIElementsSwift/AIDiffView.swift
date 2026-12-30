import Foundation
import SwiftUI

/// Classification of a single line inside a unified diff hunk.
public enum AIDiffLineKind: String, CaseIterable, Equatable, Hashable, Sendable {
    case context
    case added
    case removed
    case hunkHeader
    case metadata

    /// Leading gutter symbol rendered next to the line.
    public var prefix: String {
        switch self {
        case .context: " "
        case .added: "+"
        case .removed: "-"
        case .hunkHeader: "@@"
        case .metadata: "\\"
        }
    }

    /// Spoken prefix for VoiceOver accessibility summaries.
    public var accessibilityPrefix: String {
        switch self {
        case .context: "Context"
        case .added: "Added"
        case .removed: "Removed"
        case .hunkHeader: "Hunk"
        case .metadata: "Note"
        }
    }
}

/// A single rendered line inside a unified diff hunk.
public struct AIDiffLine: Identifiable, Equatable, Hashable, Sendable {
    public var id: String
    public var kind: AIDiffLineKind
    public var text: String
    public var oldLineNumber: Int?
    public var newLineNumber: Int?

    public init(
        id: String? = nil,
        kind: AIDiffLineKind,
        text: String,
        oldLineNumber: Int? = nil,
        newLineNumber: Int? = nil
    ) {
        self.id = id ?? "\(kind.rawValue)-\(oldLineNumber ?? -1)-\(newLineNumber ?? -1)-\(text)"
        self.kind = kind
        self.text = text
        self.oldLineNumber = oldLineNumber
        self.newLineNumber = newLineNumber
    }

    /// Plain-language VoiceOver description including line number and change kind.
    public var accessibilitySummary: String {
        switch kind {
        case .added:
            if let newLineNumber {
                return "Added line \(newLineNumber): \(text)"
            }
            return "Added: \(text)"
        case .removed:
            if let oldLineNumber {
                return "Removed line \(oldLineNumber): \(text)"
            }
            return "Removed: \(text)"
        case .context:
            if let newLineNumber {
                return "Line \(newLineNumber): \(text)"
            }
            return text
        case .hunkHeader, .metadata:
            return "\(kind.accessibilityPrefix): \(text)"
        }
    }
}

/// A single `@@ -oldStart,oldCount +newStart,newCount @@` hunk in a diff file.
public struct AIDiffHunk: Identifiable, Equatable, Hashable, Sendable {
    public var id: String
    public var header: String
    public var oldStart: Int
    public var oldCount: Int
    public var newStart: Int
    public var newCount: Int
    public var sectionHeading: String?
    public var lines: [AIDiffLine]

    public init(
        id: String? = nil,
        header: String,
        oldStart: Int,
        oldCount: Int,
        newStart: Int,
        newCount: Int,
        sectionHeading: String? = nil,
        lines: [AIDiffLine]
    ) {
        self.id = id ?? "hunk-\(oldStart)-\(oldCount)-\(newStart)-\(newCount)"
        self.header = header
        self.oldStart = oldStart
        self.oldCount = oldCount
        self.newStart = newStart
        self.newCount = newCount
        self.sectionHeading = sectionHeading
        self.lines = lines
    }

    /// Number of added lines in this hunk.
    public var additions: Int {
        lines.reduce(into: 0) { count, line in
            if line.kind == .added { count += 1 }
        }
    }

    /// Number of removed lines in this hunk.
    public var deletions: Int {
        lines.reduce(into: 0) { count, line in
            if line.kind == .removed { count += 1 }
        }
    }
}

/// File-level status derived from unified diff headers.
public enum AIDiffFileStatus: String, CaseIterable, Equatable, Hashable, Sendable {
    case modified
    case added
    case deleted
    case renamed

    public var label: String {
        switch self {
        case .modified: "Modified"
        case .added: "Added"
        case .deleted: "Deleted"
        case .renamed: "Renamed"
        }
    }

    public var systemName: String {
        switch self {
        case .modified: "pencil.circle"
        case .added: "plus.circle"
        case .deleted: "minus.circle"
        case .renamed: "arrow.right.circle"
        }
    }
}

/// Parsed unified diff for a single file.
public struct AIDiffFile: Identifiable, Equatable, Hashable, Sendable {
    public var id: String
    public var oldPath: String?
    public var newPath: String?
    public var status: AIDiffFileStatus
    public var hunks: [AIDiffHunk]
    public var isBinary: Bool

    public init(
        id: String? = nil,
        oldPath: String? = nil,
        newPath: String? = nil,
        status: AIDiffFileStatus = .modified,
        hunks: [AIDiffHunk] = [],
        isBinary: Bool = false
    ) {
        self.oldPath = oldPath
        self.newPath = newPath
        self.status = status
        self.hunks = hunks
        self.isBinary = isBinary
        self.id = id ?? "\(status.rawValue)-\(oldPath ?? "")-\(newPath ?? "")"
    }

    /// Human-readable file path shown in the header.
    public var displayPath: String {
        if status == .renamed, let oldPath, let newPath, oldPath != newPath {
            return "\(oldPath) → \(newPath)"
        }
        return newPath ?? oldPath ?? "Untitled diff"
    }

    /// Total added lines across all hunks in this file.
    public var additions: Int {
        hunks.reduce(0) { $0 + $1.additions }
    }

    /// Total removed lines across all hunks in this file.
    public var deletions: Int {
        hunks.reduce(0) { $0 + $1.deletions }
    }

    /// Total changed (added + removed) lines in this file.
    public var totalChangedLines: Int {
        additions + deletions
    }

    /// VoiceOver summary of this file's status and line deltas.
    public var accessibilitySummary: String {
        if isBinary {
            return "\(status.label) binary file \(displayPath)"
        }
        let addWord = additions == 1 ? "addition" : "additions"
        let delWord = deletions == 1 ? "deletion" : "deletions"
        return "\(status.label) \(displayPath), \(additions) \(addWord), \(deletions) \(delWord)"
    }
}

/// Aggregated file and line counts across one or more `AIDiffFile` values.
public struct AIDiffSummary: Equatable, Hashable, Sendable {
    public var fileCount: Int
    public var additions: Int
    public var deletions: Int

    public init(fileCount: Int, additions: Int, deletions: Int) {
        self.fileCount = fileCount
        self.additions = additions
        self.deletions = deletions
    }

    public var accessibilitySummary: String {
        let fileWord = fileCount == 1 ? "file" : "files"
        let addWord = additions == 1 ? "addition" : "additions"
        let delWord = deletions == 1 ? "deletion" : "deletions"
        return "\(fileCount) \(fileWord) changed, \(additions) \(addWord), \(deletions) \(delWord)"
    }
}

/// Pure, testable parser for unified diffs (single-file, multi-file git diffs,
/// plain `diff -u`, and bare hunk snippets).
public enum AIDiffParser {
    /// Parses a unified diff string into one `AIDiffFile` per changed file.
    public static func parse(_ unifiedDiff: String) -> [AIDiffFile] {
        let normalized = unifiedDiff
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        guard !normalized.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return []
        }

        let rawLines = normalized.split(separator: "\n", omittingEmptySubsequences: false).map { String($0) }
        var files: [AIDiffFile] = []

        var activeFile = FileBuilder()
        var hasActiveFile = false
        var activeHunk: HunkBuilder?
        var fileCounter = 0

        func flushHunk() {
            guard let hunk = activeHunk else { return }
            activeFile.hunks.append(hunk.build(fileIndex: fileCounter, hunkIndex: activeFile.hunks.count))
            activeHunk = nil
        }

        func flushFile() {
            flushHunk()
            guard hasActiveFile else { return }
            if activeFile.hasContent {
                files.append(activeFile.build(index: fileCounter))
                fileCounter += 1
            }
            activeFile = FileBuilder()
            hasActiveFile = false
        }

        var idx = 0
        while idx < rawLines.count {
            let line = rawLines[idx]

            // 1. `diff --git a/... b/...` always begins a new file.
            if line.hasPrefix("diff --git ") {
                flushFile()
                hasActiveFile = true
                let paths = parseGitDiffHeader(line)
                activeFile.oldPath = paths.oldPath
                activeFile.newPath = paths.newPath
                idx += 1
                continue
            }

            // 2. Hunk header `@@ -a,b +c,d @@` always begins a new hunk.
            if line.hasPrefix("@@ "), let header = parseHunkHeader(line) {
                if !hasActiveFile {
                    hasActiveFile = true
                }
                flushHunk()
                activeHunk = HunkBuilder(
                    header: line,
                    oldStart: header.oldStart,
                    oldCount: header.oldCount,
                    newStart: header.newStart,
                    newCount: header.newCount,
                    sectionHeading: header.sectionHeading
                )
                idx += 1
                continue
            }

            // 3. Check whether we are inside an unfinished hunk.
            let isInOpenHunk = activeHunk.map { !$0.isExhausted } ?? false

            // 4. Plain `--- ` / `+++ ` file headers (when not inside an open hunk).
            if !isInOpenHunk && line.hasPrefix("--- ") {
                let nextIsPlusHeader = idx + 1 < rawLines.count && rawLines[idx + 1].hasPrefix("+++ ")
                if activeHunk == nil || nextIsPlusHeader {
                    if hasActiveFile && (!activeFile.hunks.isEmpty || activeFile.hasSeenOldHeader) {
                        flushFile()
                    }
                    hasActiveFile = true
                    flushHunk()
                    activeFile.hasSeenOldHeader = true
                    let cleaned = cleanPath(String(line.dropFirst(4)))
                    activeFile.oldPath = cleaned
                    if cleaned == nil {
                        activeFile.status = .added
                    }
                    idx += 1
                    continue
                }
            }

            if !isInOpenHunk && line.hasPrefix("+++ ") && activeHunk == nil {
                if !hasActiveFile {
                    hasActiveFile = true
                }
                activeFile.hasSeenNewHeader = true
                let cleaned = cleanPath(String(line.dropFirst(4)))
                activeFile.newPath = cleaned
                if cleaned == nil {
                    activeFile.status = .deleted
                }
                idx += 1
                continue
            }

            // 5. File metadata lines outside hunks.
            if activeHunk == nil {
                if line.hasPrefix("new file mode ") {
                    hasActiveFile = true
                    activeFile.status = .added
                    idx += 1
                    continue
                }
                if line.hasPrefix("deleted file mode ") {
                    hasActiveFile = true
                    activeFile.status = .deleted
                    idx += 1
                    continue
                }
                if line.hasPrefix("rename from ") {
                    hasActiveFile = true
                    activeFile.oldPath = cleanPath(String(line.dropFirst("rename from ".count)))
                    activeFile.status = .renamed
                    idx += 1
                    continue
                }
                if line.hasPrefix("rename to ") {
                    hasActiveFile = true
                    activeFile.newPath = cleanPath(String(line.dropFirst("rename to ".count)))
                    activeFile.status = .renamed
                    idx += 1
                    continue
                }
                if (line.hasPrefix("Binary files ") && line.hasSuffix(" differ"))
                    || line == "GIT binary patch"
                {
                    hasActiveFile = true
                    activeFile.isBinary = true
                    idx += 1
                    continue
                }
                idx += 1
                continue
            }

            // 6. Hunk body lines (`+`, `-`, ` `, `\`, or blank context line).
            if line.hasPrefix("+") {
                activeHunk?.appendAdded(String(line.dropFirst()))
            } else if line.hasPrefix("-") {
                activeHunk?.appendRemoved(String(line.dropFirst()))
            } else if line.hasPrefix(" ") {
                activeHunk?.appendContext(String(line.dropFirst()))
            } else if line.hasPrefix("\\") {
                activeHunk?.appendMetadata(line)
            } else if line.isEmpty && isInOpenHunk {
                activeHunk?.appendContext("")
            }

            idx += 1
        }

        flushFile()
        return files
    }

    /// Convenience helper that parses a unified diff and applies `fallbackPath`
    /// when a bare diff has no file header.
    public static func parseSingle(_ unifiedDiff: String, fallbackPath: String? = nil) -> AIDiffFile {
        let parsed = parse(unifiedDiff)
        if var first = parsed.first {
            if first.newPath == nil && first.oldPath == nil, let fallbackPath {
                first.newPath = fallbackPath
                first.oldPath = fallbackPath
            }
            return first
        }
        return AIDiffFile(
            oldPath: fallbackPath,
            newPath: fallbackPath,
            status: .modified,
            hunks: []
        )
    }

    /// Parses a unified diff hunk header such as `@@ -10,6 +10,8 @@ func load()`.
    public static func parseHunkHeader(
        _ line: String
    ) -> (oldStart: Int, oldCount: Int, newStart: Int, newCount: Int, sectionHeading: String?)? {
        guard line.hasPrefix("@@ ") else { return nil }
        let afterOpen = line.index(line.startIndex, offsetBy: 3)
        guard let closeRange = line.range(of: " @@", range: afterOpen..<line.endIndex) else {
            return nil
        }

        let rangeSpec = String(line[afterOpen..<closeRange.lowerBound]).trimmingCharacters(in: .whitespaces)
        let parts = rangeSpec.split(separator: " ")
        guard parts.count >= 2,
              parts[0].hasPrefix("-"),
              parts[1].hasPrefix("+"),
              let oldRange = parseSpan(String(parts[0].dropFirst())),
              let newRange = parseSpan(String(parts[1].dropFirst()))
        else {
            return nil
        }

        let trailing = String(line[closeRange.upperBound...]).trimmingCharacters(in: .whitespaces)
        return (
            oldStart: oldRange.start,
            oldCount: oldRange.count,
            newStart: newRange.start,
            newCount: newRange.count,
            sectionHeading: trailing.isEmpty ? nil : trailing
        )
    }

    /// Normalizes a diff header path by removing trailing timestamps, surrounding
    /// quotes, and git `a/` or `b/` prefixes. Returns `nil` for `/dev/null`.
    public static func cleanPath(_ rawPath: String) -> String? {
        var path = rawPath
        if let tab = path.firstIndex(of: "\t") {
            path = String(path[..<tab])
        }
        path = path.trimmingCharacters(in: .whitespaces)
        if path.hasPrefix("\"") && path.hasSuffix("\"") && path.count >= 2 {
            path = String(path.dropFirst().dropLast())
        }
        if path.isEmpty || path == "/dev/null" {
            return nil
        }
        if path.hasPrefix("a/") || path.hasPrefix("b/") {
            path = String(path.dropFirst(2))
        }
        return path.isEmpty ? nil : path
    }

    /// Aggregates file, addition, and deletion counts across parsed files.
    public static func summarize(_ files: [AIDiffFile]) -> AIDiffSummary {
        AIDiffSummary(
            fileCount: files.count,
            additions: files.reduce(0) { $0 + $1.additions },
            deletions: files.reduce(0) { $0 + $1.deletions }
        )
    }

    // MARK: - Internal helpers

    private static func parseSpan(_ raw: String) -> (start: Int, count: Int)? {
        if let comma = raw.firstIndex(of: ",") {
            let startStr = String(raw[..<comma])
            let countStr = String(raw[raw.index(after: comma)...])
            guard let start = Int(startStr), let count = Int(countStr), start >= 0, count >= 0 else {
                return nil
            }
            return (start, count)
        }
        guard let start = Int(raw), start >= 0 else { return nil }
        return (start, 1)
    }

    private static func parseGitDiffHeader(_ line: String) -> (oldPath: String?, newPath: String?) {
        let remainder = String(line.dropFirst("diff --git ".count)).trimmingCharacters(in: .whitespaces)
        if let separator = remainder.range(of: " b/") {
            let left = String(remainder[..<separator.lowerBound])
            let right = String(remainder[remainder.index(after: separator.lowerBound)...])
            return (cleanPath(left), cleanPath(right))
        }
        let parts = remainder.split(separator: " ", maxSplits: 1).map { String($0) }
        if parts.count == 2 {
            return (cleanPath(parts[0]), cleanPath(parts[1]))
        }
        return (nil, nil)
    }

    private struct FileBuilder {
        var oldPath: String?
        var newPath: String?
        var status: AIDiffFileStatus = .modified
        var hunks: [AIDiffHunk] = []
        var isBinary = false
        var hasSeenOldHeader = false
        var hasSeenNewHeader = false

        var hasContent: Bool {
            oldPath != nil || newPath != nil || !hunks.isEmpty || isBinary
        }

        func build(index: Int) -> AIDiffFile {
            var resolvedStatus = status
            if oldPath == nil && newPath != nil {
                resolvedStatus = .added
            } else if oldPath != nil && newPath == nil {
                resolvedStatus = .deleted
            } else if let oldPath, let newPath, oldPath != newPath {
                resolvedStatus = .renamed
            }
            return AIDiffFile(
                id: "file-\(index)-\(resolvedStatus.rawValue)-\(newPath ?? oldPath ?? "untitled")",
                oldPath: oldPath,
                newPath: newPath,
                status: resolvedStatus,
                hunks: hunks,
                isBinary: isBinary
            )
        }
    }

    private struct HunkBuilder {
        let header: String
        let oldStart: Int
        let oldCount: Int
        let newStart: Int
        let newCount: Int
        let sectionHeading: String?

        var oldLine: Int
        var newLine: Int
        var remainingOld: Int
        var remainingNew: Int
        var lines: [AIDiffLine] = []

        init(
            header: String,
            oldStart: Int,
            oldCount: Int,
            newStart: Int,
            newCount: Int,
            sectionHeading: String?
        ) {
            self.header = header
            self.oldStart = oldStart
            self.oldCount = oldCount
            self.newStart = newStart
            self.newCount = newCount
            self.sectionHeading = sectionHeading
            self.oldLine = oldStart
            self.newLine = newStart
            self.remainingOld = oldCount
            self.remainingNew = newCount
        }

        var isExhausted: Bool {
            remainingOld <= 0 && remainingNew <= 0
        }

        mutating func appendAdded(_ text: String) {
            lines.append(AIDiffLine(
                id: "L\(lines.count)-add-\(newLine)",
                kind: .added,
                text: text,
                oldLineNumber: nil,
                newLineNumber: newLine
            ))
            newLine += 1
            remainingNew -= 1
        }

        mutating func appendRemoved(_ text: String) {
            lines.append(AIDiffLine(
                id: "L\(lines.count)-del-\(oldLine)",
                kind: .removed,
                text: text,
                oldLineNumber: oldLine,
                newLineNumber: nil
            ))
            oldLine += 1
            remainingOld -= 1
        }

        mutating func appendContext(_ text: String) {
            lines.append(AIDiffLine(
                id: "L\(lines.count)-ctx-\(oldLine)-\(newLine)",
                kind: .context,
                text: text,
                oldLineNumber: oldLine,
                newLineNumber: newLine
            ))
            oldLine += 1
            newLine += 1
            remainingOld -= 1
            remainingNew -= 1
        }

        mutating func appendMetadata(_ text: String) {
            lines.append(AIDiffLine(
                id: "L\(lines.count)-meta",
                kind: .metadata,
                text: text,
                oldLineNumber: nil,
                newLineNumber: nil
            ))
        }

        func build(fileIndex: Int, hunkIndex: Int) -> AIDiffHunk {
            AIDiffHunk(
                id: "file-\(fileIndex)-hunk-\(hunkIndex)-\(oldStart)-\(newStart)",
                header: header,
                oldStart: oldStart,
                oldCount: oldCount,
                newStart: newStart,
                newCount: newCount,
                sectionHeading: sectionHeading,
                lines: lines
            )
        }
    }
}

/// Color palette for unified diff rows and hunk headers.
public struct AIDiffPalette: Equatable, Sendable {
    public var addedBackground: Color
    public var addedAccent: Color
    public var removedBackground: Color
    public var removedAccent: Color
    public var hunkBackground: Color
    public var hunkAccent: Color

    public init(
        addedBackground: Color = Color.green.opacity(0.14),
        addedAccent: Color = .green,
        removedBackground: Color = Color.red.opacity(0.14),
        removedAccent: Color = .red,
        hunkBackground: Color = Color.accentColor.opacity(0.10),
        hunkAccent: Color = .accentColor
    ) {
        self.addedBackground = addedBackground
        self.addedAccent = addedAccent
        self.removedBackground = removedBackground
        self.removedAccent = removedAccent
        self.hunkBackground = hunkBackground
        self.hunkAccent = hunkAccent
    }
}

/// A native, Liquid Glass unified diff viewer with file path header, `+/-` counts,
/// hunk headers, dual line numbers, line-wrap toggle, and copy support.
public struct AIDiffView: View {
    private let files: [AIDiffFile]
    private let rawDiff: String
    private let palette: AIDiffPalette
    private let summary: AIDiffSummary

    @State private var showsLineNumbers: Bool
    @State private var isWrapped: Bool
    @State private var collapsedFileIDs: Set<String>
    @State private var isCopied = false
    @State private var copyTrigger = 0
    @State private var toggleTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 13
    @ScaledMetric(relativeTo: .caption2) private var lineNumberWidth: CGFloat = 30
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 12

    public init(
        _ unifiedDiff: String,
        filePath: String? = nil,
        showsLineNumbers: Bool = true,
        lineWrap: Bool = false,
        initiallyExpanded: Bool = true,
        palette: AIDiffPalette = AIDiffPalette()
    ) {
        var parsed = AIDiffParser.parse(unifiedDiff)
        if parsed.count == 1, parsed[0].oldPath == nil, parsed[0].newPath == nil, let filePath {
            parsed[0].oldPath = filePath
            parsed[0].newPath = filePath
        }
        self.init(
            files: parsed,
            rawDiff: unifiedDiff,
            showsLineNumbers: showsLineNumbers,
            lineWrap: lineWrap,
            initiallyExpanded: initiallyExpanded,
            palette: palette
        )
    }

    public init(
        files: [AIDiffFile],
        rawDiff: String? = nil,
        showsLineNumbers: Bool = true,
        lineWrap: Bool = false,
        initiallyExpanded: Bool = true,
        palette: AIDiffPalette = AIDiffPalette()
    ) {
        self.files = files
        self.rawDiff = rawDiff ?? Self.reconstructDiff(files)
        self.palette = palette
        self.summary = AIDiffParser.summarize(files)
        _showsLineNumbers = State(initialValue: showsLineNumbers)
        _isWrapped = State(initialValue: lineWrap)
        _collapsedFileIDs = State(initialValue: initiallyExpanded ? [] : Set(files.map { $0.id }))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if files.isEmpty {
                emptyState
            } else if files.count == 1, let file = files.first {
                singleFileHeader(file)
                if !collapsedFileIDs.contains(file.id) {
                    Rectangle().fill(theme.border).frame(height: 1)
                    fileDiffBody(file)
                }
            } else {
                multiFileHeader
                ForEach(files) { file in
                    Rectangle().fill(theme.border).frame(height: 1)
                    fileSectionSubheader(file)
                    if !collapsedFileIDs.contains(file.id) {
                        Rectangle().fill(theme.border.opacity(0.6)).frame(height: 1)
                        fileDiffBody(file)
                    }
                }
            }
        }
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
            value: collapsedFileIDs
        )
        .sensoryFeedback(.selection, trigger: toggleTrigger)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .onDisappear { resetTask?.cancel() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(files.isEmpty ? "Empty diff" : "Diff: \(summary.accessibilitySummary)")
    }

    // MARK: - Headers

    private var emptyState: some View {
        Text("No diff to display")
            .font(.footnote)
            .foregroundStyle(theme.muted)
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func singleFileHeader(_ file: AIDiffFile) -> some View {
        let isCollapsed = collapsedFileIDs.contains(file.id)
        return HStack(spacing: 8) {
            Button {
                toggleFile(file.id)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(theme.muted)
                        .rotationEffect(.degrees(isCollapsed ? 0 : 90))
                        .accessibilityHidden(true)

                    Image(systemName: file.status.systemName)
                        .font(.system(size: iconSize, weight: .medium))
                        .foregroundStyle(statusColor(file.status))
                        .accessibilityHidden(true)

                    Text(file.displayPath)
                        .font(.system(.footnote, design: .monospaced).weight(.semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .frame(minHeight: AIHIG.hitTargetSize(for: 0, minimum: theme.minimumInteractiveSize))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(file.accessibilitySummary)
            .accessibilityValue(isCollapsed ? "Collapsed" : "Expanded")
            .accessibilityHint(isCollapsed ? "Expands file diff" : "Collapses file diff")

            Spacer(minLength: 6)

            deltaBadges(additions: file.additions, deletions: file.deletions)
            toolbarControls
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .liquidGlassSurface(cornerRadius: 12)
    }

    private var multiFileHeader: some View {
        HStack(spacing: 8) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(theme.muted)
                .accessibilityHidden(true)

            Text("\(summary.fileCount) files changed")
                .font(.footnote.weight(.semibold))
                .lineLimit(1)

            Spacer(minLength: 8)

            deltaBadges(additions: summary.additions, deletions: summary.deletions)
            toolbarControls
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .liquidGlassSurface(cornerRadius: 12)
    }

    private func fileSectionSubheader(_ file: AIDiffFile) -> some View {
        let isCollapsed = collapsedFileIDs.contains(file.id)
        return Button {
            toggleFile(file.id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(theme.muted)
                    .rotationEffect(.degrees(isCollapsed ? 0 : 90))
                    .accessibilityHidden(true)

                Image(systemName: file.status.systemName)
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(statusColor(file.status))
                    .accessibilityHidden(true)

                Text(file.displayPath)
                    .font(.system(.footnote, design: .monospaced).weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: 8)

                if !file.isBinary {
                    deltaBadges(additions: file.additions, deletions: file.deletions)
                } else {
                    Text("Binary")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(theme.muted)
                }
            }
            .padding(.horizontal, padding)
            .frame(maxWidth: .infinity, minHeight: AIHIG.hitTargetSize(for: 0, minimum: theme.minimumInteractiveSize))
            .background(theme.surface)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(file.accessibilitySummary)
        .accessibilityValue(isCollapsed ? "Collapsed" : "Expanded")
        .accessibilityHint(isCollapsed ? "Expands file diff" : "Collapses file diff")
    }

    private func deltaBadges(additions: Int, deletions: Int) -> some View {
        HStack(spacing: 4) {
            if additions > 0 {
                Text("+\(additions)")
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(palette.addedAccent)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(palette.addedBackground, in: Capsule())
            }
            if deletions > 0 {
                Text("-\(deletions)")
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(palette.removedAccent)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(palette.removedBackground, in: Capsule())
            }
        }
        .accessibilityHidden(true)
    }

    private var toolbarControls: some View {
        HStack(spacing: 0) {
            toolbarButton(
                systemName: "text.justify.left",
                label: isWrapped ? "Disable line wrap" : "Wrap lines",
                value: isWrapped ? "On" : "Off",
                isActive: isWrapped
            ) {
                toggleTrigger += 1
                isWrapped.toggle()
            }

            toolbarButton(
                systemName: "number",
                label: showsLineNumbers ? "Hide line numbers" : "Show line numbers",
                value: showsLineNumbers ? "On" : "Off",
                isActive: showsLineNumbers
            ) {
                toggleTrigger += 1
                showsLineNumbers.toggle()
            }

            toolbarButton(
                systemName: isCopied ? "checkmark" : "doc.on.doc",
                label: isCopied ? "Copied diff" : "Copy diff",
                value: isCopied ? "Copied" : "Not copied",
                isActive: isCopied
            ) {
                copyDiff()
            }
        }
    }

    private func toolbarButton(
        systemName: String,
        label: String,
        value: String,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(isActive ? theme.accent : theme.muted)
                .frame(
                    minWidth: AIHIG.hitTargetSize(for: 0, minimum: theme.minimumInteractiveSize),
                    minHeight: AIHIG.hitTargetSize(for: 0, minimum: theme.minimumInteractiveSize)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }

    // MARK: - Hunks and Lines

    @ViewBuilder
    private func fileDiffBody(_ file: AIDiffFile) -> some View {
        if file.isBinary {
            Text("Binary file changed")
                .font(.footnote)
                .foregroundStyle(theme.muted)
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if file.hunks.isEmpty {
            Text("No line changes")
                .font(.footnote)
                .foregroundStyle(theme.muted)
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if isWrapped {
            hunksStack(file.hunks)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                hunksStack(file.hunks)
            }
        }
    }

    private func hunksStack(_ hunks: [AIDiffHunk]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(hunks) { hunk in
                hunkHeaderRow(hunk)
                ForEach(hunk.lines) { line in
                    diffLineRow(line)
                }
            }
        }
    }

    private func hunkHeaderRow(_ hunk: AIDiffHunk) -> some View {
        HStack(spacing: 8) {
            Text(hunk.header)
                .font(.system(.caption, design: .monospaced).weight(.medium))
                .foregroundStyle(palette.hunkAccent)
                .fixedSize(horizontal: !isWrapped, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, padding)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.hunkBackground)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Hunk header: \(hunk.header)")
    }

    private func diffLineRow(_ line: AIDiffLine) -> some View {
        HStack(alignment: .top, spacing: 6) {
            if showsLineNumbers {
                Text(line.oldLineNumber.map { "\($0)" } ?? "")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.muted)
                    .frame(minWidth: lineNumberWidth, alignment: .trailing)
                    .accessibilityHidden(true)

                Text(line.newLineNumber.map { "\($0)" } ?? "")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.muted)
                    .frame(minWidth: lineNumberWidth, alignment: .trailing)
                    .accessibilityHidden(true)
            }

            Text(line.kind.prefix)
                .font(.system(.footnote, design: .monospaced).weight(.semibold))
                .foregroundStyle(markerColor(for: line.kind))
                .frame(minWidth: 14, alignment: .center)
                .accessibilityHidden(true)

            Text(line.text.isEmpty ? " " : line.text)
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(line.kind == .metadata ? theme.muted : Color.primary)
                .fixedSize(horizontal: !isWrapped, vertical: true)
                .frame(maxWidth: isWrapped ? CGFloat.infinity : nil, alignment: .leading)
                .aiTextSelectionEnabled()

            if !isWrapped {
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(rowBackground(for: line.kind))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line.accessibilitySummary)
    }

    // MARK: - Helpers

    private func statusColor(_ status: AIDiffFileStatus) -> Color {
        switch status {
        case .modified: theme.accent
        case .added: palette.addedAccent
        case .deleted: palette.removedAccent
        case .renamed: .orange
        }
    }

    private func markerColor(for kind: AIDiffLineKind) -> Color {
        switch kind {
        case .added: palette.addedAccent
        case .removed: palette.removedAccent
        case .hunkHeader: palette.hunkAccent
        case .context, .metadata: theme.muted
        }
    }

    private func rowBackground(for kind: AIDiffLineKind) -> Color {
        switch kind {
        case .added: palette.addedBackground
        case .removed: palette.removedBackground
        case .hunkHeader: palette.hunkBackground
        case .context, .metadata: .clear
        }
    }

    private func toggleFile(_ id: String) {
        toggleTrigger += 1
        if collapsedFileIDs.contains(id) {
            collapsedFileIDs.remove(id)
        } else {
            collapsedFileIDs.insert(id)
        }
    }

    private func copyDiff() {
        AIPasteboard.copy(rawDiff)
        copyTrigger += 1
        isCopied = true
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            isCopied = false
        }
    }

    private static func reconstructDiff(_ files: [AIDiffFile]) -> String {
        var out: [String] = []
        for file in files {
            out.append("--- \(file.oldPath.map { "a/\($0)" } ?? "/dev/null")")
            out.append("+++ \(file.newPath.map { "b/\($0)" } ?? "/dev/null")")
            for hunk in file.hunks {
                out.append(hunk.header)
                for line in hunk.lines {
                    switch line.kind {
                    case .added: out.append("+\(line.text)")
                    case .removed: out.append("-\(line.text)")
                    case .context: out.append(" \(line.text)")
                    case .hunkHeader, .metadata: out.append(line.text)
                    }
                }
            }
        }
        return out.joined(separator: "\n")
    }
}

#if DEBUG
#Preview("Diff view") {
    let sampleDiff = """
    diff --git a/Sources/AIElementsSwift/AIElementsTheme.swift b/Sources/AIElementsSwift/AIElementsTheme.swift
    index 1a2b3c4..5d6e7f8 100644
    --- a/Sources/AIElementsSwift/AIElementsTheme.swift
    +++ b/Sources/AIElementsSwift/AIElementsTheme.swift
    @@ -14,7 +14,8 @@ public struct AIElementsTheme {
         public init(
             surface: Color = .primary.opacity(0.045),
             border: Color = .primary.opacity(0.10),
    -        accent: Color = .accentColor,
    +        accent: Color = .indigo,
             muted: Color = .secondary,
    +        glassCornerRadius: CGFloat = 16,
             minimumInteractiveSize: CGFloat = 44
         ) {
    """

    let multiDiff = """
    diff --git a/README.md b/README.md
    --- a/README.md
    +++ b/README.md
    @@ -1,3 +1,4 @@
     # AIElementsSwift
    +Native SwiftUI AI components.

     ## Install
    diff --git a/Sources/NewFeature.swift b/Sources/NewFeature.swift
    new file mode 100644
    --- /dev/null
    +++ b/Sources/NewFeature.swift
    @@ -0,0 +1,3 @@
    +import SwiftUI
    +
    +public struct NewFeature: Sendable {}
    """

    return ScrollView {
        VStack(spacing: 16) {
            AIDiffView(sampleDiff)
            AIDiffView(multiDiff)
        }
        .padding(24)
    }
    .frame(width: 620, height: 680)
}
#endif
