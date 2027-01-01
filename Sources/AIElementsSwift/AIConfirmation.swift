import SwiftUI

/// The lifecycle of an explicit user consent request.
///
/// The host owns the decision; the view only renders the state it is given
/// and reports the transitions the user asked for.
public enum AIApprovalState: String, Equatable, Sendable, CaseIterable {
    /// Awaiting a decision from the user.
    case pending
    /// The user allowed the tool call to run.
    case approved
    /// The user refused the tool call.
    case denied
    /// The user supplied an edited response to an elicitation.
    case responded

    /// A short, human-readable status label.
    public var label: String {
        switch self {
        case .pending: "Awaiting approval"
        case .approved: "Approved"
        case .denied: "Denied"
        case .responded: "Responded"
        }
    }

    /// The SF Symbol that represents the state.
    public var iconName: AIIconName {
        switch self {
        case .pending: .clock
        case .approved: .circleCheckBig
        case .denied: .circleX
        case .responded: .cornerDownLeft
        }
    }

    /// Terminal states no longer accept new transitions.
    public var isTerminal: Bool { self != .pending }

    /// The state reached by applying `action`, or `nil` when the transition
    /// is not allowed from the current state.
    public func transition(_ action: AIApprovalAction) -> AIApprovalState? {
        guard !isTerminal else { return nil }
        switch action {
        case .approve: return .approved
        case .deny: return .denied
        case .respond: return .responded
        }
    }
}

/// A decision the user can take on a confirmation card.
public enum AIApprovalAction: String, Equatable, Sendable, CaseIterable {
    case approve
    case deny
    case respond

    /// The accessibility label of the control that performs the action.
    public var label: String {
        switch self {
        case .approve: "Approve"
        case .deny: "Deny"
        case .respond: "Send response"
        }
    }
}

/// How risky the requested action is, as understood by the host.
public enum AIConfirmationRiskLevel: String, Equatable, Sendable, CaseIterable {
    case none
    case low
    case medium
    case high

    /// The short label rendered next to the risk icon.
    public var label: String {
        switch self {
        case .none: "No risk"
        case .low: "Low risk"
        case .medium: "Medium risk"
        case .high: "High risk"
        }
    }

    /// The SF Symbol that represents the level.
    public var iconName: AIIconName {
        switch self {
        case .none: .check
        case .low: .circle
        case .medium: .circleAlert
        case .high: .circleAlert
        }
    }

    /// A default explanation shown when the host does not provide one.
    public var summary: String {
        switch self {
        case .none: "This request does not change anything."
        case .low: "Reads or summarizes existing content."
        case .medium: "May modify workspace state."
        case .high: "Can modify or delete data, and may cost money."
        }
    }

    /// Whether the level deserves a prominent visual treatment.
    public var isElevated: Bool { self == .medium || self == .high }
}

/// A single parameter (or argument) of the requested tool call.
public struct AIConfirmationParameter: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let value: String
    /// Sensitive values are masked so they never reach the screen.
    public let isSensitive: Bool

    public init(id: String? = nil, name: String, value: String, isSensitive: Bool = false) {
        self.id = id ?? name
        self.name = name
        self.value = value
        self.isSensitive = isSensitive
    }

    /// The value as it should be rendered.
    public var displayValue: String {
        isSensitive ? "••••••" : value
    }
}

/// A card asking the user to approve, deny, or edit a proposed tool call.
///
/// The view never executes anything: it reports the user's intent through
/// callbacks and renders the approval state supplied by the host. Give it `.id(callID)` when one place on screen
/// shows several requests in turn, so a decision or an edit never carries over to the next one.
public struct AIConfirmation: View {
    private let toolName: String
    private let parameters: [AIConfirmationParameter]
    private let risk: AIConfirmationRiskLevel
    private let riskSummary: String?
    private let proposedInput: String?
    private let isEditable: Bool
    private let onApprove: (String?) -> Void
    private let onDeny: () -> Void
    private let onRespond: (String) -> Void
    private let onStateChange: (AIApprovalState) -> Void

    @State private var state: AIApprovalState
    @State private var isEditing: Bool
    /// What the person changed the input to, or `nil` while it is still what was proposed.
    @State private var editedInput: String?
    @State private var didDiscardEdit = false
    @State private var approveCount: Int = 0
    @State private var denyCount: Int = 0
    @State private var editCount: Int = 0
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 16
    @ScaledMetric(relativeTo: .body) private var spacing: CGFloat = 10

    public init(
        toolName: String,
        parameters: [AIConfirmationParameter] = [],
        risk: AIConfirmationRiskLevel = .low,
        riskSummary: String? = nil,
        proposedInput: String? = nil,
        isEditable: Bool = false,
        initialState: AIApprovalState = .pending,
        onApprove: @escaping (String?) -> Void = { _ in },
        onDeny: @escaping () -> Void = {},
        onRespond: @escaping (String) -> Void = { _ in },
        onStateChange: @escaping (AIApprovalState) -> Void = { _ in }
    ) {
        self.toolName = toolName
        self.parameters = parameters
        self.risk = risk
        self.riskSummary = riskSummary
        self.proposedInput = proposedInput
        self.isEditable = isEditable
        self.onApprove = onApprove
        self.onDeny = onDeny
        self.onRespond = onRespond
        self.onStateChange = onStateChange
        _state = State(initialValue: initialState)
        _isEditing = State(initialValue: false)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            header
            if !parameters.isEmpty { parameterList }
            riskRow
            if isEditing {
                editor
            } else if !input.isEmpty || approvedEdit != nil {
                inputSection
            }
            if didDiscardEdit, editedInput == nil {
                Text("The request changed, so your edit was discarded.")
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            actionRow
        }
        .aiContentGroup()
        .onChange(of: proposedInput) { old, _ in
            // An edit of the earlier proposal must not be sent as an answer to this one.
            if state == .pending, approvedEdit(of: old) != nil, editedInput != proposedInput { didDiscardEdit = true }
            editedInput = nil
            isEditing = false
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Approval request for \(toolName)")
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: state)
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: isEditing)
    }

    // MARK: - Sections

    private var header: some View {
        AIWrappingRow(alignment: .top, spacing: 8) {
            AIIcon(.wrench, scaledSize: iconSize).foregroundStyle(theme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(toolName).font(.headline).fixedSize(horizontal: false, vertical: true)
                Text(state.label).font(.caption).foregroundStyle(theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            stateBadge
        }
    }

    private var stateBadge: some View {
        HStack(spacing: 4) {
            AIIcon(state.iconName, size: 12)
            Text(state.label).font(.caption.weight(.medium))
        }
        .foregroundStyle(stateTint)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Status: \(state.label)")
    }

    private var parameterList: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(approvedEdit == nil ? "Parameters" : "Original parameters").font(.caption.weight(.semibold)).foregroundStyle(theme.muted)
            ForEach(parameters) { parameter in
                let value = AIToolInput.revealingHiddenCharacters(in: parameter.displayValue)
                AIWrappingRow(alignment: .firstTextBaseline, spacing: 6) {
                    Text(parameter.name).font(.footnote).foregroundStyle(theme.muted)
                    Text(verbatim: value).font(.footnote.monospaced())
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(parameter.name): \(value)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var riskRow: some View {
        HStack(alignment: .top, spacing: 6) {
            AIIcon(risk.iconName, size: 13).foregroundStyle(risk.isElevated ? .orange : theme.muted)
            VStack(alignment: .leading, spacing: 2) {
                Text(risk.label).font(.caption.weight(.semibold))
                    .foregroundStyle(risk.isElevated ? .orange : theme.muted)
                Text(riskSummary ?? risk.summary).font(.caption).foregroundStyle(theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Risk: \(risk.label). \(riskSummary ?? risk.summary)")
    }

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(approvedEdit == nil ? "Input" : "Input (edited)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.muted)
            if input.isEmpty {
                Text("Empty").font(.footnote).foregroundStyle(theme.muted)
            } else if let shown = Self.masking(parameters, in: input) {
                AIToolInput(shown)
            } else {
                Label("Hidden, because protected values can't be told apart from the rest. You can't see all of what "
                      + "you would approve.", systemImage: "eye.slash")
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var input: String { editedInput ?? proposedInput ?? "" }

    private var approvedEdit: String? { approvedEdit(of: proposedInput) }

    private func approvedEdit(of proposed: String?) -> String? {
        editedInput.flatMap { Self.edit($0, of: proposed) }
    }

    /// The edited input, or `nil` when it is still what was proposed.
    static func edit(_ input: String, of proposed: String?) -> String? {
        input.utf8.elementsEqual((proposed ?? "").utf8) ? nil : input
    }

    /// Hides the values of sensitive parameters wherever the input repeats them.
    static func masking(_ parameters: [AIConfirmationParameter], in input: String) -> String? {
        let sensitive = parameters.filter(\.isSensitive)
        guard !sensitive.isEmpty else { return input }
        return AIToolInput.masking(
            names: Set(sensitive.map(\.name)), values: sensitive.map(\.value).filter { !$0.isEmpty }, in: input)
    }

    @ViewBuilder private var editor: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Edit input").font(.caption.weight(.semibold)).foregroundStyle(theme.muted)
            TextField("Input", text: Binding(get: { input }, set: { editedInput = $0 }), axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .font(.footnote.monospaced())
                .accessibilityLabel("Input")
                .accessibilityHint("Edit the value before sending it back")
        }
    }

    private var actionRow: some View {
        AIFlowLayout(spacing: 8) {
            if state == .pending {
                Button(action: approve) {
                    controlLabel("Approve", icon: .check)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accent)
                .sensoryFeedback(.success, trigger: approveCount)
                .accessibilityLabel("Approve")
                .accessibilityHint("Allows \(toolName) to run")

                Button(action: deny) {
                    controlLabel("Deny", icon: .x)
                }
                .buttonStyle(.bordered)
                .tint(.red)
                .sensoryFeedback(.warning, trigger: denyCount)
                .accessibilityLabel("Deny")
                .accessibilityHint("Refuses the request")
            }

            if isEditable && state == .pending {
                Button(action: toggleEditor) {
                    controlLabel(isEditing ? "Done" : "Edit input", icon: .squarePen)
                }
                .buttonStyle(.bordered)
                .sensoryFeedback(.selection, trigger: editCount)
                .accessibilityLabel(isEditing ? "Done editing" : "Edit input")
                .accessibilityHint("Change the input before sending it back")
            }

            if isEditing {
                Button(action: submitResponse) {
                    controlLabel("Send", icon: .arrowUp)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accent)
                .accessibilityLabel("Send response")
                .accessibilityHint("Sends the edited input back")
            }
        }
        .aiDecisionControlSize()
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Actions

    private func controlLabel(_ title: String, icon: AIIconName) -> some View {
        HStack(spacing: 6) {
            AIIcon(icon, size: 13)
            Text(title).font(.footnote.weight(.medium))
        }
    }

    private func approve() {
        guard let next = state.transition(.approve) else { return }
        state = next
        approveCount += 1
        isEditing = false
        onApprove(approvedEdit)
        onStateChange(next)
    }

    private func deny() {
        guard let next = state.transition(.deny) else { return }
        state = next
        denyCount += 1
        onDeny()
        onStateChange(next)
    }

    private func toggleEditor() {
        isEditing.toggle()
        editCount += 1
    }

    private func submitResponse() {
        guard let next = state.transition(.respond) else { return }
        state = next
        isEditing = false
        onRespond(input)
        onStateChange(next)
    }

    // MARK: - Styling

    private var stateTint: Color {
        switch state {
        case .pending: theme.muted
        case .approved: .green
        case .denied: .red
        case .responded: theme.accent
        }
    }
}

#if DEBUG
#Preview("Confirmation states") {
    ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            AIConfirmation(
                toolName: "delete_file",
                parameters: [
                    AIConfirmationParameter(name: "path", value: "/Users/me/Notes/roadmap.md"),
                    AIConfirmationParameter(name: "token", value: "sk-live-9f3", isSensitive: true)
                ],
                risk: .high,
                riskSummary: "Deletes a document from disk. This cannot be undone.",
                proposedInput: "/Users/me/Notes/roadmap.md",
                isEditable: true
            )
            AIConfirmation(
                toolName: "send_email",
                parameters: [AIConfirmationParameter(name: "to", value: "team@example.com")],
                risk: .medium,
                initialState: .approved
            )
            AIConfirmation(
                toolName: "run_shell",
                parameters: [AIConfirmationParameter(name: "command", value: "rm -rf build")],
                risk: .high,
                initialState: .denied
            )
        }.padding(24)
    }.frame(width: 520, height: 780)
}
#endif
