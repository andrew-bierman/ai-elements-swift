import SwiftUI

/// Native Markdown responses with headings, lists, quotes, code, and GFM-style tables.
public struct AIResponse: View {
    private let blocks: [AIMarkdownBlock]
    private let inlineContent: ((String) -> AttributedString)?
    @Environment(\.aiElementsTheme) private var theme

    /// Supply inlineContent to enforce host-specific link policies or render citations.
    /// Link activation follows SwiftUI's openURL environment. This view loads no remote media.
    public init(_ markdown: String, inlineContent: ((String) -> AttributedString)? = nil) {
        self.blocks = AIMarkdownBlock.parse(markdown)
        self.inlineContent = inlineContent
    }

    private func attributed(_ text: String) -> AttributedString {
        if let inlineContent { return inlineContent(text) }
        return (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .code(let code):
                    ScrollView(.horizontal) {
                        Text(code).font(.footnote.monospaced()).padding(12)
                    }.background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
                case .line(let line):
                    lineView(line)
                case .table(let rows):
                    AIMarkdownTable(rows: rows.map { $0.map(attributed) })
                }
            }
        }.lineSpacing(4).aiTextSelectionEnabled()
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func lineView(_ raw: String) -> some View {
        let line = raw.trimmingCharacters(in: .whitespaces)
        let indent = min(raw.prefix { $0 == " " }.count / 2, 4)
        if line.isEmpty {
            Color.clear.frame(height: 5)
        } else if let heading = AIMarkdownLineRules.parseHeading(line) {
            Text(attributed(heading.content))
                .font(heading.level == 1 ? .title3.weight(.semibold) : .headline).padding(.top, 8)
        } else if let listItem = AIMarkdownLineRules.parseListItem(line) {
            let marker = listItem.marker
            let text = listItem.text
            if AIMarkdownLineRules.isThematicBreak(marker: marker, text: text) {
                AIMarkdownDivider()
            } else if let task = AIMarkdownLineRules.taskState(forMarker: marker) {
                listItemView(text, indent: indent) { AIMarkdownTaskMarker(state: task) }
                    .accessibilityElement(children: .combine)
            } else {
                listItemView(text, indent: indent) { Text(marker).foregroundStyle(.secondary) }
            }
        } else if line.hasPrefix("> ") {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2).fill(theme.border).frame(width: 3)
                Text(attributed(String(line.dropFirst(2)))).foregroundStyle(.secondary)
            }.fixedSize(horizontal: false, vertical: true).padding(.vertical, 4)
        } else if AIMarkdownLineRules.isThematicBreak(raw) {
            AIMarkdownDivider()
        } else {
            Text(attributed(raw)).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func listItemView<Marker: View>(
        _ text: String,
        indent: Int,
        @ViewBuilder marker: () -> Marker
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            marker().frame(minWidth: 14, alignment: .trailing)
            Text(attributed(text)).frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.leading, CGFloat(indent) * 16)
    }
}
