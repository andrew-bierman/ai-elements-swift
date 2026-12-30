import SwiftUI

/// Explicit execution state for an `AITaskItem`.
public enum AITaskStatus: String, Equatable, Hashable, Sendable, CaseIterable {
    case pending
    case inProgress
    case completed
    case failed
    case blocked
    case skipped

    public var label: String {
        switch self {
        case .pending: "Pending"
        case .inProgress: "In progress"
        case .completed: "Completed"
        case .failed: "Failed"
        case .blocked: "Blocked"
        case .skipped: "Skipped"
        }
    }

    public var iconName: AIIconName {
        switch self {
        case .pending: .circle
        case .inProgress: .loaderCircle
        case .completed: .circleCheckBig
        case .failed: .circleX
        case .blocked: .circleAlert
        case .skipped: .arrowRight
        }
    }

    public var isDone: Bool {
        self == .completed || self == .skipped
    }
}

/// Filter category for `AITaskList`.
public enum AITaskFilter: String, Equatable, Hashable, Sendable, CaseIterable {
    case all
    case active
    case completed
    case failed

    public var label: String {
        switch self {
        case .all: "All"
        case .active: "Active"
        case .completed: "Done"
        case .failed: "Failed"
        }
    }

    public func matches(_ status: AITaskStatus) -> Bool {
        switch self {
        case .all: true
        case .active: status == .pending || status == .inProgress || status == .blocked
        case .completed: status == .completed || status == .skipped
        case .failed: status == .failed
        }
    }
}

/// A structured agent task with optional nested subtasks.
public struct AITaskItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String?
    public let status: AITaskStatus
    public let children: [AITaskItem]

    public init(
        id: String = UUID().uuidString,
        title: String,
        detail: String? = nil,
        status: AITaskStatus = .pending,
        children: [AITaskItem] = []
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.status = status
        self.children = children
    }
}

/// Aggregate progress rollup across a nested `AITaskItem` hierarchy.
public struct AITaskRollup: Equatable, Sendable {
    public let totalCount: Int
    public let completedCount: Int
    public let inProgressCount: Int
    public let failedCount: Int
    public let blockedCount: Int
    public let pendingCount: Int

    public init(
        totalCount: Int,
        completedCount: Int,
        inProgressCount: Int,
        failedCount: Int,
        blockedCount: Int,
        pendingCount: Int
    ) {
        self.totalCount = totalCount
        self.completedCount = completedCount
        self.inProgressCount = inProgressCount
        self.failedCount = failedCount
        self.blockedCount = blockedCount
        self.pendingCount = pendingCount
    }

    public var fractionCompleted: Double {
        guard totalCount > 0 else { return 0 }
        return min(max(Double(completedCount) / Double(totalCount), 0), 1)
    }

    public var percentCompleted: Int {
        Int((fractionCompleted * 100).rounded())
    }

    public var summaryLabel: String {
        guard totalCount > 0 else { return "No tasks" }
        if completedCount == totalCount {
            return totalCount == 1 ? "Completed" : "All \(totalCount) completed"
        }
        return "\(completedCount) of \(totalCount) completed"
    }
}

/// A flattened row produced by `AITaskListHelper.flattened(_:)`.
public struct AITaskFlatRow: Identifiable, Equatable, Sendable {
    public let item: AITaskItem
    public let depth: Int

    public var id: String { item.id }

    public init(item: AITaskItem, depth: Int) {
        self.item = item
        self.depth = depth
    }
}

/// Pure, unit-testable tree flattening, rollup, and filtering helpers for `AITaskList`.
public enum AITaskListHelper {
    /// Flattens a nested task tree into depth-first pre-order rows.
    public static func flattened(_ items: [AITaskItem], depth: Int = 0) -> [AITaskFlatRow] {
        var rows: [AITaskFlatRow] = []
        for item in items {
            rows.append(AITaskFlatRow(item: item, depth: depth))
            if !item.children.isEmpty {
                rows.append(contentsOf: flattened(item.children, depth: depth + 1))
            }
        }
        return rows
    }

    /// Computes a recursive progress rollup across all tasks and subtasks.
    public static func rollup(_ items: [AITaskItem]) -> AITaskRollup {
        let all = flattened(items).map(\.item)
        var completed = 0
        var inProgress = 0
        var failed = 0
        var blocked = 0
        var pending = 0
        for item in all {
            switch item.status {
            case .completed, .skipped: completed += 1
            case .inProgress: inProgress += 1
            case .failed: failed += 1
            case .blocked: blocked += 1
            case .pending: pending += 1
            }
        }
        return AITaskRollup(
            totalCount: all.count,
            completedCount: completed,
            inProgressCount: inProgress,
            failedCount: failed,
            blockedCount: blocked,
            pendingCount: pending
        )
    }

    /// Recursively filters a task tree, preserving ancestor context when any child matches.
    public static func filter(_ items: [AITaskItem], by filter: AITaskFilter) -> [AITaskItem] {
        guard filter != .all else { return items }
        var result: [AITaskItem] = []
        for item in items {
            let matchingChildren = self.filter(item.children, by: filter)
            if filter.matches(item.status) || !matchingChildren.isEmpty {
                result.append(AITaskItem(
                    id: item.id,
                    title: item.title,
                    detail: item.detail,
                    status: item.status,
                    children: matchingChildren
                ))
            }
        }
        return result
    }
}

/// Structured nested agent task checklist with progress rollup, status filter
/// pills, and Liquid Glass styling.
public struct AITaskList: View {
    private let title: String
    private let tasks: [AITaskItem]
    private let showsFilters: Bool
    private let onSelectTask: ((AITaskItem) -> Void)?

    @State private var selectedFilter: AITaskFilter = .all
    @State private var selectTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 14

    public init(
        title: String = "Tasks",
        tasks: [AITaskItem],
        showsFilters: Bool = true,
        onSelectTask: ((AITaskItem) -> Void)? = nil
    ) {
        self.title = title
        self.tasks = tasks
        self.showsFilters = showsFilters
        self.onSelectTask = onSelectTask
    }

    private var rollup: AITaskRollup {
        AITaskListHelper.rollup(tasks)
    }

    private var visibleRows: [AITaskFlatRow] {
        AITaskListHelper.flattened(AITaskListHelper.filter(tasks, by: selectedFilter))
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                header
                progressBar
                if showsFilters && rollup.totalCount > 0 {
                    filterBar
                }
                if visibleRows.isEmpty {
                    Text(rollup.totalCount == 0 ? "No tasks yet" : "No tasks match this filter")
                        .font(.footnote)
                        .foregroundStyle(theme.muted)
                        .padding(.vertical, 6)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(visibleRows) { row in
                            taskRow(row.item, depth: row.depth)
                        }
                    }
                }
            }
            .padding(14)
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.18) : nil, value: selectedFilter)
        .sensoryFeedback(.selection, trigger: selectedFilter)
        .sensoryFeedback(.selection, trigger: selectTrigger)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title), \(rollup.summaryLabel)")
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Spacer()
            Text(rollup.summaryLabel)
                .font(.caption.monospacedDigit())
                .foregroundStyle(theme.muted)
            Text("\(rollup.percentCompleted)%")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(theme.accent)
        }
    }

    private var progressBar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(theme.surface)
                Capsule()
                    .fill(rollup.failedCount > 0 ? Color.orange : theme.accent)
                    .frame(width: proxy.size.width * rollup.fractionCompleted)
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(AITaskFilter.allCases, id: \.self) { filter in
                    let isSelected = selectedFilter == filter
                    Button {
                        selectedFilter = filter
                    } label: {
                        Text(filter.label)
                            .font(.caption.weight(isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? theme.accent : theme.muted)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(isSelected ? theme.accent.opacity(0.14) : theme.surface, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                }
            }
        }
    }

    private func taskRow(_ item: AITaskItem, depth: Int) -> some View {
        let clampedDepth = min(depth, 4)
        let rowContent = HStack(alignment: .top, spacing: 8) {
            AIIcon(item.status.iconName, size: iconSize)
                .foregroundStyle(tint(for: item.status))
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.footnote.weight(depth == 0 ? .medium : .regular))
                    .foregroundStyle(item.status.isDone ? theme.muted : .primary)
                    .strikethrough(item.status == .completed, color: theme.muted)
                if let detail = item.detail, !detail.isEmpty {
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(item.status.label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(tint(for: item.status))
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .padding(.leading, CGFloat(clampedDepth) * 16)
        .frame(minHeight: theme.minimumInteractiveSize)
        .background(theme.surface.opacity(depth == 0 ? 0.8 : 0.45), in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())

        return Group {
            if let onSelectTask {
                Button {
                    selectTrigger += 1
                    onSelectTask(item)
                } label: {
                    rowContent
                }
                .buttonStyle(.plain)
            } else {
                rowContent
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.title), \(item.status.label)")
    }

    private func tint(for status: AITaskStatus) -> Color {
        switch status {
        case .pending, .skipped: theme.muted
        case .inProgress: theme.accent
        case .completed: .green
        case .failed: .red
        case .blocked: .orange
        }
    }
}

#if DEBUG
#Preview("Nested task checklist") {
    ScrollView {
        AITaskList(
            title: "Agent execution plan",
            tasks: [
                AITaskItem(
                    id: "1",
                    title: "Audit SwiftUI components",
                    status: .completed,
                    children: [
                        AITaskItem(id: "1.1", title: "Verify Liquid Glass fallbacks", status: .completed),
                        AITaskItem(id: "1.2", title: "Check 44 pt HIG targets", status: .completed)
                    ]
                ),
                AITaskItem(
                    id: "2",
                    title: "Run cross-platform CI",
                    detail: "macOS 26 swift test + iOS Simulator build",
                    status: .inProgress,
                    children: [
                        AITaskItem(id: "2.1", title: "macOS Swift Testing suite", status: .completed),
                        AITaskItem(id: "2.2", title: "iOS Simulator build", status: .inProgress)
                    ]
                ),
                AITaskItem(id: "3", title: "Publish release tag", status: .pending)
            ],
            onSelectTask: { _ in }
        )
        .padding(24)
    }
    .frame(width: 520, height: 480)
}
#endif
