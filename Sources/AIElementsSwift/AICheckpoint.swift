import Foundation
import SwiftUI

/// Lifecycle state of a conversation checkpoint marker.
public enum AICheckpointStatus: String, Equatable, Sendable, CaseIterable {
    case saved
    case current
    case restored
    case branched

    /// Short human-readable label rendered in the status pill and read by VoiceOver.
    public var label: String {
        switch self {
        case .saved: "Saved"
        case .current: "Current"
        case .restored: "Restored"
        case .branched: "Branched"
        }
    }

    /// SF Symbol representing this checkpoint state.
    public var iconName: AIIconName {
        switch self {
        case .saved: .bookmark
        case .current: .circleCheckBig
        case .restored: .rotateCcw
        case .branched: .arrowUpRight
        }
    }

    /// Whether the conversation is currently positioned at this checkpoint.
    public var isActive: Bool {
        self == .current || self == .restored
    }
}

/// Actions a user can trigger on an `AICheckpoint`.
public enum AICheckpointAction: String, Equatable, Sendable, CaseIterable {
    case restore
    case branch
    case inspect

    /// Button label and VoiceOver action name.
    public var label: String {
        switch self {
        case .restore: "Restore"
        case .branch: "Branch"
        case .inspect: "Inspect"
        }
    }

    /// SF Symbol for the action control.
    public var iconName: AIIconName {
        switch self {
        case .restore: .rotateCcw
        case .branch: .arrowUpRight
        case .inspect: .fileText
        }
    }

    /// VoiceOver hint describing what the action does.
    public var accessibilityHint: String {
        switch self {
        case .restore: "Rewinds the conversation to this checkpoint"
        case .branch: "Creates a new conversation branch from this checkpoint"
        case .inspect: "Shows details captured at this checkpoint"
        }
    }
}

/// Host-supplied metadata describing a conversation checkpoint.
public struct AICheckpointMetadata: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let detail: String?
    public let timestamp: Date
    public let messageCount: Int?
    public let branchName: String?
    public let status: AICheckpointStatus

    public init(
        id: String = UUID().uuidString,
        label: String,
        detail: String? = nil,
        timestamp: Date = Date(),
        messageCount: Int? = nil,
        branchName: String? = nil,
        status: AICheckpointStatus = .saved
    ) {
        self.id = id
        self.label = label
        self.detail = detail
        self.timestamp = timestamp
        self.messageCount = messageCount
        self.branchName = branchName
        self.status = status
    }
}

/// Pure formatting and state-transition helpers for `AICheckpoint`.
public enum AICheckpointFormatting {
    /// Formats `date` relative to `reference` in a deterministic, concise form
    /// suitable for inline timeline markers.
    public static func relativeTimestamp(for date: Date, relativeTo reference: Date = Date()) -> String {
        let elapsed = max(0, Int(reference.timeIntervalSince(date)))
        if elapsed < 60 {
            return "Just now"
        }
        let minutes = elapsed / 60
        if minutes < 60 {
            return "\(minutes)m ago"
        }
        let hours = minutes / 60
        if hours < 24 {
            return "\(hours)h ago"
        }
        let days = hours / 24
        if days < 7 {
            return "\(days)d ago"
        }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    /// Formats an optional message count as `"No messages"`, `"1 message"`, or `"N messages"`.
    public static func messageCountLabel(_ count: Int?) -> String? {
        guard let count else { return nil }
        let clamped = max(0, count)
        switch clamped {
        case 0: return "No messages"
        case 1: return "1 message"
        default: return "\(clamped) messages"
        }
    }

    /// Whether restoring to a checkpoint is meaningful from `status`.
    public static func canRestore(from status: AICheckpointStatus) -> Bool {
        status != .current
    }

    /// Returns the actions available for `status`, filtered by host capabilities.
    public static func availableActions(
        for status: AICheckpointStatus,
        canRestore: Bool = true,
        canBranch: Bool = true,
        canInspect: Bool = true
    ) -> [AICheckpointAction] {
        var actions: [AICheckpointAction] = []
        if canRestore && Self.canRestore(from: status) {
            actions.append(.restore)
        }
        if canBranch {
            actions.append(.branch)
        }
        if canInspect {
            actions.append(.inspect)
        }
        return actions
    }

    /// Pure state transition when `action` is invoked on a checkpoint.
    public static func nextStatus(
        after action: AICheckpointAction,
        from current: AICheckpointStatus
    ) -> AICheckpointStatus {
        switch action {
        case .restore: .restored
        case .branch: .branched
        case .inspect: current
        }
    }

    /// Builds a single VoiceOver summary describing the checkpoint.
    public static func accessibilitySummary(
        for checkpoint: AICheckpointMetadata,
        statusOverride: AICheckpointStatus? = nil,
        relativeTo reference: Date = Date()
    ) -> String {
        let effectiveStatus = statusOverride ?? checkpoint.status
        var parts = [
            "Checkpoint: \(checkpoint.label)",
            effectiveStatus.label
        ]
        if let branchName = checkpoint.branchName,
           !branchName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parts.append("Branch \(branchName)")
        }
        if let countLabel = messageCountLabel(checkpoint.messageCount) {
            parts.append(countLabel)
        }
        parts.append(relativeTimestamp(for: checkpoint.timestamp, relativeTo: reference))
        return parts.joined(separator: ", ")
    }
}

/// A conversation checkpoint and branching marker with timestamp, label,
/// status pill, and host-wired restore/branch/inspect actions.
public struct AICheckpoint: View {
    private let checkpoint: AICheckpointMetadata
    private let referenceDate: Date
    private let onRestore: ((AICheckpointMetadata) -> Void)?
    private let onBranch: ((AICheckpointMetadata) -> Void)?
    private let onInspect: ((AICheckpointMetadata) -> Void)?

    @State private var status: AICheckpointStatus
    @State private var restoreCount: Int = 0
    @State private var branchCount: Int = 0
    @State private var inspectCount: Int = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 15
    @ScaledMetric(relativeTo: .body) private var contentPadding: CGFloat = 12
    @ScaledMetric(relativeTo: .body) private var spacing: CGFloat = 10

    public init(
        checkpoint: AICheckpointMetadata,
        referenceDate: Date = Date(),
        onRestore: ((AICheckpointMetadata) -> Void)? = nil,
        onBranch: ((AICheckpointMetadata) -> Void)? = nil,
        onInspect: ((AICheckpointMetadata) -> Void)? = nil
    ) {
        self.checkpoint = checkpoint
        self.referenceDate = referenceDate
        self.onRestore = onRestore
        self.onBranch = onBranch
        self.onInspect = onInspect
        _status = State(initialValue: checkpoint.status)
    }

    public init(
        id: String = UUID().uuidString,
        label: String,
        detail: String? = nil,
        timestamp: Date = Date(),
        messageCount: Int? = nil,
        branchName: String? = nil,
        status: AICheckpointStatus = .saved,
        referenceDate: Date = Date(),
        onRestore: ((AICheckpointMetadata) -> Void)? = nil,
        onBranch: ((AICheckpointMetadata) -> Void)? = nil,
        onInspect: ((AICheckpointMetadata) -> Void)? = nil
    ) {
        self.init(
            checkpoint: AICheckpointMetadata(
                id: id,
                label: label,
                detail: detail,
                timestamp: timestamp,
                messageCount: messageCount,
                branchName: branchName,
                status: status
            ),
            referenceDate: referenceDate,
            onRestore: onRestore,
            onBranch: onBranch,
            onInspect: onInspect
        )
    }

    private var actions: [AICheckpointAction] {
        AICheckpointFormatting.availableActions(
            for: status,
            canRestore: onRestore != nil,
            canBranch: onBranch != nil,
            canInspect: onInspect != nil
        )
    }

    private var timestampLabel: String {
        AICheckpointFormatting.relativeTimestamp(for: checkpoint.timestamp, relativeTo: referenceDate)
    }

    private var messageCountLabel: String? {
        AICheckpointFormatting.messageCountLabel(checkpoint.messageCount)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            header
            if let detail = checkpoint.detail,
               !detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !actions.isEmpty {
                actionRow
            }
        }
        .padding(contentPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                .stroke(status.isActive ? theme.accent.opacity(0.45) : theme.border, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            AICheckpointFormatting.accessibilitySummary(
                for: checkpoint,
                statusOverride: status,
                relativeTo: referenceDate
            )
        )
        .onChange(of: checkpoint.status) { _, newValue in
            status = newValue
        }
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
            value: status
        )
    }

    // MARK: - Sections

    private var header: some View {
        HStack(alignment: .top, spacing: 8) {
            AIIcon(status.iconName, size: iconSize)
                .foregroundStyle(statusTint)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(checkpoint.label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let branchName = checkpoint.branchName,
                       !branchName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(branchName)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(theme.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(theme.accent.opacity(0.12), in: Capsule())
                    }
                }
                metadataRow
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            statusBadge
        }
    }

    private var metadataRow: some View {
        HStack(spacing: 6) {
            AIIcon(.clock, size: 11)
                .foregroundStyle(theme.muted)
            Text(timestampLabel)
                .font(.caption)
                .foregroundStyle(theme.muted)
            if let messageCountLabel {
                Text("·")
                    .font(.caption)
                    .foregroundStyle(theme.muted)
                Text(messageCountLabel)
                    .font(.caption)
                    .foregroundStyle(theme.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var statusBadge: some View {
        HStack(spacing: 4) {
            AIIcon(status.iconName, size: 11)
            Text(status.label)
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(theme.surface, in: Capsule())
        .foregroundStyle(statusTint)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Status: \(status.label)")
    }

    private var actionRow: some View {
        HStack(spacing: 8) {
            ForEach(actions, id: \.self) { action in
                actionButton(for: action)
            }
        }
    }

    @ViewBuilder
    private func actionButton(for action: AICheckpointAction) -> some View {
        let button = Button {
            perform(action)
        } label: {
            HStack(spacing: 6) {
                AIIcon(action.iconName, size: 13)
                Text(action.label)
                    .font(.footnote.weight(.medium))
            }
            .padding(.horizontal, 10)
            .frame(minHeight: AIHIG.hitTargetSize(for: 0))
        }
        .accessibilityLabel(action.label)
        .accessibilityHint(action.accessibilityHint)

        switch action {
        case .restore:
            button
                .buttonStyle(.borderedProminent)
                .sensoryFeedback(.success, trigger: restoreCount)
        case .branch:
            button
                .buttonStyle(.bordered)
                .sensoryFeedback(.selection, trigger: branchCount)
        case .inspect:
            button
                .buttonStyle(.plain)
                .foregroundStyle(theme.muted)
                .sensoryFeedback(.selection, trigger: inspectCount)
        }
    }

    // MARK: - Actions

    private func perform(_ action: AICheckpointAction) {
        status = AICheckpointFormatting.nextStatus(after: action, from: status)
        switch action {
        case .restore:
            restoreCount += 1
            onRestore?(checkpoint)
        case .branch:
            branchCount += 1
            onBranch?(checkpoint)
        case .inspect:
            inspectCount += 1
            onInspect?(checkpoint)
        }
    }

    // MARK: - Styling

    private var statusTint: Color {
        switch status {
        case .saved: theme.muted
        case .current: theme.accent
        case .restored: .green
        case .branched: theme.accent
        }
    }
}

#if DEBUG
#Preview("AI Checkpoint") {
    let now = Date()
    return ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            AICheckpoint(
                label: "Before API refactor",
                detail: "3 files modified, all unit tests passing",
                timestamp: now.addingTimeInterval(-180),
                messageCount: 14,
                branchName: "main",
                status: .saved,
                referenceDate: now,
                onRestore: { _ in },
                onBranch: { _ in },
                onInspect: { _ in }
            )
            AICheckpoint(
                label: "Current conversation tip",
                timestamp: now.addingTimeInterval(-20),
                messageCount: 18,
                branchName: "feat/auth",
                status: .current,
                referenceDate: now,
                onRestore: { _ in },
                onBranch: { _ in },
                onInspect: { _ in }
            )
            AICheckpoint(
                label: "Restored snapshot",
                timestamp: now.addingTimeInterval(-7200),
                messageCount: 1,
                status: .restored,
                referenceDate: now,
                onRestore: { _ in },
                onBranch: { _ in }
            )
            AICheckpoint(
                label: "Experiment: streaming parser",
                timestamp: now.addingTimeInterval(-86400 * 2),
                messageCount: 0,
                branchName: "exp/parser",
                status: .branched,
                referenceDate: now,
                onInspect: { _ in }
            )
        }
        .padding(24)
    }
    .frame(width: 540, height: 680)
}
#endif
