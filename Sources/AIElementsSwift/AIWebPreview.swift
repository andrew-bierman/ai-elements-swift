import SwiftUI

/// The device width a web preview simulates.
public enum AIWebPreviewViewport: String, Equatable, Sendable, CaseIterable {
    case desktop
    case tablet
    case mobile

    public var label: String {
        switch self {
        case .desktop: "Desktop"
        case .tablet: "Tablet"
        case .mobile: "Mobile"
        }
    }

    public var symbolName: String {
        switch self {
        case .desktop: "display"
        case .tablet: "ipad"
        case .mobile: "iphone"
        }
    }

    /// The simulated width in points; `nil` means "fill the available width".
    public var width: CGFloat? {
        switch self {
        case .desktop: nil
        case .tablet: 768
        case .mobile: 390
        }
    }

    /// The width to lay out in, never wider than the space available.
    public func resolvedWidth(available: CGFloat) -> CGFloat {
        guard let width else { return available }
        return min(width, available)
    }
}

/// Pure URL presentation helpers for the preview's address bar.
public enum AIWebPreviewAddress {
    /// A compact, human-friendly form: no scheme, no leading "www.", no trailing slash.
    public static func displayString(for url: URL?) -> String {
        guard let url else { return "No page" }
        guard let host = url.host else { return url.absoluteString }
        let trimmedHost = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        var result = trimmedHost
        if let port = url.port { result += ":\(port)" }
        let path = url.path
        if path != "/" && !path.isEmpty { result += path }
        if let query = url.query { result += "?\(query)" }
        return result
    }

    /// Whether the page is served over HTTPS.
    public static func isSecure(_ url: URL?) -> Bool {
        url?.scheme?.lowercased() == "https"
    }

    /// Only web URLs can be opened in the browser from the preview.
    public static func canOpen(_ url: URL?) -> Bool {
        guard let scheme = url?.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }
}

/// A responsive preview frame with an address bar, viewport toggle and
/// reload / open controls.
///
/// The view does not load pages itself: pass a web view (or any content) as
/// the content builder. Reload rebuilds that content, so a fresh web view
/// loads the URL again.
public struct AIWebPreview<Content: View>: View {
    private let url: URL?
    private let content: () -> Content
    private let onReload: () -> Void

    @State private var viewport: AIWebPreviewViewport
    @State private var reloadToken = 0
    @State private var viewportTrigger = 0
    @State private var isAddressCopied = false
    @State private var copyTrigger = 0
    @State private var copyResetTask: Task<Void, Never>?
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 13
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 10

    public init(
        url: URL?,
        viewport: AIWebPreviewViewport = .desktop,
        onReload: @escaping () -> Void = {},
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.url = url
        self.onReload = onReload
        self.content = content
        _viewport = State(initialValue: viewport)
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(spacing: 0) {
                toolbar
                Rectangle().fill(theme.border).frame(height: 1)
                GeometryReader { proxy in
                    content()
                        .id(reloadToken)
                        .frame(width: viewport.resolvedWidth(available: proxy.size.width), height: proxy.size.height)
                        .frame(maxWidth: .infinity)
                        .clipped()
                }
                .background(theme.surface.opacity(0.45))
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .clipShape(RoundedRectangle(cornerRadius: theme.glassCornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: viewport)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: reloadToken)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .onDisappear { copyResetTask?.cancel() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Web preview")
    }

    private var toolbar: some View {
        HStack(spacing: 6) {
            iconButton("arrow.clockwise", label: "Reload", hint: "Reloads the preview") {
                reloadToken += 1
                onReload()
            }
            addressBar
            viewportPicker
            if let url {
                iconButton(
                    isAddressCopied ? "checkmark" : "doc.on.doc",
                    label: isAddressCopied ? "URL copied" : "Copy URL",
                    hint: "Copies the preview address",
                    tint: isAddressCopied ? .green : theme.muted
                ) {
                    AIPasteboard.copy(url.absoluteString)
                    copyTrigger += 1
                    isAddressCopied = true
                    copyResetTask?.cancel()
                    copyResetTask = Task { @MainActor in
                        try? await Task.sleep(for: .seconds(1.5))
                        if !Task.isCancelled { isAddressCopied = false }
                    }
                }
            }
            iconButton("arrow.up.right.square", label: "Open in browser", hint: "Opens the page in your browser") {
                if let url { openURL(url) }
            }
            .disabled(!AIWebPreviewAddress.canOpen(url))
        }
        .padding(.horizontal, padding)
        .frame(minHeight: theme.minimumInteractiveSize)
    }

    private var addressBar: some View {
        HStack(spacing: 6) {
            Image(systemName: AIWebPreviewAddress.isSecure(url) ? "lock.fill" : "globe")
                .font(.system(size: 11))
                .foregroundStyle(theme.muted)
                .accessibilityHidden(true)
            Text(AIWebPreviewAddress.displayString(for: url))
                .font(.footnote)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Address")
        .accessibilityValue(url?.absoluteString ?? "No page")
    }

    private var viewportPicker: some View {
        HStack(spacing: 2) {
            ForEach(AIWebPreviewViewport.allCases, id: \.self) { option in
                let isSelected = viewport == option
                Button {
                    viewport = option
                    viewportTrigger += 1
                } label: {
                    Image(systemName: option.symbolName)
                        .font(.system(size: iconSize, weight: .medium))
                        .frame(width: theme.minimumInteractiveSize, height: theme.minimumInteractiveSize)
                        .background(isSelected ? theme.accent.opacity(0.14) : Color.clear, in: Capsule())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(isSelected ? theme.accent : theme.muted)
                .accessibilityLabel(option.label)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .sensoryFeedback(.selection, trigger: viewportTrigger)
    }

    private func iconButton(
        _ symbol: String,
        label: String,
        hint: String,
        tint: Color? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: iconSize, weight: .medium))
                .frame(width: theme.minimumInteractiveSize, height: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(tint ?? theme.accent)
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }
}

public extension AIWebPreview where Content == AIWebPreviewPlaceholder {
    /// A preview with a placeholder body, for hosts that only need the chrome.
    init(url: URL?, viewport: AIWebPreviewViewport = .desktop, onReload: @escaping () -> Void = {}) {
        self.init(url: url, viewport: viewport, onReload: onReload) { AIWebPreviewPlaceholder(url: url) }
    }
}

/// The default body of `AIWebPreview` when the host supplies no web view.
public struct AIWebPreviewPlaceholder: View {
    let url: URL?
    @Environment(\.aiElementsTheme) private var theme

    public init(url: URL?) { self.url = url }

    public var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "globe").font(.largeTitle).foregroundStyle(theme.muted)
            Text(AIWebPreviewAddress.displayString(for: url)).font(.footnote).foregroundStyle(theme.muted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Web preview") {
    AIWebPreview(url: URL(string: "https://www.example.com/docs?page=1"))
        .frame(width: 560, height: 420)
        .padding(24)
}
#endif
