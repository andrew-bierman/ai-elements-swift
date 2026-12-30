import SwiftUI

/// A source behind an inline citation. The host supplies the title, URL,
/// and snippet; the domain is always derived from the URL, never typed
/// separately, so the two can never disagree.
public struct AICitationSource: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let url: URL
    public let snippet: String

    public init(id: String? = nil, title: String, url: URL, snippet: String) {
        self.id = id ?? url.absoluteString
        self.title = title
        self.url = url
        self.snippet = snippet
    }

    /// Host without a leading `www.`, lower-cased. Falls back to the full
    /// URL string when the URL has no host (e.g. a relative URL).
    public var domain: String { Self.domain(for: url) }

    public static func domain(for url: URL) -> String {
        guard let host = url.host, !host.isEmpty else { return url.absoluteString }
        let lowered = host.lowercased()
        return lowered.hasPrefix("www.") ? String(lowered.dropFirst(4)) : lowered
    }

    public static func isValid(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return false }
        return url.host?.isEmpty == false
    }

    /// Citation numbers are 1-based; zero and negatives clamp to 1.
    public static func normalizedNumber(_ number: Int) -> Int { max(1, number) }

    public static func label(for number: Int) -> String { "[\(normalizedNumber(number))]" }
}

/// Inline numbered citation pill (`[1]`, `[2]`, …) with a source popover.
///
/// Tapping the pill shows the source title, derived domain, snippet, and
/// an open-link action. The action calls `onOpen` when supplied, otherwise
/// the environment `openURL`. The pill itself stays compact enough for
/// inline prose; the popover carries the 44 pt targets.
public struct AICitation: View {
    private let number: Int
    private let source: AICitationSource
    private let onOpen: ((URL) -> Void)?
    @State private var isPresented: Bool
    @State private var openCount = 0
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 13
    @ScaledMetric(relativeTo: .caption) private var padding: CGFloat = 6

    public init(number: Int, source: AICitationSource, onOpen: ((URL) -> Void)? = nil,
                initiallyPresented: Bool = false) {
        self.number = Self.normalizedNumber(number)
        self.source = source
        self.onOpen = onOpen
        _isPresented = State(initialValue: initiallyPresented)
    }

    public init(number: Int, title: String, url: URL, snippet: String,
                onOpen: ((URL) -> Void)? = nil, initiallyPresented: Bool = false) {
        self.init(number: number,
                  source: AICitationSource(title: title, url: url, snippet: snippet),
                  onOpen: onOpen, initiallyPresented: initiallyPresented)
    }

    nonisolated public static func normalizedNumber(_ number: Int) -> Int { AICitationSource.normalizedNumber(number) }
    nonisolated public static func label(for number: Int) -> String { AICitationSource.label(for: number) }

    public var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            Text(Self.label(for: number))
                .font(.caption.weight(.semibold)).monospaced()
                .padding(.horizontal, padding)
                .padding(.vertical, 3)
                .frame(minWidth: 28, minHeight: 28)
                .liquidGlassSurface(style: .interactive, cornerRadius: 999)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isPresented)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isPresented)
        .aiRectBoundsPopover(isPresented: $isPresented) {
            sourceDetail
        }
        .accessibilityLabel("Citation \(number): \(source.title)")
        .accessibilityHint("Show source details")
        .accessibilityValue(source.domain)
        .accessibilityAddTraits(.isButton)
    }

    private var sourceDetail: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                AIIcon(.bookOpen, size: iconSize).foregroundStyle(theme.muted)
                Text("Source \(number)").font(.caption.weight(.semibold)).foregroundStyle(theme.muted)
                Spacer()
                Button {
                    isPresented = false
                } label: {
                    AIIcon(.x, size: iconSize)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close source")
            }
            Text(source.title).font(.callout.weight(.semibold)).lineLimit(2)
            HStack(spacing: 6) {
                AIIcon(.globe, size: iconSize).foregroundStyle(theme.muted)
                Text(source.domain).font(.caption).foregroundStyle(theme.muted)
                    .lineLimit(1).truncationMode(.middle)
                Spacer()
                Button {
                    openSource()
                } label: {
                    HStack(spacing: 4) {
                        AIIcon(.arrowUpRight, size: iconSize)
                        Text("Open").font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(theme.accent.opacity(0.12), in: Capsule())
                    .foregroundStyle(theme.accent)
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.selection, trigger: openCount)
                .accessibilityLabel("Open source: \(source.domain)")
                .accessibilityHint("Open the source link")
            }
            Text(source.snippet).font(.footnote).fixedSize(horizontal: false, vertical: true)
            Text(source.url.absoluteString).font(.caption2).foregroundStyle(theme.muted)
                .lineLimit(1).truncationMode(.middle)
        }
        .padding(16)
        .liquidGlassSurface(style: .regular, cornerRadius: theme.glassCornerRadius)
        .frame(maxWidth: 340)
        .accessibilityElement(children: .contain)
    }

    private func openSource() {
        openCount += 1
        if let onOpen {
            onOpen(source.url)
        } else {
            openURL(source.url)
        }
    }
}

#if DEBUG
#Preview("Citations") {
    VStack(alignment: .leading, spacing: 16) {
        Text("The team agreed to launch Friday after the final review. ")
            + Text("[1]").font(.caption.weight(.semibold))
        HStack(spacing: 8) {
            AICitation(number: 1, title: "Launch planning — meeting notes",
                       url: URL(string: "https://www.example.com/launch-planning")!,
                       snippet: "Let's launch Friday once the final review is complete.",
                       onOpen: { _ in })
            AICitation(number: 2, title: "Release checklist",
                       url: URL(string: "https://docs.example.org/checklist")!,
                       snippet: "Confirm the rollback plan before tagging the release.",
                       onOpen: { _ in })
        }
        AICitation(number: 3, title: "Design review transcript",
                   url: URL(string: "https://example.com/design-review")!,
                   snippet: "The new context meter should warn before the window fills.",
                   onOpen: { _ in })
    }
    .padding(24)
    .frame(width: 420)
}
#endif
