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
        case .byDomain: "By Domain"
        }
    }
}

/// A collapsible list of the sources behind a response, without duplicates.
///
/// The host supplies all `AICitationSource` items; the view never fetches
/// remote pages or fabricates citations.
public struct AISources: View {
    private let uniqueSources: [AICitationSource]
    private let domainGroups: [AISourceDomainGroup]
    private let summaryText: String
    private let onOpen: ((URL) -> Void)?

    @State private var isExpanded: Bool
    @State private var displayMode: AISourcesDisplayMode

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.openURL) private var openURL

    public init(
        sources: [AICitationSource],
        initiallyExpanded: Bool = false,
        displayMode: AISourcesDisplayMode = .list,
        onOpen: ((URL) -> Void)? = nil
    ) {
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
            DisclosureGroup(isExpanded: $isExpanded) {
                VStack(alignment: .leading, spacing: 8) {
                    if domainGroups.count > 1 {
                        Picker("Arrange Sources", selection: $displayMode) {
                            ForEach(AISourcesDisplayMode.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        .aiSegmentedPickerStyle()
                        .labelsHidden()
                    }
                    if displayMode == .byDomain, domainGroups.count > 1 {
                        ForEach(domainGroups) { group in
                            Text(group.domain)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(theme.muted)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(group.sources) { sourceRow($0) }
                        }
                    } else {
                        ForEach(uniqueSources) { sourceRow($0) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
            } label: {
                Label {
                    Text(summaryText).multilineTextAlignment(.leading)
                } icon: {
                    Image(systemName: AIIconName.bookOpen.systemName)
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(theme.muted)
            }
            .aiDisclosureStyle()
        }
    }

    private func sourceRow(_ source: AICitationSource) -> some View {
        let number = (uniqueSources.firstIndex { $0.id == source.id } ?? 0) + 1
        return Button {
            if let onOpen { onOpen(source.url) } else { openURL(source.url) }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(number).")
                    .monospacedDigit()
                    .foregroundStyle(theme.muted)
                VStack(alignment: .leading, spacing: 2) {
                    Text(source.title).foregroundStyle(theme.accent)
                    Text(source.domain).font(.caption).foregroundStyle(theme.muted)
                    if !source.snippet.isEmpty {
                        Text(source.snippet).font(.caption).foregroundStyle(theme.muted)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.footnote)
            .frame(minHeight: theme.minimumInteractiveSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Source \(number): \(source.title), \(source.domain)")
        .accessibilityHint("Opens the cited source")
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
