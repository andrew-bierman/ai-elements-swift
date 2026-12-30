import SwiftUI

/// JSON Schema primitive/container type rendered by `AISchemaDisplay`.
public enum AISchemaValueType: String, Equatable, Hashable, Sendable, CaseIterable {
    case string
    case integer
    case number
    case boolean
    case object
    case array
    case null
    case any

    public var label: String { rawValue }

    public static func parse(_ raw: String?) -> Self {
        guard let raw = raw?.lowercased() else { return .any }
        return Self(rawValue: raw) ?? .any
    }
}

/// A structured schema field with optional nested properties (for objects/arrays).
public struct AISchemaProperty: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let type: AISchemaValueType
    public let isRequired: Bool
    public let description: String?
    public let defaultValue: String?
    public let enumValues: [String]
    public let children: [AISchemaProperty]

    public init(
        id: String? = nil,
        name: String,
        type: AISchemaValueType,
        isRequired: Bool = false,
        description: String? = nil,
        defaultValue: String? = nil,
        enumValues: [String] = [],
        children: [AISchemaProperty] = []
    ) {
        self.id = id ?? name
        self.name = name
        self.type = type
        self.isRequired = isRequired
        self.description = description
        self.defaultValue = defaultValue
        self.enumValues = enumValues
        self.children = children
    }
}

/// Flattened schema row used for rendering and deterministic unit testing.
public struct AISchemaFlatField: Identifiable, Equatable, Sendable {
    public let property: AISchemaProperty
    public let depth: Int

    public var id: String { property.id }

    public init(property: AISchemaProperty, depth: Int) {
        self.property = property
        self.depth = depth
    }
}

/// Summary statistics for a schema tree.
public struct AISchemaSummary: Equatable, Sendable {
    public let totalFields: Int
    public let requiredCount: Int
    public let optionalCount: Int
    public let maxDepth: Int

    public init(totalFields: Int, requiredCount: Int, optionalCount: Int, maxDepth: Int) {
        self.totalFields = totalFields
        self.requiredCount = requiredCount
        self.optionalCount = optionalCount
        self.maxDepth = maxDepth
    }

    public var headline: String {
        guard totalFields > 0 else { return "No fields" }
        let noun = totalFields == 1 ? "1 field" : "\(totalFields) fields"
        if requiredCount > 0 {
            return "\(noun) · \(requiredCount) required"
        }
        return noun
    }
}

/// Pure JSON Schema parser and tree inspection helpers for `AISchemaDisplay`.
public enum AISchemaParser {
    /// Parses a JSON Schema object string into deterministic `AISchemaProperty` trees
    /// (required fields first, then alphabetical by field name).
    public static func parse(json: String) -> [AISchemaProperty]? {
        guard let data = json.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }
        return parseObjectSchema(root, pathPrefix: "")
    }

    /// Flattens a nested schema tree into depth-first pre-order rows.
    public static func flattened(
        _ properties: [AISchemaProperty],
        depth: Int = 0,
        requiredOnly: Bool = false
    ) -> [AISchemaFlatField] {
        var result: [AISchemaFlatField] = []
        for property in properties {
            let childRows = flattened(property.children, depth: depth + 1, requiredOnly: requiredOnly)
            if !requiredOnly || property.isRequired || !childRows.isEmpty {
                result.append(AISchemaFlatField(property: property, depth: depth))
                result.append(contentsOf: childRows)
            }
        }
        return result
    }

    /// Computes field counts and maximum nesting depth.
    public static func summarize(_ properties: [AISchemaProperty]) -> AISchemaSummary {
        let rows = flattened(properties)
        let required = rows.filter { $0.property.isRequired }.count
        let maxDepth = rows.map(\.depth).max() ?? 0
        return AISchemaSummary(
            totalFields: rows.count,
            requiredCount: required,
            optionalCount: rows.count - required,
            maxDepth: maxDepth
        )
    }

    private static func parseObjectSchema(_ dict: [String: Any], pathPrefix: String) -> [AISchemaProperty] {
        guard let props = dict["properties"] as? [String: Any] else { return [] }
        let requiredSet = Set((dict["required"] as? [String]) ?? [])

        var parsed: [AISchemaProperty] = []
        for (name, rawValue) in props {
            guard let schema = rawValue as? [String: Any] else { continue }
            let id = pathPrefix.isEmpty ? name : "\(pathPrefix).\(name)"
            let typeString: String?
            if let str = schema["type"] as? String {
                typeString = str
            } else if let list = schema["type"] as? [String] {
                typeString = list.first { $0 != "null" } ?? list.first
            } else {
                typeString = nil
            }
            let valueType = AISchemaValueType.parse(typeString)
            let description = schema["description"] as? String
            let defaultValue = stringifyScalar(schema["default"])
            let enumValues = (schema["enum"] as? [Any])?.compactMap { stringifyScalar($0) } ?? []

            var children: [AISchemaProperty] = []
            if valueType == .object {
                children = parseObjectSchema(schema, pathPrefix: id)
            } else if valueType == .array, let items = schema["items"] as? [String: Any] {
                children = parseObjectSchema(items, pathPrefix: "\(id)[]")
            }

            parsed.append(AISchemaProperty(
                id: id,
                name: name,
                type: valueType,
                isRequired: requiredSet.contains(name),
                description: description,
                defaultValue: defaultValue,
                enumValues: enumValues,
                children: children
            ))
        }

        return parsed.sorted { lhs, rhs in
            if lhs.isRequired != rhs.isRequired {
                return lhs.isRequired && !rhs.isRequired
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    private static func stringifyScalar(_ value: Any?) -> String? {
        guard let value, !(value is NSNull) else { return nil }
        if let string = value as? String { return string }
        if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return number.boolValue ? "true" : "false"
            }
            return number.stringValue
        }
        return nil
    }
}

/// Collapsible Liquid Glass JSON Schema and structured tool-parameter inspector.
public struct AISchemaDisplay: View {
    private let title: String
    private let properties: [AISchemaProperty]

    @State private var isExpanded: Bool
    @State private var requiredOnly = false

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let summary: AISchemaSummary
    private let allRows: [AISchemaFlatField]
    private let requiredRows: [AISchemaFlatField]

    @ScaledMetric(relativeTo: .caption) private var chevronSize: CGFloat = 12

    public init(
        title: String = "Parameters",
        properties: [AISchemaProperty],
        initiallyExpanded: Bool = true
    ) {
        self.title = title
        self.properties = properties
        self.summary = AISchemaParser.summarize(properties)
        self.allRows = AISchemaParser.flattened(properties, requiredOnly: false)
        self.requiredRows = AISchemaParser.flattened(properties, requiredOnly: true)
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    /// Convenience initializer parsing a raw JSON Schema string.
    public init(
        title: String = "Parameters",
        jsonSchema: String,
        initiallyExpanded: Bool = true
    ) {
        self.init(
            title: title,
            properties: AISchemaParser.parse(json: jsonSchema) ?? [],
            initiallyExpanded: initiallyExpanded
        )
    }

    private var rows: [AISchemaFlatField] {
        requiredOnly ? requiredRows : allRows
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                headerButton
                if isExpanded {
                    Divider().overlay(theme.border)
                    bodyContent
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                }
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.18) : nil, value: isExpanded)
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil, value: requiredOnly)
        .sensoryFeedback(.selection, trigger: isExpanded)
        .sensoryFeedback(.selection, trigger: requiredOnly)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title), \(summary.headline)")
    }

    private var headerButton: some View {
        Button {
            isExpanded.toggle()
        } label: {
            HStack(spacing: 8) {
                AIIcon(.slidersHorizontal, size: 13)
                    .foregroundStyle(theme.accent)
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                Text(summary.headline)
                    .font(.caption2)
                    .foregroundStyle(theme.muted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(theme.surface, in: Capsule())
                Spacer(minLength: 8)
                AIIcon(.chevronDown, size: chevronSize)
                    .foregroundStyle(theme.muted)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .padding(.horizontal, 12)
            .frame(minHeight: theme.minimumInteractiveSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Toggle schema field inspector")
    }

    private var bodyContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            if summary.requiredCount > 0 && summary.optionalCount > 0 {
                HStack {
                    Button {
                        requiredOnly.toggle()
                    } label: {
                        Text(requiredOnly ? "Showing required only" : "Required only")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(requiredOnly ? theme.accent : theme.muted)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(requiredOnly ? theme.accent.opacity(0.14) : theme.surface, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(requiredOnly ? [.isButton, .isSelected] : [.isButton])
                    Spacer()
                }
            }

            if rows.isEmpty {
                Text("No schema properties")
                    .font(.footnote)
                    .foregroundStyle(theme.muted)
                    .padding(.vertical, 4)
            } else {
                ForEach(rows) { row in
                    fieldRow(row.property, depth: row.depth)
                }
            }
        }
        .padding(12)
    }

    private func fieldRow(_ field: AISchemaProperty, depth: Int) -> some View {
        let clampedDepth = min(depth, 4)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(field.name)
                    .font(.footnote.weight(.semibold).monospaced())
                Text(field.type.label)
                    .font(.caption2.monospaced())
                    .foregroundStyle(theme.accent)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(theme.accent.opacity(0.12), in: Capsule())
                Text(field.isRequired ? "required" : "optional")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(field.isRequired ? .orange : theme.muted)
                Spacer(minLength: 4)
                if let defaultValue = field.defaultValue {
                    Text("= \(defaultValue)")
                        .font(.caption2.monospaced())
                        .foregroundStyle(theme.muted)
                }
            }

            if let description = field.description, !description.isEmpty {
                Text(description)
                    .font(.caption)
                    .foregroundStyle(theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !field.enumValues.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(Array(field.enumValues.enumerated()), id: \.offset) { _, value in
                            Text(verbatim: value)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(theme.surface, in: RoundedRectangle(cornerRadius: 5))
                                .overlay(RoundedRectangle(cornerRadius: 5).stroke(theme.border, lineWidth: 0.5))
                        }
                    }
                }
            }
        }
        .padding(10)
        .padding(.leading, CGFloat(clampedDepth) * 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface.opacity(depth == 0 ? 0.8 : 0.45), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(field.name), \(field.type.label), \(field.isRequired ? "required" : "optional")")
    }
}

#if DEBUG
#Preview("JSON Schema inspector") {
    ScrollView {
        AISchemaDisplay(
            title: "search_workspace",
            jsonSchema: """
            {
              "type": "object",
              "required": ["query"],
              "properties": {
                "query": { "type": "string", "description": "Search pattern or symbol name." },
                "mode": { "type": "string", "enum": ["regex", "literal", "fuzzy"], "default": "fuzzy" },
                "options": {
                  "type": "object",
                  "required": ["maxResults"],
                  "properties": {
                    "maxResults": { "type": "integer", "default": 50, "description": "Maximum matches returned." },
                    "caseSensitive": { "type": "boolean", "default": false }
                  }
                }
              }
            }
            """
        )
        .padding(24)
    }
    .frame(width: 520, height: 460)
}
#endif
