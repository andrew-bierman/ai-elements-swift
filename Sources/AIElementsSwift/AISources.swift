import SwiftUI

/// A group of citation sources sharing the same normalized host domain.
public struct AISourceDomainGroup: Identifiable, Equatable, Sendable {
    public let domain: String
    public let sources: [AICitationSource]

    public var id: String { domain }
    public var count: Int { sources.count }

    public init(domain: String, sources: [AICitationSource]) {
        self.domain = domain
        self.sources = sources
    }
}

/// Pure, unit-testable deduplication, domain grouping, and summary helpers for `AISources`.
public enum AISourcesGrouper {
    /// Deduplicates sources by normalized URL (falling back to `id`) while
    /// preserving first-seen order.
    public static func deduplicated(_ sources: [AICitationSource]) -> [AICitationSource] {
        var seen = Set<String>()
        var result: [AICitationSource] = []
        for source in sources {
            let key = source.url.absoluteString.lowercased()
            if seen.insert(key).inserted {
                result.append(source)
            }
        }
        return result
    }

    /// Groups deduplicated sources by their derived domain in deterministic
    /// first-seen domain order.
    public static func groupedByDomain(_ sources: [AICitationSource]) -> [AISourceDomainGroup] {
        let unique = deduplicated(sources)
        var order: [String] = []
        var buckets: [String: [AICitationSource]] = [:]
        for source in unique {
            let domain = source.domain
            if buckets[domain] == nil {
                order.append(domain)
            }
            buckets[domain, default: []].append(source)
        }
        return order.map { domain in
            AISourceDomainGroup(domain: domain, sources: buckets[domain] ?? [])
        }
    }

    /// Returns unique domains in deterministic first-seen order.
    public static func uniqueDomains(_ sources: [AICitationSource]) -> [String] {
        groupedByDomain(sources).map(\.domain)
    }

    /// Splits a domain list into up to `limit` visible chips and an overflow count.
    public static func overflowDomains(_ domains: [String], limit: Int = 3) -> (visible: [String], overflowCount: Int) {
        let cap = max(limit, 1)
        guard domains.count > cap else { return (domains, 0) }
        return (Array(domains.prefix(cap)), domains.count - cap)
    }

    /// Concise header summary for a collapsible source bar.
    public static func summaryLabel(sourceCount: Int, domainCount: Int) -> String {
        switch sourceCount {
        case ...0: "No sources"
        case 1: "1 source"
        default:
            domainCount > 1 ? "\(sourceCount) sources · \(domainCount) domains" : "\(sourceCount) sources"
        }
    }
}

/// Grouping display mode inside an expanded `AISources` panel.
public enum AISourcesDisplayMode: String, Equatable, Sendable, CaseIterable {
    case list
    case byDomain

    public var label: String {
        switch self {
        case .list: "All"
        case .byDomain: "By domain"
        }
    }
}

/// Grouped collapsible source citation bar and expandable source list with
/// domain deduplication and Liquid Glass styling.
///
/// The host supplies all `AICitationSource` items; the view never fetches
/// remote pages or fabricates citations.
public struct AISources: View {
    private let sources: [AICitationSource]
    private let maxDomainBadges: Int
    private let onOpen: ((URL) -> Void)?

    @State private var isExpanded: Bool
    @State private var displayMode: AISourcesDisplayMode
    @State private var openTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 13
    private let uniqueSources: [AICitationSource]
    private let domainGroups: [AISourceDomainGroup]
    private let summaryText: String

    @ScaledMetric(relativeTo: .caption) private var chevronSize: CGFloat = 12

    public init(
        sources: [AICitationSource],
        initiallyExpanded: Bool = false,
        displayMode: AISourcesDisplayMode = .list,
        maxDomainBadges: Int = 3,
        onOpen: ((URL) -> Void)? = nil
    ) {
        self.sources = sources
        self.maxDomainBadges = max(maxDomainBadges, 1)
        self.onOpen = onOpen
        let unique = AISourcesGrouper.deduplicated(sources)
        let groups = AISourcesGrouper.groupedByDomain(unique)
        self.uniqueSources = unique
        self.domainGroups = groups
        self.summaryText = AISourcesGrouper.summaryLabel(sourceCount: unique.count, domainCount: groups.count)
        _isExpanded = State(initialValue: initiallyExpanded)
        _displayMode = State(initialValue: displayMode)
    }

    public var body: some View {
        if !uniqueSources.isEmpty {
            AILiquidGlassContainer(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    headerButton
                    if isExpanded {
                        Divider().overlay(theme.border)
                        expandedBody
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                    }
                }
                .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
                .overlay(
                    RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                        .stroke(theme.border, lineWidth: 1)
                )
            }
            .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: isExpanded)
            .sensoryFeedback(.selection, trigger: isExpanded)
            .sensoryFeedback(.selection, trigger: displayMode)
            .sensoryFeedback(.selection, trigger: openTrigger)
        }
    }

    // MARK: - Header

    private var headerButton: some View {
        let badges = AISourcesGrouper.overflowDomains(domainGroups.map(\.domain), limit: maxDomainBadges)
        return Button {
            isExpanded.toggle()
        } label: {
            HStack(spacing: 8) {
                AIIcon(.bookOpen, size: iconSize)
                    .foregroundStyle(theme.accent)
                Text(summaryText)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 8)
                HStack(spacing: 4) {
                    ForEach(badges.visible, id: \.self) { domain in
                        Text(domain)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(theme.muted)
                            .lineLimit(1)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(theme.surface, in: Capsule())
                    }
                    if badges.overflowCount > 0 {
                        Text("+\(badges.overflowCount)")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(theme.muted)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(theme.surface, in: Capsule())
                    }
                }
                AIIcon(.chevronDown, size: chevronSize)
                    .foregroundStyle(theme.muted)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .padding(.horizontal, 12)
            .frame(minHeight: theme.minimumInteractiveSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(summaryText)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Toggle cited sources list")
    }

    // MARK: - Expanded list

    private var expandedBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            if domainGroups.count > 1 {
                HStack(spacing: 6) {
                    ForEach(AISourcesDisplayMode.allCases, id: \.self) { mode in
                        let isSelected = displayMode == mode
                        Button {
                            displayMode = mode
                        } label: {
                            Text(mode.label)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(isSelected ? theme.accent : theme.muted)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(isSelected ? theme.accent.opacity(0.14) : theme.surface, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                    }
                    Spacer()
                }
            }

            if displayMode == .byDomain && domainGroups.count > 1 {
                ForEach(domainGroups) { group in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            AIIcon(.globe, size: 11)
                                .foregroundStyle(theme.muted)
                            Text(group.domain)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(theme.muted)
                            Text("\(group.count)")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(theme.muted)
                        }
                        .accessibilityAddTraits(.isHeader)

                        ForEach(Array(group.sources.enumerated()), id: \.element.id) { _, source in
                            let index = (uniqueSources.firstIndex(where: { $0.id == source.id }) ?? 0) + 1
                            sourceRow(source, number: index)
                        }
                    }
                }
            } else {
                ForEach(Array(uniqueSources.enumerated()), id: \.element.id) { offset, source in
                    sourceRow(source, number: offset + 1)
                }
            }
        }
        .padding(12)
    }

    private func sourceRow(_ source: AICitationSource, number: Int) -> some View {
        Button {
            openSource(source.url)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Text("\(number)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(theme.accent)
                    .frame(minWidth: 24, minHeight: 24)
                    .background(theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))

                VStack(alignment: .leading, spacing: 3) {
                    Text(source.title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    Text(source.domain)
                        .font(.caption2)
                        .foregroundStyle(theme.muted)
                        .lineLimit(1)
                    if !source.snippet.isEmpty {
                        Text(source.snippet)
                            .font(.caption)
                            .foregroundStyle(theme.muted)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                AIIcon(.arrowUpRight, size: 12)
                    .foregroundStyle(theme.muted)
                    .padding(.top, 3)
            }
            .padding(8)
            .frame(minHeight: theme.minimumInteractiveSize)
            .background(theme.surface, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.border, lineWidth: 0.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Source \(number): \(source.title), \(source.domain)")
        .accessibilityHint("Opens the cited source")
    }

    private func openSource(_ url: URL) {
        openTrigger += 1
        if let onOpen {
            onOpen(url)
        } else {
            openURL(url)
        }
    }
}

#if DEBUG
#Preview("Grouped sources") {
    ScrollView {
        AISources(
            sources: [
                AICitationSource(title: "Apple Human Interface Guidelines — Materials", url: URL(string: "https://developer.apple.com/design/hig/materials")!, snippet: "Liquid Glass adapts to surrounding content and accessibility settings."),
                AICitationSource(title: "SwiftUI GlassEffectContainer", url: URL(string: "https://developer.apple.com/documentation/swiftui/glasseffectcontainer")!, snippet: "Combine sibling glass views into a unified material layer."),
                AICitationSource(title: "Swift Testing Documentation", url: URL(string: "https://swiftpackageindex.com/swiftlang/swift-testing")!, snippet: "Expressive @Suite, @Test, and #expect assertions for Swift.")
            ],
            initiallyExpanded: true,
            onOpen: { _ in }
        )
        .padding(24)
    }
    .frame(width: 520, height: 420)
}
#endif
