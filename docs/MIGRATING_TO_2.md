# Migrating to 2.0

Version 2 draws with system controls. Content no longer has glass, borders or nested cards, long content wraps or scrolls instead of being cut off, and options that only changed the decoration are gone.

Most apps need to change only the lines the compiler points at. Nothing about the data you pass in has changed.

| Removed | Use instead |
| --- | --- |
| `AIMessageSurfaceStyle`, `AIMessage(surfaceStyle:)` | Nothing. User messages have a plain bubble; assistant messages have no surface. |
| `AIReasoningSurfaceStyle`, `AIReasoning(surfaceStyle:)` | Nothing. It is a standard disclosure group. |
| `AIPromptSurfaceStyle.floating` and `.cornerRadius` | `.glass`, the default |
| `AISources(maxDomainBadges:)`, `AISourcesGrouper.overflowDomains(_:limit:)` | Nothing. The header wraps and the list shows every domain. |
| `AILiquidGlassContainer` | SwiftUI's `GlassEffectContainer` |
| `AIWorkflowViewport.offset` | Nothing. The canvas scrolls. |
| `AIThemePreset`, `AIDensity`, `.aiElementsPreset(_:density:)`, `.aiElementsDensity(_:)`, spacing and radius scales | `.aiElementsTheme(AIElementsTheme(...))`, `.tint(_:)`, `.controlSize(_:)` |
| `AIElementsTheme.glassSpacing` | Nothing. It had no effect. |
| `AISRGBColor`, `AIWCAGContrast`, `AIElementsThemeAudit` | Nothing. Colours are the system's, which follow Increase Contrast. |
| `AIComponentCatalog`, `AIComponentCatalogRegistry` | The demo app in `Demo/` |

## Look

- Cards use `GroupBox`. To change them all, set one `GroupBoxStyle`: `.groupBoxStyle(MyGroupBoxStyle())`.
- Buttons use the system bordered styles and follow `.tint(_:)`.
- `liquidGlassSurface(style:cornerRadius:)` is still there, for your own controls that float above content.

## New

- `AIMarkdownTable` shows a table that wraps long cells and scrolls sideways when it is still too wide.
