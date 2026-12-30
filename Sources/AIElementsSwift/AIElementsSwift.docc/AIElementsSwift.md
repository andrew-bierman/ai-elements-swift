# ``AIElementsSwift``

Native, zero-dependency SwiftUI components for AI chat interfaces, reasoning traces, structured tool calls, model pickers, prompt composers, approvals, developer views, and voice experiences across Apple platforms.

## Overview

`AIElementsSwift` adapts modern AI interaction patterns into idiomatic SwiftUI views with:

- **Zero external dependencies**: bring your own networking, model provider, and persistence.
- **Native Liquid Glass**: iOS 26 / macOS 26 / tvOS 26 / watchOS 26 glass surfaces via ``View/liquidGlassSurface(style:cornerRadius:)`` and ``AILiquidGlassContainer`` with `.ultraThinMaterial` and Reduce Transparency `.regularMaterial` fallbacks.
- **Apple HIG & Accessibility**: Dynamic Type (`@ScaledMetric`), 44 pt interactive hit targets (`AIHIG.minimumInteractiveSize`), VoiceOver labels/values/hints, Reduce Motion gating, and `sensoryFeedback` haptics.
- **Multi-platform & Swift 6 ready**: compiles cleanly across macOS 14.2+, iOS 17+, iPadOS 17+, visionOS 1+, tvOS 17+, and watchOS 10+ with `Sendable` theme, palette, and domain value types.

## Topics

### Essentials

- <doc:MultiPlatformAndConcurrency>
- ``AIComponentCatalog``
- ``AIComponentCatalogRegistry``
- ``AIElementsTheme``
- ``AILiquidGlassContainer``
- ``AIIcon``
- ``AIIconName``
- ``AIPasteboard``

### Conversation & Messages

- ``AIConversation``
- ``AIConversationScrollButton``
- ``AIConversationSearchBar``
- ``AIConversationExportSheet``
- ``AIMessage``
- ``AIMessageActionBar``
- ``AIMessageToolbar``
- ``AIFeedbackControl``
- ``AIBranch``
- ``AICheckpoint``
- ``AIOpenInChat``
- ``AISuggestions``
- ``AISystemBanner``

### Responses & Streaming

- ``AIStreamingText``
- ``AIResponse``
- ``AIStreamingMarkdown``
- ``AIStreamingIndicator``
- ``AIShimmer``
- ``AIMarkdownBlock``

### Composer, Commands & Templates

- ``AIPromptComposer``
- ``AIPromptInput``
- ``AIPromptTemplatePicker``
- ``AICommandPalette``
- ``AICommandMenu``
- ``AICommandMenuPopover``
- ``AIAttachment``
- ``AIAttachmentGallery``
- ``AIQuestion``

### Models & Telemetry

- ``AIModelPicker``
- ``AIModelPickerCatalog``
- ``AIModelCapabilitySheet``
- ``AIModelSelector``
- ``AIThinkingSlider``
- ``AIContextMeter``
- ``AITokenUsageCard``

### Reasoning, Sources & Memory

- ``AIReasoning``
- ``AIChainOfThought``
- ``AICitation``
- ``AISources``
- ``AISourcePassage``
- ``AIMemoryCard``
- ``AIMemoryList``
- ``AIDisclosure``

### Tools, Approvals & MCP

- ``AIToolCall``
- ``AIToolCallGroup``
- ``AIToolCallTimeline``
- ``AITool``
- ``AIActivityRow``
- ``AIConfirmation``
- ``AIQueue``
- ``AIMCPServerCard``
- ``AIMCPServerList``

### Code, Artifacts & Developer Views

- ``AICodeBlock``
- ``AICodeTokenizer``
- ``AIArtifact``
- ``AIFileTree``
- ``AITestResults``
- ``AITerminalOutput``
- ``AISandboxOutput``
- ``AIWebPreview``
- ``AICommit``
- ``AISchemaDisplay``
- ``AIJSONInspector``
- ``AIStackTrace``
- ``AIDiffView``
- ``AIImagePreview``
- ``AISnippet``
- ``AIEnvironmentVariables``
- ``AIPackageInfo``

### Plans, Agents & Workflows

- ``AIPlan``
- ``AITaskList``
- ``AIWorkflowStep``
- ``AIWorkflowCanvas``
- ``AIAgentCard``

### Audio & Voice

- ``AIMicSelector``
- ``AIAudioPlayer``
- ``AISpeechInput``
- ``AIAudioWaveform``
- ``AIVoiceInputBar``
- ``AITranscription``
- ``AIVoiceSelector``
- ``AIPersona``
