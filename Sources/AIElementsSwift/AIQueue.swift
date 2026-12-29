import SwiftUI

/// The lifecycle of a queued prompt or task.
///
/// The host owns execution: the queue only reports the intent to run,
/// reorder, cancel, or clear items.
public enum AIQueueStatus: String, Equatable, Sendable, CaseIterable {
    case queued
    case running
    case completed
    case failed
    case cancelled

    /// A short, human-readable label.
    public var label: String {
        switch self {
        case .queued: "Queued"
        case .running: "Running"
        case .completed: "Completed"
        case .failed: "Failed"
        case .cancelled: "Cancelled"
        }
    }

    /// The SF Symbol that represents the status.
    public var iconName: AIIconName {
        switch self {
        case .queued: .circle
        case .running: .clock
        case .completed: .circleCheckBig
        case .failed: .circleX
        case .cancelled: .circleX
        }
    }
}

/// A single queued prompt or task.
public struct AIQueueItem: Identifiable, Equatable, Sendable {
    public let id: String
    public var title: String
    public var detail: String?
    public var status: AIQueueStatus

    public init(id: String, title: String, detail: String? = nil, status: AIQueueStatus = .queued) {
        self.id = id
        self.title = title
        self.detail = detail
        self.status = status
    }
}

/// Pure queue transformations, shared by the view and unit-testable
/// without a view hierarchy.
public enum AIQueueActions {
    /// Moves the item with `id` by `offset` positions, clamped to the
    /// bounds of the list. Returns the list unchanged when the move is
    /// not possible.
    public static func moving(_ items: [AIQueueItem], id: String, offset: Int) -> [AIQueueItem] {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return items }
        let destination = index + offset
        guard destination >= 0, destination < items.count else { return items }
        return moving(items, from: index, to: destination)
    }

    /// Moves the item at `source` to `destination`, clamped to the bounds
    /// of the list. Returns the list unchanged when the move is not possible.
    public static func moving(_ items: [AIQueueItem], from source: Int, to destination: Int) -> [AIQueueItem] {
        guard items.indices.contains(source) else { return items }
        let clamped = min(max(destination, 0), items.count - 1)
        guard clamped != source else { return items }
        var result = items
        let item = result.remove(at: source)
        result.insert(item, at: clamped)
        return result
    }

    /// Removes the item with `id`.
    public static func removing(_ items: [AIQueueItem], id: String) -> [AIQueueItem] {
        items.filter { $0.id != id }
    }

    /// Promotes the item with `id` to the front of the queue.
    public static func promoting(_ items: [AIQueueItem], id: String) -> [AIQueueItem] {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return items }
        return moving(items, from: index, to: 0)
    }

    /// Empties the queue.
    public static func clearing(_ items: [AIQueueItem]) -> [AIQueueItem] {
        []
    }

    /// The next item waiting to run.
    public static func nextUp(_ items: [AIQueueItem]) -> AIQueueItem? {
        items.first(where: { $0.status == .queued })
    }

    /// How many items are waiting to run.
    public static func pendingCount(_ items: [AIQueueItem]) -> Int {
        items.filter { $0.status == .queued }.count
    }

    /// How many items exist per status.
    public static func counts(_ items: [AIQueueItem]) -> [AIQueueStatus: Int] {
        var result: [AIQueueStatus: Int] = [:]
        for item in items { result[item.status, default: 0] += 1 }
        return result
    }
}

/// A drawer listing queued prompts or tasks.
///
/// The queue is a presentation and orchestration surface: it never executes
/// anything by itself, it only reports the user's intent.
public struct AIQueue: View {
    private let onItemsChange: ([AIQueueItem]) -> Void
    private let onRunNow: (AIQueueItem) -> Void
    private let onClear: () -> Void

    @State private var items: [AIQueueItem]
    @State private var isExpanded: Bool
    @State private var runNowCount: Int = 0
    @State private var cancelCount: Int = 0
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 15
    @ScaledMetric(relativeTo: .body) private var contentPadding: CGFloat = 10
    @ScaledMetric(relativeTo: .body) private var spacing: CGFloat = 8

    public init(
        items: [AIQueueItem],
        initiallyExpanded: Bool = false,
        onItemsChange: @escaping ([AIQueueItem]) -> Void = { _ in },
        onRunNow: @escaping (AIQueueItem) -> Void = { _ in },
        onClear: @escaping () -> Void = {}
    ) {
        self.onItemsChange = onItemsChange
        self.onRunNow = onRunNow
        self.onClear = onClear
        _items = State(initialValue: items)
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            drawerHeader
            if isExpanded {
                if items.isEmpty {
                    emptyState
                } else {
                    itemList
                    clearButton
                }
            }
        }
        .padding(contentPadding)
        .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
        .overlay(RoundedRectangle(cornerRadius: theme.glassCornerRadius).stroke(theme.border, lineWidth: 1))
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: isExpanded)
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: items)
        .onChange(of: items) { _, newValue in
            onItemsChange(newValue)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Queue")
    }

    // MARK: - Sections

    private var drawerHeader: some View {
        Button {
            isExpanded.toggle()
        } label: {
            HStack(spacing: 8) {
                AIIcon(.panelLeft, size: iconSize).foregroundStyle(theme.accent)
                Text("Queue").font(.footnote.weight(.semibold))
                Text("\(items.count)")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(theme.surface, in: Capsule())
                    .foregroundStyle(theme.muted)
                Spacer(minLength: 8)
                if let next = AIQueueActions.nextUp(items) {
                    Text(next.title).font(.caption).foregroundStyle(theme.muted)
                        .lineLimit(1)
                        .accessibilityHidden(true)
                }
                AIIcon(.chevronDown, size: 13)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .foregroundStyle(theme.muted)
            }
            .contentShape(Rectangle())
            .frame(minHeight: AIHIG.hitTargetSize(for: 0))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isExpanded)
        .accessibilityLabel("Queue, \(items.count) items")
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Expand or collapse the queue")
        .accessibilityAddTraits(.isButton)
    }

    private var itemList: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                row(for: item, at: index)
                if index < items.count - 1 {
                    Divider().opacity(0.4)
                }
            }
        }
    }

    private func row(for item: AIQueueItem, at index: Int) -> some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title).font(.footnote.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                if let detail = item.detail, !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                statusBadge(for: item)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 4)
            VStack(spacing: 2) {
                actionButton(icon: .arrowUp, label: "Run \(item.title) now",
                             hint: "Moves the task to the front of the queue") {
                    runNow(item)
                }
                .disabled(item.status != .queued)
                .sensoryFeedback(.success, trigger: runNowCount)

                actionButton(icon: .chevronUp, label: "Move \(item.title) up",
                             hint: "Moves the task earlier in the queue") {
                    move(item, offset: -1)
                }
                .disabled(index == 0)

                actionButton(icon: .chevronDown, label: "Move \(item.title) down",
                             hint: "Moves the task later in the queue") {
                    move(item, offset: 1)
                }
                .disabled(index == items.count - 1)

                actionButton(icon: .circleX, label: "Cancel \(item.title)",
                             hint: "Removes the task from the queue") {
                    cancel(item)
                }
                .sensoryFeedback(.warning, trigger: cancelCount)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(item.title)
    }

    private func statusBadge(for item: AIQueueItem) -> some View {
        HStack(spacing: 4) {
            AIIcon(item.status.iconName, size: 11)
            Text(item.status.label).font(.caption2.weight(.medium))
        }
        .padding(.horizontal, 6).padding(.vertical, 2)
        .background(theme.surface, in: Capsule())
        .foregroundStyle(statusTint(for: item.status))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Status: \(item.status.label)")
    }

    private func actionButton(icon: AIIconName, label: String, hint: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            AIIcon(icon, size: 13)
                .frame(width: 30, height: AIHIG.hitTargetSize(for: 0))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(theme.accent)
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }

    private var emptyState: some View {
        Text("The queue is empty.")
            .font(.caption)
            .foregroundStyle(theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
    }

    private var clearButton: some View {
        HStack {
            Button(action: clear) {
                HStack(spacing: 6) {
                    AIIcon(.trash, size: 12)
                    Text("Clear queue").font(.caption.weight(.medium))
                }
                .frame(minHeight: AIHIG.hitTargetSize(for: 0))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.red)
            .accessibilityLabel("Clear queue")
            .accessibilityHint("Removes every task from the queue")
            Spacer(minLength: 0)
        }
    }

    // MARK: - Actions

    private func runNow(_ item: AIQueueItem) {
        items = AIQueueActions.promoting(items, id: item.id)
        runNowCount += 1
        onRunNow(item)
    }

    private func move(_ item: AIQueueItem, offset: Int) {
        items = AIQueueActions.moving(items, id: item.id, offset: offset)
    }

    private func cancel(_ item: AIQueueItem) {
        items = AIQueueActions.removing(items, id: item.id)
        cancelCount += 1
    }

    private func clear() {
        items = AIQueueActions.clearing(items)
        onClear()
    }

    private func statusTint(for status: AIQueueStatus) -> Color {
        switch status {
        case .queued: theme.muted
        case .running: theme.accent
        case .completed: .green
        case .failed: .red
        case .cancelled: theme.muted
        }
    }
}

#if DEBUG
#Preview("Queue states") {
    ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            AIQueue(
                items: [
                    AIQueueItem(id: "1", title: "Summarize the launch plan", detail: "Meeting notes", status: .queued),
                    AIQueueItem(id: "2", title: "Draft the announcement email", detail: "To the launch group", status: .queued),
                    AIQueueItem(id: "3", title: "Publish the release notes", status: .running)
                ],
                initiallyExpanded: true
            )
            AIQueue(items: [
                AIQueueItem(id: "4", title: "Archive old screenshots", status: .completed),
                AIQueueItem(id: "5", title: "Sync the analytics dashboard", status: .failed)
            ], initiallyExpanded: true)
            AIQueue(items: [], initiallyExpanded: true)
        }.padding(24)
    }.frame(width: 520, height: 700)
}
#endif
