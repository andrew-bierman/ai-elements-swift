# Port coverage

Tracks SwiftUI adaptation coverage against [Vercel AI Elements](https://github.com/vercel/ai-elements) (pinned audit revision `6a9d5b1822ffb10bba4bd97175f01edd7d8651cd`) across the foundation work, 5-lane expansion, flagship upgrades, multi-platform Apple portability, and Swift 6 strict concurrency hardening tracked in [Issue #1](https://github.com/andrew-bierman/ai-elements-swift/issues/1).

This package is a native SwiftUI adaptation for macOS 14.2+, iOS 17+, iPadOS 17+, visionOS 1+, tvOS 17+, and watchOS 10+ (with Liquid Glass on OS 26+), not a 1:1 API port of the React/TypeScript library.

## Expansion milestones landed on `main`

All planned PRs and follow-up component issues (`#23`–`#30`, `#35`–`#38`) have landed on `main` (**79 curated components across 89 source files, verified by 44 Swift Testing suites and DocC documentation**):

| Milestone | PRs | Landed components & infrastructure |
| --- | --- | --- |
| Foundation | #2, #33 | SF Symbols migration for all 47 `AIIconName` cases, `AILiquidGlass` / `AILiquidGlassContainer` with material & Reduce Transparency fallbacks, `AIElementsTheme` / `AIElementsDesignTokens` HIG tokens & WCAG 2.1 contrast auditor |
| Lane A — Approvals & queue | #5 | `AIConfirmation`, `AIQueue` |
| Lane B — Code & artifacts | #6, #41 | `AICodeBlock`, `AICodeTokenizer` (20 syntax-highlighted languages), `AIArtifact` |
| Lane C — Branch & suggestions | #3 | `AIBranch`, `AISuggestions` |
| Lane D — Plan & workflow | #4, #50 | `AIPlan`, `AIWorkflowStep`, `AIWorkflowCanvas` (`AIWorkflowLayoutEngine`), `AIAgentCard` |
| Lane E — Context & citations | #7, #44 | `AIContextMeter`, `AICitation`, `AISources`, `AIChainOfThought` |
| Conversation, search, export & handoff | #8, #12, #40, #46, #47, #58, #64 | `AIConversation` (with reader scroll-away follow), `AIConversationScrollButton`, `AIConversationSearchBar`, `AIConversationExportSheet`, `AIMessageToolbar`, `AIFeedbackControl`, `AIAttachmentGallery`, `AIOpenInChat`, `AISystemBanner` |
| Streaming, composer, commands & templates | #9, #10, #13, #14, #15, #39, #43, #48, #64 | `AIStreamingText`, `AIStreamingMarkdown`, `AIMarkdownLineRules`, `AIStreamingIndicator`, `AIMessage`, `AIMessageActionBar`, `AIToolCall`, `AIToolCallGroup`, `AIToolCallTimeline`, `AIModelPicker`, `AIModelCapabilitySheet`, `AIReasoning`, `AIPromptComposer`, `AIPromptTemplatePicker`, `AICommandPalette`, `AICommandMenu` |
| Developer, telemetry, memory & MCP views | #11, #21, #22, #34, #45, #51, #52, #53, #59, #62, #66 | `AITerminalOutput`, `AIWebPreview`, `AIQuestion`, `AICheckpoint`, `AIFileTree`, `AITestResults`, `AIStackTrace`, `AIDiffView`, `AISandboxOutput`, `AITaskList`, `AICommit`, `AISchemaDisplay`, `AIImagePreview`, `AISnippet`, `AIEnvironmentVariables`, `AIPackageInfo`, `AITokenUsageCard`, `AIMemoryCard`/`AIMemoryList`, `AIMCPServerCard`/`AIMCPServerList`, `AIJSONInspector` |
| Audio & voice | #49, #54, #59, #68 | `AIAudioPlayer`, `AISpeechInput`, `AIAudioWaveform`, `AIVoiceInputBar`, `AIMicSelector`, `AITranscription`, `AIVoiceSelector`, `AIPersona` |
| Catalog, performance, multi-platform & DocC | #20, #55, #57, #60, #61, #63, #65, #67, #69, #70, #71, #72 | `AIComponentCatalog`, pre-tokenized/precomputed init caching, idle 1 Hz timer fixes, clipboard `Task` cancellation, Apple multi-platform guards (`macOS`/`iOS`/`tvOS`/`watchOS`/`visionOS`), Swift 6 `Sendable` guarantees, `AIElementsSwift.docc` |

## Component coverage matrix

### Core chat & conversation

| Upstream component | SwiftUI implementation | Status | Notes |
| --- | --- | --- | --- |
| `conversation` | `AIConversation`, `AIConversationScrollButton`, `AIConversationSearchBar`, `AIConversationExportSheet` | Flagship | Auto-scroll respecting reader scroll-away during streaming (`onScrollGeometryChange` on OS 18/15+ with preference fallback), unread counter, jump-to-bottom pill, in-conversation search, and Markdown/JSON/transcript export |
| `message` | `AIMessage`, `AIMessageActionBar`, `AIMessageMetadata`, `AIMessageFeedback` | Flagship | Role-aware layout, `.standard` / `.glass` / `.compact` Liquid Glass surfaces, metadata headers, and copy/regenerate/feedback actions |
| `toolbar` | `AIMessageToolbar`, `AIFeedbackControl` | Ported | Hover/focus-aware floating Liquid Glass toolbar and 44 pt HIG thumbs + reason feedback chips |
| `branch` | `AIBranch`, `AIBranchSummary` | Ported | Pure boundary-safe navigation pill (`< 2 / 3 >`) with branch summary menu |
| `checkpoint` | `AICheckpoint`, `AICheckpointMetadata`, `AICheckpointFormatting` | Ported | Conversation checkpoint markers with active/saved/restored status pills and restore/branch/inspect actions |
| `suggestion` | `AISuggestions`, `AISuggestion`, `AISuggestionsLayout` | Ported | Horizontal scrollable row or wrapping Liquid Glass suggestion chips |
| `question` | `AIQuestion`, `AIQuestionOption`, `AIQuestionSelectionPolicy` | Ported | Single- and multi-select structured question cards with custom freeform response |
| `open-in-chat` | `AIOpenInChat`, `AIChatHandoffTarget`, `AIOpenInChatLinkBuilder` | Ported | Validated deep-link launcher with safe scheme allowlist, prompt+context combination, and clipboard fallback |
| *(native extension)* | `AISystemBanner`, `AIRateLimitFormatter` | Native | Liquid Glass status, quota, offline, and active-only live rate-limit countdown banner |

### Responses & streaming Markdown

| Upstream component | SwiftUI implementation | Status | Notes |
| --- | --- | --- | --- |
| `response` / streaming Markdown | `AIResponse`, `AIStreamingText`, `AIStreamingMarkdown`, `AIMarkdownLineRules`, `AIStreamingIndicator`, `AIMarkdownBlock` | Flagship | Zero-dependency streaming-safe parser parsing once per render with finalized-block stability, live syntax-highlighted `AICodeBlock` fences, dividers, task checkboxes, inline stabilization, pulsing cursor, and active-only elapsed timer (see [docs/streaming-markdown-evaluation.md](docs/streaming-markdown-evaluation.md)) |

### Composer, commands & attachments

| Upstream component | SwiftUI implementation | Status | Notes |
| --- | --- | --- | --- |
| `prompt-input` | `AIPromptComposer`, `AIPromptInput`, `AIPromptTemplatePicker`, `AICommandPalette`, `AICommandMenu` | Flagship | Liquid Glass composer with submission lifecycle, budget, attachment strip, `{{variable}}` prompt template gallery, and slash-command / `@`-mention palettes with fuzzy ranking |
| `attachments` | `AIAttachment`, `AIAttachmentGallery`, `AIAttachmentEntry`, `AIAttachmentFormatting` | Ported | Removable Liquid Glass chips plus grid/list attachment gallery with file-type inference, upload progress, and size summaries |

### Model & telemetry controls

| Upstream component | SwiftUI implementation | Status | Notes |
| --- | --- | --- | --- |
| `model-selector` | `AIModelPicker`, `AIModelCapabilitySheet` (`AIModelCapabilityProfile`), `AIModelSelector`, `AIThinkingSlider` | Flagship | Searchable provider-grouped picker with capability badges, side-by-side comparison cards, compact list selector, and discrete thinking-level slider (with tvOS stepper fallback) |
| `context` | `AIContextMeter`, `AIContextBreakdown`, `AITokenUsageCard`, `AITokenUsageAggregator` | Flagship | Context-window utilization ring plus expandable token, prompt-cache hit ratio, TTFT/throughput latency, and cost telemetry card |

### Reasoning, sources & memory

| Upstream component | SwiftUI implementation | Status | Notes |
| --- | --- | --- | --- |
| `reasoning` | `AIReasoning`, `AIReasoningTrace` | Flagship | Uncontrolled and `Binding<Bool>` controlled disclosure with structured steps, host duration/tokens, copy, and Liquid Glass surfaces |
| `shimmer` | `AIShimmer` | Ported | Equatable Reduce-Motion-aware status sweep |
| `chain-of-thought` | `AIChainOfThought`, `AIChainOfThoughtStep` | Ported | Structured research timeline with search queries and cited source pills |
| `inline-citation` | `AICitation`, `AICitationSource` | Ported | Numbered inline citation pills with validated URL popovers |
| `sources` | `AISources`, `AISourcesGrouper`, `AISourcePassage`, `AIDisclosure` | Ported | Collapsible grouped sources accordion with domain badges, list/domain modes, and passage rows |
| *(native extension)* | `AIMemoryCard`, `AIMemoryList`, `AIMemoryFilter` | Native | Searchable, category-filtered, pinnable AI memory cards |

### Tools, approvals, queues & MCP

| Upstream component | SwiftUI implementation | Status | Notes |
| --- | --- | --- | --- |
| `tool` | `AIToolCall`, `AIToolCallGroup`, `AIToolCallTimeline`, `AITool`, `AIActivityRow` | Flagship | Structured tool cards and turn groups with JSON pretty-printing, masking, truncation, retry/cancel, and active-only multi-step timeline |
| `confirmation` | `AIConfirmation`, `AIApprovalState`, `AIConfirmationRiskLevel` | Ported | Risk-labeled consent cards with parameter preview and pure state transitions |
| `queue` | `AIQueue`, `AIQueueItem`, `AIQueueActions` | Ported | Reorderable pending-task queue with pure move/remove helpers |
| *(native extension)* | `AIMCPServerCard`, `AIMCPServerList`, `AIMCPFleetHelper` | Native | Model Context Protocol (MCP) server health cards and attention-first fleet overview with tool risk badges |

### Code, artifacts & developer views

| Upstream component | SwiftUI implementation | Status | Notes |
| --- | --- | --- | --- |
| `code-block` | `AICodeBlock`, `AICodeTokenizer` (20 languages), `AICodePalette` | Flagship | Pre-tokenized lazy syntax highlighting across 20 languages (Swift, TypeScript/JS, Python, JSON, Bash, Go, Rust, Java, Kotlin, C, C++, C#, Ruby, PHP, SQL, YAML, HTML, XML, CSS, plain text) with text selection, copy, wrap, and line numbers |
| `artifact` | `AIArtifact`, `AIArtifactTab`, `AIArtifactState` | Ported | Collapsible tabbed code/Markdown/preview Liquid Glass artifact cards |
| `file-tree` | `AIFileTree`, `AIFileNode`, `AIFileIcon`, `AIFileTreeHelper` | Ported | Expandable workspace hierarchy with SF Symbol file-type icons, search, and precomputed counts |
| `terminal` | `AITerminalOutput`, `AIANSIParser` | Ported | Liquid Glass 16-color ANSI SGR output viewer with fast UTF-8 parsing and collapsible tail |
| `sandbox` | `AISandboxOutput` | Ported | Tabbed stdout/stderr/files execution sandbox card with exit status and duration |
| `test-results` | `AITestResults`, `AITestSuiteResult`, `AITestResultsHelper` | Ported | Aggregated pass/fail/skip/running summary, filter pills, and failure details |
| `web-preview` | `AIWebPreview`, `AIWebPreviewPlaceholder` | Ported | Liquid Glass browser chrome with HTTPS lock, copy URL, reload, and desktop/tablet/mobile viewport presets |
| `stack-trace` | `AIStackTrace` | Ported | Multi-language stack trace viewer distinguishing app frames from framework/system frames |
| `diff` | `AIDiffView`, `AIDiffParser`, `AIDiffPalette` | Ported | Unified/hunk code diff viewer with dual line numbers, wrap toggle, and copy |
| `commit` | `AICommit` | Ported | Git commit card with SHA copy, author metadata, diff stats, and file list |
| `schema-display` | `AISchemaDisplay`, `AISchemaParser` | Ported | Collapsible JSON Schema parameter inspector with required-only filter |
| `image` | `AIImagePreview`, `AIImageMetadata` | Ported | Media preview card with loading/error states, zoom, metadata, and export hooks |
| `snippet` | `AISnippet`, `AISnippetFormatting` | Ported | Compact copyable CLI command pill with prompt prefix and confirmation state |
| `environment-variables` | `AIEnvironmentVariables`, `AIEnvironmentFormatter` | Ported | Secret-masked `.env` table with reveal toggles, search, and redacted/raw export |
| `package-info` | `AIPackageInfo`, `AIPackageVersion` | Ported | Package dependency and SemVer diff card with advisory and license badges |
| *(native extension)* | `AIJSONInspector`, `AIJSONInspectorEngine` | Native | Interactive collapsible JSON tree inspector with search auto-expansion and JSONPath copy |

### Plans, agents & workflow canvas

| Upstream component | SwiftUI implementation | Status | Notes |
| --- | --- | --- | --- |
| `plan` | `AIPlan`, `AIPlanStep` | Ported | Multi-step execution plan card with progress summary |
| `task` | `AITaskList`, `AIWorkflowStep` | Ported | Nested hierarchical task checklist and stackable workflow step cards |
| `agent` | `AIAgentCard` | Ported | Sub-agent status card with role badge, active tool, progress, and control hooks |
| `canvas` / `node` / `edge` / `controls` | `AIWorkflowCanvas`, `AIWorkflowLayoutEngine`, `AIWorkflowViewport` | Ported | Interactive pan/zoom topological DAG canvas with precomputed layout, cycle detection, and floating zoom/reset controls |

### Audio & voice

| Upstream component | SwiftUI implementation | Status | Notes |
| --- | --- | --- | --- |
| `audio-player` | `AIAudioPlayer` | Ported | Audio playback bar with waveform, scrubbing, speed menu, and VoiceOver magic tap |
| `speech-input` | `AISpeechInput`, `AIAudioWaveform`, `AIVoiceInputBar` | Ported | Voice dictation controls, responsive audio waveform bars, and Liquid Glass recording input bar |
| `mic-selector` | `AIMicSelector`, `AIMicLevelMeter`, `AIMicDevice` | Ported | Host-supplied microphone device picker with permission banner, transport icons, and live VU meter |
| `transcription` | `AITranscription` | Ported | Timestamped multi-speaker transcript viewer with search, active highlighting, and export |
| `voice-selector` & `persona` | `AIVoiceSelector`, `AIPersona` | Ported | Searchable voice catalog with accent/style filtering and Reduce-Motion-aware animated Liquid Glass persona orb |

### Foundation, catalog & multi-platform

| Area | SwiftUI implementation | Status | Notes |
| --- | --- | --- | --- |
| Interactive catalog & DocC | `AIComponentCatalog`, `AIComponentCatalogRegistry`, `AIElementsSwift.docc` | Native | Searchable 79-component gallery across 10 categories plus Apple DocC catalog |
| Theme, tokens & HIG | `AIElementsTheme`, `AIHIG`, `AIElementsDesignTokens`, `AIWCAGContrast` | Ported | `Sendable` light/dark/high-contrast presets, 44 pt interactive targets, and WCAG 2.1 contrast auditing |
| Icons | `AIIcon` (`Equatable`), `AIIconName` (47 cases) | Ported | Semantic SF Symbols covering all 33 audited Chatbot/dependency Lucide imports plus 14 supporting icons |
| Liquid Glass & multi-platform | `AILiquidGlassContainer`, `.liquidGlassSurface(...)`, `AIPlatformModifiers`, `AIPlatformCapabilities`, `AIPasteboard` | Ported | Native iOS/macOS/tvOS/watchOS 26 `.glassEffect`, visionOS & older-OS material fallbacks, Reduce Transparency `.regularMaterial`, and compile-time platform guards across macOS/iOS/iPadOS/visionOS/tvOS/watchOS |

## Intentionally out of scope

- **`jsx-preview`**: React/JSX runtime evaluation is web-specific and incompatible with a zero-dependency native SwiftUI package.
- **Provider networking & persistence**: model transports, authorization, retrieval, citation verification, and conversation storage remain host responsibilities.
