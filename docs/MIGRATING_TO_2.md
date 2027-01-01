# Migrating to 2.0

Version 2 draws with system controls. Content no longer has glass, borders or nested cards, long content wraps or scrolls instead of being cut off, and options that only changed the decoration are gone.

Most apps need to change only the lines the compiler points at. Nothing about the data you pass in has changed.

| Removed | Use instead |
| --- | --- |
| `AIMessageSurfaceStyle`, `AIMessage(surfaceStyle:)` | Nothing. User messages have a plain bubble; assistant messages have no surface. |
| `AIReasoningSurfaceStyle`, `AIReasoning(surfaceStyle:)` | Nothing. It is a standard disclosure group. |
| `AIPromptSurfaceStyle.floating` and `.cornerRadius` | `.glass`, now also the default of `AIPromptComposer` |
| `AISnippetStyle`, `AISnippet(style:)` | Nothing. A snippet is as wide as its command. |
| `AIElementsTheme.surface` and its initializer argument | `.groupBoxStyle(_:)` |
| `AISources(maxDomainBadges:)`, `AISourcesGrouper.overflowDomains(_:limit:)` | Nothing. The header wraps and the list shows every domain. |
| `AILiquidGlassContainer` | SwiftUI's `GlassEffectContainer` |
| `AIWorkflowViewport.offset` | Nothing. The canvas scrolls. |
| `AIThemePreset`, `AIElementsTheme.preset(_:density:)`, `.aiElementsPreset(_:density:)` | `.aiElementsTheme(AIElementsTheme(...))`, `.groupBoxStyle(_:)` |
| `AIDensity`, `AIElementsTheme.withDensity(_:)`, `.aiElementsDensity(_:)`, `EnvironmentValues.aiElementsDensity`, `AISpacingScale`, `AIRadiusScale` | `.controlSize(_:)` |
| `AIElementsTheme.glassSpacing` and its initializer argument | Nothing. It had no effect. |
| `AISRGBColor`, `AIWCAGContrast`, `AIWCAGLevel`, `AIContrastCheckResult`, `AIElementsThemeAudit` | Nothing. Colours are the system's, which follow Increase Contrast. |
| `AIPlatformCapabilities`, `AIPasteboard.isSupported` | Nothing. All but `supportsNativeLiquidGlass` were always true. For that one use `#available(iOS 26, macOS 26, *)`. |
| `AIComponentCatalog`, `AIComponentCatalogRegistry`, `AIComponentCatalogSection`, `AIComponentCategory`, `AIComponentDescriptor` | The demo app in `Demo/` |

## Look

- Cards use `GroupBox`. To change them all, set one `GroupBoxStyle`: `.groupBoxStyle(MyGroupBoxStyle())`.
- `AITool` shows a flat JSON input as labelled rows, with the JSON under Raw Input. `AIToolInput` is that view on its own. Input that rows could misstate, such as a repeated name or hidden characters, stays raw with a notice.
- `AIConfirmation` always shows the proposed input. `onApprove` now receives the edited input whenever it differs from the proposal, and `nil` when it does not.
- Everything that opens in place uses the same arrow: right when closed, down when open. `.disclosureGroupStyle(.aiElements)` gives your own groups the same look.
- Buttons use the system bordered styles with `AIElementsTheme.accent`, which is the app's accent colour unless you set it.
- The rest of the theme: `muted` colours secondary text, `border` colours rules and tracks, and `glassCornerRadius` shapes floating controls.
- `AIIcon` now grows with the text size. `size` is its size at the default one.
- `liquidGlassSurface(style:cornerRadius:)` is still there, for your own controls that float above content.

## Platforms

tvOS and watchOS are no longer listed, and visionOS now starts at 26. 1.0.0 named all three but built for none of them.

## New

- `AIMarkdownTable` shows a table that wraps long cells and scrolls sideways when it is still too wide.
- `AIWrappingRow` is an `HStack` whose parts move onto further lines at accessibility text sizes.
