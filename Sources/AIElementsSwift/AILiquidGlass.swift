import SwiftUI

/// Which surface a view should use, resolved from platform availability and
/// the user's Reduce Transparency preference. Pure and testable: the view
/// modifiers below are the only places that touch `glassEffect`.
public enum AILiquidGlassMaterial: Sendable, Equatable {
    case glass
    case regularMaterial
    case ultraThinMaterial

    /// Liquid Glass only when it exists *and* transparency is welcome.
    /// Reduce Transparency always wins (opaque-ish `.regularMaterial`);
    /// older platforms get `.ultraThinMaterial`.
    public static func resolve(isAvailable: Bool, reduceTransparency: Bool) -> Self {
        if reduceTransparency { return .regularMaterial }
        return isAvailable ? .glass : .ultraThinMaterial
    }
}

/// The flavour of Liquid Glass a surface requests.
public enum AILiquidGlassStyle: Sendable, Equatable {
    case regular
    case clear
    case interactive
}

public extension View {
    /// Liquid Glass for a control that floats above scrolling content, such as a composer. Apple keeps glass
    /// out of the content layer, so never put it on messages, rows or cards, or on top of other glass.
    /// Falls back to a material on older systems and with Reduce Transparency.
    func liquidGlassSurface(
        style: AILiquidGlassStyle = .regular,
        cornerRadius: CGFloat = 16
    ) -> some View {
        modifier(AILiquidGlassSurfaceModifier(style: style, cornerRadius: cornerRadius))
    }
}

private struct AILiquidGlassSurfaceModifier: ViewModifier {
    let style: AILiquidGlassStyle
    let cornerRadius: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        #if compiler(>=6.2) && !os(visionOS)
        if #available(iOS 26.0, macOS 26.0, tvOS 26.0, watchOS 26.0, *) {
            switch AILiquidGlassMaterial.resolve(isAvailable: true, reduceTransparency: reduceTransparency) {
            case .glass:
                content.glassEffect(glass, in: RoundedRectangle(cornerRadius: cornerRadius))
            case .regularMaterial:
                content.background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
            case .ultraThinMaterial:
                content.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
            }
        } else {
            fallbackMaterial(content)
        }
        #else
        fallbackMaterial(content)
        #endif
    }

    @ViewBuilder
    private func fallbackMaterial(_ content: Content) -> some View {
        switch AILiquidGlassMaterial.resolve(isAvailable: false, reduceTransparency: reduceTransparency) {
        case .regularMaterial:
            content.background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
        case .glass, .ultraThinMaterial:
            content.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
        }
    }

    #if compiler(>=6.2) && !os(visionOS)
    @available(iOS 26.0, macOS 26.0, tvOS 26.0, watchOS 26.0, *)
    private var glass: Glass {
        switch style {
        case .regular: .regular
        case .clear: .clear
        case .interactive: .regular.interactive()
        }
    }
    #endif
}

#if DEBUG
#Preview("Floating control") {
    ScrollView {
        Text(String(repeating: "Content scrolls behind the floating control. ", count: 40)).padding()
    }
    .overlay(alignment: .bottom) {
        Text("3 new messages")
            .padding()
            .liquidGlassSurface(style: .interactive, cornerRadius: 22)
            .padding()
    }
    .frame(width: 360, height: 300)
}
#endif
