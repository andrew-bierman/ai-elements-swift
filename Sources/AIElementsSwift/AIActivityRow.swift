import SwiftUI

/// Execution state supplied by the host for an `AIActivityRow`.
public enum AIActivityState: Equatable, Sendable {
    case pending
    case running
    case completed
    case failed

    fileprivate var accessibilityDescription: String {
        switch self {
        case .pending: "Pending"
        case .running: "Running"
        case .completed: "Completed"
        case .failed: "Failed"
        }
    }
}

/// Displays an explicit state supplied by the execution layer.
public struct AIActivityRow: View, Equatable {
    private let title: String
    private let detail: String?
    private let state: AIActivityState
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .caption) private var indicatorSize: CGFloat = 16

    public init(title: String, detail: String? = nil, state: AIActivityState) {
        self.title = title
        self.detail = detail
        self.state = state
    }

    nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.title == rhs.title && lhs.detail == rhs.detail && lhs.state == rhs.state
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 8) {
            stateIndicator.frame(width: indicatorSize, height: indicatorSize).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.footnote.weight(.medium))
                if let detail, !detail.isEmpty {
                    Text(detail).font(.footnote).foregroundStyle(theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityHint(state.accessibilityDescription)
        .accessibilityValue(state.accessibilityDescription)
    }

    @ViewBuilder private var stateIndicator: some View {
        switch state {
        case .pending: AIExecutionIndicator(state: .pending)
        case .running: AIExecutionIndicator(state: .running)
        case .completed: AIExecutionIndicator(state: .completed)
        case .failed: AIExecutionIndicator(state: .failed)
        }
    }
}

#if DEBUG
#Preview("Activity rows") {
    VStack(alignment: .leading, spacing: 12) {
        AIActivityRow(title: "Queued search", state: .pending)
        AIActivityRow(title: "Indexing workspace", detail: "Scanning 142 Swift files", state: .running)
        AIActivityRow(title: "Tests passed", detail: "48 suites in 1.9 s", state: .completed)
        AIActivityRow(title: "Upload failed", detail: "Connection timed out", state: .failed)
    }
    .padding(24)
    .frame(width: 360)
}
#endif
