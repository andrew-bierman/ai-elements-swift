import SwiftUI

/// Execution state supplied by the host, never inferred from output text.
public enum AIToolState: Equatable, Sendable {
    case pending, running, completed, failed, cancelled

    public var label: String {
        switch self {
        case .pending: "Pending"
        case .running: "Running"
        case .completed: "Completed"
        case .failed: "Failed"
        case .cancelled: "Cancelled"
        }
    }
}

/// A native disclosure card for a real tool invocation. The host owns execution,
/// redaction, and truncation of potentially sensitive or large input/output.
/// Keep the view's identity stable to preserve manual expansion during updates.
public struct AITool: View {
    private let title: String
    private let state: AIToolState
    private let input: String?
    private let output: String?
    private let error: String?
    @State private var isExpanded: Bool
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 14

    public init(
        title: String,
        state: AIToolState,
        input: String? = nil,
        output: String? = nil,
        error: String? = nil,
        initiallyExpanded: Bool = false
    ) {
        self.title = title
        self.state = state
        self.input = input
        self.output = output
        self.error = error
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    public var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 12) {
                if let input, !input.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        // Labelled rows say what they are.
                        if AIToolInput.fields(in: input) == nil { heading("Input") }
                        AIToolInput(input)
                    }
                }
                section("Output", text: output)
                section("Error", text: error)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 10)
        } label: {
            AIAdaptiveRow {
                HStack(spacing: 8) {
                    AIIcon(.wrench, scaledSize: iconSize).foregroundStyle(theme.muted)
                    Text(title).font(.footnote.weight(.medium)).multilineTextAlignment(.leading)
                }
            } details: {
                HStack(spacing: 4) {
                    AIExecutionIndicator(state: state).accessibilityHidden(true)
                    Text(state.label).font(.caption).foregroundStyle(theme.muted)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .aiDisclosureStyle()
        .aiContentGroup()
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(.caption.weight(.semibold)).foregroundStyle(theme.muted)
    }

    @ViewBuilder private func section(_ title: String, text: String?) -> some View {
        if let text, !text.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                heading(title)
                Text(verbatim: text).font(.footnote.monospaced())
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Shared visual treatment, without a timer or inferred progress.
struct AIExecutionIndicator: View {
    let state: AIToolState
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .caption) private var size: CGFloat = 14

    var body: some View {
        Group {
            switch state {
            case .pending: AIIcon(.circle, scaledSize: size).foregroundStyle(theme.muted)
            case .running: AIIcon(.clock, scaledSize: size).foregroundStyle(theme.accent)
            case .completed: AIIcon(.circleCheckBig, scaledSize: size).foregroundStyle(theme.muted)
            case .failed: AIIcon(.circleX, scaledSize: size).foregroundStyle(.red)
            case .cancelled: AIIcon(.circleX, scaledSize: size).foregroundStyle(theme.muted)
            }
        }.frame(width: size + 2, height: size + 2)
    }
}

#if DEBUG
#Preview("Tool disclosures") {
    VStack(spacing: 12) {
        AITool(
            title: "Read Package.swift",
            state: .completed,
            input: "{\"path\": \"Package.swift\"}",
            output: "swift-tools-version: 5.9",
            initiallyExpanded: true
        )
        AITool(
            title: "Run Swift tests",
            state: .running,
            input: "swift test"
        )
    }
    .padding(24)
    .frame(width: 400)
}
#endif
