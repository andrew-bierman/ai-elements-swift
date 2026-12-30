import CoreFoundation
import Foundation
import SwiftUI

/// Immutable, deterministic JSON AST rendered by `AIJSONInspector`.
public enum AIJSONValue: Equatable, Sendable {
    case object([(key: String, value: AIJSONValue)])
    case array([AIJSONValue])
    case string(String)
    case number(String)
    case bool(Bool)
    case null

    public static func == (lhs: AIJSONValue, rhs: AIJSONValue) -> Bool {
        switch (lhs, rhs) {
        case (.null, .null):
            return true
        case (.bool(let a), .bool(let b)):
            return a == b
        case (.number(let a), .number(let b)):
            return a == b
        case (.string(let a), .string(let b)):
            return a == b
        case (.array(let a), .array(let b)):
            return a == b
        case (.object(let a), .object(let b)):
            guard a.count == b.count else { return false }
            for (left, right) in zip(a, b) {
                if left.key != right.key || left.value != right.value { return false }
            }
            return true
        default:
            return false
        }
    }

    public var kind: AIJSONValueKind {
        switch self {
        case .object: .object
        case .array: .array
        case .string: .string
        case .number: .number
        case .bool: .bool
        case .null: .null
        }
    }

    public var isContainer: Bool {
        switch self {
        case .object, .array: true
        case .string, .number, .bool, .null: false
        }
    }

    public var childCount: Int {
        switch self {
        case .object(let pairs): pairs.count
        case .array(let items): items.count
        case .string, .number, .bool, .null: 0
        }
    }

    /// Compact single-line representation for tree rows.
    public var compactPreview: String {
        switch self {
        case .object(let pairs):
            return pairs.isEmpty ? "{}" : "{\(pairs.count) \(pairs.count == 1 ? "key" : "keys")}"
        case .array(let items):
            return items.isEmpty ? "[]" : "[\(items.count) \(items.count == 1 ? "item" : "items")]"
        case .string(let text):
            let singleLine = text.replacingOccurrences(of: "\n", with: "\\n")
            if singleLine.count > 80 {
                return "\"\(singleLine.prefix(79))…\""
            }
            return "\"\(singleLine)\""
        case .number(let raw):
            return raw
        case .bool(let flag):
            return flag ? "true" : "false"
        case .null:
            return "null"
        }
    }
}

/// Type classification for tinting and filtering `AIJSONValue` nodes.
public enum AIJSONValueKind: String, CaseIterable, Equatable, Hashable, Sendable {
    case object
    case array
    case string
    case number
    case bool
    case null

    public var label: String {
        switch self {
        case .object: "Object"
        case .array: "Array"
        case .string: "String"
        case .number: "Number"
        case .bool: "Bool"
        case .null: "Null"
        }
    }
}

/// A flattened row ready for `LazyVStack` rendering inside `AIJSONInspector`.
public struct AIJSONTreeRow: Identifiable, Equatable, Sendable {
    public let path: String
    public let keyLabel: String?
    public let kind: AIJSONValueKind
    public let preview: String
    public let rawValueText: String
    public let depth: Int
    public let childCount: Int
    public let isExpandable: Bool
    public let isExpanded: Bool

    public var id: String { path }

    public init(
        path: String,
        keyLabel: String?,
        kind: AIJSONValueKind,
        preview: String,
        rawValueText: String,
        depth: Int,
        childCount: Int,
        isExpandable: Bool,
        isExpanded: Bool
    ) {
        self.path = path
        self.keyLabel = keyLabel
        self.kind = kind
        self.preview = preview
        self.rawValueText = rawValueText
        self.depth = depth
        self.childCount = childCount
        self.isExpandable = isExpandable
        self.isExpanded = isExpanded
    }
}

/// Summary statistics for a parsed JSON document.
public struct AIJSONStatistics: Equatable, Sendable {
    public let totalNodes: Int
    public let maxDepth: Int
    public let containerCount: Int
    public let leafCount: Int

    public init(totalNodes: Int, maxDepth: Int, containerCount: Int, leafCount: Int) {
        self.totalNodes = totalNodes
        self.maxDepth = maxDepth
        self.containerCount = containerCount
        self.leafCount = leafCount
    }
}

/// Pure, unit-testable JSON parser, JSONPath builder, and tree flattener for `AIJSONInspector`.
public enum AIJSONInspectorEngine {
    /// Parses any valid JSON document or fragment into a deterministic `AIJSONValue` tree
    /// with object keys sorted lexicographically.
    public static func parse(_ jsonString: String) -> AIJSONValue? {
        let trimmed = jsonString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else { return nil }
        guard let raw = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            return nil
        }
        return convert(raw)
    }

    private static func convert(_ raw: Any) -> AIJSONValue {
        if raw is NSNull {
            return .null
        }
        if let number = raw as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return .bool(number.boolValue)
            }
            return .number(number.stringValue)
        }
        if let text = raw as? String {
            return .string(text)
        }
        if let array = raw as? [Any] {
            return .array(array.map { convert($0) })
        }
        if let dict = raw as? [String: Any] {
            let sorted = dict.keys.sorted().map { key in
                (key: key, value: convert(dict[key] as Any))
            }
            return .object(sorted)
        }
        return .null
    }

    /// Builds a JSONPath child segment for an object key, quoting keys that require bracket notation.
    public static func childPath(parent: String, key: String) -> String {
        let isSimpleIdentifier = !key.isEmpty && key.allSatisfy { ch in
            ch.isASCII && (ch.isLetter || ch.isNumber || ch == "_" || ch == "-")
        } && !(key.first?.isNumber ?? false)
        if isSimpleIdentifier {
            return "\(parent).\(key)"
        }
        let escaped = key.replacingOccurrences(of: "\"", with: "\\\"")
        return "\(parent)[\"\(escaped)\"]"
    }

    /// Builds a JSONPath child segment for an array index.
    public static func childPath(parent: String, index: Int) -> String {
        "\(parent)[\(index)]"
    }

    /// Collects expandable container paths up to `maxDepth` (0-indexed; root is depth 0).
    public static func expandablePaths(in root: AIJSONValue, maxDepth: Int = 2) -> Set<String> {
        var paths = Set<String>()
        func walk(_ node: AIJSONValue, path: String, depth: Int) {
            guard node.childCount > 0, depth <= maxDepth else { return }
            paths.insert(path)
            switch node {
            case .object(let pairs):
                for (key, value) in pairs {
                    walk(value, path: childPath(parent: path, key: key), depth: depth + 1)
                }
            case .array(let items):
                for (index, value) in items.enumerated() {
                    walk(value, path: childPath(parent: path, index: index), depth: depth + 1)
                }
            default:
                break
            }
        }
        walk(root, path: "$", depth: 0)
        return paths
    }

    /// Computes node count and maximum depth of a JSON value tree.
    public static func statistics(of root: AIJSONValue) -> AIJSONStatistics {
        var total = 0
        var containers = 0
        var leaves = 0
        var maxDepth = 0

        func walk(_ node: AIJSONValue, depth: Int) {
            total += 1
            if depth > maxDepth { maxDepth = depth }
            switch node {
            case .object(let pairs):
                containers += 1
                for (_, value) in pairs { walk(value, depth: depth + 1) }
            case .array(let items):
                containers += 1
                for value in items { walk(value, depth: depth + 1) }
            case .string, .number, .bool, .null:
                leaves += 1
            }
        }

        walk(root, depth: 0)
        return AIJSONStatistics(
            totalNodes: total,
            maxDepth: maxDepth,
            containerCount: containers,
            leafCount: leaves
        )
    }

    /// Flattens `root` into pre-order rows honoring `expandedPaths` and optional case-insensitive search `query`.
    /// When `query` is non-empty, matching nodes and their ancestor containers are automatically expanded.
    public static func flatten(
        _ root: AIJSONValue,
        expandedPaths: Set<String>,
        query: String = ""
    ) -> [AIJSONTreeRow] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.isEmpty {
            var rows: [AIJSONTreeRow] = []
            walkUnfiltered(root, path: "$", keyLabel: nil, depth: 0, expandedPaths: expandedPaths, into: &rows)
            return rows
        }

        return walkFiltered(root, path: "$", keyLabel: nil, depth: 0, query: trimmed)
    }

    private static func walkUnfiltered(
        _ node: AIJSONValue,
        path: String,
        keyLabel: String?,
        depth: Int,
        expandedPaths: Set<String>,
        into rows: inout [AIJSONTreeRow]
    ) {
        let expandable = node.childCount > 0
        let expanded = expandable && expandedPaths.contains(path)
        rows.append(
            AIJSONTreeRow(
                path: path,
                keyLabel: keyLabel,
                kind: node.kind,
                preview: node.compactPreview,
                rawValueText: rawText(for: node),
                depth: depth,
                childCount: node.childCount,
                isExpandable: expandable,
                isExpanded: expanded
            )
        )
        guard expanded else { return }
        switch node {
        case .object(let pairs):
            for (key, value) in pairs {
                walkUnfiltered(
                    value,
                    path: childPath(parent: path, key: key),
                    keyLabel: key,
                    depth: depth + 1,
                    expandedPaths: expandedPaths,
                    into: &rows
                )
            }
        case .array(let items):
            for (index, value) in items.enumerated() {
                walkUnfiltered(
                    value,
                    path: childPath(parent: path, index: index),
                    keyLabel: "[\(index)]",
                    depth: depth + 1,
                    expandedPaths: expandedPaths,
                    into: &rows
                )
            }
        default:
            break
        }
    }

    private static func walkFiltered(
        _ node: AIJSONValue,
        path: String,
        keyLabel: String?,
        depth: Int,
        query: String
    ) -> [AIJSONTreeRow] {
        let selfMatches = (keyLabel?.lowercased().contains(query) ?? false)
            || path.lowercased().contains(query)
            || rawText(for: node).lowercased().contains(query)

        var childRows: [AIJSONTreeRow] = []
        switch node {
        case .object(let pairs):
            for (key, value) in pairs {
                childRows.append(contentsOf: walkFiltered(
                    value,
                    path: childPath(parent: path, key: key),
                    keyLabel: key,
                    depth: depth + 1,
                    query: query
                ))
            }
        case .array(let items):
            for (index, value) in items.enumerated() {
                childRows.append(contentsOf: walkFiltered(
                    value,
                    path: childPath(parent: path, index: index),
                    keyLabel: "[\(index)]",
                    depth: depth + 1,
                    query: query
                ))
            }
        default:
            break
        }

        guard selfMatches || !childRows.isEmpty else { return [] }
        let expandable = node.childCount > 0
        let row = AIJSONTreeRow(
            path: path,
            keyLabel: keyLabel,
            kind: node.kind,
            preview: node.compactPreview,
            rawValueText: rawText(for: node),
            depth: depth,
            childCount: node.childCount,
            isExpandable: expandable,
            isExpanded: !childRows.isEmpty
        )
        return [row] + childRows
    }

    private static func rawText(for node: AIJSONValue) -> String {
        switch node {
        case .string(let s): s
        case .number(let n): n
        case .bool(let b): b ? "true" : "false"
        case .null: "null"
        case .object, .array: node.compactPreview
        }
    }
}

/// Interactive, searchable Liquid Glass JSON tree inspector for tool payloads,
/// MCP responses, and structured model outputs.
public struct AIJSONInspector: View {
    private let title: String
    private let rawJSON: String
    private let parsedRoot: AIJSONValue?
    private let stats: AIJSONStatistics?
    private let allExpandablePaths: Set<String>

    @State private var expandedPaths: Set<String>
    @State private var searchQuery = ""
    @State private var copiedLabel: String?
    @State private var interactionTrigger = 0
    @State private var copyTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 12
    @ScaledMetric(relativeTo: .footnote) private var indentStep: CGFloat = 14

    public init(
        _ jsonString: String,
        title: String = "JSON",
        initialExpandDepth: Int = 2
    ) {
        self.title = title
        self.rawJSON = jsonString
        let root = AIJSONInspectorEngine.parse(jsonString)
        self.parsedRoot = root
        self.stats = root.map { AIJSONInspectorEngine.statistics(of: $0) }
        self.allExpandablePaths = root.map { AIJSONInspectorEngine.expandablePaths(in: $0, maxDepth: 64) } ?? []
        let initial = root.map { AIJSONInspectorEngine.expandablePaths(in: $0, maxDepth: initialExpandDepth) } ?? []
        _expandedPaths = State(initialValue: initial)
    }

    private var rows: [AIJSONTreeRow] {
        guard let parsedRoot else { return [] }
        return AIJSONInspectorEngine.flatten(parsedRoot, expandedPaths: expandedPaths, query: searchQuery)
    }

    private var areAllExpanded: Bool {
        !allExpandablePaths.isEmpty && allExpandablePaths.isSubset(of: expandedPaths)
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                if parsedRoot != nil {
                    Divider().overlay(theme.border)
                    searchBar
                }
                Divider().overlay(theme.border)
                treeContent
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil, value: copiedLabel)
        .sensoryFeedback(.selection, trigger: interactionTrigger)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .onDisappear { resetTask?.cancel() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title) inspector")
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "curlybraces")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.accent)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                if let stats {
                    Text("\(stats.totalNodes) nodes · depth \(stats.maxDepth)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(theme.muted)
                }
            }

            Spacer(minLength: 6)

            if let copiedLabel {
                Text(copiedLabel)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.green)
                    .transition(.opacity)
            }

            if !allExpandablePaths.isEmpty {
                Button {
                    interactionTrigger += 1
                    expandedPaths = areAllExpanded ? ["$"] : allExpandablePaths
                } label: {
                    Image(systemName: areAllExpanded ? "rectangle.compress.vertical" : "rectangle.expand.vertical")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.muted)
                        .frame(
                            minWidth: theme.minimumInteractiveSize,
                            minHeight: theme.minimumInteractiveSize
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(areAllExpanded ? "Collapse all JSON nodes" : "Expand all JSON nodes")
            }

            Button {
                copyText(rawJSON, label: "JSON copied")
            } label: {
                AIIcon(copiedLabel == "JSON copied" ? .check : .copy, size: 13)
                    .foregroundStyle(copiedLabel == "JSON copied" ? .green : theme.muted)
                    .frame(
                        minWidth: theme.minimumInteractiveSize,
                        minHeight: theme.minimumInteractiveSize
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Copy raw JSON")
        }
        .padding(.leading, padding)
        .padding(.trailing, 4)
        .frame(minHeight: theme.minimumInteractiveSize)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            AIIcon(.search, size: 13)
                .foregroundStyle(theme.muted)
                .accessibilityHidden(true)
            TextField("Filter keys, paths, or values…", text: $searchQuery)
                .aiPlainTextFieldStyle()
                .font(.footnote)
            if !searchQuery.isEmpty {
                Button {
                    searchQuery = ""
                } label: {
                    AIIcon(.x, size: 12)
                        .foregroundStyle(theme.muted)
                        .frame(
                            minWidth: theme.minimumInteractiveSize,
                            minHeight: theme.minimumInteractiveSize
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear JSON filter")
            }
        }
        .padding(.horizontal, padding)
        .frame(minHeight: theme.minimumInteractiveSize)
    }

    @ViewBuilder
    private var treeContent: some View {
        if parsedRoot == nil {
            VStack(alignment: .leading, spacing: 6) {
                Text("Invalid JSON payload")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.orange)
                Text(verbatim: rawJSON)
                    .font(.caption.monospaced())
                    .foregroundStyle(theme.muted)
                    .lineLimit(6)
                    .aiTextSelectionEnabled()
            }
            .padding(padding)
        } else if rows.isEmpty {
            Text("No matching keys or values")
                .font(.footnote)
                .foregroundStyle(theme.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
        } else {
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(rows) { row in
                    jsonRow(row)
                }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
        }
    }

    private func jsonRow(_ row: AIJSONTreeRow) -> some View {
        HStack(spacing: 6) {
            if row.isExpandable {
                Button {
                    interactionTrigger += 1
                    if expandedPaths.contains(row.path) {
                        expandedPaths.remove(row.path)
                    } else {
                        expandedPaths.insert(row.path)
                    }
                } label: {
                    AIIcon(row.isExpanded ? .chevronDown : .chevronRight, size: 11)
                        .foregroundStyle(theme.muted)
                        .frame(minWidth: 24, minHeight: theme.minimumInteractiveSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(row.isExpanded ? "Collapse" : "Expand") \(row.keyLabel ?? "root")")
            } else {
                Spacer().frame(width: 20)
            }

            if let keyLabel = row.keyLabel {
                Text(keyLabel)
                    .font(.caption.monospaced().weight(.semibold))
                    .foregroundStyle(.primary)
                Text(":")
                    .font(.caption.monospaced())
                    .foregroundStyle(theme.muted)
            } else {
                Text("$")
                    .font(.caption.monospaced().weight(.semibold))
                    .foregroundStyle(theme.muted)
            }

            Text(row.preview)
                .font(.caption.monospaced())
                .foregroundStyle(color(for: row.kind))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 6)

            Button {
                copyText(row.path, label: "Path copied")
            } label: {
                Text(row.kind.label)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(theme.muted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(theme.surface, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Copy JSON path \(row.path)")
        }
        .padding(.leading, CGFloat(row.depth) * indentStep)
        .padding(.trailing, 6)
        .frame(minHeight: 30)
    }

    private func color(for kind: AIJSONValueKind) -> Color {
        switch kind {
        case .string: .green
        case .number: .orange
        case .bool: .purple
        case .null: theme.muted
        case .object, .array: theme.accent
        }
    }

    private func copyText(_ text: String, label: String) {
        AIPasteboard.copy(text)
        copyTrigger += 1
        copiedLabel = label
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.8))
            guard !Task.isCancelled else { return }
            copiedLabel = nil
        }
    }
}

#if DEBUG
#Preview("JSON inspector") {
    ScrollView {
        AIJSONInspector(
            """
            {
              "model": "claude-sonnet-4-6",
              "usage": {
                "input_tokens": 12400,
                "cached": true,
                "cost_usd": 0.0185
              },
              "tools": ["search_files", "run_tests"],
              "error": null
            }
            """,
            title: "Tool response payload"
        )
        .padding(16)
    }
    .frame(width: 440, height: 460)
}
#endif
