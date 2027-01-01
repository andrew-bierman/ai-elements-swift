import SwiftUI

/// A single quick suggestion chip. When `id` is omitted the title is used,
/// which is stable for the common case of unique suggestion labels.
public struct AISuggestion: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let icon: AIIconName?

    public init(id: String? = nil, title: String, icon: AIIconName? = nil) {
        self.id = id ?? title
        self.title = title
        self.icon = icon
    }
}

/// How suggestion chips are arranged.
public enum AISuggestionsLayout: Sendable, Equatable {
    /// A single scrollable row, ideal above a composer.
    case horizontal
    /// Chips wrap onto additional rows within the available width.
    case wrapping
}

/// Horizontal or wrapping suggestion chips with optional leading
/// SF Symbols. Every chip is a native `Button`, so it supports pointer, keyboard
/// activation, and VoiceOver out of the box.
public struct AISuggestions: View {
    private let suggestions: [AISuggestion]
    private let layout: AISuggestionsLayout
    private let onSelect: (AISuggestion) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 13
    @ScaledMetric(relativeTo: .body) private var chipSpacing: CGFloat = 8
    @State private var feedbackTrigger = 0

    public init(
        suggestions: [AISuggestion],
        layout: AISuggestionsLayout = .horizontal,
        onSelect: @escaping (AISuggestion) -> Void
    ) {
        self.suggestions = suggestions
        self.layout = layout
        self.onSelect = onSelect
    }

    public var body: some View {
        Group {
            switch layout {
            case .horizontal:
                horizontalScroll
            case .wrapping:
                wrappingStack
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: suggestions.count)
        .sensoryFeedback(.selection, trigger: feedbackTrigger)
    }

    private var horizontalScroll: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: chipSpacing) {
                ForEach(suggestions) { suggestion in
                    chip(suggestion)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Suggestions")
    }

    private var wrappingStack: some View {
        AIFlowLayout(spacing: chipSpacing) {
            ForEach(suggestions) { suggestion in
                chip(suggestion)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Suggestions")
    }

    private func chip(_ suggestion: AISuggestion) -> some View {
        Button {
            feedbackTrigger += 1
            onSelect(suggestion)
        } label: {
            HStack(spacing: 6) {
                if let icon = suggestion.icon {
                    AIIcon(icon, size: iconSize)
                }
                Text(suggestion.title)
                    .font(.callout)
                    .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .aiRegularControlSize()
        .accessibilityLabel(suggestion.title)
        .accessibilityHint("Use this suggestion")
        .aiTooltip(suggestion.title)
    }
}

/// Pure row-packing calculation for `AIFlowLayout`, separated so wrapping and
/// spacing math can be tested without rendering.
enum AIFlowLayoutEngine {
    struct Result: Equatable {
        let origins: [CGPoint]
        let size: CGSize
    }

    static func layout(sizes: [CGSize], maxWidth: CGFloat, spacing: CGFloat) -> Result {
        guard !sizes.isEmpty else { return Result(origins: [], size: .zero) }
        let limit = maxWidth.isFinite ? max(maxWidth, 0) : .greatestFiniteMagnitude
        let spacing = max(spacing, 0)
        var origins: [CGPoint] = []
        origins.reserveCapacity(sizes.count)
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxX: CGFloat = 0

        for size in sizes {
            let width = max(size.width, 0)
            let height = max(size.height, 0)
            if x > 0, x + width > limit {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            maxX = max(maxX, x + width)
            rowHeight = max(rowHeight, height)
            x += width + spacing
        }

        return Result(
            origins: origins,
            size: CGSize(width: maxX, height: y + rowHeight)
        )
    }
}

/// A simple left-to-right wrapping layout used by `AISuggestions` when
/// `layout == .wrapping`.
struct AIFlowLayout: Layout {
    var spacing: CGFloat

    /// A child wider than the row is measured again at the row's width, so long text wraps inside it.
    private func sizes(of subviews: Subviews, width: CGFloat?) -> [CGSize] {
        subviews.map { subview in
            let ideal = subview.sizeThatFits(.unspecified)
            guard let width, ideal.width > width else { return ideal }
            return subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let finiteWidth = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let result = AIFlowLayoutEngine.layout(
            sizes: sizes(of: subviews, width: finiteWidth),
            maxWidth: finiteWidth ?? .greatestFiniteMagnitude,
            spacing: spacing
        )
        return CGSize(width: finiteWidth ?? result.size.width, height: result.size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = sizes(of: subviews, width: bounds.width)
        let result = AIFlowLayoutEngine.layout(sizes: sizes, maxWidth: bounds.width, spacing: spacing)
        for (index, subview) in subviews.enumerated() where result.origins.indices.contains(index) {
            let origin = result.origins[index]
            subview.place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                anchor: .topLeading,
                proposal: ProposedViewSize(sizes[index])
            )
        }
    }
}

#if DEBUG
private struct AISuggestionsPreview: View {
    @State private var lastSuggestion = "None"

    private let suggestions: [AISuggestion] = [
        AISuggestion(title: "Summarize decisions", icon: .fileText),
        AISuggestion(title: "Find action items", icon: .check),
        AISuggestion(title: "Compare options", icon: .slidersHorizontal),
        AISuggestion(title: "Draft a follow-up", icon: .squarePen),
        AISuggestion(title: "Cite sources", icon: .bookOpen)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Horizontal")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            AISuggestions(suggestions: suggestions, layout: .horizontal) { suggestion in
                lastSuggestion = suggestion.title
            }
            Text("Wrapping")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            AISuggestions(suggestions: suggestions, layout: .wrapping) { suggestion in
                lastSuggestion = suggestion.title
            }
            Text("Selected: \(lastSuggestion)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 460)
    }
}

#Preview("Suggestions") {
    AISuggestionsPreview()
}
#endif
