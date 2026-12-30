# Port coverage

Tracks SwiftUI adaptation coverage against [Vercel AI Elements](https://github.com/vercel/ai-elements) (pinned audit revision `6a9d5b1822ffb10bba4bd97175f01edd7d8651cd`) across the foundation work, 5-lane expansion, and flagship component upgrades tracked in [Issue #1](https://github.com/andrew-bierman/ai-elements-swift/issues/1).

This package is a native SwiftUI adaptation for macOS 14.2+ and iOS 17+ (with iOS 26 / macOS 26 Liquid Glass support), not a 1:1 API port of the React/TypeScript library.

## Expansion milestones landed on `main`

All planned PRs from the initial foundation, 5-lane expansion, flagship upgrades, and CI verification have landed on `main` (44 public SwiftUI views across 48 source files, verified by 20 Swift Testing suites):

| Milestone | PRs | Landed components & infrastructure |
| --- | --- | --- |
| Foundation | #2 | SF Symbols migration for all 47 `AIIconName` cases, `AILiquidGlass` / `AILiquidGlassContainer` with material & Reduce Transparency fallbacks, `AIElementsTheme` HIG tokens (`@ScaledMetric`, 44 pt hit targets, VoiceOver, `sensoryFeedback`), macOS 26 CI |
| Lane A — Approvals & queue | #5 | `AIConfirmation` (`AIApprovalState`, `AIApprovalAction`, `AIConfirmationRiskLevel`, `AIConfirmationParameter`), `AIQueue` (`AIQueueItem`, `AIQueueStatus`, `AIQueueActions`) |
| Lane B — Code & artifacts | #6 | `AICodeBlock`, `AICodeTokenizer` (`AICodeLanguage`, `AICodePalette`), `AIArtifact` (`AIArtifactTab`, `AIArtifactMetadata`, `AIArtifactState`) |
| Lane C — Branch & suggestions | #3 | `AIBranch` (`AIBranchSummary`), `AISuggestions` (`AISuggestion`, `AISuggestionsLayout`) |
| Lane D — Plan & workflow | #4 | `AIPlan` (`AIPlanStep`, `AIPlanStepStatus`), `AIWorkflowStep` (`AIWorkflowStepStatus`) |
| Lane E — Context & citations | #7 | `AIContextMeter` (`AIContextBreakdown`, `AIContextLevel`, `AIContextCategory`), `AICitation` (`AICitationSource`) |
| Conversation & toolbars | #8, #12 | `AIConversation`, `AIConversationScrollButton` (`AIConversationScrollState`), `AIMessageToolbar` (`AIMessageToolbarAction`, `AIMessageToolbarVisibility`, `AIMessageToolbarConfirmation`), `AIFeedbackControl` (`AIFeedbackSelection`, `AIFeedbackReason`, `AIFeedbackSubmission`) |
| Streaming & flagship upgrades | #9, #10, #13, #14, #15 | `AIStreamingText`, `AIStreamingMarkdown`, `AIStreamingIndicator`, `AIToolCallTimeline`, `AIMessage` surface styles & `AIMessageActionBar`, `AIToolCall` + `AIToolCallGroup` + `AIToolCallFormatter`, `AIModelPicker` + `AIModelPickerCatalog`, `AIReasoning` controlled binding & steps (`AIReasoningTrace`), `AIPromptComposer` & upgraded `AIPromptInput` |
| Interactive & developer views | #11, #21, #22 | `AITerminalOutput` (`AIANSIParser`), `AIWebPreview` (`AIWebPreviewViewport`, `AIWebPreviewAddress`), `AIQuestion` (`AIQuestionSelectionPolicy`), `AICheckpoint` (`AICheckpointMetadata`, `AICheckpointFormatting`), `AIFileTree` (`AIFileNode`, `AIFileTreeHelper`), `AITestResults` (`AITestSuiteResult`, `AITestSummary`, `AITestFilter`) |
| CI — iOS Simulator | #20 | Added `xcodebuild` iOS Simulator build verification alongside macOS `swift test` in `.github/workflows/ci.yml` |

*(Open PR check at snapshot time: PRs #8 and #12 are both merged on `main`; no component PRs remain open. Follow-up component work is tracked in issues #23, #24, and #25 below.)*

## Component coverage matrix

### Core chat & conversation

| Upstream component | SwiftUI implementation | Status | Notes & remaining differences |
| --- | --- | --- | --- |
| `conversation` | `AIConversation`, `AIConversationScrollButton`, `AIConversationScrollState` | Ported | Auto-scroll with bottom-sentinel pause detection, unread count badge, and Liquid Glass jump-to-bottom pill; host supplies `scrollTrigger` during token streaming |
| `message` | `AIMessage`, `AIMessageActionBar`, `AIMessageMetadata`, `AIMessageFeedback` | Flagship | Role-aware layout, `.standard` / `.glass` / `.compact` Liquid Glass surface styles, metadata headers, and copy/regenerate/feedback actions |
| `toolbar` | `AIMessageToolbar`, `AIFeedbackControl` | Ported | Hover/focus-aware floating Liquid Glass toolbar (copy, regenerate, edit, branch, share with confirmation flashes) and thumbs up/down feedback with reason chips |
| `branch` | `AIBranch`, `AIBranchSummary` | Ported | Pure boundary-safe navigation pill (`< 2 / 3 >`) with optional branch metadata; host owns branch storage |
| `checkpoint` | `AICheckpoint`, `AICheckpointMetadata`, `AICheckpointFormatting` | Ported | Conversation checkpoint markers with active/saved/restored status pills and restore/branch/inspect actions |
| `suggestion` | `AISuggestions`, `AISuggestion`, `AISuggestionsLayout` | Ported | Horizontal scrollable row or wrapping Liquid Glass suggestion chips with optional SF Symbol icons |
| `question` | `AIQuestion`, `AIQuestionOption`, `AIQuestionSelectionPolicy` | Ported | Single- and multi-select interactive question cards with optional custom freeform response and submission status |
| `open-in-chat` | — | Not ported | Deep-link launcher to external chat clients; low priority for native SwiftUI hosts |

### Responses & streaming Markdown

| Upstream component | SwiftUI implementation | Status | Notes & remaining differences |
| --- | --- | --- | --- |
| `response` / streaming Markdown | `AIResponse`, `AIStreamingText`, `AIStreamingMarkdown`, `AIStreamingIndicator`, `AIMarkdownBlock` | Flagship | Zero-dependency streaming-safe parser with finalized-block stability, live `AICodeBlock` fences, inline stabilization (`**`, `*`, `~~`, backticks, incomplete links), pulsing cursor, phase indicator, and optional host telemetry. Intentionally bounded: no full CommonMark AST, LaTeX math, or inline images (see [docs/streaming-markdown-evaluation.md](docs/streaming-markdown-evaluation.md)) |

### Composer & attachments

| Upstream component | SwiftUI implementation | Status | Notes & remaining differences |
| --- | --- | --- | --- |
| `prompt-input` | `AIPromptComposer`, `AIPromptInput`, `AIPromptSubmissionPolicy`, `AIPromptBudget` | Flagship | `AIPromptComposer` adds a full Liquid Glass composer with submission lifecycle (`idle`/`submitting`/`streaming`/`disabled`), send/stop toggle, character budget, attachment strip, and leading/trailing tool slots; `AIPromptInput` remains available when hosts embed a custom AppKit/UIKit text view. File pickers, drag-and-drop policy, and `@`-mention autocomplete remain host-owned |
| `attachments` | `AIAttachment`, `AIPromptAttachmentItem` | Partial | Compact removable context chips and composer attachment strips. Rich media thumbnails (image/audio/video previews) and grid/list gallery layouts remain future work |

### Model & context controls

| Upstream component | SwiftUI implementation | Status | Notes & remaining differences |
| --- | --- | --- | --- |
| `model-selector` | `AIModelPicker`, `AIModelPickerCatalog`, `AIModelSelector`, `AIThinkingSlider` | Flagship | Searchable, provider-grouped catalog with `AIModelCapability` badges, context-window formatting, and disabled-reason labels; compact `AIModelSelector` menu and discrete `AIThinkingSlider` remain available for lighter surfaces |
| `context` | `AIContextMeter`, `AIContextBreakdown`, `AIContextLevel`, `AIContextCategory` | Ported | Circular usage ring with warning/critical thresholds and per-category breakdown (system, messages, tools, attachments, reasoning, derived remaining capacity) |

### Reasoning & planning

| Upstream component | SwiftUI implementation | Status | Notes & remaining differences |
| --- | --- | --- | --- |
| `reasoning` | `AIReasoning`, `AIReasoningState`, `AIReasoningStep`, `AIReasoningSurfaceStyle`, `AIReasoningExpansionPolicy`, `AIReasoningFormatter` | Flagship | Supports uncontrolled and `Binding<Bool>` controlled expansion (preserving manual user toggles), structured steps, host-supplied elapsed duration and token count, copy button, and `.inline` / `.glass` surface styles. Displays only provider-visible summaries; never invents timing or thought traces |
| `shimmer` | `AIShimmer` | Ported | Animated status sweep that degrades cleanly to static text under Reduce Motion |
| `plan` | `AIPlan`, `AIPlanStep`, `AIPlanStepStatus` | Ported | Multi-step execution plan card with explicit step states, progress summary, and collapsible detail |
| `task` / `chain-of-thought` | `AIWorkflowStep`, `AIReasoning` steps, `AIPlan` | Partial | Stackable workflow step cards with connector lines, status badges, host durations, and input/output disclosures. A dedicated graph/nested chain-of-thought visualizer with inline search/image sub-cards is not separately ported |

### Tools, approvals & queues

| Upstream component | SwiftUI implementation | Status | Notes & remaining differences |
| --- | --- | --- | --- |
| `tool` | `AIToolCall`, `AIToolCallGroup`, `AIToolCallFormatter`, `AIToolCallTimeline`, `AITool`, `AIActivityRow` | Flagship | Structured tool cards and collapsible turn groups with semantic category icons, JSON pretty-printing, sensitive-argument masking, output truncation, copy actions, retry/cancel callbacks, and multi-step `AIToolCallTimeline` with live host-clock elapsed formatting; foundational `AITool` and `AIActivityRow` remain for simpler disclosures |
| `confirmation` | `AIConfirmation`, `AIApprovalState`, `AIApprovalAction`, `AIConfirmationRiskLevel`, `AIConfirmationParameter` | Ported | Explicit user consent cards with risk severity badges, parameter preview rows, and pure state transitions |
| `queue` | `AIQueue`, `AIQueueItem`, `AIQueueStatus`, `AIQueueActions` | Ported | Reorderable queue of pending/running/completed/cancelled tasks with pure move/remove helpers |

### Sources & citations

| Upstream component | SwiftUI implementation | Status | Notes & remaining differences |
| --- | --- | --- | --- |
| `inline-citation` | `AICitation`, `AICitationSource` | Ported | Numbered inline citation badges (`[1]`) with derived domains, `http`/`https` validation, and source preview popovers; inline Markdown token parsing remains host-composed via `inlineContent` |
| `sources` | `AISourcePassage`, `AIDisclosure` | Partial | Individual source passage preview rows and disclosure wrappers; a dedicated grouped sources accordion header with stacked favicons can be composed from `AIDisclosure` + `AISourcePassage` |

### Rich output & developer views

| Upstream component | SwiftUI implementation | Status | Notes & remaining differences |
| --- | --- | --- | --- |
| `code-block` | `AICodeBlock`, `AICodeTokenizer`, `AICodeLanguage`, `AICodePalette` | Ported | Native zero-dependency syntax highlighting (Swift, TypeScript/JS, Python, JSON, Bash/Shell, Go, Rust, Java, Kotlin, C, C++, C#, Ruby, PHP, SQL, YAML, HTML, XML, CSS, plain text), language header, copy confirmation, line-wrap toggle, and optional line numbers |
| `artifact` | `AIArtifact`, `AIArtifactTab`, `AIArtifactMetadata`, `AIArtifactState` | Ported | Collapsible Liquid Glass artifact cards with code, Markdown, and preview tabs plus metadata chips |
| `file-tree` | `AIFileTree`, `AIFileNode`, `AIFileIcon`, `AIFileTreeHelper` | Ported | Expandable workspace file hierarchy with SF Symbol file-type icons, selection, and flattened keyboard/test rows |
| `terminal` | `AITerminalOutput`, `AIANSIParser`, `AIANSIColor`, `AITerminalExitStatus`, `AITerminalCollapse` | Ported | 16-color ANSI SGR parser, command/exit-status header, copy affordance, and collapsible long output |
| `test-results` | `AITestResults`, `AITestSuiteResult`, `AITestCaseResult`, `AITestSummary`, `AITestFilter` | Ported | Aggregated pass/fail/skip/running summary bar, status filter pills, expandable suites, and failure details |
| `web-preview` | `AIWebPreview`, `AIWebPreviewPlaceholder`, `AIWebPreviewViewport`, `AIWebPreviewAddress` | Ported | Browser chrome with HTTPS indicator, compact URL formatting, and desktop/tablet/mobile viewport width presets; host supplies the embedded preview content so the package stays free of forced WebKit dependencies |

### Foundation & design system

| Area | SwiftUI implementation | Status | Notes & remaining differences |
| --- | --- | --- | --- |
| Theme & HIG tokens | `AIElementsTheme`, `AIHIG` | Ported | Environment-based light/dark semantic colors, `glassCornerRadius`, `glassSpacing`, and `minimumInteractiveSize` (44 pt); host retains page typography and layout control |
| Icons | `AIIcon`, `AIIconName` (47 cases) | Ported | Semantic SF Symbols covering all 33 audited Chatbot/dependency Lucide imports plus 14 supporting icons |
| Liquid Glass | `AILiquidGlassContainer`, `.liquidGlassSurface(...)` | Ported | Native iOS 26 / macOS 26 `.glassEffect(...)` and `GlassEffectContainer` with `.ultraThinMaterial` fallback on earlier OS versions and `.regularMaterial` under Reduce Transparency |
| Clipboard | `AIPasteboard` | Ported | Cross-platform AppKit/UIKit clipboard copy helper |

## Streaming Markdown & rich text evaluation

Issue #1 called for evaluating `microsoft/SwiftStreamingMarkdown` (MIT) and `gonzalezreal/textual` (MIT) as optional integrations for streaming Markdown and rich attributed text. The full technical comparison lives in [docs/streaming-markdown-evaluation.md](docs/streaming-markdown-evaluation.md).

Summary of the decision:
- Keep `AIStreamingMarkdown` + `AIStreamingText` as the zero-dependency default in `AIElementsSwift`.
- Do not add either external package as a hard dependency (avoiding SPM exact/revision pin conflicts, JavaScriptCore highlighting runtimes, SwiftSyntax macro build overhead, and raising the minimum platform floor to iOS 18 / macOS 15).
- Recommend host-level composition inside `AIMessage` when an app requires LaTeX math, full CommonMark AST parity, or native cross-block selection.

## Not yet ported

### Tracked for upcoming expansion

- **Developer views ([Issue #23](https://github.com/andrew-bierman/ai-elements-swift/issues/23)):** `AIStackTrace` (upstream `stack-trace`) and `AIDiffView` (unified/split code diff viewer).
- **Audio & voice ([Issue #24](https://github.com/andrew-bierman/ai-elements-swift/issues/24)):** `AIAudioPlayer` (upstream `audio-player`) and `AISpeechInput` (upstream `speech-input`).
- **Media & snippets ([Issue #25](https://github.com/andrew-bierman/ai-elements-swift/issues/25)):** `AIImagePreview` (upstream `image`) and `AISnippet` (upstream `snippet`).

### Remaining upstream catalog (not currently scheduled)

- **Core chat:** `open-in-chat`, dedicated grouped `sources` accordion container, media-preview `attachments` gallery.
- **Developer & structured output:** `jsx-preview`, `schema-display`, `package-info`, `environment-variables`, `commit`, `sandbox`, `agent`.
- **Audio & voice:** `mic-selector`, `transcription`, `voice-selector`, `persona`.
- **Workflow canvas:** `canvas`, `node`, `edge`, `connection`, `controls`, `panel`.

We prioritize native SwiftUI components that provide genuine value in Apple-platform AI apps rather than porting web-specific or unrelated canvas primitives solely for catalog parity.

## Host integration boundaries

Whether embedded in Muesli or any other macOS/iOS host app, application and provider policy stays outside `AIElementsSwift`:

- **Networking & model policy:** provider APIs, streaming transports, authorization, and model availability rules live in the host.
- **Persistence & search:** conversation history, branch storage, checkpoints, and `@`-mention autocomplete (e.g., saved meetings or workspace files) belong to the host.
- **Citations & security:** retrieving sources, validating URLs/grounding, redacting sensitive tool inputs/outputs, and enforcing approval decisions remain host responsibilities.
- **Honest telemetry:** reasoning summaries, step durations, and token metrics are rendered only when explicitly supplied by the host from real provider events.
