# AI Elements Swift

Native SwiftUI components for AI chat interfaces, maintained by [andrew-bierman](https://github.com/andrew-bierman), originally by [Muesli-HQ](https://github.com/Muesli-HQ). Build conversations with streaming Markdown answers, reasoning traces, structured tool calls, model pickers, prompt composers, approvals, code blocks, artifacts, and developer views.

The library adapts component patterns from [Vercel AI Elements](https://github.com/vercel/ai-elements) and renders icons as SF Symbols. It is an independent community project, with no affiliation with Vercel.

- **Native UI:** 44 public SwiftUI views across 48 source files, with no web view or JavaScript runtime.
- **Zero package dependencies:** bring your own model provider, networking, and persistence.
- **47 SF Symbols:** verified coverage of the upstream Chatbot component scope described below.
- **Liquid Glass:** iOS 26 / macOS 26 glass surfaces with material fallbacks and Reduce Transparency support.
- **Apple HIG:** Dynamic Type (`@ScaledMetric`), VoiceOver labels and hints, Reduce Motion, and `sensoryFeedback` haptics on interactive elements.
- **macOS 14.2+ and iOS 17+:** CI verifies macOS builds and all 20 Swift Testing suites (`swift test`) alongside iOS Simulator builds (`xcodebuild`) on macOS 26.

## Install

Add the repository in Xcode under **File → Add Package Dependencies**, or use Swift Package Manager:

```swift
.package(
    url: "https://github.com/andrew-bierman/ai-elements-swift.git",
    branch: "main"
)
```

Add the product to your target:

```swift
.product(name: "AIElementsSwift", package: "ai-elements-swift")
```

This README documents the current `main` branch, including the SF Symbols / Liquid Glass foundation, the 5-lane component expansion (Lanes A–E), and the flagship component upgrades.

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

All 44 public SwiftUI view types and their pure supporting state/formatting modules currently on `main`:

| Area | Components & Supporting Types | What they provide |
| --- | --- | --- |
| Conversation & messages | `AIConversation`, `AIConversationScrollButton` (`AIConversationScrollState`), `AIMessage`, `AIMessageActionBar` (`AIMessageMetadata`, `AIMessageFeedback`), `AIMessageToolbar` (`AIMessageToolbarAction`, `AIMessageToolbarVisibility`), `AIFeedbackControl` (`AIFeedbackSelection`, `AIFeedbackReason`), `AIBranch` (`AIBranchSummary`), `AICheckpoint` (`AICheckpointMetadata`, `AICheckpointFormatting`) | Auto-scrolling message list with pause detection, unread counter, and floating jump-to-bottom pill; role-aware messages with Liquid Glass surface styles and metadata headers; hover/focus action toolbars, thumbs + reason feedback controls, branch pagination, and conversation checkpoint markers |
| Responses & streaming | `AIResponse`, `AIStreamingText` (`AIStreamingTextState`, `AIStreamingCursorStyle`, `AIStreamingMetrics`), `AIStreamingMarkdown` (`AIStreamingBlock`, `AIStreamingBlockKind`), `AIStreamingIndicator` (`AIStreamingPhase`, `AIStreamingElapsed`), `AIMarkdownBlock` | Native Markdown renderer and zero-dependency streaming-safe parser with live `AICodeBlock` fences, inline syntax stabilization (unclosed emphasis, backticks, and partial links), pulsing cursor, elapsed phase indicator, and optional host-supplied streaming metrics |
| Composer & input | `AIPromptComposer` (`AIPromptSubmissionState`, `AIPromptPrimaryAction`, `AIPromptBudget`, `AIPromptAttachmentItem`, `AIPromptSubmissionPolicy`), `AIPromptInput` (`AIPromptSurfaceStyle`), `AIAttachment`, `AISuggestions` (`AISuggestion`, `AISuggestionsLayout`), `AIQuestion` (`AIQuestionOption`, `AIQuestionSelectionPolicy`, `AIQuestionResponse`) | Flagship Liquid Glass composer with submission lifecycle, character budget, attachment strip, and leading/trailing tool slots; composable header/editor/footer input container; removable context chips; horizontal or wrapping suggestion chips; single/multi-select structured question prompts |
| Command menu | `AICommandMenu` (`AICommandMenuKind`, `AICommandMenuCategory`, `AICommandMenuItem`, `AICommandMenuMatch`, `AICommandMenuMatcher`, `AICommandMenuSelection`), `AICommandMenuPopover` | Liquid Glass popover picker for slash commands and `@` mentions with deterministic fuzzy filtering and ranking, category sections, matched-character highlighting, keyboard and VoiceOver navigation, and 44 pt hit targets |
| Export | `AIConversationExportSheet` (`AIConversationExportMessage`, `AIConversationExportRole`, `AIConversationExportFormat`, `AIConversationExportStats`, `AIConversationExporter`) | Export sheet with Markdown, JSON, and plain-transcript formats, a live preview, clipboard copy, sharing, and summary statistics |
| Model & context controls | `AIModelPicker`, `AIModelPickerCatalog` (`AIModelOption`, `AIModelCapability`, `AIModelProviderGroup`, `AIModelCatalog`), `AIModelSelector` (`AIModelChoice`), `AIThinkingSlider` (`AIThinkingChoice`), `AIContextMeter` (`AIContextBreakdown`, `AIContextLevel`, `AIContextCategory`) | Searchable, provider-grouped model picker with capability badges and disabled-reason explanations; compact model selector menu; discrete supported thinking-level slider; circular context-window ring and category token breakdown |
| Reasoning & planning | `AIReasoning` (`AIReasoningState`, `AIReasoningStep`, `AIReasoningStepStatus`, `AIReasoningSurfaceStyle`, `AIReasoningExpansionPolicy`, `AIReasoningFormatter`), `AIShimmer`, `AIPlan` (`AIPlanStep`, `AIPlanStepStatus`), `AIWorkflowStep` (`AIWorkflowStepStatus`) | Expandable provider reasoning summaries with uncontrolled or `Binding<Bool>` expansion, structured steps, optional host duration/token count, copy action, and Liquid Glass surfaces; Reduce-Motion-aware shimmer; multi-step plans and stackable workflow step cards with connectors |
| Tools, approvals & queues | `AIToolCall`, `AIToolCallGroup` (`AIToolCallItem`, `AIToolCallStatus`, `AIToolCallCategory`, `AIToolCallArgument`, `AIToolCallFormatter`), `AIToolCallTimeline` (`AIToolCallStep`, `AIToolCallTimelineFormat`), `AITool` (`AIToolState`), `AIActivityRow` (`AIActivityState`), `AIConfirmation` (`AIApprovalState`, `AIApprovalAction`, `AIConfirmationRiskLevel`), `AIQueue` (`AIQueueItem`, `AIQueueStatus`, `AIQueueActions`) | Flagship structured tool cards and collapsible turn groups with semantic category icons, JSON pretty-printing, sensitive-argument masking, output truncation, and retry/cancel hooks; multi-step tool timelines; foundational tool cards and activity rows; explicit risk-labeled consent cards; reorderable pending-task queues |
| Sources & citations | `AICitation` (`AICitationSource`), `AISourcePassage`, `AIDisclosure` | Numbered inline citation pills with validated URL popovers and derived hostnames; source passage preview rows; progressive disclosure containers |
| Code, artifacts & developer views | `AICodeBlock`, `AICodeTokenizer` (`AICodeLanguage`, `AICodePalette`, `AICodeToken`), `AIArtifact` (`AIArtifactTab`, `AIArtifactMetadata`, `AIArtifactState`), `AIFileTree` (`AIFileNode`, `AIFileIcon`, `AIFileTreeHelper`), `AITerminalOutput` (`AIANSIParser`, `AIANSIColor`, `AITerminalExitStatus`), `AITestResults` (`AITestSuiteResult`, `AITestCaseResult`, `AITestSummary`, `AITestFilter`), `AIWebPreview`, `AIWebPreviewPlaceholder` (`AIWebPreviewViewport`, `AIWebPreviewAddress`) | Native syntax-highlighted code blocks (Swift, TypeScript/JS, Python, JSON, Bash/Shell, Go, plain text) with copy, wrap, and line numbers; tabbed code/markdown/preview artifact cards; hierarchical file explorer; ANSI-colored terminal output with exit status and collapse; filterable test-suite results; responsive web preview chrome with device viewport presets |
| Foundation & styling | `AIElementsTheme` (`AIHIG`), `AIIcon` (`AIIconName`), `AILiquidGlassContainer`, `.liquidGlassSurface(...)` (`AILiquidGlassMaterial`, `AILiquidGlassStyle`), `AIPasteboard` | Environment-based color and layout tokens, 47 semantic SF Symbols, Liquid Glass surfaces with material and Reduce Transparency fallbacks, and cross-platform clipboard helper |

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

The audit updates the manifest, copies missing SVGs, and rejects existing SVGs that differ from upstream. The 20 test suites in `Tests/AIElementsSwiftTests/` verify pure state machines, parsers, formatting helpers, accessibility/HIG invariants, icon mappings, and streaming Markdown stabilization.

Contributions should keep provider and application policy outside the UI package. For new components, document supported upstream behavior and any intentional differences in [PORTING.md](PORTING.md), and verify keyboard access, Dynamic Type, Reduce Motion, and Reduce Transparency behavior.

## Credits and licenses

Swift adaptations are licensed under [Apache-2.0](LICENSE). See [NOTICE](NOTICE) for attribution.

- **Vercel AI Elements** supplies the original component patterns and interaction reference. Copyright 2023 Vercel, Inc.; [Apache-2.0 license](Licenses/AI-Elements-LICENSE).
- **Lucide Icons and Contributors** supply the reference icon artwork under ISC, including Feather-derived artwork under MIT, copyright Cole Bemis. See the complete [Lucide/Feather notices](Licenses/Lucide-LICENSE). The rendered icons are SF Symbols; Lucide is retained for the coverage audit and attribution.
- **Muesli-HQ** originated this library as `Muesli-HQ/ai-elements-swift`; this fork is maintained by [andrew-bierman](https://github.com/andrew-bierman) as `andrew-bierman/ai-elements-swift`.

Notices are also bundled in the package resources. This project is a SwiftUI adaptation with broad upstream behavior coverage, not an official Vercel release or an API-compatible replacement for the TypeScript library.
