import AIElementsSwift
import SwiftUI

// One sample per component file, with the kind of content an app would show.

private struct AIReasoningPreviewHost: View {
    @State private var controlledExpanded = true

    private let sampleSteps: [AIReasoningStep] = [
        AIReasoningStep(id: "1", title: "Inspect meeting notes", detail: "2 relevant excerpts", status: .completed),
        AIReasoningStep(id: "2", title: "Cross-check launch dates", detail: "Comparing Q4 milestones", status: .active),
        AIReasoningStep(id: "3", title: "Draft concise answer", status: .pending)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            AIReasoning(
                summary: "**Comparing** the launch checklist against the latest review notes.",
                state: .streaming,
                elapsedSeconds: 4.2,
                initiallyExpanded: true,
                steps: sampleSteps,
                tokenCount: 420,
                showsCopyButton: true
            )
            AIReasoning(
                summary: "Verified all action items are assigned and dated.",
                state: .completed,
                isExpanded: $controlledExpanded,
                elapsedSeconds: 12.0,
                tokenCount: 1_240,
                showsCopyButton: true
            )
        }
    }
}

struct ReasoningSample: View {
    var body: some View {
        AIReasoningPreviewHost()
    }
}

struct ChainOfThoughtSample: View {
    var body: some View {
        AIChainOfThought(
            steps: [
                AIChainOfThoughtStep(
                    id: "1",
                    title: "Search Apple HIG Liquid Glass guidance",
                    detail: "Checking fallback behavior for Reduce Transparency.",
                    kind: .search,
                    status: .completed,
                    searchQueries: ["Liquid Glass Reduce Transparency", "GlassEffectContainer SwiftUI"],
                    duration: 0.45
                ),
                AIChainOfThoughtStep(
                    id: "2",
                    title: "Read official documentation",
                    kind: .read,
                    status: .completed,
                    sources: [
                        AICitationSource(title: "HIG Materials", url: URL(string: "https://developer.apple.com/design/hig")!, snippet: "Materials guidance"),
                        AICitationSource(title: "SwiftUI Glass", url: URL(string: "https://swift.org/documentation")!, snippet: "API reference")
                    ],
                    duration: 0.92
                ),
                AIChainOfThoughtStep(
                    id: "3",
                    title: "Verify cross-platform macOS and iOS availability",
                    detail: "Confirming iOS 17 and macOS 14.2 fallbacks.",
                    kind: .verify,
                    status: .running,
                    duration: 0.30
                )
            ],
            onOpenSource: { _ in }
        )
    }
}

struct CitationSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("The team agreed to launch Friday after the final review. ")
                + Text("[1]").font(.caption.weight(.semibold))
            HStack(spacing: 8) {
                AICitation(number: 1, title: "Launch planning — meeting notes",
                           url: URL(string: "https://www.example.com/launch-planning")!,
                           snippet: "Let's launch Friday once the final review is complete.",
                           onOpen: { _ in })
                AICitation(number: 2, title: "Release checklist",
                           url: URL(string: "https://docs.example.org/checklist")!,
                           snippet: "Confirm the rollback plan before tagging the release.",
                           onOpen: { _ in })
            }
            AICitation(number: 3, title: "Design review transcript",
                       url: URL(string: "https://example.com/design-review")!,
                       snippet: "The new context meter should warn before the window fills.",
                       onOpen: { _ in })
        }
    }
}

struct SourcesSample: View {
    var body: some View {
        AISources(
            sources: [
                AICitationSource(title: "Apple Human Interface Guidelines — Materials", url: URL(string: "https://developer.apple.com/design/hig/materials")!, snippet: "Liquid Glass adapts to surrounding content and accessibility settings."),
                AICitationSource(title: "SwiftUI GlassEffectContainer", url: URL(string: "https://developer.apple.com/documentation/swiftui/glasseffectcontainer")!, snippet: "Combine sibling glass views into a unified material layer."),
                AICitationSource(title: "Swift Testing Documentation", url: URL(string: "https://swiftpackageindex.com/swiftlang/swift-testing")!, snippet: "Expressive @Suite, @Test, and #expect assertions for Swift.")
            ],
            initiallyExpanded: true,
            onOpen: { _ in }
        )
    }
}

struct SourcePassageSample: View {
    var body: some View {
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
    }
}

struct ContextMeterSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AIContextMeter(system: 2_000, history: 18_000, tools: 4_000, output: 1_000, capacity: 128_000)
            AIContextMeter(system: 2_000, history: 92_000, tools: 8_000, output: 3_000, capacity: 128_000)
            AIContextMeter(system: 2_000, history: 118_000, tools: 6_000, output: 4_000, capacity: 128_000)
        }
    }
}

struct MemoryCardSample: View {
    var body: some View {
        AIMemoryList(
            items: [
                AIMemoryItem(
                    id: "1",
                    title: "Zero-dependency Swift packages",
                    content: "Keep AIElementsSwift free of third-party package dependencies and support iOS 17+ and macOS 14.2+.",
                    category: .instruction,
                    source: "Workspace rules",
                    tags: ["swift", "spm"],
                    isPinned: true,
                    updatedLabel: "2h ago"
                ),
                AIMemoryItem(
                    id: "2",
                    title: "Concise replies",
                    content: "Prefer concise bullet summaries with clickable file links.",
                    category: .preference,
                    confidence: .medium,
                    tags: ["style"],
                    updatedLabel: "Yesterday"
                )
            ],
            onTogglePin: { _ in },
            onEdit: { _ in },
            onForget: { _ in }
        )
    }
}

struct DisclosureSample: View {
    var body: some View {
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
    }
}
