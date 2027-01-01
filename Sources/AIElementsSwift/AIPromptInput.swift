import SwiftUI

/// Visual chrome variants for `AIPromptInput`.
public enum AIPromptSurfaceStyle: String, Equatable, Sendable, CaseIterable {
    /// Default Liquid Glass input bar.
    case glass
    /// Flat system fill, for a composer inside other content.
    case bordered
    /// Higher-radius floating Liquid Glass dock suited for bottom chat composers.
    case floating

    public var cornerRadius: CGFloat {
        switch self {
        case .glass: 12
        case .bordered: 12
        case .floating: 18
        }
    }
}

/// A composition surface, independent of editor technology and request state.
/// Pass `EmptyView` for an unused header or footer, or use the single-slot
/// convenience initializer when only an editor is needed. The host handles
/// submission, keyboard input, focus ownership, attachments, and measurements.
public struct AIPromptInput<Header: View, Editor: View, Footer: View>: View {
    private let isFocused: Bool
    private let isDisabled: Bool
    private let surfaceStyle: AIPromptSurfaceStyle
    private let header: Header
    private let editor: Editor
    private let footer: Footer

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 10

    public init(
        isFocused: Bool = false,
        isDisabled: Bool = false,
        surfaceStyle: AIPromptSurfaceStyle = .glass,
        @ViewBuilder header: () -> Header,
        @ViewBuilder editor: () -> Editor,
        @ViewBuilder footer: () -> Footer
    ) {
        self.isFocused = isFocused
        self.isDisabled = isDisabled
        self.surfaceStyle = surfaceStyle
        self.header = header()
        self.editor = editor()
        self.footer = footer()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            editor
            footer
        }
        .padding(padding)
        .modifier(AIPromptInputSurfaceModifier(style: surfaceStyle))
        .opacity(isDisabled ? 0.65 : 1.0)
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil, value: isFocused)
        .accessibilityLabel("Message input")
    }
}

public extension AIPromptInput where Header == EmptyView, Footer == EmptyView {
    /// Convenience initializer when neither header nor footer slots are needed.
    init(
        isFocused: Bool = false,
        isDisabled: Bool = false,
        surfaceStyle: AIPromptSurfaceStyle = .glass,
        @ViewBuilder editor: () -> Editor
    ) {
        self.init(
            isFocused: isFocused,
            isDisabled: isDisabled,
            surfaceStyle: surfaceStyle,
            header: { EmptyView() },
            editor: editor,
            footer: { EmptyView() }
        )
    }
}

private struct AIPromptInputSurfaceModifier: ViewModifier {
    let style: AIPromptSurfaceStyle
    @Environment(\.aiElementsTheme) private var theme

    func body(content: Content) -> some View {
        switch style {
        case .glass, .floating:
            content.liquidGlassSurface(cornerRadius: style.cornerRadius)
        case .bordered:
            content.background(.fill.quaternary, in: .rect(cornerRadius: style.cornerRadius))
        }
    }
}

#if DEBUG
#Preview("Prompt input surfaces") {
    VStack(spacing: 16) {
        AIPromptInput(isFocused: true, surfaceStyle: .glass) {
            Text("Ask anything about your codebase…")
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        AIPromptInput(isFocused: false, surfaceStyle: .floating) {
            Text("Floating dock composer surface")
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    .padding(24)
    .frame(width: 420)
}
#endif
