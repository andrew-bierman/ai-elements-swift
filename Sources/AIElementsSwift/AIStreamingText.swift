import SwiftUI

/// Flagship streaming text and incremental Markdown renderer.
///
/// Renders live provider tokens without flickering broken syntax: unclosed
/// fences stream directly into `AICodeBlock`, partial inline emphasis and
/// links are stabilized on the active tail block, and an inline cursor pulses
/// smoothly when Reduce Motion is off.
public struct AIStreamingText: View {
    private let text: String
    private let state: AIStreamingTextState
    private let cursorStyle: AIStreamingCursorStyle
    private let rendersMarkdown: Bool
    private let showsCodeBlocks: Bool
    private let metrics: AIStreamingMetrics?
    private let showsMetrics: Bool
    private let inlineContent: ((String) -> AttributedString)?

    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var blockSpacing: CGFloat = 7

    /// Creates a streaming text view.
    ///
    /// With the built-in inline Markdown, a block is rendered again only when
    /// its own content or the streaming state changes. A custom `inlineContent`
    /// runs for every block on every update, because its output may depend on
    /// host data this view cannot see, such as citations that arrive later.
    public init(
        _ text: String,
        state: AIStreamingTextState = .streaming,
        cursorStyle: AIStreamingCursorStyle = .bar,
        rendersMarkdown: Bool = true,
        showsCodeBlocks: Bool = true,
        metrics: AIStreamingMetrics? = nil,
        showsMetrics: Bool = false,
        inlineContent: ((String) -> AttributedString)? = nil
    ) {
        self.text = text
        self.state = state
        self.cursorStyle = cursorStyle
        self.rendersMarkdown = rendersMarkdown
        self.showsCodeBlocks = showsCodeBlocks
        self.metrics = metrics
        self.showsMetrics = showsMetrics
        self.inlineContent = inlineContent
    }

    /// Convenience initializer when the host tracks streaming as a simple boolean.
    public init(
        _ text: String,
        isStreaming: Bool,
        cursorStyle: AIStreamingCursorStyle = .bar,
        rendersMarkdown: Bool = true,
        showsCodeBlocks: Bool = true,
        metrics: AIStreamingMetrics? = nil,
        showsMetrics: Bool = false,
        inlineContent: ((String) -> AttributedString)? = nil
    ) {
        self.init(
            text,
            state: isStreaming ? .streaming : .completed,
            cursorStyle: cursorStyle,
            rendersMarkdown: rendersMarkdown,
            showsCodeBlocks: showsCodeBlocks,
            metrics: metrics,
            showsMetrics: showsMetrics,
            inlineContent: inlineContent
        )
    }

    public var body: some View {
        // Parse once per evaluation; every row below reads from this array.
        let blocks = rendersMarkdown ? AIStreamingMarkdown.parse(text, isStreaming: state.isActive) : []
        let lastContentBlockID = blocks.last(where: { $0.kind != .blank })?.id

        VStack(alignment: .leading, spacing: blockSpacing) {
            contentBody(blocks: blocks, lastContentBlockID: lastContentBlockID)
            if showsMetrics, let summary = metrics?.summaryText {
                metricsPill(summary)
            }
        }
        .lineSpacing(4)
        .aiTextSelectionEnabled()
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityValue(state.label)
    }

    @ViewBuilder private func contentBody(blocks: [AIStreamingBlock], lastContentBlockID: Int?) -> some View {
        if text.isEmpty {
            if state.isActive {
                AIShimmer("Generating…")
                    .font(.callout)
                    .foregroundStyle(theme.muted)
            }
        } else if !rendersMarkdown {
            AIStreamingInlineText(
                attributed: AttributedString(text),
                plainText: text,
                showsCursor: state.showsCursor,
                cursorStyle: cursorStyle,
                accentColor: theme.accent
            )
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            ForEach(blocks) { block in
                AIStreamingBlockRow(
                    block: block,
                    isTrailingActive: state.showsCursor && block.id == lastContentBlockID,
                    isActive: state.isActive,
                    cursorStyle: cursorStyle,
                    showsCodeBlocks: showsCodeBlocks,
                    inlineContent: inlineContent
                )
                .equatable()
            }
        }
    }

    private func metricsPill(_ summary: String) -> some View {
        HStack(spacing: 6) {
            if state.isActive {
                Circle()
                    .fill(theme.accent)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
            }
            Text(summary)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(theme.muted)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .liquidGlassSurface(style: .clear, cornerRadius: 10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.border, lineWidth: 0.5))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Streaming metrics: \(summary)")
    }
}

/// One parsed block, compared by value so finalized blocks skip inline Markdown
/// parsing while later tokens stream in.
struct AIStreamingBlockRow: View, Equatable {
    let block: AIStreamingBlock
    let isTrailingActive: Bool
    let isActive: Bool
    let cursorStyle: AIStreamingCursorStyle
    let showsCodeBlocks: Bool
    let inlineContent: ((String) -> AttributedString)?
    /// Whether the host supplied `inlineContent`. Kept as a plain value so
    /// `==` never has to read the closure itself.
    let usesHostInlineContent: Bool

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var cellPadding: CGFloat = 10

    init(
        block: AIStreamingBlock,
        isTrailingActive: Bool,
        isActive: Bool,
        cursorStyle: AIStreamingCursorStyle,
        showsCodeBlocks: Bool,
        inlineContent: ((String) -> AttributedString)?
    ) {
        self.block = block
        self.isTrailingActive = isTrailingActive
        self.isActive = isActive
        self.cursorStyle = cursorStyle
        self.showsCodeBlocks = showsCodeBlocks
        self.inlineContent = inlineContent
        self.usesHostInlineContent = inlineContent != nil
    }

    /// Rows that render through a host `inlineContent` closure never compare
    /// equal, so they render on every update. A closure cannot be compared,
    /// and its output can change while the block stays the same, for example
    /// when citations arrive after the text. Skipping those rows would show
    /// stale content.
    ///
    /// Rows that use the built-in inline Markdown compare by value.
    /// Environment changes such as the theme still refresh every row.
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        !lhs.usesHostInlineContent
            && !rhs.usesHostInlineContent
            && lhs.block == rhs.block
            && lhs.isTrailingActive == rhs.isTrailingActive
            && lhs.isActive == rhs.isActive
            && lhs.cursorStyle == rhs.cursorStyle
            && lhs.showsCodeBlocks == rhs.showsCodeBlocks
    }

    @ViewBuilder var body: some View {
        let stabilize = !block.isFinalized && isActive
        switch block.kind {
        case .blank:
            Color.clear.frame(height: 5).accessibilityHidden(true)

        case .heading(let level, let raw):
            let attr = attributed(raw, stabilize: stabilize)
            AIStreamingInlineText(
                attributed: attr,
                plainText: String(attr.characters),
                showsCursor: isTrailingActive,
                cursorStyle: cursorStyle,
                accentColor: theme.accent
            )
            .font(level == 1 ? .title3.weight(.semibold) : .headline)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)

        case .listItem(let marker, let indent, let raw):
            if AIMarkdownLineRules.isThematicBreak(marker: marker, text: raw) {
                AIMarkdownDivider()
            } else if let task = AIMarkdownLineRules.taskState(forMarker: marker) {
                listItem(raw, indent: indent, stabilize: stabilize) {
                    AIMarkdownTaskMarker(state: task)
                }
                .accessibilityElement(children: .combine)
            } else {
                listItem(raw, indent: indent, stabilize: stabilize) {
                    Text(marker).foregroundStyle(theme.muted)
                }
            }

        case .quote(let raw):
            let attr = attributed(raw, stabilize: stabilize)
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(theme.border)
                    .frame(width: 3)
                    .accessibilityHidden(true)
                AIStreamingInlineText(
                    attributed: attr,
                    plainText: String(attr.characters),
                    showsCursor: isTrailingActive,
                    cursorStyle: cursorStyle,
                    accentColor: theme.accent
                )
                .foregroundStyle(theme.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 4)

        case .paragraph(let raw):
            if AIMarkdownLineRules.isThematicBreak(raw) {
                AIMarkdownDivider()
            } else {
                let attr = attributed(raw, stabilize: stabilize)
                AIStreamingInlineText(
                    attributed: attr,
                    plainText: String(attr.characters),
                    showsCursor: isTrailingActive,
                    cursorStyle: cursorStyle,
                    accentColor: theme.accent
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }

        case .code(let language, let infoString, let code, let isClosed):
            if showsCodeBlocks {
                VStack(alignment: .leading, spacing: 4) {
                    AICodeBlock(
                        code,
                        language: language,
                        title: infoString,
                        showsLineNumbers: false
                    )
                    if !isClosed && isActive {
                        streamingCodeBadge
                    }
                }
            } else {
                ScrollView(.horizontal) {
                    Text(verbatim: code)
                        .font(.footnote.monospaced())
                        .padding(12)
                }
                .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
            }

        case .table(let rows):
            ScrollView(.horizontal) {
                Grid(alignment: .topLeading, horizontalSpacing: 0, verticalSpacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, cells in
                        GridRow {
                            ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                                Text(attributed(cell, stabilize: stabilize))
                                    .font(.callout.weight(index == 0 ? .semibold : .regular))
                                    .frame(minWidth: 120, maxWidth: 240, alignment: .leading)
                                    .padding(cellPadding)
                                    .background(index == 0 ? theme.surface.opacity(0.7) : theme.surface)
                                    .overlay(Rectangle().stroke(theme.border, lineWidth: 0.5))
                            }
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .padding(.vertical, 4)
        }
    }

    private func listItem<Marker: View>(
        _ raw: String,
        indent: Int,
        stabilize: Bool,
        @ViewBuilder marker: () -> Marker
    ) -> some View {
        let attr = attributed(raw, stabilize: stabilize)
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            marker()
                .frame(minWidth: 14, alignment: .trailing)
            AIStreamingInlineText(
                attributed: attr,
                plainText: String(attr.characters),
                showsCursor: isTrailingActive,
                cursorStyle: cursorStyle,
                accentColor: theme.accent
            )
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, CGFloat(indent) * 16)
    }

    private var streamingCodeBadge: some View {
        HStack(spacing: 5) {
            AIIcon(.loaderCircle, size: 11)
                .foregroundStyle(theme.accent)
            if AIHIG.shouldAnimate(reduceMotion: reduceMotion) {
                AIShimmer("Writing code…")
                    .font(.caption2)
                    .foregroundStyle(theme.muted)
            } else {
                Text("Writing code…")
                    .font(.caption2)
                    .foregroundStyle(theme.muted)
            }
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Streaming code block")
    }

    private func attributed(_ raw: String, stabilize: Bool) -> AttributedString {
        if let inlineContent {
            return inlineContent(stabilize ? AIStreamingMarkdown.stabilizeInline(raw) : raw)
        }
        return AIStreamingMarkdown.attributedInline(raw, stabilize: stabilize)
    }
}

/// Thin rule for a Markdown thematic break. Decorative, so VoiceOver skips it.
struct AIMarkdownDivider: View {
    @Environment(\.aiElementsTheme) private var theme

    var body: some View {
        Rectangle()
            .fill(theme.border)
            .frame(maxWidth: .infinity)
            .frame(height: 1)
            .padding(.vertical, 6)
            .accessibilityHidden(true)
    }
}

/// Checkbox symbol for a Markdown task-list item.
struct AIMarkdownTaskMarker: View {
    let state: AIMarkdownTaskState

    @Environment(\.aiElementsTheme) private var theme

    var body: some View {
        Image(systemName: state.symbolName)
            .foregroundStyle(state == .checked ? theme.accent : theme.muted)
            .accessibilityLabel(state.accessibilityLabel)
    }
}

/// Isolated leaf view for the active streaming text block so cursor blinking
/// never invalidates or re-parses committed blocks above it.
private struct AIStreamingInlineText: View {
    let attributed: AttributedString
    let plainText: String
    let showsCursor: Bool
    let cursorStyle: AIStreamingCursorStyle
    let accentColor: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDimmed = false

    private var shouldRenderCursor: Bool {
        showsCursor && cursorStyle != .none
    }

    private var shouldPulse: Bool {
        shouldRenderCursor && AIHIG.shouldAnimate(reduceMotion: reduceMotion)
    }

    var body: some View {
        Group {
            if shouldRenderCursor {
                (Text(attributed) + Text(cursorStyle.inlineGlyph)
                    .foregroundColor(accentColor.opacity(isDimmed ? 0.22 : 1.0)))
                    .accessibilityLabel(plainText)
            } else {
                Text(attributed)
            }
        }
        .task(id: shouldPulse) {
            guard shouldPulse else {
                isDimmed = false
                return
            }
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(550))
                guard !Task.isCancelled else { break }
                withAnimation(.easeInOut(duration: 0.22)) {
                    isDimmed.toggle()
                }
            }
        }
    }
}

#if DEBUG
#Preview("Streaming text states") {
    ScrollView {
        VStack(alignment: .leading, spacing: 24) {
            AIStreamingText(
                "## Streaming overview\n\nHere is a **partial bold phrase with an open code block:\n\n```swift\nfunc greet(_ name: String) -> String {\n    \"Hello, \\(name)!\"",
                state: .streaming,
                cursorStyle: .bar,
                metrics: AIStreamingMetrics(tokenCount: 142, tokensPerSecond: 68.4, elapsedSeconds: 2.1),
                showsMetrics: true
            )
            Divider()
            AIStreamingText(
                "The final migration plan is **ready** with [release notes](https://example.com) and zero breaking changes.",
                state: .completed,
                metrics: AIStreamingMetrics(tokenCount: 1_240, tokensPerSecond: 74.0, elapsedSeconds: 16.8),
                showsMetrics: true
            )
            Divider()
            AIStreamingText(
                "Release checklist\n\n- [x] Update the changelog\n- [ ] Tag the build\n  - [ ] Notify the **beta** group\n\n---\n\nEverything below the rule is optional.",
                state: .completed
            )
            Divider()
            AIStreamingText("", state: .streaming)
        }
        .padding(24)
    }
    .frame(width: 560, height: 640)
}
#endif
