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
    public var offset: CGSize

    public init(scale: CGFloat = 1.0, offset: CGSize = .zero) {
        self.scale = Self.clampedScale(scale)
        self.offset = offset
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
        offset = .zero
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

/// Interactive Liquid Glass DAG node-edge canvas with topological layout,
/// cycle detection badge, drag-to-pan, and floating zoom/reset controls.
public struct AIWorkflowCanvas: View {
    private let nodes: [AIWorkflowNode]
    private let edges: [AIWorkflowEdge]
    private let selectedNodeID: String?
    private let onSelectNode: ((AIWorkflowNode) -> Void)?
    private let layoutResult: AIWorkflowLayoutResult
    private let nodePositions: [String: CGPoint]

    @State private var viewport = AIWorkflowViewport()
    @State private var dragStartOffset: CGSize?
    @State private var actionTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let nodeSize = CGSize(width: 176, height: 74)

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
        let computed = AIWorkflowLayoutEngine.layout(nodes: nodes, edges: edges, nodeSize: Self.nodeSize)
        self.layoutResult = computed
        self.nodePositions = Dictionary(
            computed.positionedNodes.map { ($0.id, $0.center) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    public var body: some View {
        let layout = layoutResult

        GeometryReader { proxy in
            ZStack(alignment: .bottomTrailing) {
                ZStack {
                    edgeLayer(layout: layout, positions: nodePositions)
                    ForEach(layout.positionedNodes) { positioned in
                        nodeCard(positioned.node)
                            .position(positioned.center)
                    }
                }
                .frame(width: layout.canvasSize.width, height: layout.canvasSize.height)
                .scaleEffect(viewport.scale)
                .offset(viewport.offset)
                // Clip to the proposed viewport so the canvas fits narrow screens; the fixed-size
                // graph stays pannable inside instead of widening the surrounding layout.
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .clipped()
                .contentShape(Rectangle())
                .gesture(panGesture)

                floatingControls(hasCycle: layout.hasCycle)
                    .padding(12)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(idealHeight: 280)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: theme.glassCornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                .stroke(theme.border, lineWidth: 1)
        )
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil, value: viewport.scale)
        .sensoryFeedback(.selection, trigger: actionTrigger)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Workflow canvas, \(nodes.count) nodes, \(edges.count) connections")
    }

    private func edgeLayer(layout: AIWorkflowLayoutResult, positions: [String: CGPoint]) -> some View {
        Canvas { context, _ in
            for edge in layout.edges {
                guard let startCenter = positions[edge.sourceID],
                      let endCenter = positions[edge.targetID]
                else { continue }

                let start = CGPoint(x: startCenter.x + Self.nodeSize.width / 2, y: startCenter.y)
                let end = CGPoint(x: endCenter.x - Self.nodeSize.width / 2, y: endCenter.y)
                let dx = max(abs(end.x - start.x) * 0.45, 28)

                var path = Path()
                path.move(to: start)
                path.addCurve(
                    to: end,
                    control1: CGPoint(x: start.x + dx, y: start.y),
                    control2: CGPoint(x: end.x - dx, y: end.y)
                )
                context.stroke(path, with: .color(theme.muted.opacity(0.65)), lineWidth: 1.5)

                // Arrowhead at target entry.
                var arrow = Path()
                arrow.move(to: end)
                arrow.addLine(to: CGPoint(x: end.x - 7, y: end.y - 4))
                arrow.addLine(to: CGPoint(x: end.x - 7, y: end.y + 4))
                arrow.closeSubpath()
                context.fill(arrow, with: .color(theme.muted.opacity(0.85)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func nodeCard(_ node: AIWorkflowNode) -> some View {
        let isSelected = node.id == selectedNodeID
        return Button {
            actionTrigger += 1
            onSelectNode?(node)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    AIIcon(node.kind.iconName, size: 12)
                        .foregroundStyle(tint(for: node.status))
                    Text(node.kind.label)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(theme.muted)
                    Spacer()
                    AIIcon(node.status.icon, size: 12)
                        .foregroundStyle(tint(for: node.status))
                }
                Text(node.title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if let subtitle = node.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(theme.muted)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(width: Self.nodeSize.width, height: Self.nodeSize.height, alignment: .leading)
            .liquidGlassSurface(style: .interactive, cornerRadius: 12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? theme.accent : theme.border, lineWidth: isSelected ? 1.5 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(node.kind.label): \(node.title), \(node.status.label)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    private func floatingControls(hasCycle: Bool) -> some View {
        AILiquidGlassContainer(spacing: 6) {
            HStack(spacing: 4) {
                if hasCycle {
                    HStack(spacing: 4) {
                        AIIcon(.circleAlert, size: 12)
                            .foregroundStyle(.orange)
                        Text("Cycle detected")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.orange)
                    }
                    .padding(.horizontal, 8)
                }

                controlButton(icon: .x, label: "Zoom out", symbolOverride: "minus") {
                    actionTrigger += 1
                    viewport.zoomOut()
                }
                Text(viewport.zoomPercentLabel)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.muted)
                    .frame(minWidth: 36)
                controlButton(icon: .plus, label: "Zoom in") {
                    actionTrigger += 1
                    viewport.zoomIn()
                }
                controlButton(icon: .rotateCcw, label: "Reset viewport") {
                    actionTrigger += 1
                    viewport.reset()
                }
            }
            .padding(.horizontal, 6)
            .liquidGlassSurface(style: .interactive, cornerRadius: 22)
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(theme.border, lineWidth: 0.75))
        }
    }

    private func controlButton(
        icon: AIIconName,
        label: String,
        symbolOverride: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Group {
                if let symbolOverride {
                    Image(systemName: symbolOverride)
                        .font(.system(size: 12, weight: .medium))
                        .accessibilityHidden(true)
                } else {
                    AIIcon(icon, size: 12)
                }
            }
            .foregroundStyle(theme.muted)
            .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var panGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                let start = dragStartOffset ?? viewport.offset
                if dragStartOffset == nil { dragStartOffset = start }
                viewport.offset = CGSize(
                    width: start.width + value.translation.width,
                    height: start.height + value.translation.height
                )
            }
            .onEnded { _ in
                dragStartOffset = nil
            }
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
