import SwiftUI

/// Colours used to highlight code tokens. Hosts can override them to match
/// their own editor palette without changing the tokenizer.
public struct AICodePalette: Equatable, Sendable {
    public var keyword: Color
    public var string: Color
    public var comment: Color
    public var number: Color
    public var plain: Color

    public init(
        keyword: Color = .purple,
        string: Color = .green,
        comment: Color = .secondary,
        number: Color = .orange,
        plain: Color = .primary
    ) {
        self.keyword = keyword
        self.string = string
        self.comment = comment
        self.number = number
        self.plain = plain
    }
}

/// A native, syntax-highlighted code block.
///
/// The block renders a language header, copy-to-clipboard with confirmation,
/// a line-wrap toggle, and optional line numbers. Highlighting is produced by
/// the lightweight `AICodeTokenizer`; the code is never executed, evaluated,
/// or sent anywhere by this view.
public struct AICodeBlock: View {
    private let code: String
    private let language: AICodeLanguage
    private let title: String?
    private let palette: AICodePalette
    private let tokenizedLines: [[AICodeToken]]

    @State private var isWrapped: Bool
    @State private var showsLineNumbers: Bool

    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var menuIconSize: CGFloat = 20
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 13

    public init(
        _ code: String,
        language: AICodeLanguage = .plainText,
        title: String? = nil,
        showsLineNumbers: Bool = true,
        lineWrap: Bool = false,
        palette: AICodePalette = AICodePalette()
    ) {
        self.code = code
        self.language = language
        self.title = title
        self.palette = palette
        self.tokenizedLines = code.isEmpty ? [] : AICodeTokenizer.lines(code, language: language)
        _isWrapped = State(initialValue: lineWrap)
        _showsLineNumbers = State(initialValue: showsLineNumbers)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            content
        }
        .aiContentGroup()
    }

    // MARK: - Header

    private var header: some View {
        AIAdaptiveRow {
            HStack(spacing: 8) {
                Image(systemName: language.systemName)
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(theme.muted)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title ?? language.displayName)
                        .font(.footnote.weight(.semibold))
                    if title != nil {
                        Text(language.displayName)
                            .font(.caption2)
                            .foregroundStyle(theme.muted)
                    }
                }
            }
        } details: {
            controls
        }
    }

    /// Copy stays in reach; the two display options live in a menu.
    private var controls: some View {
        HStack(spacing: 24) {
            AICopyButton(label: "Copy Code") { code }
            Menu {
                Toggle("Wrap Lines", systemImage: "text.justify.left", isOn: $isWrapped)
                Toggle("Line Numbers", systemImage: "number", isOn: $showsLineNumbers)
            } label: {
                Label("Display Options", systemImage: "ellipsis")
                    .labelStyle(.iconOnly)
                    #if !os(macOS)
                    .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                    .contentShape(Rectangle())
                    #endif
            }
            .aiBorderlessMenuStyle()
            .fixedSize()
            #if os(macOS)
            .menuIndicator(.hidden)
            #else
            // A menu ignores a larger content shape, so give back the space its touch area adds.
            .padding(-max(0, (theme.minimumInteractiveSize - menuIconSize) / 2))
            #endif
        }
    }

    // MARK: - Content

    @ViewBuilder private var content: some View {
        if code.isEmpty {
            Text("No code to display")
                .font(.footnote)
                .foregroundStyle(theme.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            if isWrapped {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(tokenizedLines.enumerated()), id: \.offset) { index, tokens in
                        lineRow(index: index, tokens: tokens)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                AISidewaysScroll {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(tokenizedLines.enumerated()), id: \.offset) { index, tokens in
                            lineRow(index: index, tokens: tokens)
                        }
                    }
                }
            }
        }
    }

    private func lineRow(index: Int, tokens: [AICodeToken]) -> some View {
        HStack(alignment: .top, spacing: 10) {
            if showsLineNumbers {
                Text("\(index + 1)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.muted)
                    .frame(minWidth: 22, alignment: .trailing)
                    .accessibilityHidden(true)
            }
            highlighted(tokens)
                .font(.footnote.monospaced())
                .aiTextSelectionEnabled()
                .fixedSize(horizontal: !isWrapped, vertical: true)
                .frame(maxWidth: isWrapped ? CGFloat.infinity : nil, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(showsLineNumbers ? "Line \(index + 1)" : "Code")
        .accessibilityValue(tokens.map(\.text).joined())
    }

    private func highlighted(_ tokens: [AICodeToken]) -> Text {
        tokens.reduce(Text("")) { partial, token in
            partial + Text(token.text).foregroundColor(color(for: token.kind))
        }
    }

    private func color(for kind: AICodeTokenKind) -> Color {
        switch kind {
        case .keyword: palette.keyword
        case .string: palette.string
        case .comment: palette.comment
        case .number: palette.number
        case .plain: palette.plain
        }
    }

}

#if DEBUG
#Preview("Code block") {
    ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            AICodeBlock(
                """
                import SwiftUI

                struct Greeting: View {
                    let name: String  // Displayed in the header

                    var body: some View {
                        Text("Hello, \\(name)!")
                    }
                }
                """,
                language: .swift,
                title: "Greeting.swift"
            )
            AICodeBlock(
                "{\"name\": \"ai-elements-swift\", \"stars\": 42, \"private\": true}",
                language: .json,
                title: "package.json"
            )
        }
        .padding(24)
    }
    .frame(width: 620, height: 620)
}
#endif
