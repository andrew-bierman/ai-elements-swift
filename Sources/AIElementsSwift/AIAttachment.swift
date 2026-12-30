import SwiftUI

/// A compact removable context attachment. Removal semantics belong to the host.
public struct AIAttachment: View {
    private let title: String
    private let onRemove: () -> Void
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 12
    @State private var removalCount = 0

    public init(title: String, onRemove: @escaping () -> Void) {
        self.title = title
        self.onRemove = onRemove
    }

    public var body: some View {
        HStack(spacing: 6) {
            AIIcon(.fileText, size: iconSize).foregroundStyle(theme.muted).accessibilityHidden(true)
            Text(title).font(.footnote).lineLimit(1)
            Button {
                removalCount += 1
                onRemove()
            } label: {
                AIIcon(.x, size: iconSize).foregroundStyle(theme.muted)
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: removalCount)
            .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
            .accessibilityLabel("Remove \(title)")
            .accessibilityHint("Removes this attachment")
            .accessibilityAddTraits(.isButton)
        }
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .liquidGlassSurface(style: .interactive, cornerRadius: 10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.border, lineWidth: 1))
    }
}

#if DEBUG
#Preview("Attachment chips") {
    HStack(spacing: 8) {
        AIAttachment(title: "DesignSystem.swift") {}
        AIAttachment(title: "architecture-notes.md") {}
    }
    .padding(24)
}
#endif
