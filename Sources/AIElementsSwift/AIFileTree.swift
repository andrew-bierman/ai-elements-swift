import SwiftUI

/// Whether a node in `AIFileTree` represents a directory or a file.
public enum AIFileNodeKind: String, Equatable, Hashable, Sendable {
    case directory
    case file
}

/// A node in a hierarchical file/directory tree.
public struct AIFileNode: Identifiable, Equatable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var path: String
    public var kind: AIFileNodeKind
    public var children: [AIFileNode]
    public var badge: String?

    public var isDirectory: Bool { kind == .directory }

    public init(
        id: String? = nil,
        name: String,
        path: String? = nil,
        kind: AIFileNodeKind = .file,
        children: [AIFileNode] = [],
        badge: String? = nil
    ) {
        let resolvedPath = path ?? name
        self.id = id ?? resolvedPath
        self.name = name
        self.path = resolvedPath
        self.kind = kind
        self.children = children
        self.badge = badge
    }

    /// Creates a directory node.
    public static func directory(
        _ name: String,
        path: String? = nil,
        badge: String? = nil,
        children: [AIFileNode] = []
    ) -> AIFileNode {
        AIFileNode(
            name: name,
            path: path ?? name,
            kind: .directory,
            children: children,
            badge: badge
        )
    }

    /// Creates a file node.
    public static func file(
        _ name: String,
        path: String? = nil,
        badge: String? = nil
    ) -> AIFileNode {
        AIFileNode(
            name: name,
            path: path ?? name,
            kind: .file,
            children: [],
            badge: badge
        )
    }
}

/// A flattened row produced by `AIFileTreeHelper.flatten(_:expandedIDs:forceExpandAll:)`.
public struct AIFileTreeRow: Identifiable, Equatable, Sendable {
    public var id: String { node.id }
    public let node: AIFileNode
    public let depth: Int
    public let isExpanded: Bool

    public init(node: AIFileNode, depth: Int, isExpanded: Bool) {
        self.node = node
        self.depth = depth
        self.isExpanded = isExpanded
    }
}

/// Pure SF Symbol mapping for file names and directories.
public enum AIFileIcon {
    /// Lowercased file extension, or empty string when none is present.
    public static func fileExtension(for name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let dot = trimmed.lastIndex(of: "."), dot != trimmed.startIndex else {
            return ""
        }
        return String(trimmed[trimmed.index(after: dot)...]).lowercased()
    }

    /// Maps a file or directory name to a system SF Symbol name.
    public static func systemName(for name: String, isDirectory: Bool, isExpanded: Bool = false) -> String {
        if isDirectory {
            return isExpanded ? "folder.fill" : "folder"
        }

        let lower = name.lowercased()
        if lower == "package.resolved" || lower.hasSuffix(".lock") || lower == ".gitignore" || lower == ".env" {
            return "lock.doc"
        }
        if lower == "dockerfile" || lower == "makefile" {
            return "terminal"
        }

        switch fileExtension(for: name) {
        case "swift":
            return "swift"
        case "js", "jsx", "ts", "tsx", "mjs", "cjs", "json", "yaml", "yml", "toml":
            return "curlybraces"
        case "html", "css", "scss", "xml", "svg":
            return "chevron.left.forwardslash.chevron.right"
        case "py", "rb", "go", "rs", "java", "kt", "c", "cpp", "h", "hpp", "sh", "zsh", "bash":
            return "terminal"
        case "md", "markdown", "txt", "rst", "log":
            return "doc.text"
        case "pdf":
            return "doc.richtext"
        case "csv", "tsv":
            return "tablecells"
        case "png", "jpg", "jpeg", "gif", "webp", "heic", "ico":
            return "photo"
        case "mp4", "mov", "webm":
            return "film"
        case "mp3", "wav", "m4a", "aac":
            return "music.note"
        case "zip", "tar", "gz", "tgz":
            return "archivebox"
        case "plist", "xcconfig", "entitlements":
            return "gearshape"
        default:
            return "doc"
        }
    }
}

/// Pure, testable tree construction, filtering, and flattening helpers for `AIFileTree`.
public enum AIFileTreeHelper {
    /// Builds a sorted hierarchical tree from flat POSIX-style paths.
    /// Directories sort before files, and siblings sort case-insensitively by name.
    public static func buildTree(from paths: [String]) -> [AIFileNode] {
        final class Builder {
            var children: [String: Builder] = [:]
            var isDirectory = false
        }

        let root = Builder()
        for rawPath in paths {
            let parts = rawPath
                .split(separator: "/")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            guard !parts.isEmpty else { continue }

            var current = root
            for (index, part) in parts.enumerated() {
                let child = current.children[part] ?? Builder()
                if index < parts.count - 1 {
                    child.isDirectory = true
                }
                current.children[part] = child
                current = child
            }
        }

        func materialize(_ builder: Builder, prefix: String) -> [AIFileNode] {
            builder.children.sorted { lhs, rhs in
                if lhs.value.isDirectory != rhs.value.isDirectory { return lhs.value.isDirectory }
                return lhs.key.localizedCaseInsensitiveCompare(rhs.key) == .orderedAscending
            }.map { name, child in
                let path = prefix.isEmpty ? name : "\(prefix)/\(name)"
                if child.isDirectory {
                    return AIFileNode(
                        id: path,
                        name: name,
                        path: path,
                        kind: .directory,
                        children: materialize(child, prefix: path)
                    )
                } else {
                    return AIFileNode(id: path, name: name, path: path, kind: .file)
                }
            }
        }

        return materialize(root, prefix: "")
    }

    /// Filters a tree by a case-insensitive substring query against node name or path.
    /// Directories with matching descendants are preserved with only their matching descendants;
    /// directories whose own name matches with no matching descendants keep their children.
    public static func filter(_ nodes: [AIFileNode], query: String) -> [AIFileNode] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nodes }
        return filterTrimmed(nodes, query: trimmed)
    }

    private static func filterTrimmed(_ nodes: [AIFileNode], query: String) -> [AIFileNode] {
        nodes.compactMap { node in
            let selfMatches = node.name.localizedCaseInsensitiveContains(query)
                || node.path.localizedCaseInsensitiveContains(query)

            if node.isDirectory {
                let filteredChildren = filterTrimmed(node.children, query: query)
                if !filteredChildren.isEmpty {
                    var copy = node
                    copy.children = filteredChildren
                    return copy
                }
                if selfMatches {
                    return node
                }
                return nil
            } else {
                return selfMatches ? node : nil
            }
        }
    }

    /// Flattens visible nodes in depth-first pre-order.
    public static func flatten(
        _ nodes: [AIFileNode],
        expandedIDs: Set<String>,
        forceExpandAll: Bool = false
    ) -> [AIFileTreeRow] {
        var rows: [AIFileTreeRow] = []

        func walk(_ list: [AIFileNode], depth: Int) {
            for node in list {
                let expanded = node.isDirectory && (forceExpandAll || expandedIDs.contains(node.id))
                rows.append(AIFileTreeRow(node: node, depth: depth, isExpanded: expanded))
                if expanded {
                    walk(node.children, depth: depth + 1)
                }
            }
        }

        walk(nodes, depth: 0)
        return rows
    }

    /// Counts total files and directories in the tree.
    public static func countNodes(_ nodes: [AIFileNode]) -> (files: Int, directories: Int) {
        var files = 0
        var directories = 0
        for node in nodes {
            if node.isDirectory {
                directories += 1
                let nested = countNodes(node.children)
                files += nested.files
                directories += nested.directories
            } else {
                files += 1
            }
        }
        return (files, directories)
    }

    /// Collects the IDs of all directory nodes in the tree.
    public static func allDirectoryIDs(in nodes: [AIFileNode]) -> Set<String> {
        var ids = Set<String>()
        for node in nodes where node.isDirectory {
            ids.insert(node.id)
            ids.formUnion(allDirectoryIDs(in: node.children))
        }
        return ids
    }
}

/// A native, collapsible hierarchical file and directory explorer.
public struct AIFileTree: View {
    private let nodes: [AIFileNode]
    private let title: String
    private let showsSearch: Bool
    private let externalSelection: Binding<String?>?
    private let onSelect: ((AIFileNode) -> Void)?
    private let nodeCounts: (files: Int, directories: Int)
    private let allDirectoryIDs: Set<String>

    @State private var expandedIDs: Set<String>
    @State private var internalSelection: String?
    @State private var searchQuery = ""
    @State private var interactionTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 14
    @ScaledMetric(relativeTo: .footnote) private var indentStep: CGFloat = 16

    public init(
        _ nodes: [AIFileNode],
        title: String = "Files",
        showsSearch: Bool = true,
        initiallyExpandedIDs: Set<String>? = nil,
        selectedPath: Binding<String?>? = nil,
        onSelect: ((AIFileNode) -> Void)? = nil
    ) {
        self.nodes = nodes
        self.title = title
        self.showsSearch = showsSearch
        self.externalSelection = selectedPath
        self.onSelect = onSelect
        self.nodeCounts = AIFileTreeHelper.countNodes(nodes)
        self.allDirectoryIDs = AIFileTreeHelper.allDirectoryIDs(in: nodes)
        let defaultExpanded = initiallyExpandedIDs ?? Set(nodes.filter(\.isDirectory).map(\.id))
        _expandedIDs = State(initialValue: defaultExpanded)
    }

    /// Convenience initializer accepting flat POSIX paths.
    public init(
        paths: [String],
        title: String = "Files",
        showsSearch: Bool = true,
        selectedPath: Binding<String?>? = nil,
        onSelect: ((AIFileNode) -> Void)? = nil
    ) {
        self.init(
            AIFileTreeHelper.buildTree(from: paths),
            title: title,
            showsSearch: showsSearch,
            selectedPath: selectedPath,
            onSelect: onSelect
        )
    }

    private var activeSelection: String? {
        externalSelection?.wrappedValue ?? internalSelection
    }

    private var filteredNodes: [AIFileNode] {
        AIFileTreeHelper.filter(nodes, query: searchQuery)
    }

    private var isFiltering: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var visibleRows: [AIFileTreeRow] {
        AIFileTreeHelper.flatten(filteredNodes, expandedIDs: expandedIDs, forceExpandAll: isFiltering)
    }

    private var areAllExpanded: Bool {
        !allDirectoryIDs.isEmpty && allDirectoryIDs.isSubset(of: expandedIDs)
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                if showsSearch {
                    Rectangle().fill(theme.border).frame(height: 1)
                    searchBar
                }
                Rectangle().fill(theme.border).frame(height: 1)
                treeContent
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .sensoryFeedback(.selection, trigger: interactionTrigger)
    }

    // MARK: - Subviews

    private var header: some View {
        let counts = nodeCounts
        return HStack(spacing: 8) {
            Image(systemName: "folder")
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(theme.muted)
                .accessibilityHidden(true)

            Text(title)
                .font(.footnote.weight(.semibold))
                .lineLimit(1)

            Text("\(counts.files) \(counts.files == 1 ? "file" : "files")")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(theme.muted)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(theme.border.opacity(0.6), in: Capsule())

            Spacer(minLength: 8)

            if !allDirectoryIDs.isEmpty && !isFiltering {
                Button {
                    toggleExpandAll()
                } label: {
                    Image(systemName: areAllExpanded ? "rectangle.compress.vertical" : "rectangle.expand.vertical")
                        .font(.system(size: iconSize, weight: .medium))
                        .foregroundStyle(theme.muted)
                        .frame(
                            minWidth: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize),
                            minHeight: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(areAllExpanded ? "Collapse all folders" : "Expand all folders")
                .accessibilityHint("Toggles expansion for all directories in the tree")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            AIIcon(.search, size: iconSize)
                .foregroundStyle(theme.muted)
            TextField("Filter files…", text: $searchQuery)
                .font(.footnote)
                .aiPlainTextFieldStyle()
                .accessibilityLabel("Filter files")
            if !searchQuery.isEmpty {
                Button {
                    searchQuery = ""
                    interactionTrigger += 1
                } label: {
                    AIIcon(.circleX, size: iconSize)
                        .foregroundStyle(theme.muted)
                        .frame(
                            minWidth: AIHIG.hitTargetSize(for: 24, minimum: theme.minimumInteractiveSize),
                            minHeight: AIHIG.hitTargetSize(for: 24, minimum: theme.minimumInteractiveSize)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear filter")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var treeContent: some View {
        if visibleRows.isEmpty {
            VStack(spacing: 6) {
                AIIcon(.search, size: 18)
                    .foregroundStyle(theme.muted)
                Text(isFiltering ? "No matching files" : "No files")
                    .font(.footnote)
                    .foregroundStyle(theme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        } else {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(visibleRows) { row in
                    rowView(row)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func rowView(_ row: AIFileTreeRow) -> some View {
        let isSelected = activeSelection == row.node.path
        let symbol = AIFileIcon.systemName(
            for: row.node.name,
            isDirectory: row.node.isDirectory,
            isExpanded: row.isExpanded
        )

        return Button {
            handleTap(row.node)
        } label: {
            HStack(spacing: 6) {
                if row.depth > 0 {
                    Color.clear
                        .frame(width: CGFloat(row.depth) * indentStep, height: 1)
                }

                if row.node.isDirectory {
                    Image(systemName: "chevron.right")
                        .font(.system(size: max(10, iconSize - 3), weight: .semibold))
                        .foregroundStyle(theme.muted)
                        .rotationEffect(.degrees(row.isExpanded ? 90 : 0))
                        .frame(width: 12)
                } else {
                    Color.clear.frame(width: 12, height: 1)
                }

                Image(systemName: symbol)
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(row.node.isDirectory ? theme.accent : theme.muted)
                    .frame(width: 18)
                    .accessibilityHidden(true)

                Text(row.node.name)
                    .font(.footnote)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: 8)

                if let badge = row.node.badge, !badge.isEmpty {
                    Text(badge)
                        .font(.caption2.weight(.semibold).monospaced())
                        .foregroundStyle(theme.muted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(theme.border.opacity(0.6), in: Capsule())
                }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: AIHIG.hitTargetSize(for: 32, minimum: theme.minimumInteractiveSize))
            .background(isSelected ? theme.accent.opacity(0.14) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil,
            value: expandedIDs
        )
        .accessibilityLabel(rowAccessibilityLabel(row))
        .accessibilityHint(row.node.isDirectory ? "Toggles folder contents" : "Selects file")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    // MARK: - Actions & Helpers

    private func handleTap(_ node: AIFileNode) {
        interactionTrigger += 1
        if node.isDirectory {
            if expandedIDs.contains(node.id) {
                expandedIDs.remove(node.id)
            } else {
                expandedIDs.insert(node.id)
            }
        }
        if let externalSelection {
            externalSelection.wrappedValue = node.path
        } else {
            internalSelection = node.path
        }
        onSelect?(node)
    }

    private func toggleExpandAll() {
        interactionTrigger += 1
        let all = allDirectoryIDs
        if areAllExpanded {
            expandedIDs.removeAll()
        } else {
            expandedIDs = all
        }
    }

    private func rowAccessibilityLabel(_ row: AIFileTreeRow) -> String {
        var parts: [String] = []
        if row.node.isDirectory {
            parts.append("Folder \(row.node.name)")
            parts.append(row.isExpanded ? "expanded" : "collapsed")
        } else {
            parts.append("File \(row.node.name)")
        }
        if let badge = row.node.badge, !badge.isEmpty {
            parts.append("badge \(badge)")
        }
        return parts.joined(separator: ", ")
    }
}

#if DEBUG
#Preview("File tree") {
    let nodes: [AIFileNode] = [
        .directory("Sources", children: [
            .directory("AIElementsSwift", children: [
                .file("AIFileTree.swift", path: "Sources/AIElementsSwift/AIFileTree.swift", badge: "A"),
                .file("AITestResults.swift", path: "Sources/AIElementsSwift/AITestResults.swift", badge: "A"),
                .file("AIElementsTheme.swift", path: "Sources/AIElementsSwift/AIElementsTheme.swift", badge: "M")
            ])
        ]),
        .directory("Tests", children: [
            .file("FileTreeTestResultsTests.swift", path: "Tests/FileTreeTestResultsTests.swift", badge: "A")
        ]),
        .file("Package.swift", badge: "M"),
        .file("README.md")
    ]
    return AIFileTree(nodes, title: "ai-elements-swift")
        .padding(24)
        .frame(width: 420)
}
#endif
