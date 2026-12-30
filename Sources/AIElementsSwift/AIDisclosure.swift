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
            content.padding(.top, 8)
        } label: {
            HStack(spacing: 6) {
                if let icon { AIIcon(icon, size: iconSize).accessibilityHidden(true) }
                Text(title).font(.footnote.weight(.medium))
            }.foregroundStyle(theme.muted)
        }
        .disclosureGroupStyle(AIElementsDisclosureStyle())
    }
}

/// Shared Lucide trigger matching the upstream trailing-chevron disclosures.
struct AIElementsDisclosureStyle: DisclosureGroupStyle {
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var chevronSize: CGFloat = 14

    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                configuration.isExpanded.toggle()
            } label: {
                HStack(spacing: 8) {
                    configuration.label
                    AIIcon(.chevronDown, size: chevronSize)
                        .rotationEffect(.degrees(configuration.isExpanded ? 180 : 0))
                        .foregroundStyle(theme.muted)
                }
                .frame(minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: configuration.isExpanded)
            .sensoryFeedback(.selection, trigger: configuration.isExpanded)
            .accessibilityLabel("Toggle details")
            .accessibilityHint("Expand or collapse the details")
            .accessibilityValue(configuration.isExpanded ? "Expanded" : "Collapsed")
            .accessibilityAddTraits(.isButton)
            if configuration.isExpanded { configuration.content }
        }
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
