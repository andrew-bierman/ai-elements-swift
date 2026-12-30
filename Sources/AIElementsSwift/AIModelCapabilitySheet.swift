import SwiftUI

/// Input modality supported by a model in `AIModelCapabilitySheet`.
public enum AIModelModality: String, CaseIterable, Identifiable, Sendable, Comparable {
    case text
    case image
    case audio
    case video
    case pdf

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .text: "Text"
        case .image: "Image"
        case .audio: "Audio"
        case .video: "Video"
        case .pdf: "PDF"
        }
    }

    public var systemImage: String {
        switch self {
        case .text: "text.alignleft"
        case .image: "photo"
        case .audio: "waveform"
        case .video: "video"
        case .pdf: "doc.richtext"
        }
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }
}

/// Describes what a model can do. Prices are USD per million tokens.
public struct AIModelCapabilityProfile: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let provider: String
    public let contextWindow: Int
    public let maxOutputTokens: Int?
    public let inputPricePerMillion: Double?
    public let outputPricePerMillion: Double?
    public let inputModalities: Set<AIModelModality>
    public let supportsReasoning: Bool
    public let supportsTools: Bool

    public init(
        id: String, name: String, provider: String, contextWindow: Int,
        maxOutputTokens: Int? = nil,
        inputPricePerMillion: Double? = nil, outputPricePerMillion: Double? = nil,
        inputModalities: Set<AIModelModality> = [.text],
        supportsReasoning: Bool = false, supportsTools: Bool = true
    ) {
        self.id = id
        self.name = name
        self.provider = provider
        self.contextWindow = contextWindow
        self.maxOutputTokens = maxOutputTokens
        self.inputPricePerMillion = inputPricePerMillion
        self.outputPricePerMillion = outputPricePerMillion
        self.inputModalities = inputModalities
        self.supportsReasoning = supportsReasoning
        self.supportsTools = supportsTools
    }

    public var contextLabel: String { Self.tokenLabel(contextWindow) }
    public var sortedModalities: [AIModelModality] { inputModalities.sorted() }

    public var priceLabel: String {
        guard let input = inputPricePerMillion, let output = outputPricePerMillion else { return "Pricing n/a" }
        return "\(Self.priceString(input)) in · \(Self.priceString(output)) out"
    }

    /// 200_000 → "200K", 1_000_000 → "1M", 1_500_000 → "1.5M".
    public static func tokenLabel(_ tokens: Int) -> String {
        func trimmed(_ value: Double, _ suffix: String) -> String {
            let rounded = (value * 10).rounded() / 10
            if rounded == rounded.rounded() { return "\(Int(rounded))\(suffix)" }
            return "\(rounded)\(suffix)"
        }
        if tokens >= 1_000_000 { return trimmed(Double(tokens) / 1_000_000, "M") }
        if tokens >= 1_000 { return trimmed(Double(tokens) / 1_000, "K") }
        return "\(tokens)"
    }

    public static func priceString(_ price: Double) -> String {
        if price == price.rounded() { return "$\(Int(price))" }
        return "$\(AINumberFormat.fixed(price, decimals: 2))"
    }
}

/// Which model wins each comparable dimension; used to badge the cards.
public struct AIModelComparison: Equatable, Sendable {
    public let largestContextID: String?
    public let cheapestInputID: String?

    public init(models: [AIModelCapabilityProfile]) {
        largestContextID = models.max { $0.contextWindow < $1.contextWindow }?.id
        let priced = models.filter { $0.inputPricePerMillion != nil }
        cheapestInputID = priced.min { ($0.inputPricePerMillion ?? 0) < ($1.inputPricePerMillion ?? 0) }?.id
    }
}

/// Interactive comparison cards for choosing a model by capability.
public struct AIModelCapabilitySheet: View {
    private let models: [AIModelCapabilityProfile]
    private let comparison: AIModelComparison
    private let selectedID: String?
    private let onSelect: (AIModelCapabilityProfile) -> Void
    private let onDismiss: (() -> Void)?
    @Environment(\.aiElementsTheme) private var theme

    public init(models: [AIModelCapabilityProfile], selectedID: String? = nil,
                onSelect: @escaping (AIModelCapabilityProfile) -> Void, onDismiss: (() -> Void)? = nil) {
        self.models = models
        self.comparison = AIModelComparison(models: models)
        self.selectedID = selectedID
        self.onSelect = onSelect
        self.onDismiss = onDismiss
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Compare models").font(.headline)
                    Spacer()
                    if let onDismiss {
                        Button(action: onDismiss) {
                            AIIcon(.x, size: 14)
                                .frame(
                                    minWidth: theme.minimumInteractiveSize,
                                    minHeight: theme.minimumInteractiveSize
                                )
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close")
                    }
                }
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                        ForEach(models) { model in
                            card(model, comparison: comparison)
                        }
                    }
                }
            }
            .padding(16)
            .liquidGlassSurface(style: .regular, cornerRadius: theme.glassCornerRadius)
        }
        .sensoryFeedback(.selection, trigger: selectedID)
    }

    private func card(_ model: AIModelCapabilityProfile, comparison: AIModelComparison) -> some View {
        let selected = model.id == selectedID
        return Button { onSelect(model) } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.name).font(.callout.weight(.semibold))
                        Text(model.provider).font(.caption).foregroundStyle(theme.muted)
                    }
                    Spacer()
                    if selected { AIIcon(.check, size: 12).foregroundStyle(theme.accent) }
                }
                HStack(spacing: 6) {
                    badge("\(model.contextLabel) context", highlighted: model.id == comparison.largestContextID)
                    if model.id == comparison.cheapestInputID && models.count > 1 {
                        badge("Lowest price", highlighted: true)
                    }
                }
                Text(model.priceLabel).font(.caption.monospacedDigit()).foregroundStyle(theme.muted)
                HStack(spacing: 6) {
                    ForEach(model.sortedModalities) { modality in
                        Image(systemName: modality.systemImage)
                            .font(.caption)
                            .frame(width: 22, height: 22)
                            .background(theme.surface, in: Circle())
                            .accessibilityLabel(modality.label)
                    }
                    if model.supportsReasoning { badge("Reasoning", highlighted: false) }
                    if model.supportsTools { badge("Tools", highlighted: false) }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? theme.accent.opacity(0.12) : theme.surface,
                        in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? theme.accent : theme.border, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Select \(model.name)")
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : [.isButton])
    }

    private func badge(_ text: String, highlighted: Bool) -> some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(highlighted ? theme.accent.opacity(0.2) : theme.surface, in: Capsule())
            .overlay(Capsule().stroke(highlighted ? theme.accent : theme.border, lineWidth: 1))
    }
}

#if DEBUG
private struct AIModelCapabilitySheetPreviewHost: View {
    @State private var selected: String? = "sonnet"
    private let models = [
        AIModelCapabilityProfile(id: "haiku", name: "Haiku", provider: "Anthropic", contextWindow: 200_000,
                          inputPricePerMillion: 1, outputPricePerMillion: 5,
                          inputModalities: [.text, .image]),
        AIModelCapabilityProfile(id: "sonnet", name: "Sonnet", provider: "Anthropic", contextWindow: 1_000_000,
                          inputPricePerMillion: 3, outputPricePerMillion: 15,
                          inputModalities: [.text, .image, .pdf], supportsReasoning: true),
        AIModelCapabilityProfile(id: "local", name: "On-device", provider: "Apple", contextWindow: 4_096,
                          supportsTools: false),
    ]

    var body: some View {
        AIModelCapabilitySheet(models: models, selectedID: selected,
                               onSelect: { selected = $0.id }, onDismiss: {})
            .padding(24).frame(width: 520, height: 420)
    }
}

#Preview("Model capability sheet") { AIModelCapabilitySheetPreviewHost() }
#endif
