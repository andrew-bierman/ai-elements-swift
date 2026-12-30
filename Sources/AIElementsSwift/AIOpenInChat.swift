import SwiftUI

/// A host-configured external or deep-link AI chat destination for `AIOpenInChat`.
public struct AIChatHandoffTarget: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let baseURL: URL
    public let queryParameter: String
    public let icon: AIIconName
    public let subtitle: String?

    public init(
        id: String? = nil,
        name: String,
        baseURL: URL,
        queryParameter: String = "q",
        icon: AIIconName = .arrowUpRight,
        subtitle: String? = nil
    ) {
        self.id = id ?? name.lowercased()
        self.name = name
        self.baseURL = baseURL
        self.queryParameter = queryParameter
        self.icon = icon
        self.subtitle = subtitle
    }
}

/// Pure, unit-testable URL construction and scheme safety validator for `AIOpenInChat`.
public enum AIOpenInChatLinkBuilder {
    /// Allows `http` and `https` plus any host-approved custom deep-link schemes.
    /// Rejects dangerous schemes such as `javascript`, `data`, or `file`.
    public static func isAllowedScheme(
        _ scheme: String?,
        allowedCustomSchemes: Set<String> = []
    ) -> Bool {
        guard let scheme = scheme?.lowercased(), !scheme.isEmpty else { return false }
        if scheme == "http" || scheme == "https" { return true }
        let blocked: Set<String> = ["javascript", "data", "file", "vbscript"]
        guard !blocked.contains(scheme) else { return false }
        return allowedCustomSchemes.map { $0.lowercased() }.contains(scheme)
    }

    /// Combines a prompt with optional context and trims/bounds length cleanly.
    public static func combinedPrompt(
        prompt: String,
        context: String? = nil,
        maxLength: Int = 4_000
    ) -> String {
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedContext = context?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let merged: String
        if trimmedPrompt.isEmpty {
            merged = trimmedContext
        } else if trimmedContext.isEmpty {
            merged = trimmedPrompt
        } else {
            merged = "\(trimmedPrompt)\n\n\(trimmedContext)"
        }
        let cap = max(maxLength, 1)
        guard merged.count > cap else { return merged }
        return String(merged.prefix(cap))
    }

    /// Builds a safe handoff URL for `target` with encoded prompt query parameter,
    /// preserving any existing query parameters on `target.baseURL`.
    public static func buildURL(
        target: AIChatHandoffTarget,
        prompt: String,
        context: String? = nil,
        maxPromptLength: Int = 4_000,
        allowedCustomSchemes: Set<String> = []
    ) -> URL? {
        guard isAllowedScheme(target.baseURL.scheme, allowedCustomSchemes: allowedCustomSchemes),
              var components = URLComponents(url: target.baseURL, resolvingAgainstBaseURL: false)
        else {
            return nil
        }

        if components.scheme?.lowercased() == "http" || components.scheme?.lowercased() == "https" {
            guard let host = components.host, !host.isEmpty else { return nil }
        }

        let payload = combinedPrompt(prompt: prompt, context: context, maxLength: maxPromptLength)
        if !payload.isEmpty && !target.queryParameter.isEmpty {
            var items = components.queryItems ?? []
            items.removeAll { $0.name == target.queryParameter }
            items.append(URLQueryItem(name: target.queryParameter, value: payload))
            components.queryItems = items
        }

        return components.url
    }
}

/// Liquid Glass handoff control that opens a prompt and optional context in
/// host-configured AI chat destinations using validated deep links.
public struct AIOpenInChat: View {
    private let prompt: String
    private let context: String?
    private let targets: [AIChatHandoffTarget]
    private let label: String?
    private let allowedCustomSchemes: Set<String>
    private let onOpen: ((AIChatHandoffTarget, URL) -> Void)?

    @State private var isPresented = false
    @State private var isCopied = false
    @State private var actionTrigger = 0
    @State private var copyTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.openURL) private var openURL
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 13
    @ScaledMetric(relativeTo: .body) private var cornerRadius: CGFloat = 22

    public init(
        prompt: String,
        context: String? = nil,
        targets: [AIChatHandoffTarget],
        label: String? = nil,
        allowedCustomSchemes: Set<String> = [],
        onOpen: ((AIChatHandoffTarget, URL) -> Void)? = nil
    ) {
        self.prompt = prompt
        self.context = context
        self.targets = targets
        self.label = label
        self.allowedCustomSchemes = allowedCustomSchemes
        self.onOpen = onOpen
    }

    private struct ResolvedTarget: Identifiable {
        let target: AIChatHandoffTarget
        let url: URL
        var id: String { target.id }
    }

    private var resolvedTargets: [ResolvedTarget] {
        targets.compactMap { target in
            guard let url = AIOpenInChatLinkBuilder.buildURL(
                target: target,
                prompt: prompt,
                context: context,
                allowedCustomSchemes: allowedCustomSchemes
            ) else { return nil }
            return ResolvedTarget(target: target, url: url)
        }
    }

    public var body: some View {
        if let single = resolvedTargets.first, resolvedTargets.count == 1 {
            Button {
                open(target: single.target, url: single.url)
            } label: {
                pillLabel(text: label ?? "Open in \(single.target.name)", icon: single.target.icon)
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: actionTrigger)
            .accessibilityLabel(label ?? "Open in \(single.target.name)")
            .accessibilityHint("Opens this prompt in \(single.target.name)")
        } else if resolvedTargets.count > 1 {
            Button {
                actionTrigger += 1
                isPresented.toggle()
            } label: {
                pillLabel(text: label ?? "Open in…", icon: .arrowUpRight)
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: actionTrigger)
            .sensoryFeedback(.success, trigger: copyTrigger)
            .accessibilityLabel(label ?? "Open in external chat")
            .accessibilityHint("Choose an AI chat destination")
            .aiPopover(isPresented: $isPresented) {
                popoverContent
            }
            .onDisappear { resetTask?.cancel() }
        }
    }

    private func pillLabel(text: String, icon: AIIconName) -> some View {
        HStack(spacing: 6) {
            AIIcon(icon, size: iconSize)
                .foregroundStyle(theme.accent)
            Text(text)
                .font(.footnote.weight(.medium))
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: theme.minimumInteractiveSize)
        .liquidGlassSurface(style: .interactive, cornerRadius: cornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(theme.border, lineWidth: 0.75)
        )
        .contentShape(Rectangle())
    }

    private var popoverContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Open prompt in")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.muted)
                .padding(.horizontal, 8)

            ForEach(resolvedTargets) { entry in
                Button {
                    isPresented = false
                    open(target: entry.target, url: entry.url)
                } label: {
                    HStack(spacing: 10) {
                        AIIcon(entry.target.icon, size: 14)
                            .foregroundStyle(theme.accent)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(entry.target.name)
                                .font(.callout.weight(.medium))
                                .foregroundStyle(.primary)
                            if let subtitle = entry.target.subtitle, !subtitle.isEmpty {
                                Text(subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(theme.muted)
                            }
                        }
                        Spacer(minLength: 8)
                        AIIcon(.arrowUpRight, size: 12)
                            .foregroundStyle(theme.muted)
                    }
                    .padding(.horizontal, 10)
                    .frame(minHeight: theme.minimumInteractiveSize)
                    .background(theme.surface, in: RoundedRectangle(cornerRadius: 10))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open in \(entry.target.name)")
            }

            Divider().overlay(theme.border)

            Button(action: copyPrompt) {
                HStack(spacing: 8) {
                    AIIcon(isCopied ? .check : .copy, size: 13)
                        .foregroundStyle(isCopied ? theme.accent : theme.muted)
                    Text(isCopied ? "Prompt copied" : "Copy prompt")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(isCopied ? theme.accent : .primary)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .frame(minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Copy prompt")
        }
        .padding(12)
        .frame(minWidth: 240)
    }

    private func open(target: AIChatHandoffTarget, url: URL) {
        actionTrigger += 1
        if let onOpen {
            onOpen(target, url)
        } else {
            openURL(url)
        }
    }

    private func copyPrompt() {
        let payload = AIOpenInChatLinkBuilder.combinedPrompt(prompt: prompt, context: context)
        AIPasteboard.copy(payload)
        copyTrigger += 1
        isCopied = true
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            isCopied = false
        }
    }
}

#if DEBUG
#Preview("Open in chat handoff") {
    VStack(alignment: .leading, spacing: 16) {
        AIOpenInChat(
            prompt: "Review this Liquid Glass implementation for accessibility.",
            targets: [
                AIChatHandoffTarget(
                    name: "Claude",
                    baseURL: URL(string: "https://claude.ai/new")!,
                    subtitle: "Continue in Claude"
                ),
                AIChatHandoffTarget(
                    name: "ChatGPT",
                    baseURL: URL(string: "https://chatgpt.com/")!,
                    subtitle: "Continue in ChatGPT"
                )
            ],
            onOpen: { _, _ in }
        )
        AIOpenInChat(
            prompt: "Summarize this snippet.",
            targets: [
                AIChatHandoffTarget(
                    name: "Perplexity",
                    baseURL: URL(string: "https://www.perplexity.ai/search")!
                )
            ],
            onOpen: { _, _ in }
        )
    }
    .padding(24)
    .frame(width: 360)
}
#endif
