import SwiftUI

/// A passage within a source group. The caller supplies the original citation
/// number, readable metadata, a preview, and the action that opens the source.
public struct AISourcePassage: View {
    private let number: Int
    private let metadata: String
    private let preview: String
    private let action: () -> Void
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 12
    @State private var tapCount = 0

    public init(number: Int, metadata: String, preview: String, action: @escaping () -> Void) {
        self.number = number
        self.metadata = metadata
        self.preview = preview
        self.action = action
    }

    public var body: some View {
        Button {
            tapCount += 1
            action()
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Text("\(number)").font(.caption.monospaced())
                    .frame(minWidth: 22, minHeight: 22)
                    .background(theme.surface, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(theme.border, lineWidth: 1))
                VStack(alignment: .leading, spacing: 4) {
                    Text(metadata).font(.caption.weight(.medium)).foregroundStyle(theme.muted)
                    Text(preview).font(.footnote).lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                AIIcon(.arrowUpRight, size: iconSize).foregroundStyle(theme.muted).accessibilityHidden(true)
            }
            .padding(.vertical, 8)
            .frame(minHeight: theme.minimumInteractiveSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: tapCount)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Source \(number): \(metadata)")
        .accessibilityHint("Open source passage")
        .accessibilityAddTraits(.isButton)
    }
}

#if DEBUG
#Preview("Source passages") {
    VStack(spacing: 8) {
        AISourcePassage(
            number: 1,
            metadata: "Apple HIG · Materials",
            preview: "Liquid Glass adapts dynamically to surrounding content while honoring Reduce Transparency."
        ) {}
        AISourcePassage(
            number: 2,
            metadata: "Design Review · 14:20",
            preview: "Keep interactive touch targets at least 44 by 44 points across iOS and macOS."
        ) {}
    }
    .padding(24)
    .frame(width: 400)
}
#endif
