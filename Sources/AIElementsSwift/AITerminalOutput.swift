import SwiftUI

/// One of the 16 standard ANSI colors.
public enum AIANSIColor: Int, Equatable, Sendable, CaseIterable {
    case black, red, green, yellow, blue, magenta, cyan, white
    case brightBlack, brightRed, brightGreen, brightYellow
    case brightBlue, brightMagenta, brightCyan, brightWhite

    /// The SwiftUI color used to render this ANSI color.
    public var color: Color {
        switch self {
        case .black: .black
        case .red: .red
        case .green: .green
        case .yellow: .yellow
        case .blue: .blue
        case .magenta: .purple
        case .cyan: .cyan
        case .white: .gray
        case .brightBlack: .gray.opacity(0.7)
        case .brightRed: .red.opacity(0.85)
        case .brightGreen: .mint
        case .brightYellow: .orange
        case .brightBlue: .indigo
        case .brightMagenta: .pink
        case .brightCyan: .teal
        case .brightWhite: .white
        }
    }
}

/// The text attributes active for a run of terminal output.
public struct AIANSIStyle: Equatable, Sendable {
    public var foreground: AIANSIColor?
    public var isBold = false
    public var isDim = false
    public var isUnderlined = false

    public init(foreground: AIANSIColor? = nil, isBold: Bool = false, isDim: Bool = false, isUnderlined: Bool = false) {
        self.foreground = foreground
        self.isBold = isBold
        self.isDim = isDim
        self.isUnderlined = isUnderlined
    }
}

/// A run of text sharing one style.
public struct AIANSISegment: Equatable, Sendable {
    public var text: String
    public var style: AIANSIStyle

    public init(text: String, style: AIANSIStyle = AIANSIStyle()) {
        self.text = text
        self.style = style
    }
}

/// A small, pure ANSI escape-sequence parser.
///
/// Colors, bold, dim and underline (SGR) are kept; every other escape
/// sequence (cursor movement, OSC titles, background colors) is dropped, so
/// untrusted output can never move the cursor or change the window title.
public enum AIANSIParser {
    private static let escape: Character = "\u{1B}"
    private static let bell: Character = "\u{07}"

    /// Splits `text` into lines of styled segments. Style carries across lines;
    /// a carriage return keeps only what was written after it, like a terminal,
    /// while preserving any SGR styling set before the carriage return.
    public static func parseLines(_ text: String) -> [[AIANSISegment]] {
        let normalized = text.utf8.contains(0x0D)
            ? text.replacingOccurrences(of: "\r\n", with: "\n")
            : text
        let hasEscapes = normalized.utf8.contains(0x1B)
        var style = AIANSIStyle()
        return normalized.split(separator: "\n", omittingEmptySubsequences: false).map { raw in
            var slice = raw
            if slice.utf8.contains(0x0D), let cr = slice.lastIndex(of: "\r") {
                if hasEscapes {
                    advanceStyle(through: slice[..<cr], style: &style)
                }
                slice = slice[slice.index(after: cr)...]
            }
            if !hasEscapes || !slice.utf8.contains(0x1B) {
                return slice.isEmpty ? [] : [AIANSISegment(text: String(slice), style: style)]
            }
            return parseLine(slice, style: &style)
        }
    }

    /// Joins already-parsed ANSI lines into plain text without re-parsing.
    public static func plainText(from lines: [[AIANSISegment]]) -> String {
        lines.map { line in
            if line.count == 1 { return line[0].text }
            return line.map { $0.text }.joined()
        }.joined(separator: "\n")
    }

    /// The text with all escape sequences removed.
    public static func strip(_ text: String) -> String {
        plainText(from: parseLines(text))
    }

    /// Scans escape sequences in discarded pre-`\r` text so SGR colors persist.
    private static func advanceStyle(through prefix: Substring, style: inout AIANSIStyle) {
        guard prefix.utf8.contains(0x1B) else { return }
        _ = parseLine(prefix, style: &style)
    }

    private static func parseLine(_ line: Substring, style: inout AIANSIStyle) -> [AIANSISegment] {
        let chars = Array(line)
        var segments: [AIANSISegment] = []
        var current = ""
        func flush() {
            if !current.isEmpty {
                segments.append(AIANSISegment(text: current, style: style))
                current = ""
            }
        }
        var i = 0
        while i < chars.count {
            let c = chars[i]
            guard c == escape else {
                current.append(c)
                i += 1
                continue
            }
            guard i + 1 < chars.count else { break }
            let next = chars[i + 1]
            if next == "[" {
                var j = i + 2
                var params = ""
                while j < chars.count, let a = chars[j].asciiValue, a >= 0x30, a <= 0x3F {
                    params.append(chars[j])
                    j += 1
                }
                while j < chars.count, let a = chars[j].asciiValue, a >= 0x20, a <= 0x2F { j += 1 }
                if j < chars.count {
                    if chars[j] == "m" {
                        flush()
                        apply(params, to: &style)
                    }
                    j += 1
                }
                i = j
            } else if next == "]" {
                var j = i + 2
                while j < chars.count, chars[j] != bell, chars[j] != escape { j += 1 }
                if j < chars.count, chars[j] == escape { j += 1 }
                i = min(j + 1, chars.count)
            } else {
                i += 2
            }
        }
        flush()
        return segments
    }

    private static func apply(_ params: String, to style: inout AIANSIStyle) {
        let codes = params.isEmpty ? [0] : params.split(separator: ";", omittingEmptySubsequences: false).map { Int($0) ?? 0 }
        var index = 0
        while index < codes.count {
            let code = codes[index]
            switch code {
            case 0: style = AIANSIStyle()
            case 1: style.isBold = true
            case 2: style.isDim = true
            case 4: style.isUnderlined = true
            case 22: style.isBold = false; style.isDim = false
            case 24: style.isUnderlined = false
            case 30...37: style.foreground = AIANSIColor(rawValue: code - 30)
            case 39: style.foreground = nil
            case 90...97: style.foreground = AIANSIColor(rawValue: code - 90 + 8)
            case 38, 48:
                // Extended colors are skipped (but consumed): 5;n or 2;r;g;b.
                if index + 1 < codes.count {
                    index += codes[index + 1] == 5 ? 2 : (codes[index + 1] == 2 ? 4 : 1)
                }
            default: break
            }
            index += 1
        }
    }
}

/// How an `AITerminalOutput` command finished.
public enum AITerminalExitStatus: Equatable, Sendable {
    case running
    case succeeded
    case failed(Int)

    public init(exitCode: Int?, isRunning: Bool = false) {
        if isRunning { self = .running }
        else if let exitCode { self = exitCode == 0 ? .succeeded : .failed(exitCode) }
        else { self = .running }
    }

    public var label: String {
        switch self {
        case .running: "Running"
        case .succeeded: "Exit 0"
        case .failed(let code): "Exit \(code)"
        }
    }

    public var accessibilityLabel: String {
        switch self {
        case .running: "Command running"
        case .succeeded: "Command succeeded"
        case .failed(let code): "Command failed with exit code \(code)"
        }
    }

    public var symbolName: String {
        switch self {
        case .running: "circle.dashed"
        case .succeeded: "checkmark.circle"
        case .failed: "xmark.circle"
        }
    }
}

/// Pure collapse math, shared by the view and tests.
public enum AITerminalCollapse {
    /// The number of trailing lines to show. Collapsed output shows the tail,
    /// because that is where a command's result is.
    public static func visibleLineCount(total: Int, limit: Int, isExpanded: Bool) -> Int {
        isExpanded ? total : min(total, max(limit, 1))
    }

    public static func hiddenLineCount(total: Int, limit: Int, isExpanded: Bool) -> Int {
        total - visibleLineCount(total: total, limit: limit, isExpanded: isExpanded)
    }

    /// Output ending in a newline does not have an extra empty last line.
    public static func lineCount(of lines: [[AIANSISegment]]) -> Int {
        guard let last = lines.last, last.isEmpty else { return lines.count }
        return lines.count - 1
    }
}

/// A collapsible, ANSI-aware command output card with copy, a line count and
/// an exit-code badge. The view only displays text; it never runs anything.
public struct AITerminalOutput: View {
    private let command: String?
    private let lines: [[AIANSISegment]]
    private let plainText: String
    private let status: AIExitStatusInput
    private let collapsedLineLimit: Int

    @State private var isExpanded: Bool
    @State private var isCopied = false
    @State private var copyTrigger = 0
    @State private var expandTrigger = 0
    @State private var resetTask: Task<Void, Never>?
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 13
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 12

    private struct AIExitStatusInput { let value: AITerminalExitStatus }

    public init(
        _ output: String,
        command: String? = nil,
        exitCode: Int? = nil,
        isRunning: Bool = false,
        collapsedLineLimit: Int = 12,
        initiallyExpanded: Bool = false
    ) {
        self.command = command
        let parsedLines = AIANSIParser.parseLines(output)
        self.lines = parsedLines
        self.plainText = AIANSIParser.plainText(from: parsedLines)
        self.status = AIExitStatusInput(value: AITerminalExitStatus(exitCode: exitCode, isRunning: isRunning))
        self.collapsedLineLimit = collapsedLineLimit
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    private var totalLines: Int { AITerminalCollapse.lineCount(of: lines) }
    private var isCollapsible: Bool { totalLines > collapsedLineLimit }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                Rectangle().fill(theme.border).frame(height: 1)
                outputBody
                if isCollapsible { footer }
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil, value: isExpanded)
        .onDisappear { resetTask?.cancel() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Terminal output")
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "terminal")
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(theme.muted)
                .accessibilityHidden(true)
            Text(command ?? "Output")
                .font(.system(.footnote, design: .monospaced).weight(.medium))
                .lineLimit(1)
                .truncationMode(.middle)
            Text("\(totalLines) \(totalLines == 1 ? "line" : "lines")")
                .font(.caption)
                .foregroundStyle(theme.muted)
            Spacer(minLength: 8)
            statusBadge
            copyButton
        }
        .padding(.horizontal, padding)
        .frame(minHeight: AIHIG.hitTargetSize(for: 0))
    }

    private var statusBadge: some View {
        let status = self.status.value
        return HStack(spacing: 4) {
            Image(systemName: status.symbolName).font(.system(size: 11))
            Text(status.label).font(.caption2.weight(.medium))
        }
        .padding(.horizontal, 6).padding(.vertical, 2)
        .background(badgeTint(status).opacity(0.14), in: Capsule())
        .foregroundStyle(badgeTint(status))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(status.accessibilityLabel)
    }

    private func badgeTint(_ status: AITerminalExitStatus) -> Color {
        switch status {
        case .running: theme.muted
        case .succeeded: .green
        case .failed: .red
        }
    }

    private var copyButton: some View {
        Button {
            AIPasteboard.copy(plainText)
            isCopied = true
            copyTrigger += 1
            resetTask?.cancel()
            resetTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.5))
                if !Task.isCancelled { isCopied = false }
            }
        } label: {
            Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                .font(.system(size: iconSize, weight: .medium))
                .frame(width: AIHIG.hitTargetSize(for: 0), height: AIHIG.hitTargetSize(for: 0))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(isCopied ? Color.green : theme.accent)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .accessibilityLabel(isCopied ? "Copied" : "Copy output")
    }

    private var outputBody: some View {
        let count = AITerminalCollapse.visibleLineCount(total: totalLines, limit: collapsedLineLimit, isExpanded: isExpanded)
        let visible = Array(lines.prefix(totalLines).suffix(count))
        return ScrollView(.horizontal) {
            Text(attributed(visible))
                .font(.system(.footnote, design: .monospaced))
                .aiTextSelectionEnabled()
                .fixedSize(horizontal: true, vertical: true)
                .padding(padding)
        }
    }

    private var footer: some View {
        let hidden = AITerminalCollapse.hiddenLineCount(total: totalLines, limit: collapsedLineLimit, isExpanded: isExpanded)
        return VStack(spacing: 0) {
            Rectangle().fill(theme.border).frame(height: 1)
            Button {
                isExpanded.toggle()
                expandTrigger += 1
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    Text(isExpanded ? "Show less" : "Show \(hidden) more \(hidden == 1 ? "line" : "lines")")
                        .font(.caption.weight(.medium))
                }
                .frame(maxWidth: .infinity, minHeight: AIHIG.hitTargetSize(for: 0))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.accent)
            .sensoryFeedback(.selection, trigger: expandTrigger)
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        }
    }

    private func attributed(_ visible: [[AIANSISegment]]) -> AttributedString {
        var result = AttributedString()
        for (index, line) in visible.enumerated() {
            for segment in line {
                var piece = AttributedString(segment.text)
                if let color = segment.style.foreground {
                    piece[AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute.self] = color.color
                }
                if segment.style.isBold {
                    piece[AttributeScopes.FoundationAttributes.InlinePresentationIntentAttribute.self] = .stronglyEmphasized
                }
                if segment.style.isDim {
                    piece[AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute.self] = theme.muted
                }
                if segment.style.isUnderlined {
                    piece[AttributeScopes.SwiftUIAttributes.UnderlineStyleAttribute.self] = .single
                }
                result.append(piece)
            }
            if index < visible.count - 1 { result.append(AttributedString("\n")) }
        }
        return result
    }
}

#if DEBUG
#Preview("Terminal output") {
    let long = (1...30).map { "\u{1B}[90m\($0)\u{1B}[0m line of build output" }.joined(separator: "\n")
    return ScrollView {
        VStack(spacing: 16) {
            AITerminalOutput("\u{1B}[32m✔\u{1B}[0m 42 tests passed", command: "swift test", exitCode: 0)
            AITerminalOutput("\u{1B}[1;31merror:\u{1B}[0m cannot find 'foo' in scope", command: "swift build", exitCode: 1)
            AITerminalOutput(long, command: "make all", isRunning: true)
        }
        .padding(24)
    }
    .frame(width: 520, height: 640)
}
#endif
