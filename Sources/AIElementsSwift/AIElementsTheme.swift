import SwiftUI

/// Shared visual tokens. Colors resolve in the current light/dark appearance.
/// The host app retains control over typography and surrounding page layout.
public struct AIElementsTheme: Equatable, Sendable {
    public var surface: Color
    public var border: Color
    public var accent: Color
    public var muted: Color
    /// Corner radius for Liquid Glass surfaces (HIG token, default 16).
    public var glassCornerRadius: CGFloat
    /// Spacing inside `AILiquidGlassContainer` (HIG token, default 0).
    public var glassSpacing: CGFloat
    /// Minimum hit target for interactive elements (HIG: 44 pt).
    public var minimumInteractiveSize: CGFloat

    public init(
        surface: Color = .primary.opacity(0.045),
        border: Color = .primary.opacity(0.10),
        accent: Color = .accentColor,
        muted: Color = .secondary,
        glassCornerRadius: CGFloat = 16,
        glassSpacing: CGFloat = 0,
        minimumInteractiveSize: CGFloat = 44
    ) {
        self.surface = surface
        self.border = border
        self.accent = accent
        self.muted = muted
        self.glassCornerRadius = glassCornerRadius
        self.glassSpacing = glassSpacing
        self.minimumInteractiveSize = minimumInteractiveSize
    }
}

private struct AIElementsThemeKey: EnvironmentKey {
    static let defaultValue = AIElementsTheme()
}

/// Pure, testable HIG decisions shared by the foundation views.
///
/// Views still own their `@ScaledMetric` / `@Environment` reads; these helpers
/// only encode the rules (44 pt hit targets, Reduce Motion gates) so they
/// can be unit-tested without a view hierarchy.
public enum AIHIG {
    /// The HIG minimum interactive size (44 pt).
    public static let minimumInteractiveSize: CGFloat = 44

    /// Enforces the minimum hit target for a control of the given size.
    public static func hitTargetSize(for size: CGFloat, minimum: CGFloat = minimumInteractiveSize) -> CGFloat {
        max(size, minimum)
    }

    /// Animations run only when the user has not asked for reduced motion.
    public static func shouldAnimate(reduceMotion: Bool) -> Bool { !reduceMotion }
}

public extension EnvironmentValues {
    var aiElementsTheme: AIElementsTheme {
        get { self[AIElementsThemeKey.self] }
        set { self[AIElementsThemeKey.self] = newValue }
    }
}

public extension View {
    /// Overrides tokens for this subtree without introducing app-specific dependencies.
    func aiElementsTheme(_ theme: AIElementsTheme) -> some View {
        environment(\.aiElementsTheme, theme)
    }
}
