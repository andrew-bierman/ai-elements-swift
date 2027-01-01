import SwiftUI

/// Available output panes inside `AISandboxOutput`.
public enum AISandboxTab: String, Equatable, Hashable, Sendable, CaseIterable, Identifiable {
    case code
    case stdout
    case stderr
    case artifacts

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .code: "Code"
        case .stdout: "Stdout"
        case .stderr: "Stderr"
        case .artifacts: "Artifacts"
        }
    }

    public var systemName: String {
        switch self {
        case .code: "chevron.left.forwardslash.chevron.right"
        case .stdout: "terminal"
        case .stderr: "exclamationmark.triangle"
        case .artifacts: "shippingbox"
        }
    }
}

/// Explicit host-supplied execution status for `AISandboxOutput`.
public enum AISandboxStatus: String, Equatable, Sendable, CaseIterable {
    case idle
    case running
    case succeeded
    case failed
    case timedOut
    case cancelled

    public var label: String {
        switch self {
        case .idle: "Ready"
        case .running: "Running"
        case .succeeded: "Succeeded"
        case .failed: "Failed"
        case .timedOut: "Timed out"
        case .cancelled: "Cancelled"
        }
    }

    public var iconName: AIIconName {
        switch self {
        case .idle: .circle
        case .running: .loaderCircle
        case .succeeded: .circleCheckBig
        case .failed: .circleX
        case .timedOut: .clock
        case .cancelled: .x
        }
    }

    public var isRunning: Bool { self == .running }

    public var isTerminal: Bool {
        self == .succeeded || self == .failed || self == .timedOut || self == .cancelled
    }
}

/// An output artifact emitted by a sandboxed run (image, file, dataset, etc.).
public struct AISandboxArtifact: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let kind: String?
    public let byteSize: Int?
    public let preview: String?

    public init(
        id: String? = nil,
        name: String,
        kind: String? = nil,
        byteSize: Int? = nil,
        preview: String? = nil
    ) {
        self.id = id ?? name
        self.name = name
        self.kind = kind
        self.byteSize = byteSize
        self.preview = preview
    }

    public var formattedSize: String? {
        AISandboxOutputHelper.formatByteSize(byteSize)
    }
}

/// Bounded line preview result for sandbox stdout/stderr panes.
public struct AISandboxTruncatedOutput: Equatable, Sendable {
    public let text: String
    public let isTruncated: Bool
    public let hiddenLineCount: Int
    public let totalLineCount: Int

    public init(text: String, isTruncated: Bool, hiddenLineCount: Int, totalLineCount: Int) {
        self.text = text
        self.isTruncated = isTruncated
        self.hiddenLineCount = hiddenLineCount
        self.totalLineCount = totalLineCount
    }
}

/// Pure, unit-testable tab resolution, truncation, and formatting helpers for `AISandboxOutput`.
public enum AISandboxOutputHelper {
    /// Returns tabs that have content, always keeping `.code` when present or as fallback.
    public static func availableTabs(
        code: String?,
        stdout: String?,
        stderr: String?,
        artifacts: [AISandboxArtifact]
    ) -> [AISandboxTab] {
        var tabs: [AISandboxTab] = []
        if hasText(code) { tabs.append(.code) }
        if hasText(stdout) { tabs.append(.stdout) }
        if hasText(stderr) { tabs.append(.stderr) }
        if !artifacts.isEmpty { tabs.append(.artifacts) }
        return tabs.isEmpty ? [.code] : tabs
    }

    /// Selects the most informative initial tab for the current run status.
    public static func defaultTab(
        status: AISandboxStatus,
        code: String?,
        stdout: String?,
        stderr: String?,
        artifacts: [AISandboxArtifact]
    ) -> AISandboxTab {
        if (status == .failed || status == .timedOut), hasText(stderr) {
            return .stderr
        }
        if hasText(stdout) { return .stdout }
        if !artifacts.isEmpty { return .artifacts }
        if hasText(stderr) { return .stderr }
        return .code
    }

    /// Truncates multi-line output to `maxLines` while preserving line counts.
    public static func truncate(_ text: String, maxLines: Int = 12) -> AISandboxTruncatedOutput {
        let limit = max(maxLines, 1)
        guard !text.isEmpty else {
            return AISandboxTruncatedOutput(text: "", isTruncated: false, hiddenLineCount: 0, totalLineCount: 0)
        }
        let lines = text.components(separatedBy: .newlines)
        guard lines.count > limit else {
            return AISandboxTruncatedOutput(
                text: text,
                isTruncated: false,
                hiddenLineCount: 0,
                totalLineCount: lines.count
            )
        }
        return AISandboxTruncatedOutput(
            text: lines.prefix(limit).joined(separator: "\n"),
            isTruncated: true,
            hiddenLineCount: lines.count - limit,
            totalLineCount: lines.count
        )
    }

    /// Formats a status/exit badge label without fabricating exit codes.
    public static func exitBadgeLabel(exitCode: Int?, status: AISandboxStatus) -> String {
        if let exitCode, status.isTerminal {
            return "exit \(exitCode)"
        }
        return status.label
    }

    /// Formats a valid non-negative host duration.
    public static func durationLabel(_ seconds: TimeInterval?) -> String? {
        guard let seconds, seconds.isFinite, seconds >= 0 else { return nil }
        let clamped = min(seconds, 31_536_000)
        let tenths = Int((clamped * 10).rounded())
        if tenths < 10 {
            return "\(Int((clamped * 1000).rounded()))ms"
        }
        let wholeSeconds = tenths / 10
        if wholeSeconds < 60 {
            return "\(wholeSeconds).\(tenths % 10)s"
        }
        return "\(wholeSeconds / 60)m \(wholeSeconds % 60)s"
    }

    /// Formats a non-negative byte size without locale variance.
    public static func formatByteSize(_ bytes: Int?) -> String? {
        guard let bytes, bytes >= 0 else { return nil }
        if bytes < 1_024 { return "\(bytes) B" }
        let kbTenths = (bytes * 10 + 512) / 1_024
        if kbTenths < 10_240 {
            let whole = kbTenths / 10
            let frac = kbTenths % 10
            return frac == 0 ? "\(whole) KB" : "\(whole).\(frac) KB"
        }
        let mbTenths = (bytes * 10 + 524_288) / 1_048_576
        let whole = mbTenths / 10
        let frac = mbTenths % 10
        return frac == 0 ? "\(whole) MB" : "\(whole).\(frac) MB"
    }

    private static func hasText(_ text: String?) -> Bool {
        guard let text else { return false }
        return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// Tabbed Liquid Glass code-execution sandbox card displaying code, stdout,
/// stderr, and generated artifacts alongside runtime, exit code, duration,
/// and host-owned rerun/stop/copy controls.
public struct AISandboxOutput: View {
    private let title: String
    private let runtime: String
    private let language: AICodeLanguage
    private let status: AISandboxStatus
    private let exitCode: Int?
    private let duration: TimeInterval?
    private let code: String?
    private let stdout: String?
    private let stderr: String?
    private let artifacts: [AISandboxArtifact]
    private let maxPreviewLines: Int
    private let onRerun: (() -> Void)?
    private let onStop: (() -> Void)?
    private let onSelectArtifact: ((AISandboxArtifact) -> Void)?

    @State private var selectedTab: AISandboxTab
    @State private var showFullOutput = false

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 13

    public init(
        title: String = "Sandbox",
        runtime: String,
        language: AICodeLanguage = .plainText,
        status: AISandboxStatus,
        exitCode: Int? = nil,
        duration: TimeInterval? = nil,
        code: String? = nil,
        stdout: String? = nil,
        stderr: String? = nil,
        artifacts: [AISandboxArtifact] = [],
        initialTab: AISandboxTab? = nil,
        maxPreviewLines: Int = 12,
        onRerun: (() -> Void)? = nil,
        onStop: (() -> Void)? = nil,
        onSelectArtifact: ((AISandboxArtifact) -> Void)? = nil
    ) {
        self.title = title
        self.runtime = runtime
        self.language = language
        self.status = status
        self.exitCode = exitCode
        self.duration = duration
        self.code = code
        self.stdout = stdout
        self.stderr = stderr
        self.artifacts = artifacts
        self.maxPreviewLines = max(maxPreviewLines, 1)
        self.onRerun = onRerun
        self.onStop = onStop
        self.onSelectArtifact = onSelectArtifact
        let resolved = initialTab ?? AISandboxOutputHelper.defaultTab(
            status: status,
            code: code,
            stdout: stdout,
            stderr: stderr,
            artifacts: artifacts
        )
        _selectedTab = State(initialValue: resolved)
    }

    private var tabs: [AISandboxTab] {
        AISandboxOutputHelper.availableTabs(code: code, stdout: stdout, stderr: stderr, artifacts: artifacts)
    }

    private var activeTab: AISandboxTab {
        tabs.contains(selectedTab) ? selectedTab : (tabs.first ?? .code)
    }

    private var activeCopyableText: String? {
        switch activeTab {
        case .code: code
        case .stdout: stdout
        case .stderr: stderr
        case .artifacts:
            artifacts.isEmpty ? nil : artifacts.map(\.name).joined(separator: "\n")
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if tabs.count > 1 { tabBar }
            tabContent
        }
        .aiContentGroup()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title), \(runtime), \(status.label)")
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Label {
                    Text(title).font(.footnote.weight(.semibold))
                } icon: {
                    AIIcon(.monitor, scaledSize: iconSize).foregroundStyle(theme.muted)
                }
                AIAdaptiveRow {
                    statusLabel
                } details: {
                    Text([runtime, AISandboxOutputHelper.durationLabel(duration)].compactMap { $0 }.joined(separator: ", "))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(theme.muted)
                }
            }
            if status.isRunning, let onStop {
                headerButton("Stop", icon: .square, role: .destructive, action: onStop)
            } else if !status.isRunning, let onRerun {
                headerButton("Run Again", icon: .rotateCcw, action: onRerun)
            }
            if let activeCopyableText {
                AICopyButton(label: "Copy \(activeTab.label)") { activeCopyableText }
            }
        }
    }

    private var statusLabel: some View {
        let text = AISandboxOutputHelper.exitBadgeLabel(exitCode: exitCode, status: status)
        return HStack(spacing: 4) {
            AIIcon(status.iconName, scaledSize: iconSize)
            if status.isRunning && AIHIG.shouldAnimate(reduceMotion: reduceMotion) {
                AIShimmer(text)
            } else {
                Text(text)
            }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(statusTint)
    }

    private func headerButton(
        _ label: String, icon: AIIconName, role: ButtonRole? = nil, action: @escaping () -> Void
    ) -> some View {
        Button(role: role, action: action) {
            Label(label, systemImage: icon.systemName)
                .labelStyle(.iconOnly)
                .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .help(label)
    }

    // MARK: - Tabs

    private var tabBar: some View {
        Picker("Output", selection: Binding(get: { activeTab }, set: { selectedTab = $0 })) {
            ForEach(tabs) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .onChange(of: selectedTab) { showFullOutput = false }
    }

    // MARK: - Content

    @ViewBuilder private var tabContent: some View {
        switch activeTab {
        case .code:
            if let code, !code.isEmpty {
                AICodeBlock(code, language: language, showsLineNumbers: true)
            } else {
                emptyPane("No code supplied")
            }

        case .stdout:
            outputPane(stdout ?? "", isError: false)

        case .stderr:
            outputPane(stderr ?? "", isError: true)

        case .artifacts:
            artifactsPane
        }
    }

    @ViewBuilder private func outputPane(_ raw: String, isError: Bool) -> some View {
        if raw.isEmpty {
            emptyPane(isError ? "No stderr output" : "No stdout output")
        } else {
            let truncated = AISandboxOutputHelper.truncate(raw, maxLines: maxPreviewLines)
            let displayText = showFullOutput ? raw : truncated.text

            VStack(alignment: .leading, spacing: 4) {
                AISidewaysScroll {
                    Text(verbatim: displayText)
                        .font(.footnote.monospaced())
                        .foregroundStyle(isError ? .red : .primary)
                        .textSelection(.enabled)
                        .fixedSize()
                }
                if truncated.isTruncated {
                    Button(showFullOutput ? "Show Less" : "Show \(truncated.hiddenLineCount) More Lines") {
                        showFullOutput.toggle()
                    }
                    .font(.footnote)
                    .buttonStyle(.borderless)
                    .frame(minHeight: theme.minimumInteractiveSize)
                }
            }
        }
    }

    @ViewBuilder private var artifactsPane: some View {
        if artifacts.isEmpty {
            emptyPane("No artifacts generated")
        } else {
            ForEach(artifacts) { artifact in
                if let onSelectArtifact {
                    Button { onSelectArtifact(artifact) } label: { artifactRow(artifact) }
                        .buttonStyle(.plain)
                } else {
                    artifactRow(artifact)
                }
            }
        }
    }

    private func artifactRow(_ artifact: AISandboxArtifact) -> some View {
        AIAdaptiveRow {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                AIIcon(.fileText, scaledSize: iconSize).foregroundStyle(theme.muted)
                VStack(alignment: .leading, spacing: 2) {
                    Text(artifact.name).font(.footnote.weight(.medium))
                    if let preview = artifact.preview, !preview.isEmpty {
                        Text(preview).font(.caption).foregroundStyle(theme.muted)
                    }
                }
                .multilineTextAlignment(.leading)
            }
        } details: {
            Text([artifact.kind, artifact.formattedSize].compactMap { $0 }.joined(separator: ", "))
                .font(.caption.monospacedDigit())
                .foregroundStyle(theme.muted)
        }
        .frame(minHeight: theme.minimumInteractiveSize)
        .contentShape(Rectangle())
    }

    private func emptyPane(_ message: String) -> some View {
        Text(message)
            .font(.footnote)
            .foregroundStyle(theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var statusTint: Color {
        switch status {
        case .idle, .cancelled: theme.muted
        case .running: theme.accent
        case .succeeded: .green
        case .failed, .timedOut: .red
        }
    }
}

#if DEBUG
#Preview("Sandbox output") {
    ScrollView {
        AISandboxOutput(
            title: "Benchmark parser",
            runtime: "Python 3.12",
            language: .python,
            status: .succeeded,
            exitCode: 0,
            duration: 1.42,
            code: "import json\nprint(json.dumps({'passed': 42, 'ms': 18}))",
            stdout: "{\"passed\": 42, \"ms\": 18}\nAll assertions green.",
            artifacts: [
                AISandboxArtifact(name: "report.json", kind: "JSON", byteSize: 2_450, preview: "42 assertions passed")
            ],
            onRerun: {},
            onSelectArtifact: { _ in }
        )
        .padding(24)
    }
    .frame(width: 560, height: 420)
}
#endif
