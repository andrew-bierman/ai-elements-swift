import SwiftUI

/// Semantic node category rendered inside `AIWorkflowCanvas`.
public enum AIWorkflowNodeKind: String, Equatable, Hashable, Sendable, CaseIterable {
    case trigger
    case agent
    case tool
    case condition
    case output

    public var label: String {
        switch self {
        case .trigger: "Trigger"
        case .agent: "Agent"
        case .tool: "Tool"
        case .condition: "Condition"
        case .output: "Output"
        }
    }

    public var iconName: AIIconName {
        switch self {
        case .trigger: .arrowRight
        case .agent: .brain
        case .tool: .wrench
        case .condition: .slidersHorizontal
        case .output: .circleCheckBig
        }
    }
}

/// A node in an `AIWorkflowCanvas` DAG.
public struct AIWorkflowNode: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String?
    public let kind: AIWorkflowNodeKind
    public let status: AIPlanStepStatus

    public init(
        id: String,
        title: String,
        subtitle: String? = nil,
        kind: AIWorkflowNodeKind = .agent,
        status: AIPlanStepStatus = .pending
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.kind = kind
        self.status = status
    }
}

/// A directed edge connecting `sourceID` to `targetID` in `AIWorkflowCanvas`.
public struct AIWorkflowEdge: Identifiable, Equatable, Sendable {
    public let id: String
    public let sourceID: String
    public let targetID: String
    public let label: String?

    public init(id: String? = nil, sourceID: String, targetID: String, label: String? = nil) {
        self.id = id ?? "\(sourceID)->\(targetID)"
        self.sourceID = sourceID
        self.targetID = targetID
        self.label = label
    }
}

/// A node positioned on the workflow canvas by `AIWorkflowLayoutEngine`.
public struct AIWorkflowPositionedNode: Identifiable, Equatable, Sendable {
    public let node: AIWorkflowNode
    public let column: Int
    public let row: Int
    public let center: CGPoint

    public var id: String { node.id }

    public init(node: AIWorkflowNode, column: Int, row: Int, center: CGPoint) {
        self.node = node
        self.column = column
        self.row = row
        self.center = center
    }
}

/// Deterministic topological layout output from `AIWorkflowLayoutEngine`.
public struct AIWorkflowLayoutResult: Equatable, Sendable {
    public let positionedNodes: [AIWorkflowPositionedNode]
    public let edges: [AIWorkflowEdge]
    public let hasCycle: Bool
    public let cycleNodeIDs: [String]
    public let canvasSize: CGSize

    public init(
        positionedNodes: [AIWorkflowPositionedNode],
        edges: [AIWorkflowEdge],
        hasCycle: Bool,
        cycleNodeIDs: [String],
        canvasSize: CGSize
    ) {
        self.positionedNodes = positionedNodes
        self.edges = edges
        self.hasCycle = hasCycle
        self.cycleNodeIDs = cycleNodeIDs
        self.canvasSize = canvasSize
    }
}

/// Clamped zoom and pan state for `AIWorkflowCanvas`.
public struct AIWorkflowViewport: Equatable, Sendable {
    public static let minScale: CGFloat = 0.4
    public static let maxScale: CGFloat = 2.0

    public var scale: CGFloat

    public init(scale: CGFloat = 1.0) {
        self.scale = Self.clampedScale(scale)
    }

    public static func clampedScale(_ raw: CGFloat) -> CGFloat {
        guard raw.isFinite else { return 1.0 }
        return min(max(raw, minScale), maxScale)
    }

    public mutating func zoomIn(step: CGFloat = 0.2) {
        scale = Self.clampedScale(scale + step)
    }

    public mutating func zoomOut(step: CGFloat = 0.2) {
        scale = Self.clampedScale(scale - step)
    }

    public mutating func reset() {
        scale = 1.0
    }

    public var zoomPercentLabel: String {
        "\(Int((scale * 100).rounded()))%"
    }
}

/// Pure topological DAG layout and cycle detector for `AIWorkflowCanvas`.
public enum AIWorkflowLayoutEngine {
    /// Computes left-to-right layered node coordinates using Kahn's topological sort.
    ///
    /// Dangling edges referencing missing node IDs are dropped. If a cycle is
    /// present, remaining cycle nodes are placed in a trailing fallback column
    /// and `hasCycle` is set to `true` so rendering remains deterministic.
    public static func layout(
        nodes: [AIWorkflowNode],
        edges: [AIWorkflowEdge],
        nodeSize: CGSize = CGSize(width: 176, height: 74),
        horizontalSpacing: CGFloat = 72,
        verticalSpacing: CGFloat = 32,
        padding: CGFloat = 36
    ) -> AIWorkflowLayoutResult {
        guard !nodes.isEmpty else {
            return AIWorkflowLayoutResult(
                positionedNodes: [],
                edges: [],
                hasCycle: false,
                cycleNodeIDs: [],
                canvasSize: CGSize(width: padding * 2, height: padding * 2)
            )
        }

        let orderIndex = Dictionary(nodes.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: { first, _ in first })
        let nodeByID = Dictionary(nodes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let validEdges = edges.filter { nodeByID[$0.sourceID] != nil && nodeByID[$0.targetID] != nil }

        var inDegree: [String: Int] = Dictionary(uniqueKeysWithValues: nodeByID.keys.map { ($0, 0) })
        var adjacency: [String: [String]] = [:]
        for edge in validEdges {
            adjacency[edge.sourceID, default: []].append(edge.targetID)
            inDegree[edge.targetID, default: 0] += 1
        }

        var queue = nodes
            .map(\.id)
            .filter { inDegree[$0] == 0 }
        var layerOf: [String: Int] = Dictionary(uniqueKeysWithValues: queue.map { ($0, 0) })
        var visited = Set<String>()
        var head = 0

        while head < queue.count {
            let current = queue[head]
            head += 1
            guard visited.insert(current).inserted else { continue }
            let currentLayer = layerOf[current] ?? 0
            for neighbor in adjacency[current] ?? [] {
                layerOf[neighbor] = max(layerOf[neighbor] ?? 0, currentLayer + 1)
                let nextDegree = (inDegree[neighbor] ?? 1) - 1
                inDegree[neighbor] = nextDegree
                if nextDegree == 0 {
                    queue.append(neighbor)
                }
            }
        }

        let cycleNodeIDs = nodes.map(\.id).filter { !visited.contains($0) }
        let hasCycle = !cycleNodeIDs.isEmpty
        let fallbackColumn = (layerOf.values.max() ?? -1) + 1
        for id in cycleNodeIDs {
            layerOf[id] = fallbackColumn
        }

        var columns: [Int: [AIWorkflowNode]] = [:]
        for node in nodes {
            let col = layerOf[node.id] ?? 0
            columns[col, default: []].append(node)
        }

        let sortedCols = columns.keys.sorted()
        let maxRows = columns.values.map(\.count).max() ?? 1
        let colStep = nodeSize.width + horizontalSpacing
        let rowStep = nodeSize.height + verticalSpacing

        let totalWidth = padding * 2 + CGFloat(max(sortedCols.count, 1)) * nodeSize.width
            + CGFloat(max(sortedCols.count - 1, 0)) * horizontalSpacing
        let totalHeight = padding * 2 + CGFloat(maxRows) * nodeSize.height
            + CGFloat(max(maxRows - 1, 0)) * verticalSpacing

        var positioned: [AIWorkflowPositionedNode] = []
        for col in sortedCols {
            let colNodes = (columns[col] ?? []).sorted {
                (orderIndex[$0.id] ?? 0) < (orderIndex[$1.id] ?? 0)
            }
            let columnHeight = CGFloat(colNodes.count) * nodeSize.height
                + CGFloat(max(colNodes.count - 1, 0)) * verticalSpacing
            let startY = (totalHeight - columnHeight) / 2 + nodeSize.height / 2

            for (row, node) in colNodes.enumerated() {
                let x = padding + CGFloat(col) * colStep + nodeSize.width / 2
                let y = startY + CGFloat(row) * rowStep
                positioned.append(AIWorkflowPositionedNode(
                    node: node,
                    column: col,
                    row: row,
                    center: CGPoint(x: x, y: y)
                ))
            }
        }

        return AIWorkflowLayoutResult(
            positionedNodes: positioned,
            edges: validEdges,
            hasCycle: hasCycle,
            cycleNodeIDs: cycleNodeIDs,
            canvasSize: CGSize(width: totalWidth, height: totalHeight)
        )
    }
}

/// A left-to-right graph of workflow steps.
///
/// The canvas is exactly as tall as its graph. A graph wider than the space it gets scrolls sideways, and
/// the zoom menu changes its size.
public struct AIWorkflowCanvas: View {
    private let nodes: [AIWorkflowNode]
    private let edges: [AIWorkflowEdge]
    private let selectedNodeID: String?
    private let onSelectNode: ((AIWorkflowNode) -> Void)?

    @State private var viewport = AIWorkflowViewport()

    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .footnote) private var nodeWidth: CGFloat = 176
    @ScaledMetric(relativeTo: .footnote) private var nodeHeight: CGFloat = 92

    public init(
        nodes: [AIWorkflowNode],
        edges: [AIWorkflowEdge],
        selectedNodeID: String? = nil,
        onSelectNode: ((AIWorkflowNode) -> Void)? = nil
    ) {
        self.nodes = nodes
        self.edges = edges
        self.selectedNodeID = selectedNodeID
        self.onSelectNode = onSelectNode
    }

    private var nodeSize: CGSize { CGSize(width: nodeWidth, height: nodeHeight) }

    public var body: some View {
        let layout = AIWorkflowLayoutEngine.layout(
            nodes: nodes, edges: edges, nodeSize: nodeSize, horizontalSpacing: 48, verticalSpacing: 20, padding: 2)
        let size = layout.canvasSize

        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal) {
                ZStack {
                    edgeLayer(layout: layout)
                    ForEach(layout.positionedNodes) { positioned in
                        nodeView(positioned.node).position(positioned.center)
                    }
                }
                .frame(width: size.width, height: size.height)
                .scaleEffect(viewport.scale, anchor: .topLeading)
                .frame(width: size.width * viewport.scale, height: size.height * viewport.scale, alignment: .topLeading)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)

            AIAdaptiveRow {
                if layout.hasCycle {
                    Label("Cycle detected", systemImage: AIIconName.circleAlert.systemName)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            } details: {
                zoomMenu
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Workflow canvas, \(nodes.count) nodes, \(edges.count) connections")
    }

    private var zoomMenu: some View {
        Menu {
            Button("Zoom In", systemImage: "plus.magnifyingglass") { viewport.zoomIn() }
            Button("Zoom Out", systemImage: "minus.magnifyingglass") { viewport.zoomOut() }
            Button("Actual Size", systemImage: "1.magnifyingglass") { viewport.reset() }
        } label: {
            Label(viewport.zoomPercentLabel, systemImage: "magnifyingglass")
                .font(.caption.monospacedDigit())
                .frame(minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel("Zoom")
        .accessibilityValue(viewport.zoomPercentLabel)
    }

    private func edgeLayer(layout: AIWorkflowLayoutResult) -> some View {
        let positions = Dictionary(
            layout.positionedNodes.map { ($0.id, $0.center) }, uniquingKeysWith: { first, _ in first })
        return Canvas { context, _ in
            for edge in layout.edges {
                guard let startCenter = positions[edge.sourceID],
                      let endCenter = positions[edge.targetID]
                else { continue }

                let start = CGPoint(x: startCenter.x + nodeSize.width / 2, y: startCenter.y)
                let end = CGPoint(x: endCenter.x - nodeSize.width / 2, y: endCenter.y)
                let dx = max(abs(end.x - start.x) * 0.45, 20)

                var path = Path()
                path.move(to: start)
                path.addCurve(
                    to: end,
                    control1: CGPoint(x: start.x + dx, y: start.y),
                    control2: CGPoint(x: end.x - dx, y: end.y)
                )
                context.stroke(path, with: .color(theme.muted), lineWidth: 1.5)

                var arrow = Path()
                arrow.move(to: end)
                arrow.addLine(to: CGPoint(x: end.x - 7, y: end.y - 4))
                arrow.addLine(to: CGPoint(x: end.x - 7, y: end.y + 4))
                arrow.closeSubpath()
                context.fill(arrow, with: .color(theme.muted))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A graph node needs an outline for its edges to meet, which no standard control draws.
    @ViewBuilder private func nodeView(_ node: AIWorkflowNode) -> some View {
        let isSelected = node.id == selectedNodeID
        let label = VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                AIIcon(node.kind.iconName, size: 12)
                Text(node.kind.label)
                Spacer(minLength: 4)
                AIIcon(node.status.icon, size: 12).foregroundStyle(tint(for: node.status))
            }
            .font(.caption2)
            .foregroundStyle(theme.muted)
            Text(node.title).font(.footnote.weight(.semibold)).lineLimit(2)
            if let subtitle = node.subtitle, !subtitle.isEmpty {
                Text(subtitle).font(.caption2).foregroundStyle(theme.muted).lineLimit(1)
            }
        }
        .multilineTextAlignment(.leading)
        .padding(10)
        .frame(width: nodeSize.width, height: nodeSize.height, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(isSelected ? theme.accent : theme.border, lineWidth: isSelected ? 2 : 1)
        }
        .contentShape(Rectangle())

        Group {
            if let onSelectNode {
                Button { onSelectNode(node) } label: { label }.buttonStyle(.plain)
            } else {
                label.accessibilityElement(children: .ignore)
            }
        }
        .accessibilityLabel(
            [node.kind.label + ": " + node.title, node.subtitle, node.status.label].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func tint(for status: AIPlanStepStatus) -> Color {
        switch status {
        case .pending, .skipped: theme.muted
        case .running: theme.accent
        case .completed: .green
        case .failed: .red
        }
    }
}

#if DEBUG
#Preview("Workflow DAG canvas") {
    AIWorkflowCanvas(
        nodes: [
            AIWorkflowNode(id: "start", title: "User prompt", subtitle: "Trigger", kind: .trigger, status: .completed),
            AIWorkflowNode(id: "plan", title: "Planner agent", subtitle: "Gemini Neon", kind: .agent, status: .completed),
            AIWorkflowNode(id: "search", title: "Search code", subtitle: "ripgrep", kind: .tool, status: .running),
            AIWorkflowNode(id: "tests", title: "Run tests", subtitle: "macos-26", kind: .tool, status: .pending),
            AIWorkflowNode(id: "reply", title: "Synthesize PR", subtitle: "Output", kind: .output, status: .pending)
        ],
        edges: [
            AIWorkflowEdge(sourceID: "start", targetID: "plan"),
            AIWorkflowEdge(sourceID: "plan", targetID: "search"),
            AIWorkflowEdge(sourceID: "plan", targetID: "tests"),
            AIWorkflowEdge(sourceID: "search", targetID: "reply"),
            AIWorkflowEdge(sourceID: "tests", targetID: "reply")
        ],
        selectedNodeID: "search",
        onSelectNode: { _ in }
    )
    .frame(width: 720, height: 340)
    .padding(16)
}
#endif
