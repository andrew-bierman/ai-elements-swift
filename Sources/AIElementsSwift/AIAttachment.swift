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
            AIIcon(.fileText, scaledSize: iconSize).foregroundStyle(theme.muted).accessibilityHidden(true)
            Text(title).font(.footnote).lineLimit(1).truncationMode(.middle)
            Button {
                removalCount += 1
                onRemove()
            } label: {
                AIIcon(.x, scaledSize: iconSize).foregroundStyle(theme.muted)
                    .contentShape(AIHitTarget(minimum: theme.minimumInteractiveSize))
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: removalCount)
            .accessibilityLabel("Remove \(title)")
            .accessibilityHint("Removes this attachment")
            .accessibilityAddTraits(.isButton)
        }
        .aiContentGroup(fillsWidth: false)
        .fixedSize(horizontal: false, vertical: true)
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
