import SwiftUI

/// Optional human-readable metadata for a conversation branch. The host owns
/// the branch content; this is display-only copy for the picker/summary.
public struct AIBranchSummary: Equatable, Sendable {
    public let title: String
    public let detail: String?

    public init(title: String, detail: String? = nil) {
        self.title = title
        self.detail = detail
    }
}

/// Pure branch navigation rules, kept separate from rendering so boundary
/// handling and labels can be unit-tested without a view hierarchy.
enum AIBranchNavigation {
    static func clampedCount(_ count: Int) -> Int {
        max(count, 0)
    }

    static func clampedSelection(_ selection: Int, count: Int) -> Int {
        let count = clampedCount(count)
        guard count > 0 else { return 0 }
        return min(max(selection, 0), count - 1)
    }

    static func previousTarget(selection: Int, count: Int) -> Int? {
        let count = clampedCount(count)
        guard count > 0 else { return nil }
        let current = clampedSelection(selection, count: count)
        return current > 0 ? current - 1 : nil
    }

    static func nextTarget(selection: Int, count: Int) -> Int? {
        let count = clampedCount(count)
        guard count > 0 else { return nil }
        let current = clampedSelection(selection, count: count)
        return current < count - 1 ? current + 1 : nil
    }

    static func canGoPrevious(selection: Int, count: Int) -> Bool {
        previousTarget(selection: selection, count: count) != nil
    }

    static func canGoNext(selection: Int, count: Int) -> Bool {
        nextTarget(selection: selection, count: count) != nil
    }

    /// One-based position shown in the `< 2 / 3 >` pill. Returns `0` when
    /// there are no branches.
    static func displayPosition(selection: Int, count: Int) -> Int {
        let count = clampedCount(count)
        guard count > 0 else { return 0 }
        return clampedSelection(selection, count: count) + 1
    }

    static func valueLabel(selection: Int, count: Int) -> String {
        let count = clampedCount(count)
        guard count > 0 else { return "0 / 0" }
        return "\(displayPosition(selection: selection, count: count)) / \(count)"
    }

    static func accessibilityValue(selection: Int, count: Int) -> String {
        let count = clampedCount(count)
        guard count > 0 else { return "No branches" }
        return "Branch \(displayPosition(selection: selection, count: count)) of \(count)"
    }

    static func summary(for selection: Int, in summaries: [AIBranchSummary]) -> AIBranchSummary? {
        guard summaries.indices.contains(selection) else { return nil }
        return summaries[selection]
    }
}

/// Conversation branch switcher rendered as a Liquid Glass pill.
///
/// The pill shows `< current / total >` with previous/next navigation, disables
/// the controls at the boundaries, and exposes an adjustable VoiceOver
/// element. When `summaries` are supplied, an optional picker and summary are
/// shown beside the pill.
public struct AIBranch: View {
    private let count: Int
    @Binding private var selection: Int
    private let summaries: [AIBranchSummary]
    private let onSelect: ((Int) -> Void)?
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 14
    @ScaledMetric(relativeTo: .body) private var controlSize: CGFloat = 44
    @ScaledMetric(relativeTo: .body) private var pillSpacing: CGFloat = 8
    @ScaledMetric(relativeTo: .caption) private var pickerIconSize: CGFloat = 11
    @ScaledMetric(relativeTo: .footnote) private var pickerHorizontalPadding: CGFloat = 12

    public init(
        count: Int,
        selection: Binding<Int>,
        summaries: [AIBranchSummary] = [],
        onSelect: ((Int) -> Void)? = nil
    ) {
        self.count = count
        self._selection = selection
        self.summaries = summaries
        self.onSelect = onSelect
    }

    private var safeCount: Int { AIBranchNavigation.clampedCount(count) }
    private var safeSelection: Int { AIBranchNavigation.clampedSelection(selection, count: count) }
    private var previousTarget: Int? { AIBranchNavigation.previousTarget(selection: selection, count: count) }
    private var nextTarget: Int? { AIBranchNavigation.nextTarget(selection: selection, count: count) }
    private var currentSummary: AIBranchSummary? {
        guard safeCount > 0 else { return nil }
        return AIBranchNavigation.summary(for: safeSelection, in: summaries)
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: pillSpacing) {
            HStack(spacing: pillSpacing) {
                navigatorPill
                if !summaries.isEmpty && safeCount > 0 {
                    branchPicker
                }
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: safeSelection)
        .sensoryFeedback(.selection, trigger: safeSelection)
    }

    private var navigatorPill: some View {
        HStack(spacing: 0) {
            navigationButton(
                icon: .chevronLeft,
                label: "Previous branch",
                target: previousTarget
            )
            Text(AIBranchNavigation.valueLabel(selection: selection, count: count))
                .font(.callout.weight(.medium).monospacedDigit())
                .lineLimit(1)
                .padding(.horizontal, 4)
                .accessibilityHidden(true)
            navigationButton(
                icon: .chevronRight,
                label: "Next branch",
                target: nextTarget
            )
        }
        .liquidGlassSurface(style: .interactive, cornerRadius: controlSize / 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Conversation branch")
        .accessibilityValue(AIBranchNavigation.accessibilityValue(selection: selection, count: count))
        .accessibilityHint("Swipe up or down to change branch")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                if let target = nextTarget { select(target) }
            case .decrement:
                if let target = previousTarget { select(target) }
            @unknown default:
                break
            }
        }
    }

    private func navigationButton(icon: AIIconName, label: String, target: Int?) -> some View {
        let enabled = target != nil
        return Button {
            if let target { select(target) }
        } label: {
            AIIcon(icon, size: iconSize)
                .foregroundStyle(enabled ? theme.muted : theme.muted.opacity(0.35))
                .frame(minWidth: controlSize, minHeight: controlSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
        .accessibilityHint(enabled ? "Switch to \(label.lowercased())" : "No more branches in this direction")
    }

    private var branchPicker: some View {
        Menu {
            ForEach(0..<safeCount, id: \.self) { index in
                Button {
                    select(index)
                } label: {
                    if index == safeSelection {
                        Label(pickerTitle(at: index), systemImage: AIIconName.check.systemName)
                    } else {
                        Text(pickerTitle(at: index))
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(currentSummary?.title ?? "Branch \(safeSelection + 1)")
                        .font(.footnote.weight(.medium))
                        .lineLimit(1)
                    if let detail = currentSummary?.detail, !detail.isEmpty {
                        Text(detail)
                            .font(.caption2)
                            .foregroundStyle(theme.muted)
                            .lineLimit(1)
                    }
                }
                AIIcon(.chevronsUpDown, size: pickerIconSize)
                    .foregroundStyle(theme.muted)
            }
            .padding(.horizontal, pickerHorizontalPadding)
            .padding(.vertical, 4)
            .frame(minHeight: controlSize)
            .liquidGlassSurface(style: .interactive, cornerRadius: controlSize / 2)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel("Choose branch")
        .accessibilityValue(currentSummary?.title ?? AIBranchNavigation.accessibilityValue(selection: selection, count: count))
        .accessibilityHint("Select a conversation branch")
    }

    private func pickerTitle(at index: Int) -> String {
        guard summaries.indices.contains(index) else { return "Branch \(index + 1)" }
        let summary = summaries[index]
        if let detail = summary.detail, !detail.isEmpty {
            return "\(summary.title) — \(detail)"
        }
        return summary.title
    }

    private func select(_ index: Int) {
        guard safeCount > 0 else { return }
        let target = AIBranchNavigation.clampedSelection(index, count: count)
        guard target != safeSelection else { return }
        if AIHIG.shouldAnimate(reduceMotion: reduceMotion) {
            withAnimation(.snappy(duration: 0.18)) {
                selection = target
            }
        } else {
            selection = target
        }
        onSelect?(target)
    }
}

#if DEBUG
private struct AIBranchPreview: View {
    @State private var selection = 1

    private let summaries: [AIBranchSummary] = [
        AIBranchSummary(title: "Initial plan", detail: "Launch on Thursday"),
        AIBranchSummary(title: "Review feedback", detail: "Launch on Friday"),
        AIBranchSummary(title: "Final", detail: "Friday after review")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AIBranch(count: 3, selection: $selection)
            AIBranch(count: 3, selection: $selection, summaries: summaries)
            AIBranch(count: 1, selection: .constant(0))
        }
        .padding(24)
        .frame(width: 460)
    }
}

#Preview("Branch switcher") {
    AIBranchPreview()
}
#endif
