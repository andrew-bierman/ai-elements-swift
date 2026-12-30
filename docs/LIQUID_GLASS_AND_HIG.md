# Liquid Glass & Apple HIG Architecture

`AIElementsSwift` is engineered as a native-first SwiftUI component library for macOS 14.2+ and iOS 17+, with first-class support for iOS 26 / macOS 26 Liquid Glass.

## 1. Liquid Glass Surface Ladder

All glass surfaces flow through `View.liquidGlassSurface(style:cornerRadius:)` and `AILiquidGlassContainer` in `Sources/AIElementsSwift/AILiquidGlass.swift`.

| Platform / Compiler | Reduce Transparency | Resolved Surface (`AILiquidGlassMaterial`) |
| --- | --- | --- |
| iOS 26 / macOS 26 (`compiler(>=6.2)`) | Off | `.glassEffect(.regular / .clear / .regular.interactive(), in: RoundedRectangle)` |
| iOS 26 / macOS 26 (`compiler(>=6.2)`) | On | `.regularMaterial` (opaque-leaning fallback) |
| macOS 14.2–15 / iOS 17–18 | Off | `.ultraThinMaterial` |
| macOS 14.2–15 / iOS 17–18 | On | `.regularMaterial` |

### Grouping Sibling Glass Controls

When multiple interactive pills or buttons sit adjacent (for example, `AIMessageActionBar`, `AIPromptComposer`'s footer bar, `AIModelPickerCatalog`'s capability strip, or `AIToolCallGroup`), wrap them in `AILiquidGlassContainer(spacing:)`:

- On iOS 26 / macOS 26, this renders a native `GlassEffectContainer(spacing:)` so sibling glass surfaces blend optically into a unified material layer.
- On older OS versions, it degrades cleanly to a `VStack(spacing:)` without changing layout semantics.

## 2. Accessibility & Apple HIG Invariants

### Reduce Motion

Every animated transition, pulsing cursor, shimmer, or disclosure chevron checks `@Environment(\.accessibilityReduceMotion)` through `AIHIG.shouldAnimate(reduceMotion:)`:

- `AIShimmer` renders static text when Reduce Motion is enabled.
- `AIStreamingText`'s inline cursor remains steady without pulsing.
- Disclosure groups, popovers, and filter transitions disable slide/spring motion or fall back to instant opacity/state switches.

### Hit Targets & Dynamic Type

- Interactive controls enforce `AIHIG.hitTargetSize(for:minimum:)` with a **44 pt** floor (`AIHIG.minimumInteractiveSize`).
- High Contrast preset (`AIElementsTheme.preset(.highContrast)`) raises the interactive floor to **48 pt** and widens container spacing.
- Icon sizes, padding, and corner radii scale with `@ScaledMetric(relativeTo:)` so layouts remain legible across all Dynamic Type accessibility sizes.

### VoiceOver Semantics

- **Composite readouts** (status badges, metric pills, metadata headers) use `.accessibilityElement(children: .combine)` with a single pure, unit-tested formatter string so VoiceOver announces complete context without fragmented stops.
- **Interactive containers** (cards, message bubbles, tool calls, toolbars) use `.accessibilityElement(children: .contain)` so keyboard and VoiceOver users can navigate directly to nested buttons and copy actions.
- **Selection controls** (filter chips, model options, feedback toggles, question choices) declare `.accessibilityAddTraits(.isSelected)` and explicit `.accessibilityValue(...)`.

### Haptics (`sensoryFeedback`)

Components attach declarative `.sensoryFeedback(...)` triggers without importing UIKit/AppKit haptics directly:

- `.selection`: disclosure toggles, filter changes, picker selections, tab switches.
- `.success`: clipboard copy confirmations, message submission, approval confirmation, positive feedback.
- `.warning`: stop-generation actions, negative feedback, destructive confirmation warnings.

## 3. Theme Presets, Density & WCAG Contrast Auditing

`Sources/AIElementsSwift/AIElementsDesignTokens.swift` extends `AIElementsTheme` with:

- **Density presets (`AIDensity`)**: `.compact`, `.comfortable`, and `.spacious` (`\.aiElementsDensity` environment key + `AISpacingScale` / `AIRadiusScale`).
- **Built-in theme presets (`AIThemePreset`)**: `.standard`, `.highContrast`, `.midnight`, and `.paper` via `.aiElementsPreset(_:density:)`.
- **WCAG 2.1 contrast auditing (`AISRGBColor`, `AIWCAGContrast`, `AIElementsThemeAudit`)**: pure, unit-tested relative-luminance and contrast-ratio verification ensuring all built-in palette pairs satisfy AA (4.5:1) or AAA (7.0:1) contrast requirements.
