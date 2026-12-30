import SwiftUI

/// A single discrete host-supported thinking effort choice rendered by `AIThinkingSlider`.
public struct AIThinkingChoice: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let disabledReason: String?

    public init(id: String, title: String, disabledReason: String? = nil) {
        self.id = id
        self.title = title
        self.disabledReason = disabledReason
    }
}

/// Discrete positions come exclusively from the host's supported choices.
/// The host remains responsible for validating the selected ID at mutation time.
public struct AIThinkingSlider: View {
    private let title: String
    private let choices: [AIThinkingChoice]
    private let selectedID: String
    private let onSelect: (String) -> Void
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var rowSpacing: CGFloat = 7

    public init(title: String = "Thinking level", choices: [AIThinkingChoice], selectedID: String,
                onSelect: @escaping (String) -> Void) {
        self.title = title
        self.choices = choices
        self.selectedID = selectedID
        self.onSelect = onSelect
    }

    private var available: [AIThinkingChoice] { AIThinkingScale.available(choices) }
    private var selectedIndex: Int? { available.firstIndex { $0.id == selectedID } }
    private var valueLabel: String {
        choices.first { $0.id == selectedID }?.title ?? (selectedID.isEmpty ? "Unavailable" : selectedID)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: rowSpacing) {
            HStack {
                Text(title).font(.callout)
                Spacer()
                Text(valueLabel).font(.footnote.weight(.medium)).foregroundStyle(theme.muted)
            }
            #if os(tvOS)
            HStack(spacing: 12) {
                Button {
                    guard let idx = selectedIndex, idx > 0 else { return }
                    onSelect(available[idx - 1].id)
                } label: {
                    AIIcon(.chevronLeft, size: 14)
                        .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                }
                .disabled(available.count < 2 || (selectedIndex ?? 0) <= 0)
                .accessibilityLabel("Decrease \(title)")

                Spacer()

                Text(valueLabel)
                    .font(.callout.weight(.semibold))

                Spacer()

                Button {
                    guard let idx = selectedIndex, idx + 1 < available.count else { return }
                    onSelect(available[idx + 1].id)
                } label: {
                    AIIcon(.chevronRight, size: 14)
                        .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                }
                .disabled(available.count < 2 || (selectedIndex ?? available.count) >= available.count - 1)
                .accessibilityLabel("Increase \(title)")
            }
            .sensoryFeedback(.selection, trigger: selectedID)
            #else
            Slider(value: Binding(get: { Double(selectedIndex ?? 0) }, set: { value in
                guard selectedIndex != nil,
                      let choice = AIThinkingScale.choice(at: value, in: available), choice.id != selectedID else { return }
                onSelect(choice.id)
            }), in: 0...Double(max(available.count - 1, 1)), step: 1)
                .tint(theme.accent)
                .sensoryFeedback(.selection, trigger: selectedID)
                .disabled(available.count < 2 || selectedIndex == nil)
                .accessibilityLabel(title)
                .accessibilityHint("Adjust thinking level")
                .accessibilityValue(valueLabel)
            #endif
            if available.count > 1 {
                HStack(spacing: 0) {
                    ForEach(Array(available.enumerated()), id: \.element.id) { index, _ in
                        if index > 0 { Spacer(minLength: 0) }
                        Rectangle().fill(theme.border).frame(width: 1, height: 4)
                    }
                }.padding(.horizontal, 8).accessibilityHidden(true)
                HStack {
                    Text(available.first?.title ?? "")
                    Spacer()
                    Text(available.last?.title ?? "")
                }.font(.caption2).foregroundStyle(theme.muted).accessibilityHidden(true)
            }
            if let reason = choices.first(where: { $0.id == selectedID })?.disabledReason {
                Text(reason).font(.caption).foregroundStyle(theme.muted)
            }
        }
    }
}

/// Kept separate from rendering so unsupported levels and malformed positions
/// cannot accidentally map to a model setting.
enum AIThinkingScale {
    static func available(_ choices: [AIThinkingChoice]) -> [AIThinkingChoice] {
        choices.filter { $0.disabledReason == nil }
    }

    static func choice(at position: Double, in choices: [AIThinkingChoice]) -> AIThinkingChoice? {
        guard position.isFinite, !choices.isEmpty else { return nil }
        let index = Int(min(Double(choices.count - 1), max(0, position.rounded())))
        let choice = choices[index]
        return choice.disabledReason == nil ? choice : nil
    }
}

#if DEBUG
#Preview("Thinking slider") {
    AIThinkingSlider(
        choices: [
            AIThinkingChoice(id: "low", title: "Low"),
            AIThinkingChoice(id: "medium", title: "Medium"),
            AIThinkingChoice(id: "high", title: "High")
        ],
        selectedID: "medium",
        onSelect: { _ in }
    )
    .padding(20)
    .liquidGlassSurface()
    .padding(24)
    .frame(width: 340)
}
#endif
