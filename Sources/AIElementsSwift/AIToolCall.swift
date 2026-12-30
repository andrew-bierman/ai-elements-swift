import SwiftUI

/// Value model describing a tool call inside `AIToolCallGroup`.
public struct AIToolCallItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let status: AIToolCallStatus
    public let category: AIToolCallCategory
    public let summary: String?
    public let duration: TimeInterval?
    public let arguments: [AIToolCallArgument]
    public let rawInput: String?
    public let output: String?
    public let error: String?

    public init(
        id: String = UUID().uuidString,
        name: String,
        status: AIToolCallStatus,
        category: AIToolCallCategory = .general,
        summary: String? = nil,
        duration: TimeInterval? = nil,
        arguments: [AIToolCallArgument] = [],
        rawInput: String? = nil,
        output: String? = nil,
        error: String? = nil
    ) {
        self.id = id
        self.name = name
        self.status = status
        self.category = category
        self.summary = summary
        self.duration = duration
        self.arguments = arguments
        self.rawInput = rawInput
        self.output = output
        self.error = error
    }
}

/// Flagship structured tool invocation card with Liquid Glass styling,
/// semantic category icons, JSON pretty-printing, sensitive argument masking,
/// copy affordances, output truncation, and optional retry/cancel callbacks.
public struct AIToolCall: View {
    private let name: String
    private let status: AIToolCallStatus
    private let category: AIToolCallCategory
    private let summary: String?
    private let duration: TimeInterval?
    private let arguments: [AIToolCallArgument]
    private let rawInput: String?
    private let output: String?
    private let error: String?
    private let maxPreviewLines: Int
    private let onRetry: (() -> Void)?
    private let onCancel: (() -> Void)?

    @State private var isExpanded: Bool
    @State private var showFullOutput = false
    @State private var copiedSection: String?
    @State private var copyTrigger = 0
    @State private var actionTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 15
    @ScaledMetric(relativeTo: .caption) private var badgeIconSize: CGFloat = 11
    @ScaledMetric(relativeTo: .caption) private var chevronSize: CGFloat = 13

    public init(
        name: String,
        status: AIToolCallStatus,
        category: AIToolCallCategory = .general,
        summary: String? = nil,
        duration: TimeInterval? = nil,
        arguments: [AIToolCallArgument] = [],
        rawInput: String? = nil,
        output: String? = nil,
        error: String? = nil,
        maxPreviewLines: Int = 8,
        initiallyExpanded: Bool = false,
        onRetry: (() -> Void)? = nil,
        onCancel: (() -> Void)? = nil
    ) {
        self.name = name
        self.status = status
        self.category = category
        self.summary = summary
        self.duration = duration
        self.arguments = arguments
        self.rawInput = rawInput
        self.output = output
        self.error = error
        self.maxPreviewLines = max(maxPreviewLines, 1)
        self.onRetry = onRetry
        self.onCancel = onCancel
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    private var hasDetails: Bool {
        !arguments.isEmpty
            || hasNonEmpty(rawInput)
            || hasNonEmpty(output)
            || hasNonEmpty(error)
            || canCancel
            || canRetry
    }

    private var canRetry: Bool {
        onRetry != nil && (status == .failed || status == .cancelled)
    }

    private var canCancel: Bool {
        onCancel != nil && (status == .running || status == .queued)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if isExpanded && hasDetails {
                Divider()
                    .overlay(theme.border)
                    .padding(.top, 10)
                detailsBody
                    .padding(.top, 10)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                .stroke(status == .failed ? Color.red.opacity(0.35) : theme.border, lineWidth: 1)
        )
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: isExpanded)
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.18) : nil, value: copiedSection)
        .sensoryFeedback(.selection, trigger: isExpanded)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .sensoryFeedback(.selection, trigger: actionTrigger)
        .onDisappear { resetTask?.cancel() }
    }

    // MARK: - Header

    @ViewBuilder private var header: some View {
        if hasDetails {
            Button {
                isExpanded.toggle()
            } label: {
                headerRow(showsChevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityTitle)
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
            .accessibilityHint("Toggle tool call details")
            .accessibilityAddTraits(.isButton)
        } else {
            headerRow(showsChevron: false)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(accessibilityTitle)
        }
    }

    private var accessibilityTitle: String {
        AIToolCallFormatter.accessibilitySummary(
            name: name,
            category: category,
            status: status,
            summary: summary,
            duration: duration
        )
    }

    private func headerRow(showsChevron: Bool) -> some View {
        HStack(spacing: 10) {
            AIIcon(category.iconName, size: iconSize)
                .foregroundStyle(status == .running ? theme.accent : theme.muted)
                .frame(width: 28, height: 28)
                .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                if let summary, !summary.isEmpty {
                    Text(summary)
                        .font(.caption)
                        .foregroundStyle(theme.muted)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let durationText = AIToolCallFormatter.durationLabel(duration) {
                Text(durationText)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.muted)
            }

            statusPill

            if showsChevron {
                AIIcon(.chevronDown, size: chevronSize)
                    .foregroundStyle(theme.muted)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
        }
        .frame(minHeight: theme.minimumInteractiveSize)
        .contentShape(Rectangle())
    }

    private var statusPill: some View {
        HStack(spacing: 4) {
            AIIcon(status.iconName, size: badgeIconSize)
            if status == .running && AIHIG.shouldAnimate(reduceMotion: reduceMotion) {
                AIShimmer(status.label)
                    .font(.caption2.weight(.medium))
            } else {
                Text(status.label)
                    .font(.caption2.weight(.medium))
            }
        }
        .foregroundStyle(statusTint)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(statusTint.opacity(0.12), in: Capsule())
    }

    // MARK: - Details

    private var detailsBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !arguments.isEmpty {
                argumentsSection
            }
            if let rawInput, hasNonEmpty(rawInput) {
                payloadSection(id: "input", title: "Input", raw: rawInput, truncatable: false)
            }
            if let output, hasNonEmpty(output) {
                payloadSection(id: "output", title: "Output", raw: output, truncatable: true)
            }
            if let error, hasNonEmpty(error) {
                errorSection(error)
            }
            if canRetry || canCancel {
                actionRow
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var argumentsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Arguments")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.muted)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(arguments) { argument in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(argument.name)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(theme.muted)
                        Text(verbatim: argument.displayValue)
                            .font(.footnote.monospaced())
                            .aiTextSelectionEnabled()
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(argument.name): \(argument.displayValue)")
                }
            }
            .padding(10)
            .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 0.75))
        }
    }

    private func payloadSection(id: String, title: String, raw: String, truncatable: Bool) -> some View {
        let formatted = AIToolCallFormatter.prettyPrintedJSON(raw) ?? raw
        let isJSON = AIToolCallFormatter.detectLanguage(for: raw) == .json
        let preview = truncatable && !showFullOutput
            ? AIToolCallFormatter.truncatedPreview(formatted, maxLines: maxPreviewLines)
            : AIToolCallPreview(text: formatted, isTruncated: false, hiddenLineCount: 0, totalLineCount: 0)

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.muted)
                Spacer()
                Button {
                    copy(formatted, sectionID: id)
                } label: {
                    HStack(spacing: 4) {
                        AIIcon(copiedSection == id ? .check : .copy, size: 12)
                        Text(copiedSection == id ? "Copied" : "Copy")
                            .font(.caption2.weight(.medium))
                    }
                    .foregroundStyle(copiedSection == id ? theme.accent : theme.muted)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 28)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Copy \(title.lowercased())")
            }

            if isJSON && !preview.isTruncated {
                AICodeBlock(preview.text, language: .json, title: title, showsLineNumbers: false)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    Text(verbatim: preview.text)
                        .font(.footnote.monospaced())
                        .aiTextSelectionEnabled()
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(10)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 0.75))
            }

            if truncatable && (preview.isTruncated || showFullOutput) {
                let totalPreview = AIToolCallFormatter.truncatedPreview(formatted, maxLines: maxPreviewLines)
                if totalPreview.isTruncated {
                    Button {
                        actionTrigger += 1
                        showFullOutput.toggle()
                    } label: {
                        Text(showFullOutput ? "Show fewer lines" : "Show \(totalPreview.hiddenLineCount) more lines")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(theme.accent)
                            .frame(minHeight: theme.minimumInteractiveSize)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(showFullOutput ? "Show fewer output lines" : "Show full output")
                }
            }
        }
    }

    private func errorSection(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            AIIcon(.circleAlert, size: 14)
                .foregroundStyle(.red)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text("Error")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.red)
                Text(verbatim: message)
                    .font(.footnote.monospaced())
                    .foregroundStyle(.primary)
                    .aiTextSelectionEnabled()
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.red.opacity(0.28), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Tool error: \(message)")
    }

    private var actionRow: some View {
        HStack(spacing: 8) {
            if canRetry, let onRetry {
                Button {
                    actionTrigger += 1
                    onRetry()
                } label: {
                    HStack(spacing: 5) {
                        AIIcon(.rotateCcw, size: 12)
                        Text("Retry")
                            .font(.footnote.weight(.medium))
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: theme.minimumInteractiveSize)
                    .liquidGlassSurface(style: .interactive, cornerRadius: 10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.border, lineWidth: 0.75))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Retry \(name)")
            }

            if canCancel, let onCancel {
                Button {
                    actionTrigger += 1
                    onCancel()
                } label: {
                    HStack(spacing: 5) {
                        AIIcon(.square, size: 11)
                        Text("Cancel")
                            .font(.footnote.weight(.medium))
                    }
                    .foregroundStyle(.red)
                    .padding(.horizontal, 12)
                    .frame(minHeight: theme.minimumInteractiveSize)
                    .liquidGlassSurface(style: .interactive, cornerRadius: 10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.red.opacity(0.3), lineWidth: 0.75))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel \(name)")
            }
        }
    }

    // MARK: - Helpers

    private var statusTint: Color {
        switch status {
        case .queued: theme.muted
        case .running: theme.accent
        case .awaitingApproval: .orange
        case .completed: .green
        case .failed: .red
        case .cancelled: theme.muted
        }
    }

    private func hasNonEmpty(_ text: String?) -> Bool {
        guard let text else { return false }
        return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func copy(_ text: String, sectionID: String) {
        AIPasteboard.copy(text)
        copyTrigger += 1
        copiedSection = sectionID
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            copiedSection = nil
        }
    }
}

/// Collapsible group wrapper for multiple tool invocations in a single turn.
public struct AIToolCallGroup: View {
    private let title: String?
    private let items: [AIToolCallItem]
    private let onRetry: ((AIToolCallItem) -> Void)?
    private let onCancel: ((AIToolCallItem) -> Void)?

    @State private var isExpanded: Bool
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var chevronSize: CGFloat = 13

    public init(
        title: String? = nil,
        items: [AIToolCallItem],
        initiallyExpanded: Bool = false,
        onRetry: ((AIToolCallItem) -> Void)? = nil,
        onCancel: ((AIToolCallItem) -> Void)? = nil
    ) {
        self.title = title
        self.items = items
        self.onRetry = onRetry
        self.onCancel = onCancel
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    private var groupSummary: AIToolCallGroupSummary {
        AIToolCallFormatter.summarize(items.map(\.status), durations: items.map(\.duration))
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    isExpanded.toggle()
                } label: {
                    HStack(spacing: 8) {
                        AIIcon(.wrench, size: 14)
                            .foregroundStyle(groupSummary.runningCount > 0 ? theme.accent : theme.muted)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(title ?? groupSummary.headline)
                                .font(.footnote.weight(.semibold))
                            Text(groupSummary.statusSummary)
                                .font(.caption2)
                                .foregroundStyle(theme.muted)
                        }
                        Spacer(minLength: 8)
                        if let durationText = AIToolCallFormatter.durationLabel(groupSummary.totalDuration) {
                            Text(durationText)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(theme.muted)
                        }
                        AIIcon(.chevronDown, size: chevronSize)
                            .foregroundStyle(theme.muted)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: theme.minimumInteractiveSize)
                    .liquidGlassSurface(style: .interactive, cornerRadius: theme.glassCornerRadius)
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                            .stroke(theme.border, lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.selection, trigger: isExpanded)
                .accessibilityLabel("\(title ?? groupSummary.headline), \(groupSummary.statusSummary)")
                .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
                .accessibilityHint("Toggle grouped tool calls")

                if isExpanded {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(items) { item in
                            AIToolCall(
                                name: item.name,
                                status: item.status,
                                category: item.category,
                                summary: item.summary,
                                duration: item.duration,
                                arguments: item.arguments,
                                rawInput: item.rawInput,
                                output: item.output,
                                error: item.error,
                                onRetry: onRetry.map { handler in { handler(item) } },
                                onCancel: onCancel.map { handler in { handler(item) } }
                            )
                        }
                    }
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                }
            }
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: isExpanded)
    }
}

#if DEBUG
#Preview("Tool call states") {
    ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            AIToolCall(
                name: "search_workspace",
                status: .completed,
                category: .search,
                summary: "4 matching files in Sources/",
                duration: 0.34,
                arguments: [
                    AIToolCallArgument(name: "query", value: "liquidGlassSurface"),
                    AIToolCallArgument(name: "api_key", value: "sk-secret", isSensitive: true)
                ],
                output: "{\"matches\": 4, \"files\": [\"AILiquidGlass.swift\", \"AIMessage.swift\"]}",
                initiallyExpanded: true
            )
            AIToolCall(
                name: "run_swift_test",
                status: .running,
                category: .shell,
                summary: "Executing Swift Testing suite",
                duration: 4.2,
                onCancel: {}
            )
            AIToolCall(
                name: "fetch_release_notes",
                status: .failed,
                category: .web,
                summary: "HTTP 503 upstream timeout",
                duration: 1.8,
                error: "The upstream documentation host timed out after 1.8s.",
                initiallyExpanded: true,
                onRetry: {}
            )
            AIToolCallGroup(
                items: [
                    AIToolCallItem(id: "1", name: "read_manifest", status: .completed, category: .file, duration: 0.12),
                    AIToolCallItem(id: "2", name: "query_mcp", status: .running, category: .mcp, duration: 0.85)
                ],
                initiallyExpanded: true
            )
        }
        .padding(24)
    }
    .frame(width: 560, height: 760)
}
#endif
