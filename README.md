# AI Elements Swift

Native SwiftUI components for AI chat interfaces, maintained by [andrew-bierman](https://github.com/andrew-bierman), originally by [Muesli-HQ](https://github.com/Muesli-HQ). Build conversations with streaming Markdown answers, reasoning traces, structured tool calls, model pickers, prompt composers, approvals, code blocks, artifacts, and developer views.

The library adapts component patterns from [Vercel AI Elements](https://github.com/vercel/ai-elements) and renders icons as SF Symbols. It is an independent community project, with no affiliation with Vercel.

- **Native UI:** 79 curated SwiftUI components across 89 source files, with no web view or JavaScript runtime.
- **Zero package dependencies:** bring your own model provider, networking, and persistence.
- **47 SF Symbols:** verified coverage of the upstream Chatbot component scope described below.
- **Liquid Glass:** iOS 26 / macOS 26 / tvOS 26 / watchOS 26 glass surfaces with visionOS and earlier-OS material fallbacks plus Reduce Transparency support.
- **Apple HIG:** Dynamic Type (`@ScaledMetric`), VoiceOver labels and hints, Reduce Motion, 44 pt hit targets, and `sensoryFeedback` haptics on interactive elements.
- **All Apple platforms & Swift 6:** targets macOS 14.2+, iOS 17+, iPadOS 17+, visionOS 1+, tvOS 17+, and watchOS 10+ with `Sendable` value types, `AIElementsSwift.docc` documentation, and CI verification across all 44 Swift Testing suites (`swift test`) alongside iOS Simulator builds (`xcodebuild`).

## Install

Add the repository in Xcode under **File → Add Package Dependencies**, or use Swift Package Manager:

```swift
.package(
    url: "https://github.com/andrew-bierman/ai-elements-swift.git",
    from: "1.0.0"
)
```

Add the product to your target:

```swift
.product(name: "AIElementsSwift", package: "ai-elements-swift")
```

This README documents the 1.0 release, including the SF Symbols / Liquid Glass foundation, the 5-lane component expansion (Lanes A–E), and the flagship component upgrades.

## Demo app

`Demo/` contains **AI Elements Demo**, a native iOS and macOS SwiftUI app built entirely from the package. It has four tabs: a scripted **Chat** that streams a canned assistant reply (reasoning, tool timeline, streaming Markdown, sources, feedback), a searchable **Gallery** of all 79 components with live previews, a **Workbench** showcasing flagship components with host-supplied data, and **Appearance** with live theme preset, density, and light/dark switching.

| Chat | Gallery | Workbench | Appearance |
| --- | --- | --- | --- |
| ![Chat tab](docs/demo/screenshots/chat.png) | ![Gallery tab](docs/demo/screenshots/gallery.png) | ![Workbench tab](docs/demo/screenshots/workbench.png) | ![Appearance tab](docs/demo/screenshots/appearance.png) |

The Xcode project is generated from `Demo/project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen) and is not committed:

```sh
brew install xcodegen   # once
cd Demo
xcodegen generate
open AIElementsDemo.xcodeproj
```

The app uses bundle ID `com.biermancollective.ai-elements.demo` (team `666HGMV2LU`) and targets iOS 17+ and macOS 14.2+. The `Demo TestFlight` workflow archives and uploads it through the shared `apple-testflight.yml` workflow when dispatched by hand (choose `ios` or `macos`); library version tags never trigger an App Store upload.

## Build an answer

```swift
import SwiftUI
import AIElementsSwift

struct AssistantAnswer: View {
    let markdown: String
    let isStreaming: Bool
    let reasoningSummary: String
    let sourceURL: URL

    var body: some View {
        AIMessage(role: .assistant) {
            VStack(alignment: .leading, spacing: 14) {
                if !reasoningSummary.isEmpty {
                    AIReasoning(
                        summary: reasoningSummary,
                        state: isStreaming ? .streaming : .completed
                    )
                }

                AIStreamingText(
                    markdown,
                    state: isStreaming ? .streaming : .completed
                )

                HStack(spacing: 8) {
                    AICitation(
                        number: 1,
                        title: "Launch Notes",
                        url: sourceURL,
                        snippet: "We agreed to launch Friday after the final review."
                    )

                    AISourcePassage(
                        number: 1,
                        metadata: "Transcript · 10:42",
                        preview: "We agreed to review the proposal next week."
                    ) {
                        // Navigate to the source in your app.
                    }
                }
            }
        }
    }
}
```

Your app supplies the content and state. Components do not call a model, retrieve documents, validate citations, or store conversations.

## Components

All 75+ public SwiftUI views and their pure supporting state/formatting modules across 10 functional areas:

| Area | Components & Supporting Types | What they provide |
| --- | --- | --- |
| Conversation & messages | `AIConversation`, `AIConversationScrollButton`, `AIConversationSearchBar`, `AIConversationExportSheet`, `AIMessage`, `AIMessageActionBar`, `AIMessageToolbar`, `AIFeedbackControl`, `AIBranch`, `AICheckpoint`, `AIOpenInChat`, `AISystemBanner` | Auto-scrolling message list with unread counter and jump-to-bottom pill; in-conversation search bar; Markdown/JSON/transcript export sheet; Liquid Glass role-aware messages, action bars, hover toolbars, thumbs + reason controls, branch pagination, checkpoints, safe deep-link handoff, and live rate-limit/quota status banners |
| Responses & streaming | `AIResponse`, `AIStreamingText`, `AIStreamingMarkdown`, `AIStreamingIndicator`, `AIShimmer`, `AIMarkdownBlock` | Native Markdown renderer and zero-dependency streaming-safe parser with live `AICodeBlock` fences, partial-syntax stabilization, pulsing cursor, active-only elapsed phase indicator, and Reduce-Motion-aware shimmer |
| Composer, commands & templates | `AIPromptComposer`, `AIPromptInput`, `AIPromptTemplatePicker` (`AIPromptTemplateEngine`), `AICommandPalette` (`AICommandTriggerParser`), `AICommandMenu`, `AIAttachment`, `AIAttachmentGallery`, `AISuggestions`, `AIQuestion` | Flagship Liquid Glass composer with submission lifecycle, budget, and attachment strip; `{{variable}}` prompt template picker; slash-command and `@`-mention palettes with fuzzy ranking; removable chips, grid/list attachment galleries with upload progress, suggestion chips, and single/multi-select structured question cards |
| Models & telemetry | `AIModelPicker` (`AIModelPickerCatalog`, `AIModelCatalog`), `AIModelCapabilitySheet` (`AIModelCapabilityProfile`), `AIModelSelector`, `AIThinkingSlider`, `AIContextMeter`, `AITokenUsageCard` (`AITokenUsageAggregator`) | Searchable provider-grouped model picker with capability badges; side-by-side model capability/pricing comparison sheet; discrete thinking-level slider; circular context-window utilization ring; expandable token, prompt-cache hit ratio, TTFT/throughput latency, and cost telemetry card |
| Reasoning, sources & memory | `AIReasoning` (`AIReasoningTrace`), `AIChainOfThought`, `AICitation`, `AISources`, `AISourcePassage`, `AIMemoryCard`, `AIMemoryList` (`AIMemoryFilter`), `AIDisclosure` | Controlled/uncontrolled provider reasoning disclosures; structured research chain-of-thought timelines; inline citation pills and grouped domain-filtered sources accordions; searchable, pinnable AI memory cards and lists; progressive disclosure containers |
| Tools, approvals & MCP | `AIToolCall`, `AIToolCallGroup`, `AIToolCallTimeline`, `AITool`, `AIActivityRow`, `AIConfirmation`, `AIQueue`, `AIMCPServerCard`, `AIMCPServerList` (`AIMCPFleetHelper`) | Flagship structured tool cards and groups with JSON pretty-printing and masking; active-only multi-step timelines; risk-labeled approval cards; reorderable task queues; expandable Model Context Protocol (MCP) server health cards and attention-first fleet lists with tool risk badges |
| Code, artifacts & developer views | `AICodeBlock` (`AICodeTokenizer`), `AIArtifact`, `AIFileTree`, `AITestResults`, `AITerminalOutput` (`AIANSIParser`), `AISandboxOutput`, `AIWebPreview`, `AICommit`, `AISchemaDisplay`, `AIJSONInspector` (`AIJSONInspectorEngine`), `AIStackTrace`, `AIDiffView`, `AIImagePreview`, `AISnippet`, `AIEnvironmentVariables`, `AIPackageInfo` | Pre-tokenized lazy syntax-highlighted code blocks across 20 languages; tabbed artifacts; hierarchical file explorer; filterable test suites; Liquid Glass ANSI terminal and tabbed sandbox outputs; responsive web preview chrome; Git commit cards; JSON Schema and interactive collapsible JSONPath tree inspectors; multi-language stack traces; unified/split diff views; media image previews; CLI snippets; masked env-var tables; SemVer package info cards |
| Plans, agents & workflows | `AIPlan`, `AITaskList`, `AIWorkflowStep`, `AIWorkflowCanvas` (`AIWorkflowLayoutEngine`), `AIAgentCard` | Multi-step execution plans; nested hierarchical task checklists; workflow step cards; interactive pan/zoom topological DAG canvas with cycle detection; sub-agent status cards |
| Audio & voice | `AIMicSelector` (`AIMicLevelMeter`), `AIAudioPlayer`, `AISpeechInput`, `AIAudioWaveform`, `AIVoiceInputBar`, `AITranscription`, `AIVoiceSelector`, `AIPersona` | Microphone device picker with permission banner and live VU meter; audio playback bar; speech dictation control; waveform visualizer and recording bar; timestamped multi-speaker transcript viewer with search/export; voice catalog picker; Liquid Glass animated voice persona orb |
| Foundation & catalog | `AIComponentCatalog` (`AIComponentCatalogRegistry`), `AIElementsTheme` (`AIHIG`), `AIElementsDesignTokens` (`AIWCAGContrast`), `AIIcon` (`AIIconName`), `AILiquidGlassContainer`, `.liquidGlassSurface(...)`, `AIPasteboard` | Searchable interactive component catalog gallery; semantic light/dark/high-contrast theme presets and WCAG 2.1 contrast auditor; 47 `Equatable` SF Symbols; Liquid Glass surfaces with material and Reduce Transparency fallbacks; cross-platform clipboard helper |

### Design boundaries

- **Composer & model policy:** `AIPromptInput` accepts your own editor; `AIPromptComposer` provides a complete built-in composer surface while keeping sending, cancellation, uploads, and mention autocomplete under host control. `AIModelPicker`, `AIModelSelector`, and `AIThinkingSlider` render only host-supplied choices and callbacks so your app enforces provider capabilities and persistence.
- **Honest state & timing:** `AIReasoning`, `AIToolCall`, `AIToolCallTimeline`, `AIStreamingIndicator`, and `AIWorkflowStep` display only provider-visible content, execution events, and measured durations supplied by the host. No hidden thought traces, progress bars, or elapsed durations are invented. `AIShimmer` and pulsing cursors pause when Reduce Motion is enabled.
- **Bounded streaming Markdown:** `AIStreamingMarkdown` and `AIStreamingText` cover the Markdown subset common in LLM output (headings, paragraphs, lists, blockquotes, tables, inline formatting, and live syntax-highlighted `AICodeBlock` fences) with zero dependencies and no JavaScript runtime. Full CommonMark parity and LaTeX math remain intentionally out of scope for the core package. See [docs/streaming-markdown-evaluation.md](docs/streaming-markdown-evaluation.md) for the evaluation of `microsoft/SwiftStreamingMarkdown` and `gonzalezreal/textual`, and [PORTING.md](PORTING.md) for the full component coverage matrix.

## Streaming Markdown evaluation

As part of the roadmap ([Issue #1](https://github.com/andrew-bierman/ai-elements-swift/issues/1)), we evaluated `microsoft/SwiftStreamingMarkdown` (MIT) and `gonzalezreal/textual` (MIT) against our built-in `AIStreamingMarkdown` engine.

**Recommendation:** keep `AIElementsSwift` zero-dependency with `AIStreamingText` / `AIStreamingMarkdown` as the default renderer. Host apps that need LaTeX math, full CommonMark/GFM AST rendering, or cross-block rich text selection can compose `StreamedMarkdownView` or `Textual.StructuredText` directly inside `AIMessage` without adding external dependencies or raising the package's iOS 17 / macOS 14.2 platform floor. Read the full comparison in [docs/streaming-markdown-evaluation.md](docs/streaming-markdown-evaluation.md).

## Icons and verified coverage

There are **47 cases in `AIIconName`**, each mapped to a semantic SF Symbol via `Image(systemName:)`. They include **all 33 distinct Lucide icons imported by 19 upstream Chatbot components and their recursive local component dependencies**, covering **40 source files**. The other 14 icons support additional UI controls. Lucide remains the pinned reference for the coverage audit; the rendered artwork is SF Symbols.

The audit covers these components:

`attachments`, `chain-of-thought`, `checkpoint`, `confirmation`, `context`, `conversation`, `inline-citation`, `message`, `model-selector`, `plan`, `prompt-input`, `question`, `queue`, `reasoning`, `shimmer`, `sources`, `suggestion`, `task`, and `tool`.

Local dependencies include `code-block` and imported shadcn UI primitives. The audit excludes external npm package internals, documentation examples, consumer-supplied icons, custom inline SVGs, and other component categories.

| Source | Pinned revision |
| --- | --- |
| [Vercel AI Elements](https://github.com/vercel/ai-elements/tree/6a9d5b1822ffb10bba4bd97175f01edd7d8651cd) | `6a9d5b1822ffb10bba4bd97175f01edd7d8651cd` |
| [Lucide](https://github.com/lucide-icons/lucide/tree/70562c1ee1c4fdcf736fe97bc893fb8511927934) | `70562c1ee1c4fdcf736fe97bc893fb8511927934` |

The [audit manifest](Upstream/chat-icon-coverage.json) records inspected files, upstream import names, canonical SVG names, Swift cases, and SVG SHA-256 hashes. Aliases are resolved explicitly—for example, `CheckCircleIcon` → `.circleCheckBig`, `Loader2Icon` → `.loaderCircle`, and `XCircleIcon` → `.circleX`.

### Use an icon

```swift
Button {
    // Start a search.
} label: {
    AIIcon(.search, size: 18)
        .foregroundStyle(.secondary)
}
.accessibilityLabel("Search")
```

Icons inherit foreground styling and scale with Dynamic Type. They are decorative to accessibility; label the enclosing control. No runtime asset downloads are needed — each case maps to a system SF Symbol (`AIIconName.systemName`), with a VoiceOver-friendly `accessibilityLabel` for standalone use.

### Available cases

| | | |
| --- | --- | --- |
| `archive` | `arrowDown` | `arrowLeft` |
| `arrowRight` | `arrowUp` | `arrowUpRight` |
| `atSign` | `book` | `bookOpen` |
| `bookmark` | `brain` | `check` |
| `chevronDown` | `chevronLeft` | `chevronRight` |
| `chevronUp` | `chevronsUpDown` | `circle` |
| `circleAlert` | `circleCheckBig` | `circleX` |
| `clock` | `copy` | `cornerDownLeft` |
| `cpu` | `dot` | `download` |
| `ellipsis` | `fileText` | `globe` |
| `image` | `loader` | `loaderCircle` |
| `monitor` | `music2` | `panelLeft` |
| `paperclip` | `plus` | `rotateCcw` |
| `search` | `slidersHorizontal` | `square` |
| `squarePen` | `trash` | `video` |
| `wrench` | `x` | |

## Liquid Glass

Surfaces opt into Liquid Glass with `.liquidGlassSurface(...)` and sibling glass views group with `AILiquidGlassContainer`. Both are gated on `#if compiler(>=6.2)` and `#available(iOS 26.0, macOS 26.0, *)`, so they use `.glassEffect(...)` / `GlassEffectContainer` only where available. On older platforms they fall back to `.ultraThinMaterial`, and when `@Environment(\.accessibilityReduceTransparency)` is `true` they use `.regularMaterial` instead. `AIElementsTheme` carries the shared `glassCornerRadius`, `glassSpacing`, and `minimumInteractiveSize` (44 pt) tokens.

## Develop and contribute

Open the package in Xcode to explore `AIElementsShowcase` previews across all components, or run tests and builds from the command line:

```sh
swift build
swift test
xcodebuild -scheme AIElementsSwift -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

To add icons, place SVGs from the pinned Lucide revision in `Upstream/Lucide`, then regenerate and test:

```sh
python3 Scripts/generate_icons.py
swift test
```

The generator fails on unsupported SVG elements or commands. Keep upstream notices intact and avoid manually editing generated paths.

To reproduce the source audit, use local checkouts at the pinned revisions:

```sh
python3 Scripts/audit_chat_icons.py /path/to/ai-elements /path/to/lucide
python3 Scripts/generate_icons.py
swift test
```

The audit updates the manifest, copies missing SVGs, and rejects existing SVGs that differ from upstream. The 44 test suites in `Tests/AIElementsSwiftTests/` verify pure state machines, parsers, formatting helpers, accessibility/HIG invariants, multi-platform capabilities, Swift 6 `Sendable` conformance, icon mappings, and streaming Markdown stabilization.

Contributions should keep provider and application policy outside the UI package. For new components, document supported upstream behavior and any intentional differences in [PORTING.md](PORTING.md), and verify keyboard access, Dynamic Type, Reduce Motion, and Reduce Transparency behavior.

## Credits and licenses

Swift adaptations are licensed under [Apache-2.0](LICENSE). See [NOTICE](NOTICE) for attribution.

- **Vercel AI Elements** supplies the original component patterns and interaction reference. Copyright 2023 Vercel, Inc.; [Apache-2.0 license](Licenses/AI-Elements-LICENSE).
- **Lucide Icons and Contributors** supply the reference icon artwork under ISC, including Feather-derived artwork under MIT, copyright Cole Bemis. See the complete [Lucide/Feather notices](Licenses/Lucide-LICENSE). The rendered icons are SF Symbols; Lucide is retained for the coverage audit and attribution.
- **Muesli-HQ** originated this library as `Muesli-HQ/ai-elements-swift`; this fork is maintained by [andrew-bierman](https://github.com/andrew-bierman) as `andrew-bierman/ai-elements-swift`.

Notices are also bundled in the package resources. This project is a SwiftUI adaptation with broad upstream behavior coverage, not an official Vercel release or an API-compatible replacement for the TypeScript library.
