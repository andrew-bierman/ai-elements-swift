import SwiftUI

/// Outcome of a test case or aggregated suite.
public enum AITestStatus: String, CaseIterable, Equatable, Hashable, Sendable {
    case passed
    case failed
    case skipped
    case running

    public var label: String {
        switch self {
        case .passed: "Passed"
        case .failed: "Failed"
        case .skipped: "Skipped"
        case .running: "Running"
        }
    }

    public var systemName: String {
        switch self {
        case .passed: "checkmark.circle.fill"
        case .failed: "xmark.circle.fill"
        case .skipped: "minus.circle.fill"
        case .running: "circle.dashed"
        }
    }

    public var color: Color {
        switch self {
        case .passed: .green
        case .failed: .red
        case .skipped: .orange
        case .running: .blue
        }
    }
}

/// Filter options for `AITestResults`.
public enum AITestFilter: String, CaseIterable, Equatable, Hashable, Sendable {
    case all
    case passed
    case failed
    case skipped

    public var label: String {
        switch self {
        case .all: "All"
        case .passed: "Passed"
        case .failed: "Failed"
        case .skipped: "Skipped"
        }
    }

    func matches(_ status: AITestStatus) -> Bool {
        switch self {
        case .all: true
        case .passed: status == .passed
        case .failed: status == .failed
        case .skipped: status == .skipped
        }
    }
}

/// A single test case execution result.
public struct AITestCaseResult: Identifiable, Equatable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var status: AITestStatus
    public var duration: TimeInterval?
    public var failureMessage: String?
    public var fileLocation: String?

    public init(
        id: String? = nil,
        name: String,
        status: AITestStatus,
        duration: TimeInterval? = nil,
        failureMessage: String? = nil,
        fileLocation: String? = nil
    ) {
        self.id = id ?? name
        self.name = name
        self.status = status
        self.duration = duration
        self.failureMessage = failureMessage
        self.fileLocation = fileLocation
    }
}

/// A test suite containing individual test case results.
public struct AITestSuiteResult: Identifiable, Equatable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var cases: [AITestCaseResult]
    public var duration: TimeInterval?

    public init(
        id: String? = nil,
        name: String,
        cases: [AITestCaseResult],
        duration: TimeInterval? = nil
    ) {
        self.id = id ?? name
        self.name = name
        self.cases = cases
        self.duration = duration
    }
}

/// Aggregated pass/fail/skip/running counts and duration across suites.
public struct AITestSummary: Equatable, Sendable {
    public var total: Int
    public var passed: Int
    public var failed: Int
    public var skipped: Int
    public var running: Int
    public var totalDuration: TimeInterval?

    public init(
        total: Int,
        passed: Int,
        failed: Int,
        skipped: Int,
        running: Int,
        totalDuration: TimeInterval?
    ) {
        self.total = total
        self.passed = passed
        self.failed = failed
        self.skipped = skipped
        self.running = running
        self.totalDuration = totalDuration
    }

    public var overallStatus: AITestStatus {
        if running > 0 { return .running }
        if failed > 0 { return .failed }
        if passed > 0 { return .passed }
        if skipped > 0 { return .skipped }
        return .passed
    }

    public var passRate: Double {
        guard total > 0 else { return 0 }
        return Double(passed) / Double(total)
    }

    public var headline: String {
        guard total > 0 else { return "No tests" }
        if running > 0 {
            return "Running \(total) \(total == 1 ? "test" : "tests")"
        }
        if failed == 0 && skipped == 0 {
            return "All \(passed) passed"
        }
        return "\(passed)/\(total) passed"
    }
}

/// Pure, testable summary, filtering, and formatting helpers for `AITestResults`.
public enum AITestResultsHelper {
    /// Summarizes one or more test suites.
    public static func summarize(_ suites: [AITestSuiteResult]) -> AITestSummary {
        var total = 0
        var passed = 0
        var failed = 0
        var skipped = 0
        var running = 0
        var durationSum: TimeInterval = 0
        var hasDuration = false

        for suite in suites {
            if let suiteDuration = validDuration(suite.duration) {
                durationSum += suiteDuration
                hasDuration = true
            } else {
                for testCase in suite.cases {
                    if let d = validDuration(testCase.duration) {
                        durationSum += d
                        hasDuration = true
                    }
                }
            }

            for testCase in suite.cases {
                total += 1
                switch testCase.status {
                case .passed: passed += 1
                case .failed: failed += 1
                case .skipped: skipped += 1
                case .running: running += 1
                }
            }
        }

        return AITestSummary(
            total: total,
            passed: passed,
            failed: failed,
            skipped: skipped,
            running: running,
            totalDuration: hasDuration ? durationSum : nil
        )
    }

    /// Summarizes a flat list of test cases.
    public static func summarize(cases: [AITestCaseResult], duration: TimeInterval? = nil) -> AITestSummary {
        summarize([AITestSuiteResult(name: "Suite", cases: cases, duration: duration)])
    }

    /// Filters suites by status filter and optional search query.
    public static func filter(
        _ suites: [AITestSuiteResult],
        by filter: AITestFilter,
        query: String = ""
    ) -> [AITestSuiteResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if filter == .all && trimmed.isEmpty {
            return suites.filter { !$0.cases.isEmpty }
        }

        return suites.compactMap { suite in
            let suiteMatchesQuery = trimmed.isEmpty
                || suite.name.localizedCaseInsensitiveContains(trimmed)

            let filteredCases = suite.cases.filter { testCase in
                guard filter.matches(testCase.status) else { return false }
                if trimmed.isEmpty || suiteMatchesQuery { return true }
                return testCase.name.localizedCaseInsensitiveContains(trimmed)
                    || (testCase.failureMessage?.localizedCaseInsensitiveContains(trimmed) ?? false)
                    || (testCase.fileLocation?.localizedCaseInsensitiveContains(trimmed) ?? false)
            }

            guard !filteredCases.isEmpty else { return nil }
            var copy = suite
            copy.cases = filteredCases
            return copy
        }
    }

    /// Formats a valid, finite, non-negative duration for display.
    public static func formatDuration(_ duration: TimeInterval?) -> String? {
        guard let d = validDuration(duration) else { return nil }
        if d < 1.0 {
            return "\(Int((d * 1000).rounded()))ms"
        }
        if d < 60.0 {
            return "\(AINumberFormat.fixed(d, decimals: 2))s"
        }
        let minutes = Int(d) / 60
        let seconds = Int(d) % 60
        return "\(minutes)m \(seconds)s"
    }

    /// Builds a readable VoiceOver summary string.
    public static func accessibilitySummary(for summary: AITestSummary) -> String {
        guard summary.total > 0 else { return "Test results: No tests" }
        var parts = ["Test results: \(summary.passed) passed"]
        if summary.failed > 0 { parts.append("\(summary.failed) failed") }
        if summary.skipped > 0 { parts.append("\(summary.skipped) skipped") }
        if summary.running > 0 { parts.append("\(summary.running) running") }
        if let duration = formatDuration(summary.totalDuration) {
            parts.append("Duration \(duration)")
        }
        return parts.joined(separator: ", ")
    }

    private static func validDuration(_ value: TimeInterval?) -> TimeInterval? {
        guard let value, value.isFinite, value >= 0 else { return nil }
        return value
    }
}

/// A structured test suite and test case results card with duration, filtering,
/// and failure detail disclosure.
public struct AITestResults: View {
    private let suites: [AITestSuiteResult]
    private let title: String
    private let summary: AITestSummary

    @State private var selectedFilter: AITestFilter = .all
    @State private var expandedSuiteIDs: Set<String>
    @State private var expandedFailureIDs: Set<String> = []
    @State private var filterTrigger = 0
    @State private var toggleTrigger = 0
    @State private var copyTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 14

    public init(
        _ suites: [AITestSuiteResult],
        title: String = "Test Results",
        initiallyExpandedFailures: Bool = true
    ) {
        self.suites = suites
        self.title = title
        self.summary = AITestResultsHelper.summarize(suites)
        if initiallyExpandedFailures {
            let failingSuites = suites
                .filter { $0.cases.contains { $0.status == .failed } }
                .map(\.id)
            _expandedSuiteIDs = State(initialValue: Set(failingSuites))
        } else {
            _expandedSuiteIDs = State(initialValue: [])
        }
    }

    private var filteredSuites: [AITestSuiteResult] {
        AITestResultsHelper.filter(suites, by: selectedFilter)
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                if summary.total > 0 {
                    progressBar
                    filterBar
                }
                Rectangle().fill(theme.border).frame(height: 1)
                suiteList
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .sensoryFeedback(.selection, trigger: filterTrigger)
        .sensoryFeedback(.selection, trigger: toggleTrigger)
        .sensoryFeedback(.success, trigger: copyTrigger)
    }

    // MARK: - Header & Progress

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: summary.overallStatus.systemName)
                .font(.system(size: iconSize + 1, weight: .semibold))
                .foregroundStyle(summary.overallStatus.color)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                Text(summary.headline)
                    .font(.caption)
                    .foregroundStyle(theme.muted)
            }

            Spacer(minLength: 8)

            if let duration = AITestResultsHelper.formatDuration(summary.totalDuration) {
                Text(duration)
                    .font(.caption2.monospacedDigit().weight(.medium))
                    .foregroundStyle(theme.muted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(theme.border.opacity(0.6), in: Capsule())
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(AITestResultsHelper.accessibilitySummary(for: summary))
    }

    private var progressBar: some View {
        GeometryReader { proxy in
            let total = max(1, summary.total)
            let passedWidth = proxy.size.width * CGFloat(summary.passed) / CGFloat(total)
            let failedWidth = proxy.size.width * CGFloat(summary.failed) / CGFloat(total)
            let skippedWidth = proxy.size.width * CGFloat(summary.skipped) / CGFloat(total)

            HStack(spacing: 0) {
                if passedWidth > 0 {
                    Rectangle().fill(AITestStatus.passed.color).frame(width: passedWidth)
                }
                if failedWidth > 0 {
                    Rectangle().fill(AITestStatus.failed.color).frame(width: failedWidth)
                }
                if skippedWidth > 0 {
                    Rectangle().fill(AITestStatus.skipped.color).frame(width: skippedWidth)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: 3)
        .background(theme.border)
        .accessibilityHidden(true)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(AITestFilter.allCases, id: \.self) { filter in
                    filterChip(filter)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    private func filterChip(_ filter: AITestFilter) -> some View {
        let count = count(for: filter)
        let isSelected = selectedFilter == filter

        return Button {
            selectedFilter = filter
            filterTrigger += 1
        } label: {
            HStack(spacing: 4) {
                Text(filter.label)
                Text("\(count)")
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? theme.accent : theme.muted)
            }
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize))
            .background(
                isSelected ? theme.accent.opacity(0.14) : theme.border.opacity(0.35),
                in: Capsule()
            )
            .foregroundStyle(isSelected ? theme.accent : .primary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(filter.label) tests, \(count)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    private func count(for filter: AITestFilter) -> Int {
        switch filter {
        case .all: summary.total
        case .passed: summary.passed
        case .failed: summary.failed
        case .skipped: summary.skipped
        }
    }

    // MARK: - Suites & Cases

    @ViewBuilder
    private var suiteList: some View {
        if filteredSuites.isEmpty {
            VStack(spacing: 6) {
                AIIcon(.circleCheckBig, size: 18)
                    .foregroundStyle(theme.muted)
                Text(summary.total == 0 ? "No test results" : "No tests match \(selectedFilter.label.lowercased())")
                    .font(.footnote)
                    .foregroundStyle(theme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        } else {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(filteredSuites.enumerated()), id: \.element.id) { index, suite in
                    if index > 0 {
                        Rectangle().fill(theme.border).frame(height: 1)
                    }
                    suiteSection(suite)
                }
            }
        }
    }

    private func suiteSection(_ suite: AITestSuiteResult) -> some View {
        let isExpanded = expandedSuiteIDs.contains(suite.id)
        let suiteSummary = AITestResultsHelper.summarize([suite])

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                toggleSuite(suite.id)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: max(10, iconSize - 3), weight: .semibold))
                        .foregroundStyle(theme.muted)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .frame(width: 12)

                    Image(systemName: suiteSummary.overallStatus.systemName)
                        .font(.system(size: iconSize, weight: .medium))
                        .foregroundStyle(suiteSummary.overallStatus.color)
                        .accessibilityHidden(true)

                    Text(suite.name)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Spacer(minLength: 8)

                    Text("\(suiteSummary.passed)/\(suiteSummary.total)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(theme.muted)

                    if let duration = AITestResultsHelper.formatDuration(suiteSummary.totalDuration) {
                        Text(duration)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(theme.muted)
                    }
                }
                .padding(.horizontal, 12)
                .frame(minHeight: AIHIG.hitTargetSize(for: 36, minimum: theme.minimumInteractiveSize))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .animation(
                AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil,
                value: isExpanded
            )
            .accessibilityLabel("\(suite.name), \(suiteSummary.headline)")
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
            .accessibilityHint("Expands or collapses test cases in this suite")

            if isExpanded {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(suite.cases) { testCase in
                        caseRow(testCase)
                    }
                }
                .padding(.bottom, 6)
            }
        }
    }

    private func caseRow(_ testCase: AITestCaseResult) -> some View {
        let hasFailure = testCase.failureMessage != nil && !(testCase.failureMessage?.isEmpty ?? true)
        let isFailureExpanded = expandedFailureIDs.contains(testCase.id)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: testCase.status.systemName)
                    .font(.system(size: iconSize - 1, weight: .medium))
                    .foregroundStyle(testCase.status.color)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 1) {
                    Text(testCase.name)
                        .font(.footnote)
                        .foregroundStyle(.primary)
                        .lineLimit(2)

                    if let location = testCase.fileLocation, !location.isEmpty {
                        Text(location)
                            .font(.caption2.monospaced())
                            .foregroundStyle(theme.muted)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                if let duration = AITestResultsHelper.formatDuration(testCase.duration) {
                    Text(duration)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(theme.muted)
                }

                if hasFailure {
                    Button {
                        toggleFailure(testCase.id)
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: max(10, iconSize - 3), weight: .semibold))
                            .foregroundStyle(theme.muted)
                            .rotationEffect(.degrees(isFailureExpanded ? 180 : 0))
                            .frame(
                                minWidth: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize),
                                minHeight: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Toggle failure details for \(testCase.name)")
                    .accessibilityValue(isFailureExpanded ? "Expanded" : "Collapsed")
                }
            }
            .padding(.leading, 32)
            .padding(.trailing, 12)
            .padding(.vertical, 4)

            if hasFailure, isFailureExpanded, let message = testCase.failureMessage {
                failureBox(message)
                    .padding(.leading, 32)
                    .padding(.trailing, 12)
                    .padding(.bottom, 4)
            }
        }
        .accessibilityElement(children: hasFailure ? .contain : .combine)
        .accessibilityLabel(caseAccessibilityLabel(testCase))
    }

    private func failureBox(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(message)
                .font(.caption.monospaced())
                .foregroundStyle(.red)
                .aiTextSelectionEnabled()
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                AIPasteboard.copy(message)
                copyTrigger += 1
            } label: {
                AIIcon(.copy, size: iconSize - 1)
                    .foregroundStyle(theme.muted)
                    .frame(
                        minWidth: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize),
                        minHeight: AIHIG.hitTargetSize(for: 28, minimum: theme.minimumInteractiveSize)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Copy failure message")
        }
        .padding(10)
        .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.red.opacity(0.25), lineWidth: 1))
    }

    // MARK: - Actions & Accessibility

    private func toggleSuite(_ id: String) {
        toggleTrigger += 1
        if expandedSuiteIDs.contains(id) {
            expandedSuiteIDs.remove(id)
        } else {
            expandedSuiteIDs.insert(id)
        }
    }

    private func toggleFailure(_ id: String) {
        toggleTrigger += 1
        if expandedFailureIDs.contains(id) {
            expandedFailureIDs.remove(id)
        } else {
            expandedFailureIDs.insert(id)
        }
    }

    private func caseAccessibilityLabel(_ testCase: AITestCaseResult) -> String {
        var parts = ["\(testCase.status.label): \(testCase.name)"]
        if let duration = AITestResultsHelper.formatDuration(testCase.duration) {
            parts.append("Duration \(duration)")
        }
        if let location = testCase.fileLocation, !location.isEmpty {
            parts.append(location)
        }
        return parts.joined(separator: ", ")
    }
}

#if DEBUG
#Preview("Test results") {
    let suites: [AITestSuiteResult] = [
        AITestSuiteResult(
            name: "FileTreeTests",
            cases: [
                AITestCaseResult(name: "builds sorted tree from paths", status: .passed, duration: 0.012),
                AITestCaseResult(name: "filters nested files", status: .passed, duration: 0.008)
            ]
        ),
        AITestSuiteResult(
            name: "TestResultsTests",
            cases: [
                AITestCaseResult(name: "summarizes mixed outcomes", status: .passed, duration: 0.015),
                AITestCaseResult(
                    name: "rejects negative durations",
                    status: .failed,
                    duration: 0.042,
                    failureMessage: "Expectation failed: formatDuration(-1) == nil",
                    fileLocation: "FileTreeTestResultsTests.swift:88"
                ),
                AITestCaseResult(name: "skips macmini-only integration check", status: .skipped, duration: 0.001)
            ]
        )
    ]
    return AITestResults(suites)
        .padding(24)
        .frame(width: 520)
}
#endif
