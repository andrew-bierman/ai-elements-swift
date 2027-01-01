import SwiftUI

/// A Markdown table: a bold header, rows divided by hairlines, and no painted cells.
///
/// Columns take the width their text needs up to a readable limit, then wrap. A table wider than the
/// space it gets scrolls sideways, so no cell is ever cut off.
public struct AIMarkdownTable: View {
    private let rows: [[AttributedString]]
    private let alignments: [HorizontalAlignment]
    @ScaledMetric(relativeTo: .callout) private var maximumColumnWidth: CGFloat = 220
    @ScaledMetric(relativeTo: .callout) private var columnSpacing: CGFloat = 16

    /// The first row is the header. Columns without an alignment are leading.
    public init(rows: [[AttributedString]], alignments: [HorizontalAlignment] = []) {
        self.rows = rows
        self.alignments = alignments
    }

    public var body: some View {
        ScrollView(.horizontal) {
            Grid(alignment: .topLeading, horizontalSpacing: columnSpacing, verticalSpacing: 8) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, cells in
                    GridRow {
                        ForEach(Array(cells.enumerated()), id: \.offset) { column, cell in
                            AIMaximumWidthLayout(width: maximumColumnWidth) {
                                Text(cell)
                                    .font(.callout.weight(index == 0 ? .semibold : .regular))
                                    .multilineTextAlignment(textAlignment(for: column))
                            }
                            .gridColumnAlignment(alignment(for: column))
                        }
                    }
                    .accessibilityAddTraits(index == 0 ? .isHeader : [])
                    if index < rows.count - 1 {
                        Divider().gridCellUnsizedAxes(.horizontal)
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .aiTextSelectionEnabled()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Table with \(rows.first?.count ?? 0) columns and \(max(rows.count - 1, 0)) rows")
    }

    private func alignment(for column: Int) -> HorizontalAlignment {
        alignments.indices.contains(column) ? alignments[column] : .leading
    }

    private func textAlignment(for column: Int) -> TextAlignment {
        switch alignment(for: column) {
        case .center: .center
        case .trailing: .trailing
        default: .leading
        }
    }
}

/// Gives its child the width it asks for up to `width`, and wraps it there. A flexible frame inside a
/// `Grid` measures the unwrapped text and then clips it.
struct AIMaximumWidthLayout: Layout {
    let width: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let ideal = child.sizeThatFits(.unspecified)
        return ideal.width <= width ? ideal : child.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
