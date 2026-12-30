import Foundation
import SwiftUI

/// Package manager ecosystem represented by `AIPackageInfo`.
public enum AIPackageEcosystem: String, Equatable, Hashable, Sendable, CaseIterable, Identifiable {
    case swift
    case npm
    case cargo
    case pypi
    case go
    case homebrew
    case other

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .swift: "Swift"
        case .npm: "npm"
        case .cargo: "Cargo"
        case .pypi: "PyPI"
        case .go: "Go"
        case .homebrew: "Homebrew"
        case .other: "Package"
        }
    }

    public var systemName: String {
        switch self {
        case .swift: "swift"
        case .npm: "shippingbox"
        case .cargo: "cube.box"
        case .pypi: "puzzlepiece.extension"
        case .go: "bolt.horizontal.circle"
        case .homebrew: "mug"
        case .other: "archivebox"
        }
    }

    public var tintColor: Color {
        switch self {
        case .swift: .orange
        case .npm: .red
        case .cargo: .brown
        case .pypi: .blue
        case .go: .cyan
        case .homebrew: .teal
        case .other: .secondary
        }
    }
}

/// SemVer bump classification between a current and target version.
public enum AIPackageVersionBump: String, Equatable, Hashable, Sendable, CaseIterable {
    case major
    case minor
    case patch
    case prerelease
    case unchanged

    public var label: String {
        switch self {
        case .major: "Major"
        case .minor: "Minor"
        case .patch: "Patch"
        case .prerelease: "Prerelease"
        case .unchanged: "Unchanged"
        }
    }

    public var systemName: String {
        switch self {
        case .major: "exclamationmark.triangle"
        case .minor: "arrow.up.right"
        case .patch: "checkmark.circle"
        case .prerelease: "sparkles"
        case .unchanged: "equal.circle"
        }
    }
}

/// Strict SemVer 2.0.0 version model with parsing, precedence comparison, and bump classification.
///
/// Per SemVer 2.0.0 §10, build metadata does not affect precedence or equality (`Equatable`/`Hashable`),
/// while `buildMetadata` and `description` still preserve the original metadata identifiers.
public struct AIPackageVersion: Equatable, Hashable, Comparable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int
    public let prerelease: [String]
    public let buildMetadata: [String]

    public init(
        major: Int,
        minor: Int,
        patch: Int,
        prerelease: [String] = [],
        buildMetadata: [String] = []
    ) {
        self.major = max(0, major)
        self.minor = max(0, minor)
        self.patch = max(0, patch)
        self.prerelease = prerelease
        self.buildMetadata = buildMetadata
    }

    /// True when the version carries one or more prerelease identifiers.
    public var isPrerelease: Bool { !prerelease.isEmpty }

    public var description: String {
        var result = "\(major).\(minor).\(patch)"
        if !prerelease.isEmpty {
            result += "-" + prerelease.joined(separator: ".")
        }
        if !buildMetadata.isEmpty {
            result += "+" + buildMetadata.joined(separator: ".")
        }
        return result
    }

    /// SemVer 2.0.0 precedence equality (ignores build metadata).
    public static func == (lhs: AIPackageVersion, rhs: AIPackageVersion) -> Bool {
        lhs.major == rhs.major
            && lhs.minor == rhs.minor
            && lhs.patch == rhs.patch
            && lhs.prerelease == rhs.prerelease
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(major)
        hasher.combine(minor)
        hasher.combine(patch)
        hasher.combine(prerelease)
    }

    /// SemVer 2.0.0 precedence ordering (§11).
    public static func < (lhs: AIPackageVersion, rhs: AIPackageVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }

        // Prerelease versions have lower precedence than normal releases.
        switch (lhs.prerelease.isEmpty, rhs.prerelease.isEmpty) {
        case (true, true):
            return false
        case (true, false):
            return false
        case (false, true):
            return true
        case (false, false):
            let sharedCount = min(lhs.prerelease.count, rhs.prerelease.count)
            for idx in 0..<sharedCount {
                let left = lhs.prerelease[idx]
                let right = rhs.prerelease[idx]
                if left == right { continue }

                let leftNumeric = isASCIIDigits(left)
                let rightNumeric = isASCIIDigits(right)
                if leftNumeric && rightNumeric {
                    return compareNumericStrings(left, right)
                }
                if leftNumeric != rightNumeric {
                    // Numeric identifiers always have lower precedence than non-numeric.
                    return leftNumeric
                }
                return left < right
            }
            return lhs.prerelease.count < rhs.prerelease.count
        }
    }

    /// Parses a SemVer 2.0.0 string, accepting an optional leading `v` or `V` prefix.
    /// Returns `nil` for invalid formats (missing core components, leading zeros in numeric
    /// parts, or illegal characters).
    public static func parse(_ raw: String) -> AIPackageVersion? {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.first == "v" || trimmed.first == "V" {
            trimmed.removeFirst()
        }
        guard !trimmed.isEmpty else { return nil }

        // Split build metadata on the first `+` before splitting prerelease on `-`.
        let beforeBuild: Substring
        let buildParts: [String]
        if let plusIndex = trimmed.firstIndex(of: "+") {
            beforeBuild = trimmed[..<plusIndex]
            let rawBuild = trimmed[trimmed.index(after: plusIndex)...]
            guard !rawBuild.isEmpty else { return nil }
            let identifiers = rawBuild.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            guard identifiers.allSatisfy(isValidIdentifier) else { return nil }
            buildParts = identifiers
        } else {
            beforeBuild = trimmed[...]
            buildParts = []
        }

        // Split prerelease on the first `-`.
        let coreSlice: Substring
        let prereleaseParts: [String]
        if let dashIndex = beforeBuild.firstIndex(of: "-") {
            coreSlice = beforeBuild[..<dashIndex]
            let rawPre = beforeBuild[beforeBuild.index(after: dashIndex)...]
            guard !rawPre.isEmpty else { return nil }
            let identifiers = rawPre.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            guard identifiers.allSatisfy(isValidPrereleaseIdentifier) else { return nil }
            prereleaseParts = identifiers
        } else {
            coreSlice = beforeBuild
            prereleaseParts = []
        }

        let coreParts = coreSlice.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard coreParts.count == 3,
              let major = parseCoreNumber(coreParts[0]),
              let minor = parseCoreNumber(coreParts[1]),
              let patch = parseCoreNumber(coreParts[2])
        else {
            return nil
        }

        return AIPackageVersion(
            major: major,
            minor: minor,
            patch: patch,
            prerelease: prereleaseParts,
            buildMetadata: buildParts
        )
    }

    /// Classifies the highest differing SemVer component between `current` and `target`.
    public static func bump(
        from current: AIPackageVersion,
        to target: AIPackageVersion
    ) -> AIPackageVersionBump {
        if current.major != target.major { return .major }
        if current.minor != target.minor { return .minor }
        if current.patch != target.patch { return .patch }
        if current.prerelease != target.prerelease { return .prerelease }
        return .unchanged
    }

    /// Parses two version strings and computes a full `AIPackageVersionDiff`.
    public static func diff(from currentRaw: String?, to targetRaw: String?) -> AIPackageVersionDiff? {
        guard let currentRaw, let targetRaw,
              let current = parse(currentRaw),
              let target = parse(targetRaw)
        else {
            return nil
        }
        return AIPackageVersionDiff(current: current, target: target)
    }

    // MARK: - Private SemVer Validation Helpers

    private static func isASCIIDigits(_ text: String) -> Bool {
        !text.isEmpty && text.utf8.allSatisfy { $0 >= 48 && $0 <= 57 }
    }

    private static func isValidIdentifier(_ text: String) -> Bool {
        !text.isEmpty && text.utf8.allSatisfy { byte in
            (byte >= 48 && byte <= 57)     // 0-9
                || (byte >= 65 && byte <= 90)  // A-Z
                || (byte >= 97 && byte <= 122) // a-z
                || byte == 45                  // -
        }
    }

    private static func isValidPrereleaseIdentifier(_ text: String) -> Bool {
        guard isValidIdentifier(text) else { return false }
        if isASCIIDigits(text), text.count > 1, text.first == "0" {
            return false
        }
        return true
    }

    private static func parseCoreNumber(_ text: String) -> Int? {
        guard isASCIIDigits(text) else { return nil }
        if text.count > 1, text.first == "0" { return nil }
        return Int(text)
    }

    private static func compareNumericStrings(_ lhs: String, _ rhs: String) -> Bool {
        let left = lhs.drop { $0 == "0" }
        let right = rhs.drop { $0 == "0" }
        if left.count != right.count { return left.count < right.count }
        return left < right
    }
}

/// Structured comparison between a package's current and target SemVer versions.
public struct AIPackageVersionDiff: Equatable, Hashable, Sendable {
    public let current: AIPackageVersion
    public let target: AIPackageVersion
    public let bump: AIPackageVersionBump

    public init(current: AIPackageVersion, target: AIPackageVersion) {
        self.current = current
        self.target = target
        self.bump = AIPackageVersion.bump(from: current, to: target)
    }

    public var isUpgrade: Bool { target > current }
    public var isDowngrade: Bool { target < current }
    public var isBreaking: Bool { isUpgrade && bump == .major }

    public var badgeLabel: String {
        if bump == .unchanged { return "Unchanged" }
        if isDowngrade { return "Downgrade" }
        return bump.label
    }

    public var badgeSystemName: String {
        if isDowngrade { return "arrow.down.right" }
        return bump.systemName
    }
}

/// Severity of a security advisory associated with a package.
public enum AIPackageAdvisorySeverity: String, Equatable, Hashable, Sendable, CaseIterable, Comparable {
    case low
    case moderate
    case high
    case critical

    private var rank: Int {
        switch self {
        case .low: 0
        case .moderate: 1
        case .high: 2
        case .critical: 3
        }
    }

    public static func < (lhs: AIPackageAdvisorySeverity, rhs: AIPackageAdvisorySeverity) -> Bool {
        lhs.rank < rhs.rank
    }

    public var label: String {
        switch self {
        case .low: "Low"
        case .moderate: "Moderate"
        case .high: "High"
        case .critical: "Critical"
        }
    }

    public var systemName: String {
        switch self {
        case .low: "info.circle"
        case .moderate: "exclamationmark.triangle"
        case .high: "exclamationmark.triangle.fill"
        case .critical: "shield.slash.fill"
        }
    }

    public var color: Color {
        switch self {
        case .low: .blue
        case .moderate: .orange
        case .high: .pink
        case .critical: .red
        }
    }
}

/// A security vulnerability advisory attached to a package.
public struct AIPackageAdvisory: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let severity: AIPackageAdvisorySeverity
    public let patchedVersion: String?
    public let summary: String?

    public init(
        id: String,
        title: String,
        severity: AIPackageAdvisorySeverity,
        patchedVersion: String? = nil,
        summary: String? = nil
    ) {
        self.id = id
        self.title = title
        self.severity = severity
        self.patchedVersion = patchedVersion
        self.summary = summary
    }
}

/// Scope of a package dependency.
public enum AIPackageDependencyScope: String, Equatable, Hashable, Sendable, CaseIterable {
    case runtime
    case development
    case peer
    case optional
    case transitive

    public var label: String {
        switch self {
        case .runtime: "Runtime"
        case .development: "Dev"
        case .peer: "Peer"
        case .optional: "Optional"
        case .transitive: "Transitive"
        }
    }
}

/// A dependency entry listed inside `AIPackageInfo`.
public struct AIPackageDependency: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let requirement: String
    public let scope: AIPackageDependencyScope

    public init(
        id: String? = nil,
        name: String,
        requirement: String,
        scope: AIPackageDependencyScope = .runtime
    ) {
        self.id = id ?? "\(scope.rawValue):\(name)"
        self.name = name
        self.requirement = requirement
        self.scope = scope
    }
}

/// Value model describing a package for `AIPackageInfo`.
public struct AIPackageMetadata: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let ecosystem: AIPackageEcosystem
    public let currentVersion: String?
    public let targetVersion: String?
    public let summary: String?
    public let license: String?
    public let sizeBytes: Int64?
    public let repositoryURL: URL?
    public let advisories: [AIPackageAdvisory]
    public let dependencies: [AIPackageDependency]
    public let changelogNotes: [String]

    public init(
        id: String? = nil,
        name: String,
        ecosystem: AIPackageEcosystem = .other,
        currentVersion: String? = nil,
        targetVersion: String? = nil,
        summary: String? = nil,
        license: String? = nil,
        sizeBytes: Int64? = nil,
        repositoryURL: URL? = nil,
        advisories: [AIPackageAdvisory] = [],
        dependencies: [AIPackageDependency] = [],
        changelogNotes: [String] = []
    ) {
        self.id = id ?? "\(ecosystem.rawValue):\(name)"
        self.name = name
        self.ecosystem = ecosystem
        self.currentVersion = currentVersion
        self.targetVersion = targetVersion
        self.summary = summary
        self.license = license
        self.sizeBytes = sizeBytes
        self.repositoryURL = repositoryURL
        self.advisories = advisories
        self.dependencies = dependencies
        self.changelogNotes = changelogNotes
    }
}

/// Pure, testable formatting and summary helpers for `AIPackageInfo`.
public enum AIPackageInfoFormatter {
    /// Formats a non-negative byte size deterministically (decimal SI units).
    /// Returns `nil` for `nil` or negative sizes.
    public static func formatByteSize(_ bytes: Int64?) -> String? {
        guard let bytes, bytes >= 0 else { return nil }
        if bytes < 1_000 {
            return "\(bytes) B"
        }
        if bytes < 1_000_000 {
            return formatScaled(bytes, unitDivisor: 1_000, unit: "KB")
        }
        if bytes < 1_000_000_000 {
            return formatScaled(bytes, unitDivisor: 1_000_000, unit: "MB")
        }
        return formatScaled(bytes, unitDivisor: 1_000_000_000, unit: "GB")
    }

    /// Returns the highest severity across a list of security advisories.
    public static func highestSeverity(in advisories: [AIPackageAdvisory]) -> AIPackageAdvisorySeverity? {
        advisories.map(\.severity).max()
    }

    /// Builds a short advisory pill label (for example `"1 advisory · Critical"`).
    public static func advisoryPillLabel(for advisories: [AIPackageAdvisory]) -> String? {
        guard let highest = highestSeverity(in: advisories) else { return nil }
        let countLabel = advisories.count == 1 ? "1 advisory" : "\(advisories.count) advisories"
        return "\(countLabel) · \(highest.label)"
    }

    /// Formats a copyable package identifier string (for example `"swift-nio@2.72.0"`).
    public static func packageSpec(name: String, version: String?) -> String {
        guard let version, !version.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return name
        }
        return "\(name)@\(version.trimmingCharacters(in: .whitespacesAndNewlines))"
    }

    /// Builds a readable VoiceOver summary for a package card.
    public static func accessibilitySummary(
        name: String,
        ecosystem: AIPackageEcosystem,
        currentVersion: String?,
        targetVersion: String?,
        diff: AIPackageVersionDiff?,
        license: String?,
        sizeBytes: Int64?,
        advisories: [AIPackageAdvisory]
    ) -> String {
        var parts = ["\(ecosystem.label) package: \(name)"]
        if let currentVersion, let targetVersion {
            parts.append("version \(currentVersion) to \(targetVersion)")
            if let diff {
                parts.append(diff.badgeLabel)
            }
        } else if let version = targetVersion ?? currentVersion {
            parts.append("version \(version)")
        }
        if let license, !license.isEmpty {
            parts.append("license \(license)")
        }
        if let sizeText = formatByteSize(sizeBytes) {
            parts.append("size \(sizeText)")
        }
        if let advisoryText = advisoryPillLabel(for: advisories) {
            parts.append(advisoryText)
        }
        return parts.joined(separator: ", ")
    }

    private static func formatScaled(_ bytes: Int64, unitDivisor: Int64, unit: String) -> String {
        let wholeDiv = bytes / unitDivisor
        let remainder = bytes % unitDivisor
        let roundedTenths = (remainder * 10 + unitDivisor / 2) / unitDivisor
        let whole = wholeDiv + roundedTenths / 10
        let fraction = roundedTenths % 10
        return fraction == 0 ? "\(whole) \(unit)" : "\(whole).\(fraction) \(unit)"
    }
}

/// Package & dependency summary card supporting multi-ecosystem badges, SemVer
/// upgrade classification, license/size/advisory pills, and expandable
/// dependency and changelog notes.
public struct AIPackageInfo: View {
    private let name: String
    private let ecosystem: AIPackageEcosystem
    private let currentVersion: String?
    private let targetVersion: String?
    private let summary: String?
    private let license: String?
    private let sizeBytes: Int64?
    private let repositoryURL: URL?
    private let advisories: [AIPackageAdvisory]
    private let dependencies: [AIPackageDependency]
    private let changelogNotes: [String]
    private let onUpdate: (() -> Void)?
    private let onOpenRepository: ((URL) -> Void)?
    private let versionDiff: AIPackageVersionDiff?
    private let highestAdvisorySeverity: AIPackageAdvisorySeverity?
    private let indexedNotes: [IndexedNote]

    // One-time seed from `initiallyExpanded`; user disclosure toggles mutate this state.
    @State private var isExpanded: Bool
    @State private var copiedSpec = false
    @State private var copyToken = 0
    @State private var toggleTrigger = 0
    @State private var actionTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 15
    @ScaledMetric(relativeTo: .caption) private var badgeIconSize: CGFloat = 11
    @ScaledMetric(relativeTo: .caption) private var chevronSize: CGFloat = 12

    private struct IndexedNote: Identifiable {
        let id: String
        let text: String
    }

    public init(
        name: String,
        ecosystem: AIPackageEcosystem = .other,
        currentVersion: String? = nil,
        targetVersion: String? = nil,
        summary: String? = nil,
        license: String? = nil,
        sizeBytes: Int64? = nil,
        repositoryURL: URL? = nil,
        advisories: [AIPackageAdvisory] = [],
        dependencies: [AIPackageDependency] = [],
        changelogNotes: [String] = [],
        initiallyExpanded: Bool = false,
        onUpdate: (() -> Void)? = nil,
        onOpenRepository: ((URL) -> Void)? = nil
    ) {
        self.name = name
        self.ecosystem = ecosystem
        self.currentVersion = currentVersion
        self.targetVersion = targetVersion
        self.summary = summary
        self.license = license
        self.sizeBytes = sizeBytes
        self.repositoryURL = repositoryURL
        self.advisories = advisories
        self.dependencies = dependencies
        self.changelogNotes = changelogNotes
        self.onUpdate = onUpdate
        self.onOpenRepository = onOpenRepository
        self.versionDiff = AIPackageVersion.diff(from: currentVersion, to: targetVersion)
        self.highestAdvisorySeverity = AIPackageInfoFormatter.highestSeverity(in: advisories)
        self.indexedNotes = changelogNotes.enumerated().map { offset, text in
            IndexedNote(id: "\(offset)-\(text)", text: text)
        }
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    public init(
        _ metadata: AIPackageMetadata,
        initiallyExpanded: Bool = false,
        onUpdate: (() -> Void)? = nil,
        onOpenRepository: ((URL) -> Void)? = nil
    ) {
        self.init(
            name: metadata.name,
            ecosystem: metadata.ecosystem,
            currentVersion: metadata.currentVersion,
            targetVersion: metadata.targetVersion,
            summary: metadata.summary,
            license: metadata.license,
            sizeBytes: metadata.sizeBytes,
            repositoryURL: metadata.repositoryURL,
            advisories: metadata.advisories,
            dependencies: metadata.dependencies,
            changelogNotes: metadata.changelogNotes,
            initiallyExpanded: initiallyExpanded,
            onUpdate: onUpdate,
            onOpenRepository: onOpenRepository
        )
    }

    private var hasDetails: Bool {
        !advisories.isEmpty || !dependencies.isEmpty || !changelogNotes.isEmpty
    }

    private var hasVersionInfo: Bool {
        hasNonEmpty(currentVersion) || hasNonEmpty(targetVersion)
    }

    private var hasMetadataPills: Bool {
        hasNonEmpty(license)
            || AIPackageInfoFormatter.formatByteSize(sizeBytes) != nil
            || !advisories.isEmpty
            || !dependencies.isEmpty
            || repositoryURL != nil
    }

    private var cardBorderColor: Color {
        switch highestAdvisorySeverity {
        case .critical: Color.red.opacity(0.40)
        case .high: Color.orange.opacity(0.38)
        default: theme.border
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if hasVersionInfo {
                versionRow
            }
            if hasMetadataPills {
                metadataStrip
            }
            if isExpanded && hasDetails {
                Divider().overlay(theme.border)
                detailsBody
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                .stroke(cardBorderColor, lineWidth: 1)
        )
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
            value: isExpanded
        )
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil,
            value: copiedSpec
        )
        .sensoryFeedback(.selection, trigger: toggleTrigger)
        .sensoryFeedback(.success, trigger: copyToken)
        .sensoryFeedback(.selection, trigger: actionTrigger)
        .task(id: copyToken) {
            guard copiedSpec else { return }
            let current = copyToken
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, copyToken == current else { return }
            copiedSpec = false
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: ecosystem.systemName)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(ecosystem.tintColor)
                .frame(width: 30, height: 30)
                .background(ecosystem.tintColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(verbatim: name)
                        .font(.footnote.weight(.semibold).monospaced())
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(ecosystem.label)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(ecosystem.tintColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(ecosystem.tintColor.opacity(0.12), in: Capsule())
                }

                if let summary, !summary.isEmpty {
                    Text(verbatim: summary)
                        .font(.caption)
                        .foregroundStyle(theme.muted)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                AIPackageInfoFormatter.accessibilitySummary(
                    name: name,
                    ecosystem: ecosystem,
                    currentVersion: currentVersion,
                    targetVersion: targetVersion,
                    diff: versionDiff,
                    license: license,
                    sizeBytes: sizeBytes,
                    advisories: advisories
                )
            )

            HStack(spacing: 2) {
                Button {
                    copySpec()
                } label: {
                    AIIcon(copiedSpec ? .check : .copy, size: iconSize - 2)
                        .foregroundStyle(copiedSpec ? Color.green : theme.muted)
                        .frame(
                            minWidth: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize),
                            minHeight: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .aiTooltip(copiedSpec ? "Copied" : "Copy package identifier")
                .accessibilityLabel(copiedSpec ? "Copied package identifier" : "Copy package identifier for \(name)")

                if hasDetails {
                    Button {
                        toggleTrigger += 1
                        isExpanded.toggle()
                    } label: {
                        AIIcon(.chevronDown, size: chevronSize)
                            .foregroundStyle(theme.muted)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                            .frame(
                                minWidth: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize),
                                minHeight: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .aiTooltip(isExpanded ? "Hide details" : "Show details")
                    .accessibilityLabel("Toggle package details for \(name)")
                    .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
                    .accessibilityHint("Shows dependencies, changelog notes, and advisories")
                }
            }
        }
    }

    // MARK: - Version & Upgrade Row

    private var versionRow: some View {
        HStack(spacing: 8) {
            if let currentVersion, hasNonEmpty(currentVersion),
               let targetVersion, hasNonEmpty(targetVersion)
            {
                versionTag(currentVersion, muted: versionDiff?.bump != .unchanged)
                AIIcon(.arrowRight, size: badgeIconSize)
                    .foregroundStyle(theme.muted)
                versionTag(targetVersion, muted: false)

                if let diff = versionDiff {
                    bumpBadge(diff)
                }
            } else if let singleVersion = targetVersion ?? currentVersion, hasNonEmpty(singleVersion) {
                versionTag(singleVersion, muted: false)
            }

            Spacer(minLength: 8)

            if let onUpdate, shouldOfferUpdate {
                Button {
                    actionTrigger += 1
                    onUpdate()
                } label: {
                    HStack(spacing: 4) {
                        AIIcon(.download, size: badgeIconSize)
                        Text("Update")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(theme.accent)
                    .padding(.horizontal, 10)
                    .frame(minHeight: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize))
                    .liquidGlassSurface(style: .interactive, cornerRadius: 10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.accent.opacity(0.35), lineWidth: 0.75))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Update \(name)")
            }
        }
    }

    private var shouldOfferUpdate: Bool {
        guard hasNonEmpty(targetVersion) else { return false }
        if let diff = versionDiff {
            return diff.bump != .unchanged
        }
        return currentVersion != targetVersion
    }

    private func versionTag(_ version: String, muted: Bool) -> some View {
        Text(verbatim: version)
            .font(.caption.monospaced().weight(.medium))
            .foregroundStyle(muted ? theme.muted : .primary)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(theme.surface, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.border, lineWidth: 0.75))
    }

    private func bumpBadge(_ diff: AIPackageVersionDiff) -> some View {
        let tint = bumpTint(diff)
        return HStack(spacing: 4) {
            Image(systemName: diff.badgeSystemName)
                .font(.system(size: max(9, badgeIconSize - 1), weight: .semibold))
                .accessibilityHidden(true)
            Text(diff.badgeLabel)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(tint.opacity(0.12), in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Version change: \(diff.badgeLabel)")
    }

    private func bumpTint(_ diff: AIPackageVersionDiff) -> Color {
        if diff.isDowngrade { return .orange }
        switch diff.bump {
        case .major: return .red
        case .minor: return .blue
        case .patch: return .green
        case .prerelease: return .purple
        case .unchanged: return theme.muted
        }
    }

    // MARK: - Metadata Pills

    private var metadataStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            AILiquidGlassContainer(spacing: 6) {
                HStack(spacing: 6) {
                    if let license, !license.isEmpty {
                        metadataPill(systemName: "checkmark.seal", text: license, tint: theme.muted)
                    }

                    if let sizeText = AIPackageInfoFormatter.formatByteSize(sizeBytes) {
                        metadataPill(systemName: "internaldrive", text: sizeText, tint: theme.muted)
                    }

                    if let advisoryLabel = AIPackageInfoFormatter.advisoryPillLabel(for: advisories),
                       let highest = highestAdvisorySeverity
                    {
                        metadataPill(
                            systemName: highest.systemName,
                            text: advisoryLabel,
                            tint: highest.color,
                            emphasized: true
                        )
                    }

                    if !dependencies.isEmpty {
                        let depLabel = dependencies.count == 1
                            ? "1 dependency"
                            : "\(dependencies.count) dependencies"
                        metadataPill(systemName: "shippingbox", text: depLabel, tint: theme.muted)
                    }

                    if let url = repositoryURL {
                        repositoryLink(url)
                    }
                }
            }
        }
    }

    private func metadataPill(
        systemName: String,
        text: String,
        tint: Color,
        emphasized: Bool = false
    ) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemName)
                .font(.system(size: max(10, badgeIconSize - 1), weight: .medium))
                .accessibilityHidden(true)
            Text(verbatim: text)
                .font(.caption2.weight(emphasized ? .semibold : .medium))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            emphasized ? tint.opacity(0.12) : theme.surface,
            in: Capsule()
        )
        .overlay(
            Capsule().stroke(
                emphasized ? tint.opacity(0.35) : theme.border,
                lineWidth: 0.75
            )
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(text)
    }

    @ViewBuilder
    private func repositoryLink(_ url: URL) -> some View {
        if let onOpenRepository {
            Button {
                actionTrigger += 1
                onOpenRepository(url)
            } label: {
                repositoryPillLabel
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open repository for \(name)")
        } else {
            Link(destination: url) {
                repositoryPillLabel
            }
            .accessibilityLabel("Open repository for \(name)")
        }
    }

    private var repositoryPillLabel: some View {
        HStack(spacing: 4) {
            Text("Repo")
                .font(.caption2.weight(.medium))
            AIIcon(.arrowUpRight, size: max(9, badgeIconSize - 1))
        }
        .foregroundStyle(theme.accent)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(theme.accent.opacity(0.10), in: Capsule())
        .overlay(Capsule().stroke(theme.accent.opacity(0.30), lineWidth: 0.75))
    }

    // MARK: - Expandable Details

    private var detailsBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !advisories.isEmpty {
                advisoriesSection
            }
            if !changelogNotes.isEmpty {
                changelogSection
            }
            if !dependencies.isEmpty {
                dependenciesSection
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var advisoriesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Security Advisories")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.muted)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(advisories) { advisory in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: advisory.severity.systemName)
                                .font(.system(size: badgeIconSize, weight: .semibold))
                                .foregroundStyle(advisory.severity.color)
                                .accessibilityHidden(true)

                            Text(advisory.severity.label)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(advisory.severity.color)

                            Text(verbatim: advisory.id)
                                .font(.caption2.monospaced())
                                .foregroundStyle(theme.muted)

                            Spacer(minLength: 4)

                            if let patched = advisory.patchedVersion, !patched.isEmpty {
                                Text(verbatim: "Fixed in \(patched)")
                                    .font(.caption2.monospaced().weight(.medium))
                                    .foregroundStyle(.green)
                            }
                        }

                        Text(verbatim: advisory.title)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.primary)

                        if let summary = advisory.summary, !summary.isEmpty {
                            Text(verbatim: summary)
                                .font(.caption)
                                .foregroundStyle(theme.muted)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(advisory.severity.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(advisory.severity.color.opacity(0.28), lineWidth: 0.75)
                    )
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(advisory.severity.label) advisory \(advisory.id): \(advisory.title)")
                }
            }
        }
    }

    private var changelogSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Changelog Notes")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.muted)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 5) {
                ForEach(indexedNotes) { note in
                    HStack(alignment: .top, spacing: 6) {
                        Text("•")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(theme.muted)
                            .accessibilityHidden(true)
                        Text(verbatim: note.text)
                            .font(.footnote)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 0.75))
        }
    }

    private var dependenciesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Dependencies")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.muted)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(dependencies) { dependency in
                    HStack(spacing: 8) {
                        Text(verbatim: dependency.name)
                            .font(.footnote.monospaced())
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .truncationMode(.middle)

                        if dependency.scope != .runtime {
                            Text(dependency.scope.label)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(theme.muted)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(theme.border.opacity(0.45), in: Capsule())
                        }

                        Spacer(minLength: 8)

                        Text(verbatim: dependency.requirement)
                            .font(.caption.monospaced())
                            .foregroundStyle(theme.muted)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(dependency.name), \(dependency.scope.label), \(dependency.requirement)")
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 0.75))
        }
    }

    // MARK: - Helpers

    private func hasNonEmpty(_ text: String?) -> Bool {
        guard let text else { return false }
        return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func copySpec() {
        let spec = AIPackageInfoFormatter.packageSpec(
            name: name,
            version: targetVersion ?? currentVersion
        )
        AIPasteboard.copy(spec)
        copiedSpec = true
        copyToken += 1
    }
}

#if DEBUG
#Preview("Package info cards") {
    ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            AIPackageInfo(
                name: "swift-nio",
                ecosystem: .swift,
                currentVersion: "2.68.0",
                targetVersion: "2.72.0",
                summary: "Event-driven network application framework for Swift.",
                license: "Apache-2.0",
                sizeBytes: 1_840_000,
                repositoryURL: URL(string: "https://github.com/apple/swift-nio"),
                dependencies: [
                    AIPackageDependency(name: "swift-atomics", requirement: ">= 1.1.0"),
                    AIPackageDependency(name: "swift-collections", requirement: ">= 1.1.0"),
                    AIPackageDependency(name: "swift-system", requirement: ">= 1.2.1", scope: .transitive)
                ],
                changelogNotes: [
                    "Adds Swift 6 strict concurrency annotations across core channel handlers.",
                    "Improves HTTP/2 header frame allocation throughput under high contention."
                ],
                initiallyExpanded: true,
                onUpdate: {}
            )

            AIPackageInfo(
                name: "next",
                ecosystem: .npm,
                currentVersion: "14.2.5",
                targetVersion: "15.1.0",
                summary: "The React Framework for the Web.",
                license: "MIT",
                sizeBytes: 12_450_000,
                advisories: [
                    AIPackageAdvisory(
                        id: "GHSA-example-9999",
                        title: "Request header bypass in middleware matcher",
                        severity: .critical,
                        patchedVersion: "15.1.0",
                        summary: "Upgrade immediately to enforce normalized middleware routing checks."
                    )
                ],
                changelogNotes: [
                    "Breaking: minimum React peer dependency updated to 19.0.0."
                ],
                initiallyExpanded: true,
                onUpdate: {}
            )

            AIPackageInfo(
                name: "serde",
                ecosystem: .cargo,
                currentVersion: "1.0.214",
                targetVersion: "1.0.215",
                license: "MIT OR Apache-2.0",
                sizeBytes: 78_500
            )

            AIPackageInfo(
                name: "httpx",
                ecosystem: .pypi,
                currentVersion: "0.28.0-rc.1",
                targetVersion: "0.28.0",
                license: "BSD-3-Clause",
                sizeBytes: 142_000
            )

            AIPackageInfo(
                name: "gh",
                ecosystem: .homebrew,
                currentVersion: "2.63.1",
                targetVersion: "2.63.1",
                license: "MIT",
                sizeBytes: 14_200_000
            )
        }
        .padding(24)
    }
    .frame(width: 560, height: 820)
}
#endif
