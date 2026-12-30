# Streaming Markdown & Rich Text Evaluation

**Context:** [Issue #1](https://github.com/andrew-bierman/ai-elements-swift/issues/1) ("Reference / Optional Integration Evaluation") and [Issue #17](https://github.com/andrew-bierman/ai-elements-swift/issues/17).

This document evaluates our built-in, zero-dependency **`AIStreamingMarkdown` + `AIStreamingText`** renderer against two open-source MIT SwiftUI Markdown / rich-text libraries:

1. **`microsoft/SwiftStreamingMarkdown`** (MIT)
2. **`gonzalezreal/textual`** (MIT)

## Executive summary & recommendation

**Recommendation: Keep `AIElementsSwift` zero-dependency with `AIStreamingMarkdown` + `AIStreamingText` as the default renderer. Treat `SwiftStreamingMarkdown` and `Textual` as opt-in host-app integrations rather than core package dependencies.**

Why:

- **`AIElementsSwift` guarantees zero package dependencies, no JavaScript runtime, and macOS 14.2+ / iOS 17+ support.** Both third-party candidates break one or more of those core invariants:
  - `microsoft/SwiftStreamingMarkdown` pulls in **5 runtime packages** (including `swift-markdown` / `cmark-gfm`, `HighlightSwift` via JavaScriptCore, `iosMath`, `SwiftUI-Shimmer`, and the `ordo-one/equatable` SwiftSyntax macro) using **exact version and commit-revision pins** that create severe SPM dependency-conflict risk for host apps.
  - `gonzalezreal/textual` requires **Swift 6.0 and iOS 18+ / macOS 15+**, raising the deployment floor above `AIElementsSwift`'s iOS 17 / macOS 14.2 target, adds 2 runtime dependencies plus a bundled Prism.js (`JavaScriptCore`) highlighter, and does not ship a streaming-token syntax stabilizer out of the box.
- **Host apps are not locked out.** `AIMessage`, `AIConversation`, `AIArtifact`, and `AIMessageToolbar` accept arbitrary SwiftUI `@ViewBuilder` content. A host app that specifically needs LaTeX math, full CommonMark/GFM AST parity, animated inline images, or cross-block rich text selection can embed `SwiftStreamingMarkdown` or `Textual` directly inside `AIMessage` today with zero changes to `AIElementsSwift`.
- **Targeted, zero-dependency upgrades to `AIStreamingMarkdown`** (incremental prefix caching, partial-table stabilization, thematic breaks, and broader `AICodeTokenizer` language coverage) close most real-world chat gaps without compromising build speed, binary size, or Liquid Glass visual cohesion.

---

## Side-by-side comparison

| Dimension | `AIStreamingMarkdown` + `AIStreamingText` (built-in) | `microsoft/SwiftStreamingMarkdown` | `gonzalezreal/textual` |
| --- | --- | --- | --- |
| **License** | Apache-2.0 | MIT | MIT |
| **Swift tools version** | 5.9 | 5.9 | 6.0 |
| **Minimum platforms** | macOS 14.2+, iOS 17+ | macOS 14+, iOS 16+ | macOS 15+, iOS 18+, tvOS 18+, watchOS 11+, visionOS 2+ |
| **Runtime package dependencies** | **0** (Foundation + SwiftUI only) | **5** (`swift-markdown`, `highlightswift`, `iosMath`, `ordo-one/equatable`, `SwiftUI-Shimmer`) | **2** (`swift-concurrency-extras`, `swiftui-math`) |
| **SPM version pinning** | N/A | **Exact versions & git revisions** (high diamond-dependency conflict risk) | Semver ranges (`from:`) |
| **Non-Swift runtimes / C libs** | None | `cmark-gfm` (C), `HighlightSwift` (JavaScriptCore), `iosMath` (Obj-C), SwiftSyntax macro (`equatable`) | Bundled `prism-bundle.js` (JavaScriptCore), `swiftui-math` |
| **Binary / asset overhead** | Negligible (pure Swift) | ~1 MB App Store download + bundled Copilot `Assets.xcassets` + math fonts | Moderate (`prism-bundle.js` + math layout resources) |
| **Parser engine** | Line/block scanner + `Foundation.AttributedString` (`.inlineOnlyPreservingWhitespace`) | `swift-markdown` (`cmark-gfm` AST) + streaming rewriters | `Foundation.AttributedString` (`PresentationIntent`) + extensible `MarkupParser` protocol |
| **Streaming stabilization** | **Built-in:** unclosed code fences stream live into `AICodeBlock`; `stabilizeInline(_:)` balances `**`, `*`, `~~`, backticks, and strips incomplete `[label](url` links while preserving `[1]` citations | **Built-in:** `StreamedMarkdownView` (`AsyncStream<String>` snapshots), `PartialEmphasisScanner`/`Rewriter`, `PartialTableScanner`/`Rewriter`, fade-in token animations | **None built-in:** renders complete Markdown snapshots; partial fences/emphasis/links flicker until closed unless pre-stabilized by caller |
| **Syntax highlighting** | Pure-Swift `AICodeTokenizer` (Swift, TS/JS, Python, JSON, Bash/Shell, Go, Rust, Java, Kotlin, C, C++, C#, Ruby, PHP, SQL, YAML, HTML, XML, CSS, plain text) via `AICodeBlock` | Highlight.js via `HighlightSwift` (JavaScriptCore) | Prism.js (`prism-bundle.js` via JavaScriptCore) with custom themes |
| **LaTeX math** | Not supported | Native inline `\(...\)` & display `$$...$$` via `iosMath` | Native inline & block math via `.math` + `swiftui-math` |
| **Tables** | Pipe tables via SwiftUI `Grid` | GFM tables with alignment, copy/download hooks, and partial-table streaming rewriter | Full GFM tables with customizable cell/table styles and overflow scrolling |
| **Images & attachments** | Not rendered inline (handled by `AIAttachment` / host views) | Opt-in block images (`ImageConfig` allowlist) with fullscreen viewer | Async inline & block images (including animated GIF/APNG/WebP) + custom `:emoji:` |
| **Multi-block text selection** | Per-block `.textSelection(.enabled)` | Custom `TextSelectionView` / UIKit-AppKit `SelectableTextView` | Native AppKit/UIKit-backed multi-block selection with HTML + plain-text `TransferableText` copy |
| **Liquid Glass & `AIElementsTheme` fit** | **Native:** first-class `AIElementsTheme`, `@ScaledMetric`, `AICodeBlock`, `AILiquidGlass`, Reduce Motion, VoiceOver | **Low:** Copilot-themed asset catalog, UIKit/AppKit `ParagraphUIView` wrappers, own shimmer & citation pills | **High (SwiftUI-native):** pure `Environment` `.textual.*` style protocols and `.fontScaled()` measurements; easily wrapped in `.liquidGlassSurface(...)` |

---

## Candidate deep dives

### 1. Built-in: `AIStreamingMarkdown` + `AIStreamingText`

Located in `Sources/AIElementsSwift/AIStreamingMarkdown.swift` and `Sources/AIElementsSwift/AIStreamingText.swift`.

#### Architecture
- **Block parser (`AIStreamingMarkdown.parse(_:isStreaming:)`):** Splits incoming Markdown into `[AIStreamingBlock]` entries with positional `id` and an `isFinalized` flag so committed blocks before the active tail are not re-stabilized on every token. Supports headings (`#`–`######`), ordered/unordered/task lists (with indentation), blockquotes, GFM pipe tables, fenced code blocks (`` ``` `` and `~~~`, including unclosed streaming fences), and paragraphs.
- **Inline stabilizer (`AIStreamingMarkdown.stabilizeInline(_:)`):** Three-pass pure Swift stabilizer applied to the active tail while streaming:
  1. Strips incomplete trailing `[label](partial-url` syntax while keeping `label` readable and preserving numbered `[1]` citations.
  2. Balances unclosed inline code backtick spans (trimming bare dangling backticks).
  3. Balances unclosed `**`, `~~`, and `*` spans in LIFO order (trimming bare trailing opening markers that have no text yet).
- **View layer (`AIStreamingText`):** Renders blocks in a SwiftUI `VStack` using `AIElementsTheme` and `@ScaledMetric`, streams fenced code blocks directly into `AICodeBlock` (with `AICodeTokenizer` highlighting, copy, wrap, and line numbers), appends an inline streaming cursor (`bar`, `block`, `dot`, or `none`) that respects Reduce Motion, optionally displays host-supplied `AIStreamingMetrics` (token count, tokens/sec, elapsed time), and exposes an `inlineContent: ((String) -> AttributedString)?` hook for host customization.

#### Pros
- **Zero dependencies & instant compiles:** No C compilation, no SwiftSyntax macros, no JavaScriptCore bootstrap, and no bundled asset catalogs.
- **Perfect design-system integration:** Shares `AIElementsTheme`, `AICodeBlock`, `AILiquidGlass`, `@ScaledMetric`, VoiceOver labels, and Reduce Motion rules with every other component in the package.
- **Deterministic, unit-tested streaming semantics:** Pure Swift state and parser functions covered directly in `StreamingTextAndMessageTests.swift` and `MarkdownBlockTests.swift`.
- **Full platform compatibility:** Runs identically on macOS 14.2+ and iOS 17+ with Swift 5.9+.

#### Cons & current gaps
- **Bounded Markdown grammar:** No full CommonMark AST (e.g., no thematic breaks `---`, no nested multi-paragraph blockquotes/list items, no footnotes, no inline images).
- **No LaTeX math:** Math expressions render as raw text or code spans.
- **Full-string re-parse per snapshot:** While `isFinalized` avoids re-stabilizing completed blocks, `parse(_:isStreaming:)` still scans from line 0 on every update, which can become noticeable on very long (10,000+ character) streamed responses.
- **Limited selection & tokenizer breadth:** SwiftUI `.textSelection(.enabled)` operates per block rather than seamlessly dragging across headings, paragraphs, and code blocks; `AICodeTokenizer` currently covers 6 programming languages plus plain text.

---

### 2. `microsoft/SwiftStreamingMarkdown` (MIT)

Repository: [github.com/microsoft/SwiftStreamingMarkdown](https://github.com/microsoft/SwiftStreamingMarkdown)

#### Dependency footprint & build impact
Inspecting `Package.swift` reveals 5 runtime dependencies (plus `swift-snapshot-testing` for tests):

- `swiftlang/swift-markdown` — pinned to `exact: "0.7.3"` (wraps C `cmark-gfm`)
- `appstefan/highlightswift` — pinned to commit `revision` (Highlight.js via JavaScriptCore)
- `junyan72/iosMath` — pinned to commit `revision` (LaTeX math renderer)
- `ordo-one/equatable` — pinned to `exact: "1.4.1"` (SwiftSyntax macro package)
- `markiv/SwiftUI-Shimmer` — pinned to `exact: "1.5.1"`

Per Microsoft's README, the package adds ~1 MB to App Store download size from `cmark-gfm`, `iosMath`, `HighlightSwift`, math fonts, and bundled Copilot theme colors (`Assets.xcassets/Colors/Copilot/...`).

#### Architecture & capabilities
- Parses Markdown through `swift-markdown` (`cmark-gfm`) augmented by streaming scanners and rewriters (`PartialEmphasisScanner`/`PartialEmphasisRewriter`, `PartialTableScanner`/`PartialTableRewriter`, `LaTexPreProcessor`).
- Exposes `StreamedMarkdownView` consuming a `StreamedMarkdownSource` (`AsyncStream<String>` emitting full snapshots) with built-in token fade-in animations and a `MarkdownListener` environment hook for analytics and table copy/download interactions.
- Renders paragraphs through platform-bridged UIKit/AppKit views (`ParagraphUIView` / `MDParagraphView` with `ParagraphViewCache`) and custom `TextSelectionView` / `SelectableTextView`.
- Ships native inline (`\(...\)`) and display (`$$...$$`) LaTeX math, inline citation attachments (`InlineCitationAttachment`), opt-in block images with fullscreen preview, and profiled streaming smoothness on older devices (e.g., iPhone XS).

#### Pros
- **Turnkey LLM streaming fidelity:** Purpose-built for streaming Markdown with real CommonMark + GFM AST parsing, partial emphasis and partial table stabilization, and smooth fade-in animations.
- **Built-in LaTeX math & rich code highlighting:** Solves math-heavy STEM/research assistants and broad language highlighting immediately.
- **Compatible deployment floor:** Targets iOS 16+ and macOS 14+ on Swift 5.9.

#### Cons & risks for `AIElementsSwift`
- **Exact/revision SPM pins break host dependency graphs:** Pinning `swift-markdown`, `ordo-one/equatable`, `SwiftUI-Shimmer`, `highlightswift`, and `iosMath` to exact versions/commits makes `SwiftStreamingMarkdown` hazardous to ship inside a reusable UI library — any host app that also uses `swift-markdown` or a different SwiftSyntax macro version will hit SPM resolution failures.
- **Heavy build & runtime weight:** Pulling SwiftSyntax (via `ordo-one/equatable`), C `cmark-gfm`, Objective-C `iosMath`, and JavaScriptCore (`HighlightSwift`) dramatically increases clean CI build times and contradicts `AIElementsSwift`'s zero-dependency, no-JS-runtime stance.
- **Design-system mismatch:** Bundles Copilot-specific color assets, UIKit/AppKit paragraph views, and its own shimmer, code block, and citation pill implementations instead of composing with `AIElementsTheme`, `AICodeBlock`, `AICitation`, and `AILiquidGlass`.

---

### 3. `gonzalezreal/textual` (MIT)

Repository: [github.com/gonzalezreal/textual](https://github.com/gonzalezreal/textual)

#### Dependency footprint & build impact
Inspecting `Package.swift` reveals 2 runtime dependencies (both semver ranges, plus `swift-snapshot-testing` for tests):

- `pointfreeco/swift-concurrency-extras` (`from: "1.3.1"`)
- `gonzalezreal/swiftui-math` (`from: "0.1.0"`)
- Bundled `Internal/Highlighter/Prism/prism-bundle.js` resource (Prism.js syntax highlighting via JavaScriptCore)

Requires **`swift-tools-version: 6.0`** and platforms **`.macOS(.v15), .iOS(.v18), .tvOS(.v18), .watchOS(.v11), .visionOS(.v2)`**.

#### Architecture & capabilities
- Spiritual successor to `MarkdownUI`, architected as a general SwiftUI rich-text rendering engine preserving SwiftUI's native `Text` pipeline.
- Provides `InlineText` (inline drop-in replacement for `Text` with async attachments) and `StructuredText` (headings, paragraphs, blockquotes, lists, code blocks, tables, thematic breaks, math blocks).
- Uses Foundation's `AttributedString` Markdown parser (`PresentationIntent`) by default, with an extensible `MarkupParser` protocol for custom parsers or syntax extensions (`.math`, `.emoji(...)`).
- Implements native AppKit/UIKit-assisted **multi-block text selection** with HTML and plain-text clipboard transfer (`TransferableText`), animated inline images (GIF/APNG/WebP), and a clean `.textual.*` environment modifier namespace using font-relative measurements (`.fontScaled(...)`).

#### Pros
- **Best-in-class SwiftUI ergonomics & Liquid Glass fit:** Pure SwiftUI `StructuredText.Style` / `InlineStyle` composition and `.fontScaled()` measurements align naturally with Dynamic Type, `AIElementsTheme`, and iOS 26 / macOS 26 `.liquidGlassSurface(...)` modifiers on custom block styles (e.g., replacing code blocks or callouts with Liquid Glass cards).
- **Superior reading & selection UX:** Seamless multi-block drag selection and rich copy/paste solve one of SwiftUI's hardest long-standing limitations.
- **Clean dependency hygiene:** Only 2 semver-ranged runtime dependencies (no SwiftSyntax macros, no exact pins).
- **Extensibility:** The `MarkupParser` protocol lets a host combine `Textual`'s rendering with a custom streaming preprocessor.

#### Cons & risks for `AIElementsSwift`
- **Raises minimum OS & Swift toolchain floor:** Requiring iOS 18+ / macOS 15+ and Swift 6.0 would drop iOS 17 and macOS 14.2 support across `AIElementsSwift` unless gated behind availability checks or split into a separate package.
- **No built-in streaming syntax stabilizer:** Because `Textual` targets general document rendering rather than live LLM token streams, raw partial `**bold`, unclosed code fences, or truncated `[label](https://...` links flicker unless pre-processed before each render.
- **Still breaks zero-dependency & no-JS-runtime promises:** Adds 2 external Swift packages and executes Prism.js in JavaScriptCore for code highlighting.

---

## Decision guide for host apps

| If your app needs… | Recommended renderer |
| --- | --- |
| Zero external dependencies, fast builds, iOS 17 / macOS 14.2 support, tight Liquid Glass & `AICodeBlock` integration, and flicker-free token streaming | **`AIStreamingText` / `AIStreamingMarkdown`** (built-in default) |
| iOS 18+ / macOS 15+ rich reading UX, native cross-block text selection, LaTeX math, animated inline images, and SwiftUI-idiomatic styling (paired with `AIStreamingMarkdown.stabilizeInline(_:)` while streaming) | **`gonzalezreal/textual`** composed inside `AIMessage` |
| iOS 16+ / macOS 14+ turnkey `cmark-gfm` streaming with LaTeX math, partial-table rewriting, and fade-in token animations (and exact SPM pins + ~1 MB overhead are acceptable) | **`microsoft/SwiftStreamingMarkdown`** composed inside `AIMessage` |

### Composing an external renderer inside `AIMessage`

Because `AIMessage` takes any SwiftUI `@ViewBuilder` body, host apps can adopt either external renderer selectively without forking `AIElementsSwift`:

```swift
// Example: pairing AIElementsSwift chrome with Textual on iOS 18+ / macOS 15+
AIMessage(role: .assistant, surfaceStyle: .standard) {
    VStack(alignment: .leading, spacing: 12) {
        if !reasoningSummary.isEmpty {
            AIReasoning(summary: reasoningSummary, state: reasoningState)
        }

        // Pre-stabilize trailing inline syntax while tokens are still arriving:
        let safeMarkdown = isStreaming
            ? AIStreamingMarkdown.stabilizeInline(markdown)
            : markdown

        StructuredText(markdown: safeMarkdown, syntaxExtensions: [.math])
    }
}
```

```swift
// Example: pairing AIElementsSwift chrome with Microsoft SwiftStreamingMarkdown
AIMessage(role: .assistant, surfaceStyle: .standard) {
    StreamedMarkdownView(source: chatResponseSource)
}
```

---

## Recommended zero-dependency roadmap for `AIStreamingMarkdown`

Rather than absorbing third-party dependencies into the core library, we should fold the highest-value streaming lessons from both projects directly into `AIStreamingMarkdown`:

1. **Incremental prefix caching:** Retain finalized leading `AIStreamingBlock` values and re-parse only from the active tail block boundary on each appended token delta, keeping frame times flat even on multi-thousand-word responses.
2. **Partial-table & block coverage:** Add thematic breaks (`---`), nested blockquote/list continuations, and partial-table stabilization (inspired by `SwiftStreamingMarkdown`'s `PartialTableRewriter`) so streaming tables don't jump between raw pipes and `Grid` layout.
3. **Broader pure-Swift `AICodeTokenizer` language support:** Add lightweight keyword/comment/string rules for high-frequency LLM languages (Rust, SQL, HTML/CSS, YAML, Markdown, Diff) without introducing JavaScriptCore.
4. **Optional companion adapter package (only if demand warrants):** If math or full CommonMark becomes a recurring requirement across multiple host apps on iOS 18+ / macOS 15+, ship a separate opt-in companion package (e.g., `ai-elements-swift-textual`) that maps `AIElementsTheme` and `AILiquidGlass` into `StructuredText.Style` while keeping `AIElementsSwift` permanently zero-dependency.
