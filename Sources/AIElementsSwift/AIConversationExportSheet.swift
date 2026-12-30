import SwiftUI

/// A sheet that exports a conversation as Markdown, JSON, or a plain transcript.
///
/// The sheet renders a live preview of the selected format, shows summary
/// statistics for the conversation, and lets the user copy or share the
/// exported payload. All formatting lives in `AIConversationExporter` so the
/// exact payload can be reused and unit-tested by hosts.
public struct AIConversationExportSheet: View {
    private let messages: [AIConversationExportMessage]
    private let title: String?
    private let maximumPreviewCharacters: Int
    private let onDismiss: (() -> Void)?
    private let cachedStats: AIConversationExportStats
    @State private var format: AIConversationExportFormat
    @State private var didCopy = false
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var minimumButtonHeight: CGFloat = 44

    public init(
        messages: [AIConversationExportMessage],
        title: String? = nil,
        format: AIConversationExportFormat = .markdown,
        maximumPreviewCharacters: Int = 4000,
        onDismiss: (() -> Void)? = nil
    ) {
        self.messages = messages
        self.title = title
        self.maximumPreviewCharacters = maximumPreviewCharacters
        self.onDismiss = onDismiss
        self.cachedStats = AIConversationExporter.stats(for: messages)
        _format = State(initialValue: format)
    }

    /// The statistics of the exported conversation.
    public var stats: AIConversationExportStats {
        cachedStats
    }

    /// The full exported payload for the selected format.
    public var exportedText: String {
        AIConversationExporter.export(messages, format: format, title: title)
    }

    private func previewPayload(for exported: String) -> (text: String, isTruncated: Bool) {
        guard exported.count > maximumPreviewCharacters else { return (exported, false) }
        return (String(exported.prefix(maximumPreviewCharacters)) + "\n…", true)
    }

    public var body: some View {
        let exported = exportedText
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider().opacity(0.35)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    formatPicker
                    statsSection
                    previewSection(exported: exported)
                }
                .padding(16)
            }
            Divider().opacity(0.35)
            footer(exported: exported)
        }
        .frame(width: 560, height: 540)
        .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
        .onChange(of: format) { _, _ in didCopy = false }
    }

    // MARK: - Sections

    private var header: some View {
        HStack(spacing: 10) {
            AIIcon(.fileText, size: 16)
            VStack(alignment: .leading, spacing: 2) {
                Text(title ?? "Export conversation").font(.headline)
                Text(stats.summary).font(.caption).foregroundStyle(theme.muted)
            }
            Spacer(minLength: 8)
            if let onDismiss {
                Button {
                    onDismiss()
                } label: {
                    AIIcon(.x, size: 13)
                        .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close export sheet")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var formatPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Format").font(.caption.weight(.semibold)).foregroundStyle(theme.muted)
            Picker("Format", selection: $format) {
                ForEach(AIConversationExportFormat.allCases, id: \.self) { option in
                    Label(option.label, systemImage: option.systemImageName).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Export format")
        }
    }

    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Summary").font(.caption.weight(.semibold)).foregroundStyle(theme.muted)
            let stats = self.stats
            let items: [(String, String)] = [
                ("Messages", "\(stats.messageCount)"),
                ("You", "\(stats.userMessageCount)"),
                ("Assistant", "\(stats.assistantMessageCount)"),
                ("Words", "\(stats.wordCount)"),
                ("Characters", "\(stats.characterCount)"),
                ("Tokens", "~\(stats.estimatedTokenCount)")
            ]
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(items.indices, id: \.self) { index in
                    let item = items[index]
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.1).font(.callout.weight(.semibold))
                        Text(item.0).font(.caption2).foregroundStyle(theme.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(theme.surface, in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityElement(children: .combine)
                }
            }
            if let duration = stats.formattedDuration {
                Text("Conversation length: \(duration)")
                    .font(.caption)
                    .foregroundStyle(theme.muted)
            }
        }
    }

    private func previewSection(exported: String) -> some View {
        let preview = previewPayload(for: exported)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("Preview").font(.caption.weight(.semibold)).foregroundStyle(theme.muted)
                Spacer(minLength: 8)
                Text("\(format.label) · \(format.fileExtension)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(theme.muted)
            }
            ScrollView {
                Text(preview.text)
                    .font(.system(size: 12, design: .monospaced))
                    .aiTextSelectionEnabled()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 220)
            .padding(10)
            .background(theme.surface, in: RoundedRectangle(cornerRadius: 10))
            .accessibilityLabel("Export preview")
            if preview.isTruncated {
                Text("Preview truncated to \(maximumPreviewCharacters) characters. The copied and shared export contains the full conversation.")
                    .font(.caption2)
                    .foregroundStyle(theme.muted)
            }
        }
    }

    private func footer(exported: String) -> some View {
        HStack(spacing: 10) {
            Button {
                AIPasteboard.copy(exported)
                didCopy = true
            } label: {
                Label(didCopy ? "Copied" : "Copy", systemImage: didCopy ? "checkmark" : "doc.on.doc")
            }
            .buttonStyle(.bordered)
            .frame(minHeight: minimumButtonHeight)
            .sensoryFeedback(.success, trigger: didCopy)
            .accessibilityLabel(didCopy ? "Copied the export to the clipboard" : "Copy the export to the clipboard")

            #if !os(tvOS)
            ShareLink(item: exported) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.bordered)
            .frame(minHeight: minimumButtonHeight)
            .accessibilityLabel("Share the export")
            #endif

            Spacer(minLength: 8)

            if let onDismiss {
                Button("Done") {
                    onDismiss()
                }
                .buttonStyle(.borderedProminent)
                .frame(minHeight: minimumButtonHeight)
            }
        }
        .padding(16)
    }
}

#if DEBUG
private struct AIConversationExportPreviewHost: View {
    private let messages: [AIConversationExportMessage] = [
        AIConversationExportMessage(
            id: "1",
            role: .user,
            text: "Summarise the launch plan for the team.",
            timestamp: Date(timeIntervalSince1970: 1_767_225_600)
        ),
        AIConversationExportMessage(
            id: "2",
            role: .assistant,
            text: "The team agreed to launch on Friday after the final review.",
            timestamp: Date(timeIntervalSince1970: 1_767_225_660),
            title: "Summary"
        ),
        AIConversationExportMessage(
            id: "3",
            role: .system,
            text: "Sources: 2 passages, 1 document."
        )
    ]

    var body: some View {
        AIConversationExportSheet(messages: messages, title: "Launch plan")
    }
}

#Preview("Conversation export sheet") {
    AIConversationExportPreviewHost()
}
#endif
