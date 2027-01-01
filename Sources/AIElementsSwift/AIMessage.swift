import SwiftUI

/// Author role for an `AIMessage` container (`.user` or `.assistant`).
public enum AIMessageRole: Equatable, Sendable {
    case user
    case assistant
}

/// A role-aware message layout with an optional metadata header and an interactive `AIMessageActionBar`.
/// User messages sit in a plain system-filled bubble; assistant messages have no surface at all.
public struct AIMessage<Content: View>: View {
    public let role: AIMessageRole
    private let metadata: AIMessageMetadata?
    private let actionBar: AIMessageActionBar?
    private let content: Content

    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var bubbleHorizontalPadding: CGFloat = 14
    @ScaledMetric(relativeTo: .body) private var bubbleVerticalPadding: CGFloat = 10

    public init(
        role: AIMessageRole,
        metadata: AIMessageMetadata? = nil,
        actionBar: AIMessageActionBar? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.role = role
        self.metadata = metadata
        self.actionBar = actionBar
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: role == .user ? .trailing : .leading, spacing: 6) {
            if let metadata, !metadata.isEmpty {
                metadataHeader(metadata)
            }

            messageBody

            if let actionBar {
                actionBar
            }
        }
        .frame(maxWidth: .infinity, alignment: role == .user ? .trailing : .leading)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var messageBody: some View {
        if role == .user {
            HStack(alignment: .top, spacing: 0) {
                Spacer(minLength: 24)
                content
                    .environment(\.aiIsInContentGroup, true)
                    .padding(.horizontal, bubbleHorizontalPadding)
                    .padding(.vertical, bubbleVerticalPadding)
                    .background(.fill.tertiary, in: .rect(cornerRadius: 18))
            }
        } else {
            content.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func metadataHeader(_ metadata: AIMessageMetadata) -> some View {
        HStack(spacing: 6) {
            if let author = metadata.author, !author.isEmpty {
                Text(author)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            if let modelName = metadata.modelName, !modelName.isEmpty {
                Text(modelName)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(theme.muted)
            }
            if let badge = metadata.badge, !badge.isEmpty {
                Text(badge)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(theme.accent)
            }
            if let timestamp = metadata.timestamp {
                Text(AIMessageMetadata.formattedTimestamp(timestamp))
                    .font(.caption2)
                    .foregroundStyle(theme.muted)
            }
            if metadata.isEdited {
                Text("Edited")
                    .font(.caption2)
                    .foregroundStyle(theme.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
private struct AIMessagePreviewHost: View {
    @State private var feedback: AIMessageFeedback = .positive

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                AIMessage(
                    role: .user,
                    metadata: AIMessageMetadata(author: "You", timestamp: Date().addingTimeInterval(-120))
                ) {
                    Text("Stream a SwiftUI Liquid Glass summary with a code snippet.")
                }
                AIMessage(
                    role: .assistant,
                    metadata: AIMessageMetadata(author: "Assistant", modelName: "Gemini Neon", timestamp: Date()),
                    actionBar: AIMessageActionBar(
                        copyText: "Here is the summary.",
                        onRegenerate: {},
                        feedback: $feedback
                    )
                ) {
                    AIStreamingText(
                        "Here is a **streaming** example:\n\n```swift\nText(\"Liquid Glass\")\n    .liquidGlassSurface()\n```",
                        state: .streaming,
                        metrics: AIStreamingMetrics(tokenCount: 84, tokensPerSecond: 62.5, elapsedSeconds: 1.3),
                        showsMetrics: true
                    )
                }
            }
            .padding(24)
        }
        .frame(width: 560, height: 520)
    }
}

#Preview("Flagship message and actions") {
    AIMessagePreviewHost()
}
#endif
