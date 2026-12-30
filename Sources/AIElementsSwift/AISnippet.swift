import Foundation
import SwiftUI

/// How long text inside an `AISnippet` is shortened when a maximum character
/// budget is applied or when the layout constrains horizontal space.
public enum AISnippetTruncationStyle: String, Equatable, Hashable, Sendable, CaseIterable {
    case none
    case tail
    case middle
    case head

    /// Equivalent SwiftUI `Text.TruncationMode` for single-line text rendering.
    public var textTruncationMode: Text.TruncationMode {
        switch self {
        case .none, .tail: .tail
        case .middle: .middle
        case .head: .head
        }
    }
}

/// Container silhouette for `AISnippet`.
public enum AISnippetStyle: String, Equatable, Hashable, Sendable, CaseIterable {
    /// Compact capsule pill suited to inline commands, flags, and short tokens.
    case pill
    /// Rounded-rectangle card suited to longer commands or wider rows.
    case card
}

/// Pure, unit-testable formatting, truncation, redaction, and copy-payload
/// helpers for `AISnippet`.
public enum AISnippetFormatting {
    /// Default shell prompt prefix shown before command snippets.
    public static let defaultPrefix = "$ "

    /// Collapses embedded line breaks into single spaces and trims outer
    /// whitespace so snippet pills always stay on one clean line.
    public static func sanitizedText(_ text: String) -> String {
        let unified = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = unified
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.joined(separator: " ")
    }

    /// Character-safe truncation that preserves Swift extended grapheme clusters.
    public static func truncated(
        _ text: String,
        maxLength: Int?,
        style: AISnippetTruncationStyle = .tail,
        ellipsis: String = "…"
    ) -> String {
        guard style != .none, let maxLength else { return text }
        guard maxLength > 0 else { return "" }
        guard text.count > maxLength else { return text }
        guard maxLength > ellipsis.count else {
            return String(text.prefix(maxLength))
        }

        let budget = maxLength - ellipsis.count
        switch style {
        case .none:
            return text
        case .tail:
            return String(text.prefix(budget)) + ellipsis
        case .head:
            return ellipsis + String(text.suffix(budget))
        case .middle:
            let leading = (budget + 1) / 2
            let trailing = budget - leading
            return String(text.prefix(leading)) + ellipsis + String(text.suffix(trailing))
        }
    }

    /// Masks the interior of a secret token or API key while keeping optional
    /// leading and trailing characters visible for recognition.
    public static func redactedToken(
        _ token: String,
        visiblePrefix: Int = 4,
        visibleSuffix: Int = 4,
        mask: String = "••••"
    ) -> String {
        let cleaned = sanitizedText(token)
        guard !cleaned.isEmpty else { return "" }
        let lead = max(0, visiblePrefix)
        let trail = max(0, visibleSuffix)
        guard cleaned.count > lead + trail else {
            return String(repeating: "•", count: max(4, min(cleaned.count, 8)))
        }
        return String(cleaned.prefix(lead)) + mask + String(cleaned.suffix(trail))
    }

    /// Resolves the exact string written to the pasteboard when the user taps Copy.
    ///
    /// By default the prompt prefix (e.g. `"$ "`) is omitted so commands paste
    /// directly into a terminal without editing.
    public static func copyPayload(
        text: String,
        prefix: String? = nil,
        includePrefixWhenCopying: Bool = false
    ) -> String {
        let cleaned = sanitizedText(text)
        guard !cleaned.isEmpty else { return "" }
        if includePrefixWhenCopying, let prefix, !prefix.isEmpty {
            return prefix + cleaned
        }
        return cleaned
    }

    /// Formats the visible snippet string, applying sanitization, optional
    /// redaction, optional truncation, and optional prefix.
    public static func displayText(
        text: String,
        prefix: String? = nil,
        maxLength: Int? = nil,
        truncation: AISnippetTruncationStyle = .none,
        isRedacted: Bool = false
    ) -> String {
        let cleaned = sanitizedText(text)
        let body: String
        if isRedacted {
            body = redactedToken(cleaned)
        } else {
            body = truncated(cleaned, maxLength: maxLength, style: truncation)
        }
        guard !body.isEmpty else { return "" }
        if let prefix, !prefix.isEmpty {
            return prefix + body
        }
        return body
    }

    /// Plain-language VoiceOver label for the snippet container.
    ///
    /// Never exposes raw secret text when `isRedacted` is `true`.
    public static func accessibilityLabel(
        text: String,
        prefix: String? = nil,
        label: String? = nil,
        isRedacted: Bool = false
    ) -> String {
        if let custom = label?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        let cleaned = sanitizedText(text)
        guard !cleaned.isEmpty else { return "Empty snippet" }
        if isRedacted {
            return "Redacted snippet"
        }
        if prefix?.trimmingCharacters(in: .whitespacesAndNewlines) == "$" {
            return "Command: \(cleaned)"
        }
        return "Snippet: \(cleaned)"
    }
}

/// A compact Liquid Glass copyable command or token snippet pill.
///
/// Renders an optional leading prompt prefix (`"$ "` by default), monospaced
/// text with optional truncation or token redaction, and an accessible copy
/// button with a confirmation flash and haptic feedback.
public struct AISnippet: View {
    private let text: String
    private let prefix: String?
    private let label: String?
    private let style: AISnippetStyle
    private let maxDisplayLength: Int?
    private let truncation: AISnippetTruncationStyle
    private let isRedacted: Bool
    private let includePrefixWhenCopying: Bool
    private let onCopy: ((String) -> Void)?

    @State private var isCopied = false
    @State private var copyTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 13
    @ScaledMetric(relativeTo: .footnote) private var leadingPadding: CGFloat = 12
    @ScaledMetric(relativeTo: .footnote) private var trailingPadding: CGFloat = 4

    public init(
        _ text: String,
        prefix: String? = AISnippetFormatting.defaultPrefix,
        label: String? = nil,
        style: AISnippetStyle = .pill,
        maxDisplayLength: Int? = nil,
        truncation: AISnippetTruncationStyle = .middle,
        isRedacted: Bool = false,
        includePrefixWhenCopying: Bool = false,
        onCopy: ((String) -> Void)? = nil
    ) {
        self.text = text
        self.prefix = prefix
        self.label = label
        self.style = style
        self.maxDisplayLength = maxDisplayLength
        self.truncation = truncation
        self.isRedacted = isRedacted
        self.includePrefixWhenCopying = includePrefixWhenCopying
        self.onCopy = onCopy
    }

    public var body: some View {
        HStack(spacing: 8) {
            snippetContent
            if isCopied {
                Text("Copied")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(theme.accent)
                    .transition(.opacity)
                    .accessibilityHidden(true)
            }
            copyButton
        }
        .padding(.leading, leadingPadding)
        .padding(.trailing, trailingPadding)
        .frame(minHeight: theme.minimumInteractiveSize)
        .liquidGlassSurface(style: .regular, cornerRadius: cornerRadius)
        .overlay {
            if style == .pill {
                Capsule().stroke(theme.border, lineWidth: 1)
            } else {
                RoundedRectangle(cornerRadius: 10).stroke(theme.border, lineWidth: 1)
            }
        }
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
            value: isCopied
        )
        .onDisappear {
            resetTask?.cancel()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            AISnippetFormatting.accessibilityLabel(
                text: text,
                prefix: prefix,
                label: label,
                isRedacted: isRedacted
            )
        )
    }

    // MARK: - Content

    private var cornerRadius: CGFloat {
        style == .pill ? 999 : 10
    }

    private var cleanedText: String {
        AISnippetFormatting.sanitizedText(text)
    }

    private var displayedBody: String {
        guard !cleanedText.isEmpty else { return "Empty" }
        if isRedacted {
            return AISnippetFormatting.redactedToken(cleanedText)
        }
        return AISnippetFormatting.truncated(
            cleanedText,
            maxLength: maxDisplayLength,
            style: truncation
        )
    }

    private var payload: String {
        AISnippetFormatting.copyPayload(
            text: text,
            prefix: prefix,
            includePrefixWhenCopying: includePrefixWhenCopying
        )
    }

    @ViewBuilder
    private var snippetContent: some View {
        if truncation == .none && maxDisplayLength == nil && !isRedacted {
            ScrollView(.horizontal, showsIndicators: false) {
                inlineRow
                    .fixedSize(horizontal: true, vertical: false)
            }
        } else {
            inlineRow
        }
    }

    private var inlineRow: some View {
        HStack(spacing: 0) {
            if let prefix, !prefix.isEmpty {
                Text(prefix)
                    .font(.footnote.monospaced().weight(.semibold))
                    .foregroundStyle(theme.muted)
                    .accessibilityHidden(true)
            }
            Text(displayedBody)
                .font(.footnote.monospaced())
                .foregroundStyle(cleanedText.isEmpty ? theme.muted : Color.primary)
                .lineLimit(1)
                .truncationMode(truncation.textTruncationMode)
                .accessibilityLabel(
                    isRedacted ? "Redacted value" : (cleanedText.isEmpty ? "Empty" : cleanedText)
                )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Copy Control

    private var copyButton: some View {
        Button(action: copy) {
            AIIcon(isCopied ? .check : .copy, size: iconSize)
                .foregroundStyle(isCopied ? theme.accent : theme.muted)
                .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(payload.isEmpty)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .accessibilityLabel(isCopied ? "Copied snippet" : "Copy snippet")
        .accessibilityValue(isCopied ? "Copied" : "Not copied")
        .accessibilityHint("Copies the snippet to the clipboard")
        .accessibilityAddTraits(.isButton)
    }

    private func copy() {
        let value = payload
        guard !value.isEmpty else { return }
        AIPasteboard.copy(value)
        copyTrigger += 1
        isCopied = true
        onCopy?(value)
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            isCopied = false
        }
    }
}

#if DEBUG
#Preview("Snippets") {
    VStack(alignment: .leading, spacing: 14) {
        AISnippet("swift package resolve")
        AISnippet("npm install @ai-sdk/openai", prefix: "$ ", style: .card)
        AISnippet(
            "sk-live-9876543210abcdef9876",
            prefix: nil,
            label: "OpenAI API key",
            isRedacted: true
        )
        AISnippet(
            "https://api.example.com/v1/responses/resp_01JABC9XYZ",
            prefix: nil,
            maxDisplayLength: 32,
            truncation: .middle
        )
        AISnippet("git status --short", prefix: "> ")
    }
    .padding(24)
    .frame(width: 420)
}
#endif
