import SwiftUI

/// A row whose parts move onto further lines at accessibility text sizes, so none of them is squeezed to a few
/// letters or cut off. At the other sizes it is an `HStack`.
struct AIWrappingRow<Content: View>: View {
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat?
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(AIWrappingRowLayout(spacing: max(spacing ?? 8, 8)))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content }
    }
}

struct AIWrappingRowLayout: Layout {
    var spacing: CGFloat = 8

    /// The line offsets and widths for parts of these widths. A part that does not fit starts a new line, except
    /// after something as narrow as an icon: then it wraps in the space beside it.
    static func lines(widths: [CGFloat], available: CGFloat, spacing: CGFloat) -> [[(index: Int, x: CGFloat, width: CGFloat)]] {
        var lines: [[(index: Int, x: CGFloat, width: CGFloat)]] = []
        var line: [(index: Int, x: CGFloat, width: CGFloat)] = []
        var x: CGFloat = 0
        for (index, width) in widths.enumerated() {
            let remaining = available - x
            if width <= remaining || (!line.isEmpty && x <= available * 0.35) {
                line.append((index, x, min(width, remaining)))
            } else {
                if !line.isEmpty { lines.append(line) }
                x = 0
                line = [(index, 0, min(width, available))]
            }
            x += line[line.count - 1].width + spacing
        }
        if !line.isEmpty { lines.append(line) }
        return lines
    }

    private func arrange(_ subviews: Subviews, width: CGFloat?) -> (size: CGSize, frames: [CGRect]) {
        let available = width ?? .infinity
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }
        var frames = [CGRect](repeating: .zero, count: subviews.count)
        var y: CGFloat = 0
        var widest: CGFloat = 0
        for line in Self.lines(widths: ideal, available: available, spacing: spacing) {
            var height: CGFloat = 0
            for part in line {
                let size = subviews[part.index].sizeThatFits(ProposedViewSize(width: part.width, height: nil))
                frames[part.index] = CGRect(x: part.x, y: y, width: part.width, height: size.height)
                height = max(height, size.height)
                widest = max(widest, part.x + part.width)
            }
            // Centre an icon on the first line of the text beside it only when both are one line high.
            for part in line where height < frames[part.index].height * 2 {
                frames[part.index].origin.y = y + (height - frames[part.index].height) / 2
            }
            y += height + 4
        }
        return (CGSize(width: widest, height: max(0, y - 4)), frames)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let size = arrange(subviews, width: width).size
        // Rows fill their width, as the spacers in them would.
        return CGSize(width: width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, frame) in arrange(subviews, width: bounds.width).frames.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(width: frame.width, height: nil))
        }
    }
}
