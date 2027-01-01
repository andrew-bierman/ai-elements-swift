import AIElementsSwift
import SwiftUI

// One sample per component file, with the kind of content an app would show.

private struct AIModelPickerPreviewHost: View {
    @State private var selectedID = "nova-4"

    private let catalog: [AIModelOption] = [
        AIModelOption(
            id: "nova-4",
            name: "Nova 4",
            provider: "Nova Labs",
            subtitle: "Deep reasoning and flagship code generation",
            contextWindowTokens: 1_000_000,
            capabilities: [.reasoning, .code, .vision, .tools, .longContext],
            badge: "XHigh",
            isRecommended: true
        ),
        AIModelOption(
            id: "atlas-reason",
            name: "Atlas Reason",
            provider: "Atlas",
            subtitle: "Balanced coding and everyday chat",
            contextWindowTokens: 200_000,
            capabilities: [.reasoning, .code, .tools, .vision]
        ),
        AIModelOption(
            id: "swift-mini",
            name: "Swift Mini",
            provider: "Swift",
            subtitle: "Low-latency utility tasks",
            contextWindowTokens: 128_000,
            capabilities: [.fast, .tools]
        ),
        AIModelOption(
            id: "local-mlx",
            name: "Local MLX 32B",
            provider: "On-Device",
            subtitle: "Offline private inference",
            contextWindowTokens: 32_768,
            capabilities: [.code],
            disabledReason: "Requires Apple Silicon with 32 GB RAM"
        )
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AIModelPicker(
                models: catalog,
                selectedID: selectedID,
                recentIDs: ["atlas-reason", "nova-4"]
            ) { selectedID = $0 }

            AIModelPickerCatalog(
                models: catalog,
                selectedID: selectedID,
                recentIDs: ["atlas-reason"]
            ) { selectedID = $0 }
            
        }
    }
}

struct ModelPickerSample: View {
    var body: some View {
        AIModelPickerPreviewHost()
    }
}

private struct AIModelCapabilitySheetPreviewHost: View {
    @State private var selected: String? = "sonnet"
    private let models = [
        AIModelCapabilityProfile(id: "haiku", name: "Haiku", provider: "Atlas", contextWindow: 200_000,
                          inputPricePerMillion: 1, outputPricePerMillion: 5,
                          inputModalities: [.text, .image]),
        AIModelCapabilityProfile(id: "sonnet", name: "Sonnet", provider: "Atlas", contextWindow: 1_000_000,
                          inputPricePerMillion: 3, outputPricePerMillion: 15,
                          inputModalities: [.text, .image, .pdf], supportsReasoning: true),
        AIModelCapabilityProfile(id: "local", name: "On-device", provider: "Apple", contextWindow: 4_096,
                          supportsTools: false),
    ]

    var body: some View {
        AIModelCapabilitySheet(models: models, selectedID: selected,
                               onSelect: { selected = $0.id }, onDismiss: {})
    }
}

struct ModelCapabilitySheetSample: View {
    var body: some View {
        AIModelCapabilitySheetPreviewHost()
    }
}

struct ModelSelectorSample: View {
    var body: some View {
        AIModelSelector(
            choices: [
                AIModelChoice(id: "sonnet", title: "Atlas Reason 4.6"),
                AIModelChoice(id: "gemini", title: "Gemini 2.5 Pro"),
                AIModelChoice(id: "local", title: "Local Model", disabledReason: "Requires Apple Silicon")
            ],
            selectedID: "sonnet",
            onSelect: { _ in }
        )
    }
}

struct ThinkingSliderSample: View {
    var body: some View {
        AIThinkingSlider(
            choices: [
                AIThinkingChoice(id: "low", title: "Low"),
                AIThinkingChoice(id: "medium", title: "Medium"),
                AIThinkingChoice(id: "high", title: "High")
            ],
            selectedID: "medium",
            onSelect: { _ in }
        )
    }
}

struct TokenUsageCardSample: View {
    var body: some View {
        VStack(spacing: 16) {
            AITokenUsageCard(
                title: "Turn telemetry",
                modelName: "Atlas Reason 4.6",
                breakdown: AITokenUsageBreakdown(
                    inputTokens: 18_400,
                    cachedInputTokens: 14_200,
                    outputTokens: 1_240,
                    reasoningTokens: 680,
                    estimatedCostUSD: 0.0245
                ),
                latency: AILatencyTelemetry(
                    timeToFirstTokenSeconds: 0.42,
                    totalDurationSeconds: 14.8
                ),
                initiallyExpanded: true
            )
        }
    }
}
