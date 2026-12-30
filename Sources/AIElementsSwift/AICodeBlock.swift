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
    @State private var isCopied: Bool
    @State private var copyTrigger = 0
    @State private var wrapTrigger = 0
    @State private var numberTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
        _isCopied = State(initialValue: false)
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                Rectangle().fill(theme.border).frame(height: 1)
                content
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .onDisappear { resetTask?.cancel() }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: language.systemName)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(theme.muted)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title ?? language.displayName)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                if title != nil {
                    Text(language.displayName)
                        .font(.caption2)
                        .foregroundStyle(theme.muted)
                }
            }
            Spacer(minLength: 8)
            if isCopied {
                Text("Copied")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(theme.accent)
                    .transition(.opacity)
            }
            controls
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: isCopied)
    }

    private var controls: some View {
        HStack(spacing: 0) {
            controlButton(
                systemName: "text.justify.left",
                label: isWrapped ? "Disable line wrap" : "Wrap lines",
                value: isWrapped ? "On" : "Off",
                isActive: isWrapped
            ) {
                wrapTrigger += 1
                isWrapped.toggle()
            }
            controlButton(
                systemName: "number",
                label: showsLineNumbers ? "Hide line numbers" : "Show line numbers",
                value: showsLineNumbers ? "On" : "Off",
                isActive: showsLineNumbers
            ) {
                numberTrigger += 1
                showsLineNumbers.toggle()
            }
            controlButton(
                systemName: isCopied ? "checkmark" : "doc.on.doc",
                label: "Copy code",
                value: isCopied ? "Copied" : "Not copied",
                isActive: isCopied
            ) {
                copy()
            }
        }
        .sensoryFeedback(.selection, trigger: wrapTrigger)
        .sensoryFeedback(.selection, trigger: numberTrigger)
        .sensoryFeedback(.success, trigger: copyTrigger)
    }

    private func controlButton(systemName: String, label: String, value: String,
                               isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(isActive ? theme.accent : theme.muted)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
        .accessibilityLabel(label)
        .accessibilityValue(value)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - Content

    @ViewBuilder private var content: some View {
        if code.isEmpty {
            Text("No code to display")
                .font(.footnote)
                .foregroundStyle(theme.muted)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            if isWrapped {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(tokenizedLines.enumerated()), id: \.offset) { index, tokens in
                        lineRow(index: index, tokens: tokens)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(tokenizedLines.enumerated()), id: \.offset) { index, tokens in
                            lineRow(index: index, tokens: tokens)
                        }
                    }
                    .padding(12)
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

    // MARK: - Actions

    private func copy() {
        AIPasteboard.copy(code)
        copyTrigger += 1
        isCopied = true
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            isCopied = false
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
