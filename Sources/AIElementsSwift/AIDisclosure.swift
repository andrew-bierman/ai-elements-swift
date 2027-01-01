import SwiftUI

/// Progressive disclosure for tool activity, provider summaries, or sources.
/// This component does not invent reasoning or infer execution state.
public struct AIDisclosure<Content: View>: View {
    private let title: String
    private let icon: AIIconName?
    private let content: Content
    @State private var isExpanded: Bool
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 13

    public init(
        title: String,
        icon: AIIconName? = nil,
        initiallyExpanded: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.icon = icon
        self.content = content()
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    public var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
        } label: {
            HStack(spacing: 6) {
                if let icon { AIIcon(icon, scaledSize: iconSize) }
                Text(title).font(.footnote.weight(.medium)).multilineTextAlignment(.leading)
            }
            .foregroundStyle(theme.muted)
        }
        .aiDisclosureStyle()
    }
}

#if DEBUG
#Preview("Disclosure") {
    VStack(alignment: .leading, spacing: 12) {
        AIDisclosure(title: "2 cited passages", icon: .bookOpen, initiallyExpanded: true) {
            Text("Supporting evidence rendered inside the progressive disclosure container.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        AIDisclosure(title: "Tool metadata", icon: .wrench) {
            Text("Duration: 120 ms")
                .font(.caption)
        }
    }
    .padding(24)
    .frame(width: 360)
}
#endif
