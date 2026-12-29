import SwiftUI

public enum AIMessageRole: Equatable, Sendable {
    case user
    case assistant
}

/// Visual surface treatment for `AIMessage`.
public enum AIMessageSurfaceStyle: String, Equatable, Sendable, CaseIterable {
    /// Restrained Liquid Glass bubble for user messages and flat layout for assistant messages.
    case standard
    /// Liquid Glass card surface for both user and assistant messages.
    case glass
    /// Tighter padding suited for dense sidebars or inspector panes.
    case compact

    /// Default corner radius used when the message draws a surface container.
    public var cornerRadius: CGFloat {
        switch self {
        case .standard: 14
        case .glass: 16
        case .compact: 12
        }
    }
}

/// A role-aware message layout with optional metadata header, Liquid Glass
/// surface styles, and an interactive `AIMessageActionBar`.
public struct AIMessage<Content: View>: View {
    public let role: AIMessageRole
    private let metadata: AIMessageMetadata?
    private let surfaceStyle: AIMessageSurfaceStyle
    private let actionBar: AIMessageActionBar?
    private let content: Content

    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var bubbleHorizontalPadding: CGFloat = 14
    @ScaledMetric(relativeTo: .body) private var bubbleVerticalPadding: CGFloat = 10
    @ScaledMetric(relativeTo: .body) private var compactHorizontalPadding: CGFloat = 10
    @ScaledMetric(relativeTo: .body) private var compactVerticalPadding: CGFloat = 7

    public init(
        role: AIMessageRole,
        metadata: AIMessageMetadata? = nil,
        surfaceStyle: AIMessageSurfaceStyle = .standard,
        actionBar: AIMessageActionBar? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.role = role
        self.metadata = metadata
        self.surfaceStyle = surfaceStyle
        self.actionBar = actionBar
        self.content = content()
    }

    private var horizontalPadding: CGFloat {
        surfaceStyle == .compact ? compactHorizontalPadding : bubbleHorizontalPadding
    }

    private var verticalPadding: CGFloat {
        surfaceStyle == .compact ? compactVerticalPadding : bubbleVerticalPadding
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
                    .padding(.horizontal, horizontalPadding)
                    .padding(.vertical, verticalPadding)
                    .liquidGlassSurface(cornerRadius: surfaceStyle.cornerRadius)
            }
        } else if surfaceStyle == .glass {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .liquidGlassSurface(cornerRadius: surfaceStyle.cornerRadius)
                .overlay(
                    RoundedRectangle(cornerRadius: surfaceStyle.cornerRadius)
                        .stroke(theme.border, lineWidth: 1)
                )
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
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(theme.surface, in: Capsule())
                    .overlay(Capsule().stroke(theme.border, lineWidth: 0.5))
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
                    surfaceStyle: .glass,
                    actionBar: AIMessageActionBar(
                        copyText: "Here is the summary.",
                        onRegenerate: {},
                        feedback: $feedback
                    )
                ) {
                    AIStreamingText(
                        "Here is a **streaming** example:\n\n```swift\nText(\"Liquid Glass\")\n    .liquidGlassSurface()\n```",
                        phase: .streaming,
                        metrics: AIStreamingMetrics(tokenCount: 84, tokensPerSecond: 62.5, elapsedSeconds: 1.3),
                        showsMetrics: true
                    )
                }
                HStack {
                    Spacer()
                    AIConversationScrollButton(unreadCount: 3, label: "Latest") {}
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
