# Liquid Glass and the Human Interface Guidelines

`AIElementsSwift` uses system controls and styles wherever one exists, and draws its own shapes only where nothing standard does the job (waveforms, the workflow graph, the code minimap).

## 1. Where Liquid Glass goes

Apple keeps Liquid Glass for controls and navigation that float above content, and asks apps not to use it in the content layer or stack it on other glass. The library follows that:

| What | Surface |
| --- | --- |
| Messages, tool runs, code, sources, cards | Flat, or one system `GroupBox`. A group inside a group stays flat. |
| Buttons inside content | `.bordered`, `.borderedProminent` or `.borderless` |
| Filters | Small bordered capsules; the selected one takes the theme's accent |
| Jump-to-latest button | `.buttonStyle(.glass)` on iOS 26 and macOS 26, `.bordered` before |
| Composer, voice bar, hover toolbar, controls over an image | `liquidGlassSurface(...)`: `glassEffect`, or a material on older systems and with Reduce Transparency |
| Toolbars, sheets, popovers, menus | Nothing added. The system draws them. |

Restyle every content group at once with your own `GroupBoxStyle`:

```swift
ChatView().groupBoxStyle(MyGroupBoxStyle())
```

### Content sets its own size

Text wraps. Code, terminal output, wide tables and the workflow graph scroll sideways inside their own box. A title and its details stack when they no longer fit side by side. Only file paths, addresses, hashes and the labels inside a workflow graph are shortened.

## 2. Accessibility & Apple HIG Invariants

### Reduce Motion

Every animated transition, pulsing cursor, shimmer, or disclosure chevron checks `@Environment(\.accessibilityReduceMotion)` through `AIHIG.shouldAnimate(reduceMotion:)`:

- `AIShimmer` renders static text when Reduce Motion is enabled.
- `AIStreamingText`'s inline cursor remains steady without pulsing.
- Disclosure groups, popovers, and filter transitions disable slide/spring motion or fall back to instant opacity/state switches.

### Hit Targets & Dynamic Type

- Interactive controls enforce `AIHIG.hitTargetSize(for:minimum:)` with a **44 pt** floor (`AIHIG.minimumInteractiveSize`).
- Icon sizes and padding scale with `@ScaledMetric(relativeTo:)` so layouts remain legible across all Dynamic Type accessibility sizes.

### VoiceOver Semantics

- **Composite readouts** (status badges, metric pills, metadata headers) use `.accessibilityElement(children: .combine)` with a single pure, unit-tested formatter string so VoiceOver announces complete context without fragmented stops.
- **Interactive containers** (cards, message bubbles, tool calls, toolbars) use `.accessibilityElement(children: .contain)` so keyboard and VoiceOver users can navigate directly to nested buttons and copy actions.
- **Selection controls** (filter chips, model options, feedback toggles, question choices) declare `.accessibilityAddTraits(.isSelected)` and explicit `.accessibilityValue(...)`.

### Haptics (`sensoryFeedback`)

Components attach declarative `.sensoryFeedback(...)` triggers without importing UIKit/AppKit haptics directly:

- `.selection`: disclosure toggles, filter changes, picker selections, tab switches.
- `.success`: clipboard copy confirmations, message submission, approval confirmation, positive feedback.
- `.warning`: stop-generation actions, negative feedback, destructive confirmation warnings.
