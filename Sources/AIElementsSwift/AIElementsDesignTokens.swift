import Foundation
import SwiftUI

/// Layout density preset controlling component padding, spacing, and corner radii.
///
/// Minimum interactive hit targets always respect Apple HIG (44 pt floor) even
/// under `.compact` density so touch and pointer usability never degrades.
public enum AIDensity: String, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case compact
    case comfortable
    case spacious

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .compact: "Compact"
        case .comfortable: "Comfortable"
        case .spacious: "Spacious"
        }
    }

    /// Multiplier applied to base spacing tokens.
    public var spacingScale: CGFloat {
        switch self {
        case .compact: 0.75
        case .comfortable: 1.0
        case .spacious: 1.25
        }
    }

    /// Default card interior padding in points.
    public var cardPadding: CGFloat {
        switch self {
        case .compact: 10
        case .comfortable: 14
        case .spacious: 18
        }
    }

    /// Default spacing between stacked elements inside a card.
    public var stackSpacing: CGFloat {
        switch self {
        case .compact: 6
        case .comfortable: 10
        case .spacious: 14
        }
    }

    /// Default Liquid Glass corner radius for this density.
    public var glassCornerRadius: CGFloat {
        switch self {
        case .compact: 12
        case .comfortable: 16
        case .spacious: 20
        }
    }

    /// Resolves spacing tokens scaled for this density.
    public var spacing: AISpacingScale {
        AISpacingScale(scale: spacingScale)
    }

    /// Resolves corner radius tokens for this density.
    public var radii: AIRadiusScale {
        AIRadiusScale(density: self)
    }
}

/// Deterministic spacing ladder derived from an `AIDensity` scale factor.
public struct AISpacingScale: Equatable, Sendable {
    public let xxs: CGFloat
    public let xs: CGFloat
    public let sm: CGFloat
    public let md: CGFloat
    public let lg: CGFloat
    public let xl: CGFloat
    public let xxl: CGFloat

    public init(scale: CGFloat = 1.0) {
        let clamped = max(0.5, min(scale, 2.0))
        self.xxs = (2 * clamped).rounded()
        self.xs = (4 * clamped).rounded()
        self.sm = (8 * clamped).rounded()
        self.md = (12 * clamped).rounded()
        self.lg = (16 * clamped).rounded()
        self.xl = (24 * clamped).rounded()
        self.xxl = (32 * clamped).rounded()
    }
}

/// Deterministic corner radius ladder aligned with Liquid Glass surfaces.
public struct AIRadiusScale: Equatable, Sendable {
    public let sm: CGFloat
    public let md: CGFloat
    public let lg: CGFloat
    public let xl: CGFloat
    public let pill: CGFloat

    public init(density: AIDensity = .comfortable) {
        switch density {
        case .compact:
            self.sm = 6
            self.md = 10
            self.lg = 12
            self.xl = 16
            self.pill = 999
        case .comfortable:
            self.sm = 8
            self.md = 12
            self.lg = 16
            self.xl = 20
            self.pill = 999
        case .spacious:
            self.sm = 10
            self.md = 14
            self.lg = 20
            self.xl = 24
            self.pill = 999
        }
    }
}

/// Built-in visual presets for `AIElementsTheme`.
public enum AIThemePreset: String, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case standard
    case highContrast
    case midnight
    case paper

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .standard: "Standard"
        case .highContrast: "High Contrast"
        case .midnight: "Midnight"
        case .paper: "Paper"
        }
    }

    public var description: String {
        switch self {
        case .standard: "Adaptive system surfaces with Liquid Glass defaults"
        case .highContrast: "Reinforced borders and WCAG AAA foreground contrast"
        case .midnight: "Deep slate surfaces tuned for dark developer workspaces"
        case .paper: "Warm, low-glare reading surfaces for long-form writing"
        }
    }
}

public extension AIElementsTheme {
    /// Creates an `AIElementsTheme` configured for a named `AIThemePreset`.
    static func preset(_ preset: AIThemePreset, density: AIDensity = .comfortable) -> AIElementsTheme {
        switch preset {
        case .standard:
            return AIElementsTheme(
                surface: .primary.opacity(0.045),
                border: .primary.opacity(0.10),
                accent: .accentColor,
                muted: .secondary,
                glassCornerRadius: density.glassCornerRadius,
                glassSpacing: 0,
                minimumInteractiveSize: AIHIG.minimumInteractiveSize
            )
        case .highContrast:
            return AIElementsTheme(
                surface: .primary.opacity(0.09),
                border: .primary.opacity(0.42),
                accent: .accentColor,
                muted: .primary.opacity(0.78),
                glassCornerRadius: density.glassCornerRadius,
                glassSpacing: 4,
                minimumInteractiveSize: max(AIHIG.minimumInteractiveSize, 48)
            )
        case .midnight:
            return AIElementsTheme(
                surface: Color(red: 0.11, green: 0.13, blue: 0.17),
                border: Color(red: 0.24, green: 0.28, blue: 0.36),
                accent: Color(red: 0.38, green: 0.65, blue: 0.98),
                muted: Color(red: 0.64, green: 0.70, blue: 0.79),
                glassCornerRadius: density.glassCornerRadius,
                glassSpacing: 0,
                minimumInteractiveSize: AIHIG.minimumInteractiveSize
            )
        case .paper:
            return AIElementsTheme(
                surface: Color(red: 0.96, green: 0.95, blue: 0.92),
                border: Color(red: 0.82, green: 0.79, blue: 0.74),
                accent: Color(red: 0.07, green: 0.29, blue: 0.58),
                muted: Color(red: 0.33, green: 0.31, blue: 0.28),
                glassCornerRadius: density.glassCornerRadius,
                glassSpacing: 0,
                minimumInteractiveSize: AIHIG.minimumInteractiveSize
            )
        }
    }

    /// Returns a copy of this theme adjusted for `density`.
    func withDensity(_ density: AIDensity) -> AIElementsTheme {
        var copy = self
        copy.glassCornerRadius = density.glassCornerRadius
        return copy
    }
}

private struct AIDensityKey: EnvironmentKey {
    static let defaultValue: AIDensity = .comfortable
}

public extension EnvironmentValues {
    /// Current layout density for AI Elements components.
    var aiElementsDensity: AIDensity {
        get { self[AIDensityKey.self] }
        set { self[AIDensityKey.self] = newValue }
    }
}

public extension View {
    /// Applies a layout density preset to AI Elements views in this subtree.
    func aiElementsDensity(_ density: AIDensity) -> some View {
        environment(\.aiElementsDensity, density)
    }

    /// Applies both a built-in theme preset and layout density in one modifier.
    func aiElementsPreset(_ preset: AIThemePreset, density: AIDensity = .comfortable) -> some View {
        environment(\.aiElementsTheme, AIElementsTheme.preset(preset, density: density))
            .environment(\.aiElementsDensity, density)
    }
}

// MARK: - Pure sRGB & WCAG 2.1 Contrast Auditing

/// Pure sRGB color triplet with components clamped to `0...1` for deterministic
/// WCAG 2.1 relative-luminance and contrast-ratio verification.
public struct AISRGBColor: Equatable, Hashable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = Self.clamp(red)
        self.green = Self.clamp(green)
        self.blue = Self.clamp(blue)
    }

    /// Parses `#RRGGBB`, `RRGGBB`, `#RGB`, or `RGB` hex strings.
    public init?(hex: String) {
        let trimmed = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        let raw = trimmed.hasPrefix("#") ? String(trimmed.dropFirst()) : trimmed
        let expanded: String
        if raw.count == 3 {
            expanded = raw.map { "\($0)\($0)" }.joined()
        } else if raw.count == 6 {
            expanded = raw
        } else {
            return nil
        }

        guard let value = UInt32(expanded, radix: 16) else { return nil }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }

    /// Uppercase `#RRGGBB` hex representation.
    public var hexString: String {
        let r = Int((red * 255.0).rounded())
        let g = Int((green * 255.0).rounded())
        let b = Int((blue * 255.0).rounded())
        return AINumberFormat.hexColor(red: r, green: g, blue: b)
    }

    /// Bridges to SwiftUI `Color` in the sRGB color space.
    public var swiftUIColor: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: 1.0)
    }

    private static func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }
}

/// WCAG 2.1 contrast conformance tier for a foreground/background pair.
public enum AIWCAGLevel: String, CaseIterable, Equatable, Sendable {
    case fail
    case aaLarge
    case aaNormal
    case aaaNormal

    public var minimumRatio: Double {
        switch self {
        case .fail: 1.0
        case .aaLarge: 3.0
        case .aaNormal: 4.5
        case .aaaNormal: 7.0
        }
    }

    public var label: String {
        switch self {
        case .fail: "Fail"
        case .aaLarge: "AA Large"
        case .aaNormal: "AA"
        case .aaaNormal: "AAA"
        }
    }
}

/// Pure WCAG 2.1 relative-luminance and contrast-ratio calculations.
public enum AIWCAGContrast {
    /// Computes WCAG 2.1 relative luminance in `0...1`.
    public static func relativeLuminance(of color: AISRGBColor) -> Double {
        func linearize(_ channel: Double) -> Double {
            if channel <= 0.03928 {
                return channel / 12.92
            }
            return pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(color.red)
            + 0.7152 * linearize(color.green)
            + 0.0722 * linearize(color.blue)
    }

    /// Computes symmetric WCAG 2.1 contrast ratio in `1.0...21.0`.
    public static func ratio(between first: AISRGBColor, and second: AISRGBColor) -> Double {
        let l1 = relativeLuminance(of: first)
        let l2 = relativeLuminance(of: second)
        let lighter = max(l1, l2)
        let darker = min(l1, l2)
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// Classifies the highest WCAG 2.1 conformance tier met by `foreground` on `background`.
    public static func level(foreground: AISRGBColor, background: AISRGBColor) -> AIWCAGLevel {
        let value = ratio(between: foreground, and: background)
        if value >= AIWCAGLevel.aaaNormal.minimumRatio { return .aaaNormal }
        if value >= AIWCAGLevel.aaNormal.minimumRatio { return .aaNormal }
        if value >= AIWCAGLevel.aaLarge.minimumRatio { return .aaLarge }
        return .fail
    }

    /// Returns whether the pair meets `minimum` WCAG conformance.
    public static func meets(
        _ minimum: AIWCAGLevel,
        foreground: AISRGBColor,
        background: AISRGBColor
    ) -> Bool {
        ratio(between: foreground, and: background) >= minimum.minimumRatio
    }

    /// Picks the candidate foreground color with the highest contrast ratio against `background`.
    public static func bestForeground(
        on background: AISRGBColor,
        candidates: [AISRGBColor] = [
            AISRGBColor(red: 0, green: 0, blue: 0),
            AISRGBColor(red: 1, green: 1, blue: 1)
        ]
    ) -> AISRGBColor? {
        candidates.max { lhs, rhs in
            ratio(between: lhs, and: background) < ratio(between: rhs, and: background)
        }
    }
}

/// Named contrast-pair result produced by `AIElementsThemeAudit`.
public struct AIContrastCheckResult: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let foreground: AISRGBColor
    public let background: AISRGBColor
    public let requiredLevel: AIWCAGLevel
    public let ratio: Double
    public let achievedLevel: AIWCAGLevel

    public var passed: Bool {
        ratio >= requiredLevel.minimumRatio
    }

    public init(
        name: String,
        foreground: AISRGBColor,
        background: AISRGBColor,
        requiredLevel: AIWCAGLevel
    ) {
        self.id = name
        self.name = name
        self.foreground = foreground
        self.background = background
        self.requiredLevel = requiredLevel
        self.ratio = AIWCAGContrast.ratio(between: foreground, and: background)
        self.achievedLevel = AIWCAGContrast.level(foreground: foreground, background: background)
    }
}

/// Deterministic palette contrast audits for the built-in presets.
public enum AIElementsThemeAudit {
    /// Audits the `midnight` dark developer preset against WCAG AA targets.
    public static func auditMidnight() -> [AIContrastCheckResult] {
        let surface = AISRGBColor(red: 0.11, green: 0.13, blue: 0.17)
        let primaryText = AISRGBColor(red: 0.95, green: 0.96, blue: 0.98)
        let mutedText = AISRGBColor(red: 0.64, green: 0.70, blue: 0.79)
        let accent = AISRGBColor(red: 0.38, green: 0.65, blue: 0.98)
        return [
            AIContrastCheckResult(name: "Midnight primary text on surface", foreground: primaryText, background: surface, requiredLevel: .aaaNormal),
            AIContrastCheckResult(name: "Midnight muted text on surface", foreground: mutedText, background: surface, requiredLevel: .aaNormal),
            AIContrastCheckResult(name: "Midnight accent on surface", foreground: accent, background: surface, requiredLevel: .aaNormal)
        ]
    }

    /// Audits the `paper` light reading preset against WCAG AA/AAA targets.
    public static func auditPaper() -> [AIContrastCheckResult] {
        let surface = AISRGBColor(red: 0.96, green: 0.95, blue: 0.92)
        let primaryText = AISRGBColor(red: 0.10, green: 0.10, blue: 0.09)
        let mutedText = AISRGBColor(red: 0.33, green: 0.31, blue: 0.28)
        let accent = AISRGBColor(red: 0.07, green: 0.29, blue: 0.58)
        return [
            AIContrastCheckResult(name: "Paper primary text on surface", foreground: primaryText, background: surface, requiredLevel: .aaaNormal),
            AIContrastCheckResult(name: "Paper muted text on surface", foreground: mutedText, background: surface, requiredLevel: .aaaNormal),
            AIContrastCheckResult(name: "Paper accent on surface", foreground: accent, background: surface, requiredLevel: .aaaNormal)
        ]
    }

    /// Audits light and dark high-contrast surface pairs against WCAG AAA targets.
    public static func auditHighContrast() -> [AIContrastCheckResult] {
        let lightSurface = AISRGBColor(red: 0.91, green: 0.91, blue: 0.91)
        let lightPrimary = AISRGBColor(red: 0.0, green: 0.0, blue: 0.0)
        let darkSurface = AISRGBColor(red: 0.09, green: 0.09, blue: 0.09)
        let darkPrimary = AISRGBColor(red: 1.0, green: 1.0, blue: 1.0)
        return [
            AIContrastCheckResult(name: "High Contrast light primary", foreground: lightPrimary, background: lightSurface, requiredLevel: .aaaNormal),
            AIContrastCheckResult(name: "High Contrast dark primary", foreground: darkPrimary, background: darkSurface, requiredLevel: .aaaNormal)
        ]
    }
}

#if DEBUG
#Preview("Design tokens and theme presets") {
    ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(AIThemePreset.allCases) { preset in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(preset.label)
                            .font(.headline)
                        Spacer()
                        Text(preset.rawValue)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    Text(preset.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .liquidGlassSurface(cornerRadius: AIDensity.comfortable.glassCornerRadius)
                .aiElementsPreset(preset)
            }
        }
        .padding(24)
    }
    .frame(width: 460, height: 520)
}
#endif
