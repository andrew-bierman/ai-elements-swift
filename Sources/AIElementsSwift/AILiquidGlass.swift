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
    /// Applies Liquid Glass on iOS 26 / macOS 26 (Swift 6.2+), falling back
    /// to a material surface when the platform is older or Reduce
    /// Transparency is on. The corner radius is a HIG token, not a
    /// hard-coded magic number at call sites that care.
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

/// Groups sibling glass surfaces so they blend as one material, per the
/// Liquid Glass guidance. On older platforms / compilers it degrades to a
/// plain stack with the same spacing.
public struct AILiquidGlassContainer<Content: View>: View {
    private let spacing: CGFloat
    private let content: () -> Content

    public init(spacing: CGFloat = 0, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    public var body: some View {
        #if compiler(>=6.2) && !os(visionOS)
        if #available(iOS 26.0, macOS 26.0, tvOS 26.0, watchOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            VStack(spacing: spacing) { content() }
        }
        #else
        VStack(spacing: spacing) { content() }
        #endif
    }
}

#if DEBUG
#Preview("Liquid Glass surfaces") {
    AILiquidGlassContainer(spacing: 12) {
        VStack(spacing: 12) {
            Text("Regular glass surface")
                .font(.footnote.weight(.medium))
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .liquidGlassSurface(style: .regular)
            Text("Clear glass surface")
                .font(.footnote.weight(.medium))
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .liquidGlassSurface(style: .clear)
            Text("Interactive glass surface")
                .font(.footnote.weight(.medium))
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .liquidGlassSurface(style: .interactive)
        }
    }
    .padding(24)
    .frame(width: 360)
}
#endif
