import SwiftUI

/// A single host-authorized model option rendered in `AIModelSelector`.
public struct AIModelChoice: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let disabledReason: String?

    public init(id: String, title: String, disabledReason: String? = nil) {
        self.id = id
        self.title = title
        self.disabledReason = disabledReason
    }
}

/// Catalog-driven model rows. Unknown current models remain visible without
/// manufacturing an option that the host has not authorized.
public struct AIModelSelector: View {
    private let choices: [AIModelChoice]
    private let selectedID: String
    private let currentTitle: String?
    private let onSelect: (String) -> Void
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var rowVerticalPadding: CGFloat = 10

    public init(choices: [AIModelChoice], selectedID: String, currentTitle: String? = nil,
                onSelect: @escaping (String) -> Void) {
        self.choices = choices
        self.selectedID = selectedID
        self.currentTitle = currentTitle
        self.onSelect = onSelect
    }

    public var body: some View {
        ScrollView {
            LazyVStack(spacing: 2) {
                if !choices.contains(where: { $0.id == selectedID }) {
                    VStack(alignment: .leading, spacing: 4) {
                        row(title: currentTitle ?? selectedID, selected: true)
                        Text("Current custom model").font(.caption).foregroundStyle(theme.muted)
                            .padding(.horizontal, 16).padding(.bottom, 8)
                    }
                }
                ForEach(choices) { choice in
                    Button {
                        guard choice.disabledReason == nil else { return }
                        onSelect(choice.id)
                    } label: {
                        row(title: choice.title, selected: choice.id == selectedID)
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.selection, trigger: selectedID)
                    .disabled(choice.disabledReason != nil)
                    .aiTooltip(choice.disabledReason ?? choice.title)
                    .accessibilityHint(choice.disabledReason ?? "Select \(choice.title)")
                    .accessibilityAddTraits(choice.id == selectedID ? [.isSelected, .isButton] : [.isButton])
                }
            }
        }.frame(maxHeight: 280)
    }

    private func row(title: String, selected: Bool) -> some View {
        HStack {
            Text(title).font(.callout)
            Spacer()
            if selected { AIIcon(.check, size: 12).foregroundStyle(theme.accent).accessibilityHidden(true) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, rowVerticalPadding)
        .frame(minHeight: theme.minimumInteractiveSize)
        .contentShape(Rectangle())
        .background(selected ? theme.accent.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
    }
}

#if DEBUG
#Preview("Model selector") {
    AIModelSelector(
        choices: [
            AIModelChoice(id: "sonnet", title: "Claude Sonnet 4.6"),
            AIModelChoice(id: "gemini", title: "Gemini 2.5 Pro"),
            AIModelChoice(id: "local", title: "Local Model", disabledReason: "Requires Apple Silicon")
        ],
        selectedID: "sonnet",
        onSelect: { _ in }
    )
    .padding(16)
    .liquidGlassSurface()
    .padding(24)
    .frame(width: 320)
}
#endif
