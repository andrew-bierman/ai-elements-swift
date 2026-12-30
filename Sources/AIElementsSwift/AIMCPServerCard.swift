import SwiftUI

/// Connection health for a host-managed Model Context Protocol (MCP) server.
public enum AIMCPConnectionState: String, CaseIterable, Equatable, Hashable, Sendable {
    case connected
    case connecting
    case degraded
    case disconnected
    case authRequired

    public var label: String {
        switch self {
        case .connected: "Connected"
        case .connecting: "Connecting"
        case .degraded: "Degraded"
        case .disconnected: "Disconnected"
        case .authRequired: "Sign-in required"
        }
    }

    public var needsAttention: Bool {
        switch self {
        case .degraded, .disconnected, .authRequired: true
        case .connected, .connecting: false
        }
    }

    public var systemImage: String {
        switch self {
        case .connected: "checkmark.circle.fill"
        case .connecting: "circle.dashed"
        case .degraded: "exclamationmark.triangle.fill"
        case .disconnected: "xmark.circle.fill"
        case .authRequired: "key.fill"
        }
    }
}

/// Transport protocol used by an MCP server.
public enum AIMCPTransport: String, CaseIterable, Equatable, Hashable, Sendable {
    case stdio
    case streamableHTTP
    case sse

    public var label: String {
        switch self {
        case .stdio: "stdio"
        case .streamableHTTP: "HTTP"
        case .sse: "SSE"
        }
    }
}

/// Host-declared safety tier for an MCP tool.
public enum AIMCPToolRisk: String, CaseIterable, Equatable, Hashable, Sendable {
    case readOnly
    case write
    case destructive

    public var label: String {
        switch self {
        case .readOnly: "Read-only"
        case .write: "Write"
        case .destructive: "Destructive"
        }
    }
}

/// Descriptor for a single tool exposed by an MCP server.
public struct AIMCPToolDescriptor: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let summary: String?
    public let risk: AIMCPToolRisk
    public let isEnabled: Bool

    public init(
        id: String? = nil,
        name: String,
        summary: String? = nil,
        risk: AIMCPToolRisk = .readOnly,
        isEnabled: Bool = true
    ) {
        self.id = id ?? name
        self.name = name
        self.summary = summary
        self.risk = risk
        self.isEnabled = isEnabled
    }
}

/// Host-supplied MCP server descriptor rendered by `AIMCPServerCard` and `AIMCPServerList`.
public struct AIMCPServerDescriptor: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let endpoint: String
    public let transport: AIMCPTransport
    public let state: AIMCPConnectionState
    public let latencyMs: Int?
    public let tools: [AIMCPToolDescriptor]
    public let statusDetail: String?

    public init(
        id: String,
        name: String,
        endpoint: String,
        transport: AIMCPTransport = .streamableHTTP,
        state: AIMCPConnectionState = .connected,
        latencyMs: Int? = nil,
        tools: [AIMCPToolDescriptor] = [],
        statusDetail: String? = nil
    ) {
        self.id = id
        self.name = name
        self.endpoint = endpoint
        self.transport = transport
        self.state = state
        if let latencyMs, latencyMs >= 0 {
            self.latencyMs = latencyMs
        } else {
            self.latencyMs = nil
        }
        self.tools = tools
        self.statusDetail = statusDetail
    }

    /// Count of enabled tools advertised by this server.
    public var enabledToolCount: Int {
        tools.filter { $0.isEnabled }.count
    }
}

/// Filter presets for `AIMCPServerList`.
public enum AIMCPServerFilterMode: String, CaseIterable, Equatable, Sendable {
    case all
    case needsAttention
    case connected

    public var label: String {
        switch self {
        case .all: "All"
        case .needsAttention: "Needs attention"
        case .connected: "Connected"
        }
    }
}

/// Aggregated MCP server fleet health rollup.
public struct AIMCPFleetSummary: Equatable, Sendable {
    public let totalServers: Int
    public let connectedCount: Int
    public let attentionCount: Int
    public let totalTools: Int
    public let enabledTools: Int

    public init(
        totalServers: Int,
        connectedCount: Int,
        attentionCount: Int,
        totalTools: Int,
        enabledTools: Int
    ) {
        self.totalServers = totalServers
        self.connectedCount = connectedCount
        self.attentionCount = attentionCount
        self.totalTools = totalTools
        self.enabledTools = enabledTools
    }
}

/// Pure, unit-testable fleet summary, server/tool filtering, and formatting helpers for MCP views.
public enum AIMCPFleetHelper {
    public static func summarize(_ servers: [AIMCPServerDescriptor]) -> AIMCPFleetSummary {
        var connected = 0
        var attention = 0
        var totalTools = 0
        var enabledTools = 0
        for server in servers {
            if server.state == .connected { connected += 1 }
            if server.state.needsAttention { attention += 1 }
            totalTools += server.tools.count
            enabledTools += server.enabledToolCount
        }
        return AIMCPFleetSummary(
            totalServers: servers.count,
            connectedCount: connected,
            attentionCount: attention,
            totalTools: totalTools,
            enabledTools: enabledTools
        )
    }

    /// Filters servers by mode and query (matching server name, endpoint, or exposed tool names),
    /// ordering attention-needed servers first.
    public static func filter(
        _ servers: [AIMCPServerDescriptor],
        mode: AIMCPServerFilterMode = .all,
        query: String = ""
    ) -> [AIMCPServerDescriptor] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let matched = servers.filter { server in
            switch mode {
            case .all: break
            case .needsAttention:
                guard server.state.needsAttention else { return false }
            case .connected:
                guard server.state == .connected else { return false }
            }
            guard !trimmed.isEmpty else { return true }
            if server.name.lowercased().contains(trimmed) { return true }
            if server.endpoint.lowercased().contains(trimmed) { return true }
            return server.tools.contains {
                $0.name.lowercased().contains(trimmed)
                    || ($0.summary?.lowercased().contains(trimmed) ?? false)
            }
        }

        return matched.sorted { lhs, rhs in
            if lhs.state.needsAttention != rhs.state.needsAttention {
                return lhs.state.needsAttention
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    /// Formats latency in milliseconds or seconds using exact integer tenths (half-up).
    public static func formatLatency(_ latencyMs: Int?) -> String? {
        guard let latencyMs, latencyMs >= 0 else { return nil }
        if latencyMs >= 1_000 {
            let tenths = (latencyMs + 50) / 100
            return "\(tenths / 10).\(tenths % 10)s"
        }
        return "\(latencyMs)ms"
    }
}

/// Expandable Liquid Glass MCP server health and tool-capability card.
public struct AIMCPServerCard: View {
    private let server: AIMCPServerDescriptor
    private let onReconnect: ((AIMCPServerDescriptor) -> Void)?
    private let onToggleTool: ((AIMCPServerDescriptor, AIMCPToolDescriptor) -> Void)?

    @State private var isExpanded: Bool
    @State private var toolQuery = ""
    @State private var interactionTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 12
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 13

    public init(
        _ server: AIMCPServerDescriptor,
        initiallyExpanded: Bool = false,
        onReconnect: ((AIMCPServerDescriptor) -> Void)? = nil,
        onToggleTool: ((AIMCPServerDescriptor, AIMCPToolDescriptor) -> Void)? = nil
    ) {
        self.server = server
        self.onReconnect = onReconnect
        self.onToggleTool = onToggleTool
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    private var visibleTools: [AIMCPToolDescriptor] {
        let trimmed = toolQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return server.tools }
        return server.tools.filter {
            $0.name.lowercased().contains(trimmed)
                || ($0.summary?.lowercased().contains(trimmed) ?? false)
        }
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                if let detail = server.statusDetail, !detail.isEmpty {
                    Divider().overlay(theme.border)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(server.state.needsAttention ? .orange : theme.muted)
                        .padding(.horizontal, padding)
                        .padding(.vertical, 8)
                }
                if isExpanded && !server.tools.isEmpty {
                    Divider().overlay(theme.border)
                    toolsSection
                }
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(server.state.needsAttention ? Color.orange.opacity(0.45) : theme.border, lineWidth: 1)
            )
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: isExpanded)
        .sensoryFeedback(.selection, trigger: interactionTrigger)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(server.name), \(server.state.label)")
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button {
                guard !server.tools.isEmpty else { return }
                interactionTrigger += 1
                isExpanded.toggle()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: server.state.systemImage)
                        .font(.system(size: iconSize + 1, weight: .semibold))
                        .foregroundStyle(stateColor)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(server.name)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text(server.transport.label)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(theme.muted)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(theme.surface, in: Capsule())
                        }
                        Text(server.endpoint)
                            .font(.caption2.monospaced())
                            .foregroundStyle(theme.muted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    Spacer(minLength: 6)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(server.enabledToolCount)/\(server.tools.count) tools")
                            .font(.caption2.monospacedDigit().weight(.medium))
                            .foregroundStyle(.primary)
                        if let latency = AIMCPFleetHelper.formatLatency(server.latencyMs) {
                            Text(latency)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(theme.muted)
                        }
                    }

                    if !server.tools.isEmpty {
                        AIIcon(isExpanded ? .chevronUp : .chevronDown, size: 12)
                            .foregroundStyle(theme.muted)
                            .accessibilityHidden(true)
                    }
                }
                .frame(minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(server.name), \(server.state.label), \(server.enabledToolCount) of \(server.tools.count) tools enabled")
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

            if let onReconnect {
                Button {
                    interactionTrigger += 1
                    onReconnect(server)
                } label: {
                    AIIcon(.rotateCcw, size: iconSize)
                        .foregroundStyle(server.state.needsAttention ? theme.accent : theme.muted)
                        .frame(
                            minWidth: theme.minimumInteractiveSize,
                            minHeight: theme.minimumInteractiveSize
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Reconnect \(server.name)")
            }
        }
        .padding(.leading, padding)
        .padding(.trailing, 4)
    }

    private var toolsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if server.tools.count >= 5 {
                HStack(spacing: 6) {
                    AIIcon(.search, size: 12)
                        .foregroundStyle(theme.muted)
                    TextField("Filter tools…", text: $toolQuery)
                        .aiPlainTextFieldStyle()
                        .font(.caption)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
            }

            LazyVStack(spacing: 4) {
                ForEach(visibleTools) { tool in
                    toolRow(tool)
                }
            }
        }
        .padding(padding)
    }

    private func toolRow(_ tool: AIMCPToolDescriptor) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(tool.name)
                        .font(.caption.monospaced().weight(.medium))
                        .foregroundStyle(tool.isEnabled ? .primary : theme.muted)
                        .lineLimit(1)
                    Text(tool.risk.label)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(riskColor(tool.risk))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(riskColor(tool.risk).opacity(0.12), in: Capsule())
                }
                if let summary = tool.summary, !summary.isEmpty {
                    Text(summary)
                        .font(.caption2)
                        .foregroundStyle(theme.muted)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 6)

            if let onToggleTool {
                Button {
                    interactionTrigger += 1
                    onToggleTool(server, tool)
                } label: {
                    Text(tool.isEnabled ? "Enabled" : "Disabled")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(tool.isEnabled ? theme.accent : theme.muted)
                        .padding(.horizontal, 8)
                        .frame(minHeight: theme.minimumInteractiveSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(tool.isEnabled ? "Disable" : "Enable") \(tool.name)")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(theme.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
    }

    private var stateColor: Color {
        switch server.state {
        case .connected: .green
        case .connecting: theme.accent
        case .degraded, .authRequired: .orange
        case .disconnected: .red
        }
    }

    private func riskColor(_ risk: AIMCPToolRisk) -> Color {
        switch risk {
        case .readOnly: .green
        case .write: .orange
        case .destructive: .red
        }
    }
}

/// Filterable fleet overview of host-configured MCP servers.
public struct AIMCPServerList: View {
    private let title: String
    private let servers: [AIMCPServerDescriptor]
    private let summary: AIMCPFleetSummary
    private let onReconnect: ((AIMCPServerDescriptor) -> Void)?
    private let onToggleTool: ((AIMCPServerDescriptor, AIMCPToolDescriptor) -> Void)?

    @State private var mode: AIMCPServerFilterMode = .all
    @State private var searchQuery = ""
    @State private var filterTrigger = 0

    @Environment(\.aiElementsTheme) private var theme

    public init(
        title: String = "MCP Servers",
        servers: [AIMCPServerDescriptor],
        onReconnect: ((AIMCPServerDescriptor) -> Void)? = nil,
        onToggleTool: ((AIMCPServerDescriptor, AIMCPToolDescriptor) -> Void)? = nil
    ) {
        self.title = title
        self.servers = servers
        self.summary = AIMCPFleetHelper.summarize(servers)
        self.onReconnect = onReconnect
        self.onToggleTool = onToggleTool
    }

    private var filteredServers: [AIMCPServerDescriptor] {
        AIMCPFleetHelper.filter(servers, mode: mode, query: searchQuery)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.headline)
                Spacer()
                Text("\(summary.connectedCount)/\(summary.totalServers) online · \(summary.enabledTools) tools")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(theme.muted)
            }

            HStack(spacing: 6) {
                ForEach(AIMCPServerFilterMode.allCases, id: \.self) { option in
                    let isSelected = mode == option
                    Button {
                        filterTrigger += 1
                        mode = option
                    } label: {
                        Text(label(for: option))
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .frame(minHeight: theme.minimumInteractiveSize)
                            .foregroundStyle(isSelected ? theme.accent : theme.muted)
                            .background(
                                isSelected ? theme.accent.opacity(0.14) : theme.surface,
                                in: Capsule()
                            )
                            .overlay(
                                Capsule().stroke(isSelected ? theme.accent.opacity(0.45) : theme.border, lineWidth: 1)
                            )
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                }
            }

            if servers.count >= 4 {
                HStack(spacing: 8) {
                    AIIcon(.search, size: 13)
                        .foregroundStyle(theme.muted)
                    TextField("Search servers or tools…", text: $searchQuery)
                        .aiPlainTextFieldStyle()
                        .font(.footnote)
                }
                .padding(.horizontal, 12)
                .frame(minHeight: theme.minimumInteractiveSize)
                .liquidGlassSurface(cornerRadius: 12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))
            }

            if filteredServers.isEmpty {
                Text("No matching MCP servers")
                    .font(.footnote)
                    .foregroundStyle(theme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(filteredServers) { server in
                        AIMCPServerCard(
                            server,
                            onReconnect: onReconnect,
                            onToggleTool: onToggleTool
                        )
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: filterTrigger)
    }

    private func label(for option: AIMCPServerFilterMode) -> String {
        switch option {
        case .all: "All (\(summary.totalServers))"
        case .needsAttention: "Attention (\(summary.attentionCount))"
        case .connected: "Connected (\(summary.connectedCount))"
        }
    }
}

#if DEBUG
#Preview("MCP server list") {
    ScrollView {
        AIMCPServerList(
            servers: [
                AIMCPServerDescriptor(
                    id: "github",
                    name: "GitHub",
                    endpoint: "https://api.githubcopilot.com/mcp/",
                    transport: .streamableHTTP,
                    state: .connected,
                    latencyMs: 84,
                    tools: [
                        AIMCPToolDescriptor(name: "list_pull_requests", summary: "List open pull requests", risk: .readOnly),
                        AIMCPToolDescriptor(name: "merge_pull_request", summary: "Squash merge a PR", risk: .write),
                        AIMCPToolDescriptor(name: "delete_branch", summary: "Delete remote ref", risk: .destructive, isEnabled: false)
                    ]
                ),
                AIMCPServerDescriptor(
                    id: "linear",
                    name: "Linear",
                    endpoint: "https://mcp.linear.app/sse",
                    transport: .sse,
                    state: .authRequired,
                    statusDetail: "OAuth token expired — re-authenticate to restore issue tools."
                )
            ],
            onReconnect: { _ in },
            onToggleTool: { _, _ in }
        )
        .padding(16)
    }
    .frame(width: 440, height: 500)
}
#endif
