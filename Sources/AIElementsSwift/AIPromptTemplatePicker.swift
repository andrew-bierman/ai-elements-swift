import SwiftUI

/// Category for organizing reusable templates in `AIPromptTemplatePicker`.
public enum AIPromptTemplateCategory: String, CaseIterable, Equatable, Hashable, Sendable {
    case coding
    case writing
    case research
    case review
    case planning

    public var label: String {
        switch self {
        case .coding: "Coding"
        case .writing: "Writing"
        case .research: "Research"
        case .review: "Review"
        case .planning: "Planning"
        }
    }

    public var icon: AIIconName {
        switch self {
        case .coding: .cpu
        case .writing: .squarePen
        case .research: .bookOpen
        case .review: .circleCheckBig
        case .planning: .slidersHorizontal
        }
    }
}

/// A reusable prompt template with optional `{{variable}}` placeholders.
public struct AIPromptTemplate: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let summary: String
    public let body: String
    public let category: AIPromptTemplateCategory
    public let tags: [String]
    public let defaultValues: [String: String]

    public init(
        id: String,
        title: String,
        summary: String,
        body: String,
        category: AIPromptTemplateCategory = .coding,
        tags: [String] = [],
        defaultValues: [String: String] = [:]
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.body = body
        self.category = category
        self.tags = tags
        self.defaultValues = defaultValues
    }
}

/// Pure, unit-testable `{{variable}}` parser, renderer, and catalog filter for `AIPromptTemplatePicker`.
public enum AIPromptTemplateEngine {
    /// Extracts unique placeholder names in order of first appearance (e.g. `{{file}}`, `{{goal}}`).
    public static func extractVariables(from templateBody: String) -> [String] {
        var result: [String] = []
        var seen: Set<String> = []
        var cursor = templateBody.startIndex

        while cursor < templateBody.endIndex {
            guard let open = templateBody[cursor...].range(of: "{{") else { break }
            guard let close = templateBody[open.upperBound...].range(of: "}}") else { break }
            let rawName = templateBody[open.upperBound..<close.lowerBound]
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !rawName.isEmpty && !rawName.contains("{") && !rawName.contains("}") && !seen.contains(rawName) {
                seen.insert(rawName)
                result.append(rawName)
            }
            cursor = close.upperBound
        }

        return result
    }

    /// Substitutes `values` (falling back to `defaults`) for every `{{variable}}` placeholder.
    /// Unsupplied placeholders remain intact so callers can see what is still needed.
    public static func render(
        _ templateBody: String,
        values: [String: String],
        defaults: [String: String] = [:]
    ) -> String {
        var output = ""
        var cursor = templateBody.startIndex

        while cursor < templateBody.endIndex {
            guard let open = templateBody[cursor...].range(of: "{{") else {
                output.append(contentsOf: templateBody[cursor...])
                break
            }
            output.append(contentsOf: templateBody[cursor..<open.lowerBound])
            guard let close = templateBody[open.upperBound...].range(of: "}}") else {
                output.append(contentsOf: templateBody[open.lowerBound...])
                break
            }
            let rawName = templateBody[open.upperBound..<close.lowerBound]
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let supplied = values[rawName]?.trimmingCharacters(in: .whitespacesAndNewlines)
            let fallback = defaults[rawName]?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let supplied, !supplied.isEmpty {
                output.append(supplied)
            } else if let fallback, !fallback.isEmpty {
                output.append(fallback)
            } else {
                output.append(contentsOf: templateBody[open.lowerBound..<close.upperBound])
            }
            cursor = close.upperBound
        }

        return output
    }

    /// Returns placeholder names that have neither a non-empty user value nor a non-empty default.
    public static func missingVariables(
        in templateBody: String,
        values: [String: String],
        defaults: [String: String] = [:]
    ) -> [String] {
        extractVariables(from: templateBody).filter { name in
            let supplied = values[name]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let fallback = defaults[name]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return supplied.isEmpty && fallback.isEmpty
        }
    }

    /// Filters templates by optional category and case-insensitive search query.
    public static func filter(
        _ templates: [AIPromptTemplate],
        category: AIPromptTemplateCategory? = nil,
        query: String = ""
    ) -> [AIPromptTemplate] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return templates.filter { template in
            if let category, template.category != category { return false }
            guard !trimmed.isEmpty else { return true }
            if template.title.lowercased().contains(trimmed) { return true }
            if template.summary.lowercased().contains(trimmed) { return true }
            if template.body.lowercased().contains(trimmed) { return true }
            return template.tags.contains { $0.lowercased().contains(trimmed) }
        }
    }
}

/// Searchable Liquid Glass prompt template gallery with inline `{{variable}}` slot filling,
/// live rendered preview, clipboard copy, and host insert callback.
public struct AIPromptTemplatePicker: View {
    private let title: String
    private let templates: [AIPromptTemplate]
    private let onInsert: (AIPromptTemplate, String) -> Void

    @State private var selectedCategory: AIPromptTemplateCategory?
    @State private var searchQuery = ""
    @State private var activeTemplateID: String?
    @State private var slotValues: [String: String] = [:]
    @State private var copiedTemplateID: String?
    @State private var selectionTrigger = 0
    @State private var copyTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 12

    public init(
        title: String = "Prompt templates",
        templates: [AIPromptTemplate],
        onInsert: @escaping (AIPromptTemplate, String) -> Void
    ) {
        self.title = title
        self.templates = templates
        self.onInsert = onInsert
    }

    private var filteredTemplates: [AIPromptTemplate] {
        AIPromptTemplateEngine.filter(
            templates,
            category: selectedCategory,
            query: searchQuery
        )
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 10) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title)
                        .font(.headline)
                    Spacer()
                    Text("\(filteredTemplates.count) of \(templates.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(theme.muted)
                }

                HStack(spacing: 8) {
                    AIIcon(.search, size: 13)
                        .foregroundStyle(theme.muted)
                        .accessibilityHidden(true)
                    TextField("Search templates…", text: $searchQuery)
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
                        .accessibilityLabel("Clear template search")
                    }
                }
                .padding(.horizontal, 12)
                .frame(minHeight: theme.minimumInteractiveSize)
                .liquidGlassSurface(cornerRadius: 12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        categoryChip(title: "All", isSelected: selectedCategory == nil) {
                            selectedCategory = nil
                        }
                        ForEach(AIPromptTemplateCategory.allCases, id: \.self) { category in
                            categoryChip(title: category.label, isSelected: selectedCategory == category) {
                                selectedCategory = selectedCategory == category ? nil : category
                            }
                        }
                    }
                }

                if filteredTemplates.isEmpty {
                    Text("No matching prompt templates")
                        .font(.footnote)
                        .foregroundStyle(theme.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredTemplates) { template in
                            templateCard(template)
                        }
                    }
                }
            }
            .padding(padding)
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: activeTemplateID)
        .sensoryFeedback(.selection, trigger: selectionTrigger)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .onDisappear { resetTask?.cancel() }
    }

    private func categoryChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            selectionTrigger += 1
            action()
        } label: {
            Text(title)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 10)
                .frame(minHeight: theme.minimumInteractiveSize)
                .foregroundStyle(isSelected ? theme.accent : theme.muted)
                .background(isSelected ? theme.accent.opacity(0.14) : theme.surface, in: Capsule())
                .overlay(Capsule().stroke(isSelected ? theme.accent.opacity(0.45) : theme.border, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private func templateCard(_ template: AIPromptTemplate) -> some View {
        let variables = AIPromptTemplateEngine.extractVariables(from: template.body)
        let isExpanded = activeTemplateID == template.id
        let rendered = AIPromptTemplateEngine.render(
            template.body,
            values: slotValues,
            defaults: template.defaultValues
        )
        let missing = AIPromptTemplateEngine.missingVariables(
            in: template.body,
            values: slotValues,
            defaults: template.defaultValues
        )

        return VStack(alignment: .leading, spacing: 8) {
            Button {
                selectionTrigger += 1
                if isExpanded {
                    activeTemplateID = nil
                } else {
                    activeTemplateID = template.id
                    slotValues = template.defaultValues
                }
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    AIIcon(template.category.icon, size: 14)
                        .foregroundStyle(theme.accent)
                        .padding(.top, 2)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(template.title)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.primary)
                            if !variables.isEmpty {
                                Text("\(variables.count) \(variables.count == 1 ? "field" : "fields")")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(theme.accent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(theme.accent.opacity(0.12), in: Capsule())
                            }
                        }
                        Text(template.summary)
                            .font(.caption)
                            .foregroundStyle(theme.muted)
                            .lineLimit(2)
                    }

                    Spacer(minLength: 6)

                    AIIcon(isExpanded ? .chevronUp : .chevronDown, size: 12)
                        .foregroundStyle(theme.muted)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                Divider().overlay(theme.border)

                if !variables.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(variables, id: \.self) { variable in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(variable)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(theme.muted)
                                TextField(
                                    template.defaultValues[variable] ?? "Enter \(variable)…",
                                    text: Binding(
                                        get: { slotValues[variable] ?? "" },
                                        set: { slotValues[variable] = $0 }
                                    )
                                )
                                .aiPlainTextFieldStyle()
                                .font(.footnote)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 1))
                            }
                        }
                    }
                }

                Text(rendered)
                    .font(.caption.monospaced())
                    .foregroundStyle(.primary)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
                    .aiTextSelectionEnabled()

                HStack(spacing: 8) {
                    Button {
                        selectionTrigger += 1
                        onInsert(template, rendered)
                    } label: {
                        HStack(spacing: 6) {
                            AIIcon(.cornerDownLeft, size: 12)
                            Text("Insert prompt")
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 12)
                        .frame(minHeight: theme.minimumInteractiveSize)
                        .foregroundStyle(missing.isEmpty ? theme.accent : theme.muted)
                        .background(theme.accent.opacity(missing.isEmpty ? 0.14 : 0.06), in: Capsule())
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        copyRendered(rendered, id: template.id)
                    } label: {
                        HStack(spacing: 5) {
                            AIIcon(copiedTemplateID == template.id ? .check : .copy, size: 12)
                            Text(copiedTemplateID == template.id ? "Copied" : "Copy")
                                .font(.caption.weight(.medium))
                        }
                        .padding(.horizontal, 10)
                        .frame(minHeight: theme.minimumInteractiveSize)
                        .foregroundStyle(copiedTemplateID == template.id ? .green : theme.muted)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    if !missing.isEmpty {
                        Text("\(missing.count) unfilled")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
        .padding(padding)
        .liquidGlassSurface(cornerRadius: 12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isExpanded ? theme.accent.opacity(0.4) : theme.border, lineWidth: 1)
        )
    }

    private func copyRendered(_ rendered: String, id: String) {
        AIPasteboard.copy(rendered)
        copyTrigger += 1
        copiedTemplateID = id
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            copiedTemplateID = nil
        }
    }
}

#if DEBUG
#Preview("Prompt template picker") {
    ScrollView {
        AIPromptTemplatePicker(
            templates: [
                AIPromptTemplate(
                    id: "swift-review",
                    title: "SwiftUI HIG Review",
                    summary: "Audit a view for Dynamic Type, Reduce Motion, and 44 pt hit targets.",
                    body: "Review {{file}} for {{focus}} and list concrete fixes.",
                    category: .review,
                    tags: ["swiftui", "hig"],
                    defaultValues: ["focus": "Liquid Glass & VoiceOver"]
                ),
                AIPromptTemplate(
                    id: "perf-audit",
                    title: "Hot-Path Performance Audit",
                    summary: "Find redundant allocations and SwiftUI body recomputations.",
                    body: "Profile {{module}} and propose zero-regression optimizations.",
                    category: .coding,
                    tags: ["perf"]
                )
            ],
            onInsert: { _, _ in }
        )
    }
    .frame(width: 440, height: 520)
}
#endif
