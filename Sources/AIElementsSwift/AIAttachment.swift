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
        .padding(.leading, 9)
        .padding(.trailing, 5)
        .padding(.vertical, 4)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))
    }
}
