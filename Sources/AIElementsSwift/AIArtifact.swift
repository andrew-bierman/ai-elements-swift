import Foundation
import SwiftUI

/// The kind of content an artifact carries, and the tab used to view it.
public enum AIArtifactTab: String, CaseIterable, Sendable, Equatable, Identifiable {
    case code
    case markdown
    case preview

    public var id: String { rawValue }

    /// Label shown in the tab picker.
    public var label: String {
        switch self {
        case .code: "Code"
        case .markdown: "Markdown"
        case .preview: "Preview"
        }
    }

    /// SF Symbol representing the tab.
    public var systemName: String {
        switch self {
        case .code: "chevron.left.forwardslash.chevron.right"
        case .markdown: "text.alignleft"
        case .preview: "eye"
        }
    }

    /// Tabs offered for an artifact of the given kind.
    public static func defaultTabs(for kind: AIArtifactTab) -> [AIArtifactTab] {
        switch kind {
        case .code: [.code, .preview]
        case .markdown: [.markdown, .preview]
        case .preview: [.preview]
        }
    }
}

/// A single metadata entry shown in the artifact header, e.g. `Language · Swift`.
public struct AIArtifactMetadata: Equatable, Sendable, Identifiable {
    public let label: String
    public let value: String

    public var id: String { "\(label)|\(value)" }

    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }
}

/// The pure state of an artifact card, so hosts can drive or observe it
/// without reaching into the view hierarchy.
public struct AIArtifactState: Equatable, Sendable {
    /// Whether the artifact body is visible.
    public var isExpanded: Bool
    /// The tab currently showing the artifact body.
    public var selectedTab: AIArtifactTab
    /// Whether the preview tab shows the full content instead of a summary.
    public var isPreviewExpanded: Bool

    public init(isExpanded: Bool = true, selectedTab: AIArtifactTab = .code, isPreviewExpanded: Bool = false) {
        self.isExpanded = isExpanded
        self.selectedTab = selectedTab
        self.isPreviewExpanded = isPreviewExpanded
    }

    public mutating func toggleExpansion() {
        isExpanded.toggle()
    }

    public mutating func select(_ tab: AIArtifactTab) {
        selectedTab = tab
    }

    public mutating func togglePreviewExpansion() {
        isPreviewExpanded.toggle()
    }

    /// VoiceOver value for the expand/collapse control.
    public var accessibilityValue: String {
        isExpanded ? "Expanded" : "Collapsed"
    }
}

/// A collapsible artifact card with a rich preview.
///
/// The host owns the artifact content, metadata, and what happens after a
/// copy or an export. This view renders the content it is given and never
/// fetches, evaluates, or persists anything on its own.
public struct AIArtifact: View {
    private let title: String
    private let content: String
    private let language: AICodeLanguage
    private let metadata: [AIArtifactMetadata]
    private let metadataSubtitle: String?
    private let tabs: [AIArtifactTab]
    private let onCopy: (() -> Void)?
    private let onExport: ((URL) -> Void)?

    @State private var state: AIArtifactState
    @State private var copyTrigger = 0
    @State private var exportTrigger = 0
    @State private var expandTrigger = 0
    @State private var didCopy = false
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 14

    public init(
        title: String,
        kind: AIArtifactTab = .code,
        content: String,
        language: AICodeLanguage = .plainText,
        metadata: [AIArtifactMetadata] = [],
        tabs: [AIArtifactTab]? = nil,
        initiallyExpanded: Bool = true,
        initiallyPreviewExpanded: Bool = false,
        onCopy: (() -> Void)? = nil,
        onExport: ((URL) -> Void)? = nil
    ) {
        self.title = title
        self.content = content
        self.language = language
        self.metadata = metadata
        self.metadataSubtitle = metadata.isEmpty
            ? nil
            : metadata.map { "\($0.label): \($0.value)" }.joined(separator: " · ")
        let resolvedTabs = tabs ?? AIArtifactTab.defaultTabs(for: kind)
        self.tabs = resolvedTabs
        self.onCopy = onCopy
        self.onExport = onExport
        let initialTab = resolvedTabs.contains(kind) ? kind : (resolvedTabs.first ?? .preview)
        _state = State(initialValue: AIArtifactState(isExpanded: initiallyExpanded,
                                                     selectedTab: initialTab,
                                                     isPreviewExpanded: initiallyPreviewExpanded))
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                if state.isExpanded {
                    Rectangle().fill(theme.border).frame(height: 1)
                    artifactBody
                }
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
                   value: state.isExpanded)
        .onDisappear { resetTask?.cancel() }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "doc.text")
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(theme.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                if let metadataSubtitle {
                    Text(metadataSubtitle)
                        .font(.caption2)
                        .foregroundStyle(theme.muted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if didCopy {
                Text("Copied")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(theme.accent)
                    .transition(.opacity)
            }
            Button {
                expandTrigger += 1
                state.toggleExpansion()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: iconSize, weight: .semibold))
                    .foregroundStyle(theme.muted)
                    .rotationEffect(.degrees(state.isExpanded ? 180 : 0))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
            .accessibilityLabel(state.isExpanded ? "Collapse artifact" : "Expand artifact")
            .accessibilityValue(state.accessibilityValue)
            .accessibilityHint("Shows or hides the artifact content")
            .accessibilityAddTraits(.isButton)
            .sensoryFeedback(.selection, trigger: expandTrigger)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    // MARK: - Body

    @ViewBuilder private var artifactBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            if tabs.count > 1 {
                Picker("Artifact view", selection: tabBinding) {
                    ForEach(tabs) { tab in
                        Text(tab.label).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(.horizontal, 12)
                .padding(.top, 10)
            }
            contentView
                .padding(.horizontal, 12)
            actions
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
        }
    }

    @ViewBuilder private var contentView: some View {
        switch state.selectedTab {
        case .code:
            AICodeBlock(content, language: language)
        case .markdown:
            AIResponse(content)
                .padding(.top, 10)
        case .preview:
            preview
        }
    }

    private var preview: some View {
        ScrollView {
            Text(previewText)
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10)
        }
        .frame(maxHeight: state.isPreviewExpanded ? 520 : 180, alignment: .top)
        .accessibilityLabel("Artifact preview")
    }

    private var previewText: AttributedString {
        (try? AttributedString(markdown: content, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(content)
    }

    private var actions: some View {
        HStack(spacing: 8) {
            actionButton(systemName: didCopy ? "checkmark" : "doc.on.doc",
                         label: didCopy ? "Copied" : "Copy") {
                copy()
            }
            actionButton(systemName: "square.and.arrow.up", label: "Export") {
                export()
            }
            if state.selectedTab == .preview {
                actionButton(systemName: state.isPreviewExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                             label: state.isPreviewExpanded ? "Collapse preview" : "Expand preview") {
                    state.togglePreviewExpansion()
                }
            }
        }
        .sensoryFeedback(.success, trigger: copyTrigger)
        .sensoryFeedback(.success, trigger: exportTrigger)
    }

    private func actionButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label {
                Text(label).font(.caption.weight(.medium))
            } icon: {
                Image(systemName: systemName)
                    .font(.system(size: iconSize - 1, weight: .medium))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(theme.surface, in: Capsule())
            .overlay(Capsule().stroke(theme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .frame(minHeight: theme.minimumInteractiveSize)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - State helpers

    private var tabBinding: Binding<AIArtifactTab> {
        Binding {
            state.selectedTab
        } set: { newValue in
            state.select(newValue)
        }
    }

    // MARK: - Actions

    private func copy() {
        AIPasteboard.copy(content)
        copyTrigger += 1
        didCopy = true
        onCopy?()
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            didCopy = false
        }
    }

    private func export() {
        let url = exportURL()
        try? content.write(to: url, atomically: true, encoding: .utf8)
        exportTrigger += 1
        onExport?(url)
    }

    private func exportURL() -> URL {
        let base = title
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        let name = base.isEmpty ? "artifact" : base.lowercased()
        let fileExtension: String
        switch state.selectedTab {
        case .markdown: fileExtension = "md"
        case .code, .preview: fileExtension = "txt"
        }
        return FileManager.default.temporaryDirectory
            .appendingPathComponent(name)
            .appendingPathExtension(fileExtension)
    }
}

#if DEBUG
#Preview("Artifact card") {
    ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            AIArtifact(
                title: "Release checklist",
                kind: .markdown,
                content: """
                # Release checklist

                - [x] Freeze the schema
                - [ ] Publish the package
                - [ ] Announce the release
                """,
                metadata: [AIArtifactMetadata(label: "Language", value: "Markdown")],
                onExport: { _ in }
            )
            AIArtifact(
                title: "Release.swift",
                kind: .code,
                content: """
                func release() {
                    print("Shipping")
                }
                """,
                language: .swift,
                metadata: [
                    AIArtifactMetadata(label: "Language", value: "Swift"),
                    AIArtifactMetadata(label: "Lines", value: "3")
                ]
            )
        }
        .padding(24)
    }
    .frame(width: 620, height: 700)
}
#endif
