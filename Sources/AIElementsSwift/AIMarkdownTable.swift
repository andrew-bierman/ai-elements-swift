import SwiftUI

/// A Markdown table: a bold header, rows divided by hairlines, and no painted cells.
///
/// Columns take the width their text needs up to a limit, then wrap; the limit drops before the table gives
/// up and scrolls sideways. At accessibility text sizes each row becomes a list of its values.
public struct AIMarkdownTable: View {
    private let rows: [[AttributedString]]
    private let alignments: [HorizontalAlignment]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .callout) private var maximumColumnWidth: CGFloat = 220
    @ScaledMetric(relativeTo: .callout) private var columnSpacing: CGFloat = 16

    /// The first row is the header. Columns without an alignment are leading.
    public init(rows: [[AttributedString]], alignments: [HorizontalAlignment] = []) {
        self.rows = rows
        self.alignments = alignments
    }

    public var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize, rows.count > 1 {
                records
            } else {
                // Narrower columns wrap more; the text never shrinks.
                ViewThatFits(in: .horizontal) {
                    grid(columnWidth: maximumColumnWidth * 1.6)
                    grid(columnWidth: maximumColumnWidth)
                    grid(columnWidth: maximumColumnWidth * 0.7)
                    AISidewaysScroll { grid(columnWidth: maximumColumnWidth) }
                }
            }
        }
        .padding(.vertical, 4)
        .aiTextSelectionEnabled()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Table with \(rows.first?.count ?? 0) columns and \(max(rows.count - 1, 0)) rows")
    }

    private func grid(columnWidth: CGFloat) -> some View {
        Grid(alignment: .topLeading, horizontalSpacing: columnSpacing, verticalSpacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, cells in
                GridRow {
                    ForEach(Array(cells.enumerated()), id: \.offset) { column, cell in
                        AIMaximumWidthLayout(width: columnWidth) {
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
    }

    /// At accessibility text sizes two columns no longer fit a phone, so each row becomes a short list of
    /// its column names and values.
    private var records: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(rows.dropFirst().enumerated()), id: \.offset) { index, cells in
                if index > 0 { Divider() }
                ForEach(Array(cells.enumerated()), id: \.offset) { column, cell in
                    VStack(alignment: .leading, spacing: 2) {
                        if let header = rows[0].indices.contains(column) ? rows[0][column] : nil {
                            Text(header).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                        Text(cell).font(.callout)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
