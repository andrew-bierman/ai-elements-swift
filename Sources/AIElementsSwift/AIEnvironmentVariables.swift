import Foundation
import SwiftUI

/// A single environment variable entry rendered inside `AIEnvironmentVariables`.
public struct AIEnvironmentVariable: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let key: String
    public let value: String
    /// Whether this variable holds sensitive material and should be masked by default.
    public let isSecret: Bool
    /// Optional environment scope or source badge (for example `"production"`, `"local"`, or `"CI"`).
    public let scope: String?
    /// Optional short human-readable explanation of the variable.
    public let description: String?

    public init(
        id: String? = nil,
        key: String,
        value: String,
        isSecret: Bool? = nil,
        scope: String? = nil,
        description: String? = nil
    ) {
        self.id = id ?? key
        self.key = key
        self.value = value
        self.isSecret = isSecret ?? AIEnvironmentFormatter.isLikelySecretKey(key)
        self.scope = scope
        self.description = description
    }

    /// Masked representation of `value`.
    public var maskedValue: String {
        AIEnvironmentFormatter.mask(value)
    }

    /// Value shown on screen given whether this row is currently revealed.
    public func displayValue(revealed: Bool, visibleSuffixCount: Int = 0) -> String {
        guard isSecret && !revealed else { return value }
        return AIEnvironmentFormatter.mask(value, visibleSuffixCount: visibleSuffixCount)
    }
}

/// Export mode used when copying or serializing a `.env` block.
public enum AIEnvironmentExportMode: String, Equatable, Hashable, Sendable, CaseIterable {
    /// Replaces secret variable values with a redaction placeholder.
    case redacted
    /// Includes raw unmasked secret values.
    case raw

    public var label: String {
        switch self {
        case .redacted: "Redacted .env"
        case .raw: "Raw .env"
        }
    }

    public var accessibilityLabel: String {
        switch self {
        case .redacted: "Copy redacted .env block"
        case .raw: "Copy raw .env block including secrets"
        }
    }
}

/// Visibility filter chips for `AIEnvironmentVariables`.
public enum AIEnvironmentFilter: String, Equatable, Hashable, Sendable, CaseIterable, Identifiable {
    case all
    case secrets
    case plain

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .all: "All"
        case .secrets: "Secrets"
        case .plain: "Plain"
        }
    }

    public func matches(_ variable: AIEnvironmentVariable) -> Bool {
        switch self {
        case .all: true
        case .secrets: variable.isSecret
        case .plain: !variable.isSecret
        }
    }
}

/// Aggregate counts for a collection of environment variables.
public struct AIEnvironmentSummary: Equatable, Sendable {
    public let totalCount: Int
    public let secretCount: Int
    public let plainCount: Int
    public let emptyCount: Int

    public init(totalCount: Int, secretCount: Int, plainCount: Int, emptyCount: Int) {
        self.totalCount = totalCount
        self.secretCount = secretCount
        self.plainCount = plainCount
        self.emptyCount = emptyCount
    }

    public var headline: String {
        switch totalCount {
        case 0: "No variables"
        case 1: "1 variable"
        default: "\(totalCount) variables"
        }
    }

    public var secretBadgeLabel: String? {
        switch secretCount {
        case 0: nil
        case 1: "1 secret"
        default: "\(secretCount) secrets"
        }
    }
}

/// Pure, testable `.env` parsing, secret detection, masking, quoting, and filtering helpers.
public enum AIEnvironmentFormatter {
    /// Default placeholder substituted for secret values during redacted `.env` export.
    public static let defaultRedactionPlaceholder = "REDACTED"

    /// Canonical word tokens that mark an environment variable key as secret-bearing.
    public static let secretKeyKeywords: [String] = [
        "TOKEN",
        "SECRET",
        "KEY",
        "PASSWORD",
        "AUTH",
        "CREDENTIAL"
    ]

    private static let exactSecretTokens: Set<String> = [
        "TOKEN", "TOKENS",
        "SECRET", "SECRETS",
        "KEY", "KEYS",
        "PASSWORD", "PASSWORDS", "PASSWD",
        "AUTH", "OAUTH", "AUTHORIZATION",
        "CREDENTIAL", "CREDENTIALS",
        "APIKEY", "ACCESSKEY", "SECRETKEY", "PRIVATEKEY", "PASSKEY", "SIGNINGKEY",
        "AUTHTOKEN", "BEARER", "JWT"
    ]

    private static let compoundSecretSubstrings: [String] = [
        "TOKEN",
        "SECRET",
        "PASSWORD",
        "PASSWD",
        "CREDENTIAL",
        "APIKEY",
        "PRIVATEKEY",
        "ACCESSKEY",
        "SIGNINGKEY"
    ]

    /// Detects whether an environment variable key likely stores a secret
    /// (such as `TOKEN`, `SECRET`, `KEY`, `PASSWORD`, `AUTH`, or `CREDENTIAL`).
    ///
    /// Splits on underscores, hyphens, dots, whitespace, and camelCase boundaries
    /// to catch both `OPENAI_API_KEY` and `clientSecret` while avoiding common false
    /// positives such as `KEYBOARD_LAYOUT` or `AUTHOR_NAME`.
    public static func isLikelySecretKey(_ key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        let tokens = splitKeyTokens(trimmed)
        for token in tokens {
            if exactSecretTokens.contains(token) {
                return true
            }
            if compoundSecretSubstrings.contains(where: { token.contains($0) }) {
                return true
            }
        }
        return false
    }

    /// Masks a sensitive value using fixed-length bullets by default so secret length is not leaked.
    ///
    /// When `visibleSuffixCount > 0`, reveals the trailing characters only if the secret
    /// is long enough to keep at least 5 leading characters hidden (`value.count > visibleSuffixCount + 4`).
    public static func mask(_ value: String, visibleSuffixCount: Int = 0) -> String {
        guard !value.isEmpty else { return "" }
        let suffixCount = max(0, visibleSuffixCount)
        guard suffixCount > 0, value.count > suffixCount + 4 else {
            return "••••••••"
        }
        return "••••" + String(value.suffix(suffixCount))
    }

    /// Quotes and escapes a value for safe `.env` serialization when needed.
    ///
    /// Plain alphanumeric/URL values without whitespace, quotes, backslashes, comments (`#`),
    /// `$`, or newlines remain unquoted; all other non-empty values are double-quoted with
    /// standard `\n`, `\r`, `\t`, `\"`, and `\\` escapes for lossless round-tripping.
    public static func quoteValue(_ value: String) -> String {
        guard !value.isEmpty else { return "" }
        let needsQuoting = value.contains { char in
            char.isWhitespace
                || char == "\""
                || char == "'"
                || char == "\\"
                || char == "#"
                || char == "$"
                || char == "\n"
                || char == "\r"
                || char == "\t"
        }
        guard needsQuoting else { return value }

        var escaped = "\""
        escaped.reserveCapacity(value.count + 4)
        for scalar in value.unicodeScalars {
            switch scalar {
            case "\\": escaped.append("\\\\")
            case "\"": escaped.append("\\\"")
            case "\n": escaped.append("\\n")
            case "\r": escaped.append("\\r")
            case "\t": escaped.append("\\t")
            default: escaped.unicodeScalars.append(scalar)
            }
        }
        escaped.append("\"")
        return escaped
    }

    /// Formats a single `KEY=VALUE` `.env` line, honoring redaction rules.
    public static func formatLine(
        _ variable: AIEnvironmentVariable,
        mode: AIEnvironmentExportMode = .redacted,
        redactionPlaceholder: String = defaultRedactionPlaceholder,
        includeExportPrefix: Bool = false
    ) -> String? {
        let cleanKey = variable.key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else { return nil }
        let effectiveValue = (mode == .redacted && variable.isSecret)
            ? redactionPlaceholder
            : variable.value
        let prefix = includeExportPrefix ? "export " : ""
        return "\(prefix)\(cleanKey)=\(quoteValue(effectiveValue))"
    }

    /// Formats a list of environment variables as a `.env` block.
    /// Defaults to `.redacted` so secrets are never leaked accidentally.
    public static func formatDotEnv(
        _ variables: [AIEnvironmentVariable],
        mode: AIEnvironmentExportMode = .redacted,
        redactionPlaceholder: String = defaultRedactionPlaceholder,
        includeExportPrefix: Bool = false
    ) -> String {
        variables
            .compactMap {
                formatLine(
                    $0,
                    mode: mode,
                    redactionPlaceholder: redactionPlaceholder,
                    includeExportPrefix: includeExportPrefix
                )
            }
            .joined(separator: "\n")
    }

    /// Parses `.env` formatted text into `AIEnvironmentVariable` entries.
    ///
    /// Supports `#` full-line and inline comments, optional `export` prefixes,
    /// single-quoted literal values, double-quoted escaped/multiline values, and
    /// unquoted values. Duplicate keys update earlier entries in place so the last
    /// definition wins while preserving key order.
    public static func parseDotEnv(_ content: String) -> [AIEnvironmentVariable] {
        let normalized = content
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        let chars = Array(normalized)
        let count = chars.count
        var index = 0

        var results: [AIEnvironmentVariable] = []
        var keyIndices: [String: Int] = [:]

        func skipHorizontalWhitespace() {
            while index < count && (chars[index] == " " || chars[index] == "\t") {
                index += 1
            }
        }

        func skipToNextLine() {
            while index < count && chars[index] != "\n" {
                index += 1
            }
            if index < count && chars[index] == "\n" {
                index += 1
            }
        }

        while index < count {
            skipHorizontalWhitespace()
            if index >= count { break }

            if chars[index] == "\n" {
                index += 1
                continue
            }
            if chars[index] == "#" {
                skipToNextLine()
                continue
            }

            // Optional `export ` / `export\t` prefix.
            if matchesExportPrefix(in: chars, at: index) {
                index += 6
                skipHorizontalWhitespace()
            }

            // Read key up to `=` or end of line.
            let keyStart = index
            while index < count && chars[index] != "=" && chars[index] != "\n" {
                index += 1
            }
            guard index < count && chars[index] == "=" else {
                skipToNextLine()
                continue
            }

            let rawKey = String(chars[keyStart..<index])
                .trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
            index += 1 // consume `=`

            guard !rawKey.isEmpty else {
                skipToNextLine()
                continue
            }

            skipHorizontalWhitespace()

            let parsedValue: String
            if index >= count || chars[index] == "\n" {
                parsedValue = ""
                if index < count && chars[index] == "\n" { index += 1 }
            } else if chars[index] == "\"" {
                index += 1 // consume opening quote
                var value = ""
                while index < count {
                    let ch = chars[index]
                    if ch == "\\" && index + 1 < count {
                        let next = chars[index + 1]
                        switch next {
                        case "n": value.append("\n")
                        case "r": value.append("\r")
                        case "t": value.append("\t")
                        case "\"": value.append("\"")
                        case "\\": value.append("\\")
                        case "$": value.append("$")
                        default:
                            value.append("\\")
                            value.append(next)
                        }
                        index += 2
                    } else if ch == "\"" {
                        index += 1 // consume closing quote
                        break
                    } else {
                        value.append(ch)
                        index += 1
                    }
                }
                parsedValue = value
                skipToNextLine()
            } else if chars[index] == "'" {
                index += 1 // consume opening single quote
                var value = ""
                while index < count {
                    let ch = chars[index]
                    if ch == "'" {
                        index += 1 // consume closing single quote
                        break
                    }
                    value.append(ch)
                    index += 1
                }
                parsedValue = value
                skipToNextLine()
            } else {
                let valueStart = index
                while index < count && chars[index] != "\n" {
                    index += 1
                }
                let rawValue = String(chars[valueStart..<index])
                if index < count && chars[index] == "\n" { index += 1 }
                parsedValue = stripUnquotedInlineComment(rawValue)
            }

            let entry = AIEnvironmentVariable(key: rawKey, value: parsedValue)
            if let existingIndex = keyIndices[rawKey] {
                results[existingIndex] = entry
            } else {
                keyIndices[rawKey] = results.count
                results.append(entry)
            }
        }

        return results
    }

    /// Filters environment variables by visibility category and multi-term search query.
    ///
    /// By default, secret values are excluded from search matching (`searchSecretValues = false`)
    /// so masked secrets cannot be probed through the filter bar.
    public static func filter(
        _ variables: [AIEnvironmentVariable],
        query: String = "",
        filter: AIEnvironmentFilter = .all,
        searchSecretValues: Bool = false
    ) -> [AIEnvironmentVariable] {
        let terms = query
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        return variables.filter { variable in
            guard filter.matches(variable) else { return false }
            guard !terms.isEmpty else { return true }

            var searchableParts: [String] = [
                variable.key,
                variable.scope ?? "",
                variable.description ?? ""
            ]
            if !variable.isSecret || searchSecretValues {
                searchableParts.append(variable.value)
            }
            let haystack = searchableParts.joined(separator: " ").lowercased()
            return terms.allSatisfy { haystack.contains($0) }
        }
    }

    /// Computes total, secret, plain, and empty counts for a list of variables.
    public static func summarize(_ variables: [AIEnvironmentVariable]) -> AIEnvironmentSummary {
        var secretCount = 0
        var emptyCount = 0
        for variable in variables {
            if variable.isSecret { secretCount += 1 }
            if variable.value.isEmpty { emptyCount += 1 }
        }
        return AIEnvironmentSummary(
            totalCount: variables.count,
            secretCount: secretCount,
            plainCount: variables.count - secretCount,
            emptyCount: emptyCount
        )
    }

    /// Builds a concise VoiceOver summary for an `AIEnvironmentVariables` card.
    public static func accessibilitySummary(
        title: String,
        summary: AIEnvironmentSummary,
        revealedSecretCount: Int
    ) -> String {
        var parts = ["\(title): \(summary.headline)"]
        if summary.secretCount > 0 {
            let clampedRevealed = min(max(revealedSecretCount, 0), summary.secretCount)
            parts.append("\(summary.secretCount) \(summary.secretCount == 1 ? "secret" : "secrets")")
            parts.append("\(clampedRevealed) revealed")
        }
        return parts.joined(separator: ", ")
    }

    // MARK: - Private Parsing Helpers

    private static func splitKeyTokens(_ key: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        let chars = Array(key)

        func flush() {
            if !current.isEmpty {
                tokens.append(current.uppercased())
                current = ""
            }
        }

        for i in chars.indices {
            let ch = chars[i]
            if !ch.isLetter && !ch.isNumber {
                flush()
                continue
            }
            if !current.isEmpty && ch.isUppercase {
                let prev = chars[i - 1]
                let nextIsLower = (i + 1 < chars.count) && chars[i + 1].isLowercase
                if prev.isLowercase || prev.isNumber || (prev.isUppercase && nextIsLower) {
                    flush()
                }
            }
            current.append(ch)
        }
        flush()
        return tokens
    }

    private static func matchesExportPrefix(in chars: [Character], at index: Int) -> Bool {
        let keyword: [Character] = ["e", "x", "p", "o", "r", "t"]
        guard index + keyword.count < chars.count else { return false }
        for offset in keyword.indices where chars[index + offset] != keyword[offset] {
            return false
        }
        let trailing = chars[index + keyword.count]
        return trailing == " " || trailing == "\t"
    }

    private static func stripUnquotedInlineComment(_ raw: String) -> String {
        let chars = Array(raw)
        var endIndex = chars.count
        for i in chars.indices where chars[i] == "#" {
            if i == 0 || chars[i - 1] == " " || chars[i - 1] == "\t" {
                endIndex = i
                break
            }
        }
        return String(chars[0..<endIndex])
            .trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
    }
}

/// Secret-safe key/value configuration card with automatic secret detection,
/// masked-by-default display, per-row and global reveal toggles, search/filter,
/// and single-value or redacted/raw `.env` clipboard export.
public struct AIEnvironmentVariables: View {
    private let variables: [AIEnvironmentVariable]
    private let title: String
    private let showsSearch: Bool
    private let showsFilterBar: Bool
    private let showsExportActions: Bool
    private let allowsRevealAll: Bool
    private let visibleSecretSuffixCount: Int
    private let onCopy: ((String) -> Void)?
    private let summary: AIEnvironmentSummary
    private let secretIDs: Set<String>

    // One-time seed from `initiallyRevealedIDs`; user toggles mutate this state.
    @State private var revealedIDs: Set<String>
    @State private var searchQuery = ""
    @State private var selectedFilter: AIEnvironmentFilter = .all
    @State private var copiedTarget: String?
    @State private var copyToken = 0
    @State private var revealTrigger = 0
    @State private var filterTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 14
    @ScaledMetric(relativeTo: .caption) private var badgeIconSize: CGFloat = 11

    public init(
        _ variables: [AIEnvironmentVariable],
        title: String = "Environment Variables",
        showsSearch: Bool = true,
        showsFilterBar: Bool = true,
        showsExportActions: Bool = true,
        allowsRevealAll: Bool = true,
        visibleSecretSuffixCount: Int = 0,
        initiallyRevealedIDs: Set<String> = [],
        onCopy: ((String) -> Void)? = nil
    ) {
        self.variables = variables
        self.title = title
        self.showsSearch = showsSearch
        self.showsFilterBar = showsFilterBar
        self.showsExportActions = showsExportActions
        self.allowsRevealAll = allowsRevealAll
        self.visibleSecretSuffixCount = max(0, visibleSecretSuffixCount)
        self.onCopy = onCopy
        self.summary = AIEnvironmentFormatter.summarize(variables)
        self.secretIDs = Set(variables.filter { $0.isSecret }.map { $0.id })
        _revealedIDs = State(initialValue: initiallyRevealedIDs)
    }

    /// Convenience initializer parsing raw `.env` text via `AIEnvironmentFormatter.parseDotEnv(_:)`.
    public init(
        dotEnv: String,
        title: String = "Environment Variables",
        showsSearch: Bool = true,
        showsFilterBar: Bool = true,
        showsExportActions: Bool = true,
        allowsRevealAll: Bool = true,
        visibleSecretSuffixCount: Int = 0,
        onCopy: ((String) -> Void)? = nil
    ) {
        self.init(
            AIEnvironmentFormatter.parseDotEnv(dotEnv),
            title: title,
            showsSearch: showsSearch,
            showsFilterBar: showsFilterBar,
            showsExportActions: showsExportActions,
            allowsRevealAll: allowsRevealAll,
            visibleSecretSuffixCount: visibleSecretSuffixCount,
            onCopy: onCopy
        )
    }

    private var areAllSecretsRevealed: Bool {
        !secretIDs.isEmpty && secretIDs.isSubset(of: revealedIDs)
    }

    private var revealedSecretCount: Int {
        secretIDs.intersection(revealedIDs).count
    }

    private var filteredVariables: [AIEnvironmentVariable] {
        AIEnvironmentFormatter.filter(
            variables,
            query: searchQuery,
            filter: selectedFilter
        )
    }

    private var isFiltering: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || selectedFilter != .all
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if !variables.isEmpty && showsSearch {
                Divider().overlay(theme.border)
                searchBar
            }
            if !variables.isEmpty && showsFilterBar && summary.secretCount > 0 && summary.plainCount > 0 {
                if !showsSearch {
                    Divider().overlay(theme.border)
                }
                filterBar
            }
            Divider().overlay(theme.border)
            variableList
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                .stroke(theme.border, lineWidth: 1)
        )
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil,
            value: revealedIDs
        )
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil,
            value: selectedFilter
        )
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil,
            value: copiedTarget
        )
        .sensoryFeedback(.selection, trigger: revealTrigger)
        .sensoryFeedback(.selection, trigger: filterTrigger)
        .sensoryFeedback(.success, trigger: copyToken)
        .task(id: copyToken) {
            guard copiedTarget != nil else { return }
            let current = copyToken
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, copyToken == current else { return }
            copiedTarget = nil
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: summary.secretCount > 0 ? "lock.shield" : "slider.horizontal.3")
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(summary.secretCount > 0 ? Color.orange : theme.muted)
                .frame(width: 28, height: 28)
                .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(verbatim: title)
                        .font(.footnote.weight(.semibold))
                        .lineLimit(1)

                    Text("\(summary.totalCount)")
                        .font(.caption2.monospacedDigit().weight(.medium))
                        .foregroundStyle(theme.muted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(theme.surface, in: Capsule())

                    if let secretLabel = summary.secretBadgeLabel {
                        HStack(spacing: 3) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: max(9, badgeIconSize - 2), weight: .semibold))
                                .accessibilityHidden(true)
                            Text(secretLabel)
                                .font(.caption2.weight(.medium))
                        }
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.12), in: Capsule())
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                AIEnvironmentFormatter.accessibilitySummary(
                    title: title,
                    summary: summary,
                    revealedSecretCount: revealedSecretCount
                )
            )

            if allowsRevealAll && summary.secretCount > 0 {
                Button {
                    toggleRevealAll()
                } label: {
                    Image(systemName: areAllSecretsRevealed ? "eye.slash" : "eye")
                        .font(.system(size: iconSize, weight: .medium))
                        .foregroundStyle(areAllSecretsRevealed ? theme.accent : theme.muted)
                        .frame(
                            minWidth: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize),
                            minHeight: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .aiTooltip(areAllSecretsRevealed ? "Hide all secrets" : "Reveal all secrets")
                .accessibilityLabel(areAllSecretsRevealed ? "Hide all secrets" : "Reveal all secrets")
                .accessibilityValue(areAllSecretsRevealed ? "Revealed" : "Masked")
                .accessibilityHint("Toggles visibility for all secret environment variables")
            }

            if showsExportActions && !variables.isEmpty {
                exportControl
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var exportControl: some View {
        let isExportCopied = copiedTarget == "export-redacted" || copiedTarget == "export-raw"
        let exportSource = filteredVariables.isEmpty ? variables : filteredVariables

        if summary.secretCount > 0 {
            Menu {
                Button {
                    copyValue(
                        AIEnvironmentFormatter.formatDotEnv(exportSource, mode: .redacted),
                        target: "export-redacted"
                    )
                } label: {
                    Label("Copy Redacted .env", systemImage: "lock.shield")
                }

                Button {
                    copyValue(
                        AIEnvironmentFormatter.formatDotEnv(exportSource, mode: .raw),
                        target: "export-raw"
                    )
                } label: {
                    Label("Copy Raw .env", systemImage: "doc.on.doc")
                }
            } label: {
                exportChipLabel(isCopied: isExportCopied)
            }
            .buttonStyle(.plain)
            .aiTooltip("Copy .env block")
            .accessibilityLabel("Export .env options")
            .accessibilityHint("Choose redacted or raw .env clipboard export")
        } else {
            Button {
                copyValue(
                    AIEnvironmentFormatter.formatDotEnv(exportSource, mode: .raw),
                    target: "export-raw"
                )
            } label: {
                exportChipLabel(isCopied: isExportCopied)
            }
            .buttonStyle(.plain)
            .aiTooltip("Copy .env block")
            .accessibilityLabel(isExportCopied ? "Copied .env block" : "Copy .env block")
        }
    }

    private func exportChipLabel(isCopied: Bool) -> some View {
        HStack(spacing: 4) {
            AIIcon(isCopied ? .check : .copy, size: badgeIconSize)
            Text(isCopied ? "Copied" : ".env")
                .font(.caption2.weight(.semibold).monospaced())
        }
        .foregroundStyle(isCopied ? Color.green : theme.muted)
        .padding(.horizontal, 10)
        .frame(minHeight: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize))
        .contentShape(Rectangle())
    }

    // MARK: - Search & Filter

    private var searchBar: some View {
        HStack(spacing: 8) {
            AIIcon(.search, size: iconSize)
                .foregroundStyle(theme.muted)

            TextField("Filter variables…", text: $searchQuery)
                .font(.footnote)
                .aiPlainTextFieldStyle()
                .autocorrectionDisabled()
                .accessibilityLabel("Filter environment variables")

            if !searchQuery.isEmpty {
                Button {
                    searchQuery = ""
                    filterTrigger += 1
                } label: {
                    AIIcon(.circleX, size: iconSize)
                        .foregroundStyle(theme.muted)
                        .frame(
                            minWidth: AIHIG.hitTargetSize(for: 24, minimum: theme.minimumInteractiveSize),
                            minHeight: AIHIG.hitTargetSize(for: 24, minimum: theme.minimumInteractiveSize)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            AILiquidGlassContainer(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(AIEnvironmentFilter.allCases) { filter in
                        filterChip(filter)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
    }

    private func filterChip(_ filter: AIEnvironmentFilter) -> some View {
        let isSelected = selectedFilter == filter
        let count: Int = switch filter {
        case .all: summary.totalCount
        case .secrets: summary.secretCount
        case .plain: summary.plainCount
        }

        return Button {
            selectedFilter = filter
            filterTrigger += 1
        } label: {
            HStack(spacing: 4) {
                Text(filter.label)
                Text("\(count)")
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? theme.accent : theme.muted)
            }
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10)
            .frame(minHeight: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize))
            .background(
                isSelected ? theme.accent.opacity(0.14) : theme.surface,
                in: Capsule()
            )
            .overlay(
                Capsule().stroke(
                    isSelected ? theme.accent.opacity(0.45) : theme.border,
                    lineWidth: 0.75
                )
            )
            .foregroundStyle(isSelected ? theme.accent : .primary)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(filter.label) variables, \(count)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    // MARK: - Variable Rows

    @ViewBuilder
    private var variableList: some View {
        let items = filteredVariables
        if items.isEmpty {
            VStack(spacing: 6) {
                AIIcon(.search, size: 18)
                    .foregroundStyle(theme.muted)
                Text(isFiltering ? "No matching variables" : "No environment variables")
                    .font(.footnote)
                    .foregroundStyle(theme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        } else {
            let firstID = items.first?.id
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(items) { variable in
                    VStack(alignment: .leading, spacing: 0) {
                        if variable.id != firstID {
                            Divider().overlay(theme.border)
                        }
                        variableRow(variable)
                    }
                }
            }
        }
    }

    private func variableRow(_ variable: AIEnvironmentVariable) -> some View {
        let isRevealed = !variable.isSecret || revealedIDs.contains(variable.id)
        let isCopied = copiedTarget == "row-\(variable.id)"
        let display = variable.displayValue(
            revealed: isRevealed,
            visibleSuffixCount: visibleSecretSuffixCount
        )

        return HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    if variable.isSecret {
                        Image(systemName: isRevealed ? "lock.open.fill" : "lock.fill")
                            .font(.system(size: max(10, badgeIconSize - 1), weight: .semibold))
                            .foregroundStyle(isRevealed ? theme.accent : Color.orange)
                            .accessibilityHidden(true)
                    }

                    Text(verbatim: variable.key)
                        .font(.footnote.weight(.semibold).monospaced())
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    if let scope = variable.scope, !scope.isEmpty {
                        Text(verbatim: scope)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(theme.muted)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(theme.surface, in: Capsule())
                            .overlay(Capsule().stroke(theme.border, lineWidth: 0.5))
                    }
                }

                valueView(variable: variable, display: display, isRevealed: isRevealed)

                if let description = variable.description, !description.isEmpty {
                    Text(verbatim: description)
                        .font(.caption2)
                        .foregroundStyle(theme.muted)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(rowAccessibilityLabel(variable, isRevealed: isRevealed))

            HStack(spacing: 2) {
                if variable.isSecret {
                    Button {
                        toggleReveal(variable.id)
                    } label: {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .font(.system(size: iconSize, weight: .medium))
                            .foregroundStyle(isRevealed ? theme.accent : theme.muted)
                            .frame(
                                minWidth: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize),
                                minHeight: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .aiTooltip(isRevealed ? "Hide value" : "Reveal value")
                    .accessibilityLabel(isRevealed ? "Hide \(variable.key)" : "Reveal \(variable.key)")
                    .accessibilityValue(isRevealed ? "Revealed" : "Masked")
                }

                Button {
                    copyValue(variable.value, target: "row-\(variable.id)")
                } label: {
                    AIIcon(isCopied ? .check : .copy, size: iconSize - 1)
                        .foregroundStyle(isCopied ? Color.green : theme.muted)
                        .frame(
                            minWidth: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize),
                            minHeight: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .aiTooltip(isCopied ? "Copied" : "Copy value")
                .accessibilityLabel(isCopied ? "Copied \(variable.key)" : "Copy value for \(variable.key)")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func valueView(variable: AIEnvironmentVariable, display: String, isRevealed: Bool) -> some View {
        if variable.value.isEmpty {
            Text("(empty)")
                .font(.caption.italic())
                .foregroundStyle(theme.muted)
        } else if isRevealed {
            Text(verbatim: display)
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)
                .aiTextSelectionEnabled()
                .lineLimit(2)
                .truncationMode(.tail)
        } else {
            Text(verbatim: display)
                .font(.footnote.monospaced())
                .foregroundStyle(theme.muted)
                .lineLimit(1)
        }
    }

    // MARK: - Actions & Accessibility

    private func toggleReveal(_ id: String) {
        revealTrigger += 1
        if revealedIDs.contains(id) {
            revealedIDs.remove(id)
        } else {
            revealedIDs.insert(id)
        }
    }

    private func toggleRevealAll() {
        revealTrigger += 1
        if areAllSecretsRevealed {
            revealedIDs.subtract(secretIDs)
        } else {
            revealedIDs.formUnion(secretIDs)
        }
    }

    private func copyValue(_ text: String, target: String) {
        AIPasteboard.copy(text)
        onCopy?(text)
        copiedTarget = target
        copyToken += 1
    }

    private func rowAccessibilityLabel(_ variable: AIEnvironmentVariable, isRevealed: Bool) -> String {
        var parts = [variable.key]
        if let scope = variable.scope, !scope.isEmpty {
            parts.append("scope \(scope)")
        }
        if variable.value.isEmpty {
            parts.append("empty")
        } else if variable.isSecret && !isRevealed {
            parts.append("secret, hidden")
        } else {
            parts.append(variable.value)
        }
        return parts.joined(separator: ", ")
    }
}

#if DEBUG
#Preview("Environment variables") {
    ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            AIEnvironmentVariables(
                [
                    AIEnvironmentVariable(
                        key: "OPENAI_API_KEY",
                        value: "sk-proj-example-secret-9876",
                        scope: "production",
                        description: "Primary model inference key"
                    ),
                    AIEnvironmentVariable(
                        key: "GITHUB_TOKEN",
                        value: "ghp_exampleTokenValue123456",
                        scope: "CI"
                    ),
                    AIEnvironmentVariable(
                        key: "DATABASE_PASSWORD",
                        value: "s3cur3#pass word",
                        scope: "production"
                    ),
                    AIEnvironmentVariable(
                        key: "API_BASE_URL",
                        value: "https://api.example.com/v1",
                        scope: "production"
                    ),
                    AIEnvironmentVariable(
                        key: "LOG_LEVEL",
                        value: "info",
                        scope: "local",
                        description: "Structured diagnostics verbosity"
                    ),
                    AIEnvironmentVariable(
                        key: "OPTIONAL_WEBHOOK_URL",
                        value: ""
                    )
                ],
                title: "Runtime Configuration"
            )

            AIEnvironmentVariables(
                dotEnv: """
                # Service environment
                export APP_ENV=staging
                PORT=8080 # HTTP listener
                AUTH_SECRET="super secret value"
                """,
                title: ".env.staging",
                showsSearch: false
            )
        }
        .padding(24)
    }
    .frame(width: 520, height: 760)
}
#endif
