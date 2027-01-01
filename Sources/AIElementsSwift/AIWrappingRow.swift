import SwiftUI

/// A row whose parts move onto further lines at accessibility text sizes, so none of them is squeezed to a few
/// letters or cut off. At the other sizes it is an `HStack`.
///
/// Give a colour, shape or resizable image in it a frame: content that grows both ways counts as a spacer.
public struct AIWrappingRow<Content: View>: View {
    private let alignment: VerticalAlignment
    private let spacing: CGFloat?
    private let content: Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(
        alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(AIWrappingRowLayout(spacing: max(spacing ?? 8, 8)))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content }
    }
}

struct AIWrappingRowLayout: Layout {
    enum Part: Equatable {
        /// Content this wide; `grows` when it takes the room left on its line.
        case content(CGFloat, grows: Bool = false)
        case spacer
    }

    struct Placement: Equatable {
        let index: Int
        var x: CGFloat
        var width: CGFloat
    }

    var spacing: CGFloat = 8

    /// A part that does not fit starts a new line, except after an icon: then it wraps in the space beside it.
    static func lines(_ parts: [Part], available: CGFloat, spacing: CGFloat) -> [[Placement]] {
        var lines: [[Placement]] = [[]]
        var x: CGFloat = 0
        for (index, part) in parts.enumerated() {
            guard case .content(let width, _) = part else {
                lines[lines.count - 1].append(Placement(index: index, x: min(x, available), width: 0))
                continue
            }
            let before = lines[lines.count - 1].filter { parts[$0.index] != .spacer }
            let isBesideIcon = before.count == 1 && x < available && before[0].width <= available * 0.25
            // Half a point covers the rounding in a width this layout itself asked for.
            if !before.isEmpty, width > available - x + 0.5, !isBesideIcon {
                lines.append([])
                x = 0
            }
            let placed = max(0, min(width, available - x))
            lines[lines.count - 1].append(Placement(index: index, x: x, width: placed))
            x += placed + spacing
        }
        return lines.enumerated().map { number, line in
            number > 0 && !line.contains { parts[$0.index] != .spacer }
                ? [] : sharingSlack(line, parts: parts, available: available)
        }
    }

    /// Gives the room left on a line to its spacers and to parts that grow.
    private static func sharingSlack(_ line: [Placement], parts: [Part], available: CGFloat) -> [Placement] {
        let takers = line.filter {
            switch parts[$0.index] {
            case .content(_, let grows): grows
            case .spacer: true
            }
        }
        let end = line.map { $0.x + $0.width }.max() ?? 0
        guard available.isFinite, !takers.isEmpty, end < available else { return line }
        let share = (available - end) / CGFloat(takers.count)
        var shift: CGFloat = 0
        return line.map { placement in
            var moved = placement
            moved.x += shift
            if takers.contains(placement) {
                moved.width += share
                shift += share
            }
            return moved
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat?) -> (size: CGSize, frames: [CGRect]) {
        let parts = subviews.map { subview -> Part in
            let widest = subview.sizeThatFits(.infinity)
            // Outside a stack only a spacer grows both ways.
            if widest.width == .infinity, widest.height == .infinity { return .spacer }
            return .content(subview.sizeThatFits(.unspecified).width, grows: widest.width == .infinity)
        }
        var frames = [CGRect](repeating: .zero, count: subviews.count)
        var y: CGFloat = 0
        var end: CGFloat = 0
        for line in Self.lines(parts, available: width ?? .infinity, spacing: spacing) where !line.isEmpty {
            var height: CGFloat = 0
            for part in line {
                let size = subviews[part.index].sizeThatFits(ProposedViewSize(width: part.width, height: nil))
                let partHeight = parts[part.index] == .spacer ? 0 : size.height
                frames[part.index] = CGRect(x: part.x, y: y, width: part.width, height: partHeight)
                height = max(height, partHeight)
                end = max(end, part.x + part.width)
            }
            // Centre parts on each other, unless one has wrapped: then an icon stays by the first line.
            for part in line where height < frames[part.index].height * 2 {
                frames[part.index].origin.y = y + (height - frames[part.index].height) / 2
            }
            y += height + 4
        }
        return (CGSize(width: end, height: max(0, y - 4)), frames)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width.flatMap { $0.isFinite ? $0 : nil }).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, frame) in arrange(subviews, width: bounds.width).frames.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(width: frame.width, height: nil))
        }
    }
}
