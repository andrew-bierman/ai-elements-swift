import Foundation
import SwiftUI

/// Origin classification for a single stack frame, used to highlight
/// application code and collapse noisy framework or runtime frames.
public enum AIStackFrameOrigin: String, CaseIterable, Equatable, Hashable, Sendable {
    case application
    case framework
    case system

    /// Short display label for badges and accessibility.
    public var label: String {
        switch self {
        case .application: "App"
        case .framework: "Framework"
        case .system: "System"
        }
    }

    /// Whether frames with this origin are collapsed by default in `AIStackTrace`.
    public var isCollapsedByDefault: Bool {
        self != .application
    }

    /// Whether frames with this origin render with dimmed emphasis.
    public var isDimmed: Bool {
        self != .application
    }
}

/// A single parsed frame in a stack trace.
public struct AIStackFrame: Identifiable, Equatable, Hashable, Sendable {
    public var id: String
    public var index: Int
    public var symbol: String
    public var module: String?
    public var filePath: String?
    public var lineNumber: Int?
    public var columnNumber: Int?
    public var address: String?
    public var origin: AIStackFrameOrigin
    public var rawLine: String

    public init(
        id: String? = nil,
        index: Int,
        symbol: String,
        module: String? = nil,
        filePath: String? = nil,
        lineNumber: Int? = nil,
        columnNumber: Int? = nil,
        address: String? = nil,
        origin: AIStackFrameOrigin = .application,
        rawLine: String = ""
    ) {
        self.id = id ?? "frame-\(index)-\(symbol)-\(filePath ?? "")-\(lineNumber ?? -1)"
        self.index = index
        self.symbol = symbol
        self.module = module
        self.filePath = filePath
        self.lineNumber = lineNumber
        self.columnNumber = columnNumber
        self.address = address
        self.origin = origin
        self.rawLine = rawLine
    }

    /// Display symbol, falling back to `<anonymous>` when blank.
    public var displaySymbol: String {
        let trimmed = symbol.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "<anonymous>" : trimmed
    }

    /// Last path component of `filePath`, handling both Unix and Windows separators.
    public var fileName: String? {
        guard let filePath, !filePath.isEmpty else { return nil }
        let normalized = filePath.replacingOccurrences(of: "\\", with: "/")
        let trimmed = normalized.hasSuffix("/") ? String(normalized.dropLast()) : normalized
        guard let slash = trimmed.lastIndex(of: "/") else { return trimmed }
        let component = String(trimmed[trimmed.index(after: slash)...])
        return component.isEmpty ? trimmed : component
    }

    /// Compact `File.swift:42` or `File.swift:42:13` location string.
    public var formattedLocation: String? {
        guard let name = fileName else { return nil }
        guard let lineNumber else { return name }
        if let columnNumber {
            return "\(name):\(lineNumber):\(columnNumber)"
        }
        return "\(name):\(lineNumber)"
    }

    /// Plain-language VoiceOver description of this frame.
    public var accessibilitySummary: String {
        var parts: [String] = ["Frame \(index), \(displaySymbol)"]
        if let module, !module.isEmpty {
            parts.append("in \(module)")
        }
        if let name = fileName {
            if let lineNumber, let columnNumber {
                parts.append("at \(name) line \(lineNumber) column \(columnNumber)")
            } else if let lineNumber {
                parts.append("at \(name) line \(lineNumber)")
            } else {
                parts.append("at \(name)")
            }
        }
        if origin != .application {
            parts.append("\(origin.label.lowercased()) frame")
        }
        return parts.joined(separator: ", ")
    }
}

/// A parsed stack trace containing optional exception header metadata and frames.
public struct AIParsedStackTrace: Equatable, Hashable, Sendable {
    public var errorType: String?
    public var message: String?
    public var frames: [AIStackFrame]
    public var rawText: String

    public init(
        errorType: String? = nil,
        message: String? = nil,
        frames: [AIStackFrame] = [],
        rawText: String = ""
    ) {
        self.errorType = errorType
        self.message = message
        self.frames = frames
        self.rawText = rawText
    }

    /// Single-line title combining `errorType` and `message` when available.
    public var headerTitle: String {
        switch (errorType, message) {
        case let (type?, msg?) where !type.isEmpty && !msg.isEmpty:
            return "\(type): \(msg)"
        case let (type?, _) where !type.isEmpty:
            return type
        case let (_, msg?) where !msg.isEmpty:
            return msg
        default:
            return "Stack Trace"
        }
    }

    /// Count of frames classified as `.application`.
    public var applicationFrameCount: Int {
        frames.reduce(into: 0) { count, frame in
            if frame.origin == .application { count += 1 }
        }
    }

    /// Count of frames classified as `.framework` or `.system`.
    public var collapsedFrameCount: Int {
        frames.count - applicationFrameCount
    }

    /// Whether the trace contains any non-application frames that can be collapsed.
    public var hasHiddenFrames: Bool {
        collapsedFrameCount > 0
    }
}

/// A display item produced when collapsing contiguous non-application frames.
public enum AIStackTraceSegment: Identifiable, Equatable, Hashable, Sendable {
    case frame(AIStackFrame)
    case collapsedGroup(id: String, frames: [AIStackFrame])

    public var id: String {
        switch self {
        case .frame(let frame): frame.id
        case .collapsedGroup(let id, _): id
        }
    }
}

/// Pure, heuristic classifier that separates application frames from framework
/// and OS/runtime system frames across Swift, JS/Node, Python, Java/Kotlin, and Go.
public enum AIStackTraceClassifier {
    private static let systemModulePrefixes: [String] = [
        "libsystem",
        "libdispatch",
        "libobjc",
        "libswift",
        "libc++",
        "dyld",
        "corefoundation",
        "foundation",
        "coregraphics",
        "quartzcore",
        "graphicsservices",
        "frontboardservices",
        "attributegraph",
        "darwin",
        "java.base",
        "jdk.internal"
    ]

    private static let frameworkModuleNames: Set<String> = [
        "swiftui",
        "uikit",
        "uikitcore",
        "appkit",
        "combine",
        "cfnetwork",
        "webkit",
        "avfoundation",
        "swiftdata",
        "coredata",
        "metal",
        "xctest",
        "testing",
        "swifttesting"
    ]

    private static let systemPathMarkers: [String] = [
        "node:internal/",
        "internal/modules/",
        "<frozen ",
        "/usr/lib/",
        "/system/library/",
        "/usr/local/go/src/runtime/",
        "/src/runtime/"
    ]

    private static let frameworkPathMarkers: [String] = [
        "/node_modules/",
        "node_modules/",
        "/site-packages/",
        "/dist-packages/",
        "/pods/",
        "/deriveddata/",
        "/.build/checkouts/",
        "/carthage/",
        "/vendor/",
        "/frameworks/",
        ".framework/"
    ]

    private static let systemSymbolPrefixes: [String] = [
        "dyld",
        "__cfrunloop",
        "_dispatch_",
        "objc_msgsend",
        "swift_",
        "_assertionfailure",
        "std::",
        "runtime.",
        "java.lang.",
        "java.util.",
        "sun.reflect.",
        "jdk.internal."
    ]

    private static let frameworkSymbolPrefixes: [String] = [
        "swiftui.",
        "uikit.",
        "appkit.",
        "combine.",
        "react.",
        "org.springframework.",
        "io.netty.",
        "androidx.",
        "android."
    ]

    /// Classifies a stack frame using its symbol, module, file path, and optional
    /// caller-supplied set of application module names.
    public static func classify(
        symbol: String,
        module: String? = nil,
        filePath: String? = nil,
        appModules: Set<String> = []
    ) -> AIStackFrameOrigin {
        let lowerAppModules = Set(appModules.map { $0.lowercased() })
        let lowerModule = module?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let lowerPath = filePath?
            .replacingOccurrences(of: "\\", with: "/")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let lowerSymbol = symbol.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if let lowerModule, !lowerModule.isEmpty, lowerAppModules.contains(lowerModule) {
            return .application
        }

        if let lowerPath {
            if systemPathMarkers.contains(where: { lowerPath.contains($0) }) {
                return .system
            }
            if frameworkPathMarkers.contains(where: { lowerPath.contains($0) }) {
                return .framework
            }
        }

        if let lowerModule, !lowerModule.isEmpty {
            if systemModulePrefixes.contains(where: { lowerModule.hasPrefix($0) }) {
                return .system
            }
            if frameworkModuleNames.contains(lowerModule) {
                return .framework
            }
        }

        if systemSymbolPrefixes.contains(where: { lowerSymbol.hasPrefix($0) }) {
            return .system
        }
        if frameworkSymbolPrefixes.contains(where: { lowerSymbol.hasPrefix($0) }) {
            return .framework
        }

        return .application
    }
}

/// Pure, multi-format stack trace parser and frame-grouping utility.
///
/// Recognizes JavaScript/Node/V8, Python, Apple/Swift crash backtraces,
/// Java/Kotlin, and Go stack traces without executing or mutating anything.
public enum AIStackTraceParser {
    /// Parses raw stack trace text into structured header metadata and frames.
    public static func parse(_ raw: String, appModules: Set<String> = []) -> AIParsedStackTrace {
        let normalized = raw
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false).map { String($0) }

        var errorType: String?
        var message: String?
        var frames: [AIStackFrame] = []
        var isPythonTraceback = false
        var lineIndex = 0

        while lineIndex < lines.count {
            let line = lines[lineIndex]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                lineIndex += 1
                continue
            }

            if trimmed.hasPrefix("Traceback (most recent call last):") {
                isPythonTraceback = true
                lineIndex += 1
                continue
            }

            if trimmed.hasPrefix("goroutine ") && trimmed.hasSuffix(":") {
                lineIndex += 1
                continue
            }

            if let frame = parsePythonFrame(trimmed, rawLine: line, nextIndex: frames.count, appModules: appModules) {
                frames.append(frame)
                // Skip optional indented source snippet line right below a Python File frame.
                if lineIndex + 1 < lines.count {
                    let nextRaw = lines[lineIndex + 1]
                    let nextTrimmed = nextRaw.trimmingCharacters(in: .whitespaces)
                    let isIndented = nextRaw.hasPrefix(" ") || nextRaw.hasPrefix("\t")
                    if isIndented && !nextTrimmed.isEmpty && !nextTrimmed.hasPrefix("File \"") {
                        lineIndex += 2
                        continue
                    }
                }
                lineIndex += 1
                continue
            }

            if let frame = parseAtFrame(trimmed, rawLine: line, nextIndex: frames.count, appModules: appModules) {
                frames.append(frame)
                lineIndex += 1
                continue
            }

            if let frame = parseAppleFrame(trimmed, rawLine: line, appModules: appModules) {
                frames.append(frame)
                lineIndex += 1
                continue
            }

            if lineIndex + 1 < lines.count,
               let frame = parseGoFramePair(
                   symbolLine: line,
                   locationLine: lines[lineIndex + 1],
                   nextIndex: frames.count,
                   appModules: appModules
               )
            {
                frames.append(frame)
                lineIndex += 2
                continue
            }

            if frames.isEmpty && errorType == nil && message == nil {
                let header = parseHeader(trimmed)
                errorType = header.errorType
                message = header.message
            } else if isPythonTraceback && !line.hasPrefix(" ") && !line.hasPrefix("\t") {
                let header = parseHeader(trimmed)
                errorType = header.errorType
                message = header.message
            }

            lineIndex += 1
        }

        return AIParsedStackTrace(
            errorType: errorType,
            message: message,
            frames: frames,
            rawText: raw
        )
    }

    /// Collapses contiguous non-application frames into `.collapsedGroup` segments
    /// when `collapseNonAppFrames` is `true`, or returns every frame flat when `false`.
    public static func groupFrames(
        _ frames: [AIStackFrame],
        collapseNonAppFrames: Bool
    ) -> [AIStackTraceSegment] {
        guard collapseNonAppFrames else {
            return frames.map { .frame($0) }
        }

        var segments: [AIStackTraceSegment] = []
        var pending: [AIStackFrame] = []

        func flushPending() {
            guard let first = pending.first, let last = pending.last else { return }
            segments.append(.collapsedGroup(id: "collapsed-\(first.index)-\(last.index)", frames: pending))
            pending.removeAll()
        }

        for frame in frames {
            if frame.origin.isCollapsedByDefault {
                pending.append(frame)
            } else {
                flushPending()
                segments.append(.frame(frame))
            }
        }
        flushPending()
        return segments
    }

    /// Summarizes a collapsed group for its toggle button (e.g. `"3 framework frames"`).
    public static func collapsedGroupLabel(for frames: [AIStackFrame]) -> String {
        let count = frames.count
        let noun = count == 1 ? "frame" : "frames"
        let hasFramework = frames.contains { $0.origin == .framework }
        let hasSystem = frames.contains { $0.origin == .system }

        switch (hasFramework, hasSystem) {
        case (true, true):
            return "\(count) framework & system \(noun)"
        case (true, false):
            return "\(count) framework \(noun)"
        case (false, true):
            return "\(count) system \(noun)"
        case (false, false):
            return "\(count) hidden \(noun)"
        }
    }

    /// Formats a parsed stack trace as plain text suitable for the clipboard.
    public static func formatForClipboard(_ trace: AIParsedStackTrace, includeCollapsed: Bool = true) -> String {
        if includeCollapsed && !trace.rawText.isEmpty {
            return trace.rawText
        }
        var lines: [String] = []
        if trace.errorType != nil || trace.message != nil {
            lines.append(trace.headerTitle)
        }
        let filtered = includeCollapsed ? trace.frames : trace.frames.filter { !$0.origin.isCollapsedByDefault }
        for frame in filtered {
            if let location = frame.formattedLocation {
                lines.append("  #\(frame.index) \(frame.displaySymbol) (\(location))")
            } else if let module = frame.module {
                lines.append("  #\(frame.index) [\(module)] \(frame.displaySymbol)")
            } else {
                lines.append("  #\(frame.index) \(frame.displaySymbol)")
            }
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Header parsing

    private static func parseHeader(_ line: String) -> (errorType: String?, message: String?) {
        // Handle Java "Exception in thread \"main\" java.lang.NullPointerException: msg"
        var working = line
        if working.hasPrefix("Exception in thread "), let quoteEnd = working.lastIndex(of: "\"") {
            let afterQuote = working[working.index(after: quoteEnd)...].trimmingCharacters(in: .whitespaces)
            if !afterQuote.isEmpty {
                working = afterQuote
            }
        }

        if let range = working.range(of: ": ") {
            let left = String(working[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
            let right = String(working[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            if !left.isEmpty {
                return (left, right.isEmpty ? nil : right)
            }
        }

        if let colon = working.firstIndex(of: ":") {
            let left = String(working[..<colon]).trimmingCharacters(in: .whitespaces)
            let right = String(working[working.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            if !left.isEmpty && !left.contains(" ") {
                return (left, right.isEmpty ? nil : right)
            }
        }

        return (working, nil)
    }

    // MARK: - JS / Node / Java / Kotlin (`at ...`)

    private static func parseAtFrame(
        _ trimmed: String,
        rawLine: String,
        nextIndex: Int,
        appModules: Set<String>
    ) -> AIStackFrame? {
        guard trimmed.hasPrefix("at ") else { return nil }
        let body = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        guard !body.isEmpty else { return nil }

        var symbol = "<anonymous>"
        var module: String?
        var filePath: String?
        var lineNumber: Int?
        var columnNumber: Int?
        var isNative = false

        if body.hasSuffix(")"), let openParen = body.lastIndex(of: "(") {
            let before = String(body[..<openParen]).trimmingCharacters(in: .whitespaces)
            let inside = String(body[body.index(after: openParen)..<body.index(before: body.endIndex)])
                .trimmingCharacters(in: .whitespaces)

            if !before.isEmpty {
                // Handle Java 9+ module prefix like "java.base/java.util.ArrayList.get"
                if let slash = before.firstIndex(of: "/"), !before.contains(" ") {
                    module = String(before[..<slash])
                    symbol = String(before[before.index(after: slash)...])
                } else {
                    symbol = before
                }
            }

            if inside == "Native Method" || inside == "native" {
                isNative = true
            } else if inside != "Unknown Source" && !inside.isEmpty {
                let loc = parseLocation(inside)
                filePath = loc.filePath
                lineNumber = loc.lineNumber
                columnNumber = loc.columnNumber
            }
        } else {
            let loc = parseLocation(body)
            if loc.lineNumber != nil {
                filePath = loc.filePath
                lineNumber = loc.lineNumber
                columnNumber = loc.columnNumber
            } else {
                symbol = body
            }
        }

        var origin = AIStackTraceClassifier.classify(
            symbol: symbol,
            module: module,
            filePath: filePath,
            appModules: appModules
        )
        if isNative && origin == .application {
            origin = .system
        }

        return AIStackFrame(
            index: nextIndex,
            symbol: symbol,
            module: module,
            filePath: filePath,
            lineNumber: lineNumber,
            columnNumber: columnNumber,
            origin: origin,
            rawLine: rawLine
        )
    }

    // MARK: - Python (`File "...", line N, in fn`)

    private static func parsePythonFrame(
        _ trimmed: String,
        rawLine: String,
        nextIndex: Int,
        appModules: Set<String>
    ) -> AIStackFrame? {
        guard trimmed.hasPrefix("File \"") else { return nil }
        let afterOpen = trimmed.dropFirst(6)
        guard let closeQuote = afterOpen.firstIndex(of: "\"") else { return nil }
        let filePath = String(afterOpen[..<closeQuote])
        let rest = String(afterOpen[afterOpen.index(after: closeQuote)...])

        var lineNumber: Int?
        if let lineRange = rest.range(of: "line ") {
            let digits = rest[lineRange.upperBound...].prefix { $0.isNumber }
            lineNumber = Int(digits)
        }

        var symbol = "<module>"
        if let inRange = rest.range(of: ", in ") {
            let parsedSymbol = String(rest[inRange.upperBound...]).trimmingCharacters(in: .whitespaces)
            if !parsedSymbol.isEmpty {
                symbol = parsedSymbol
            }
        }

        let origin = AIStackTraceClassifier.classify(
            symbol: symbol,
            module: nil,
            filePath: filePath,
            appModules: appModules
        )

        return AIStackFrame(
            index: nextIndex,
            symbol: symbol,
            filePath: filePath,
            lineNumber: lineNumber,
            origin: origin,
            rawLine: rawLine
        )
    }

    // MARK: - Apple / Swift crash report (`0   MyApp   0x104a1b2c0 MyType.load() + 48 (File.swift:42)`)

    private static func parseAppleFrame(
        _ trimmed: String,
        rawLine: String,
        appModules: Set<String>
    ) -> AIStackFrame? {
        let tokens = trimmed.split(whereSeparator: { $0 == " " || $0 == "\t" })
        guard tokens.count >= 4, let frameIndex = Int(tokens[0]), frameIndex >= 0 else {
            return nil
        }

        guard let addressTokenIndex = tokens.dropFirst(2).firstIndex(where: { isHexAddress(String($0)) }) else {
            return nil
        }

        let module = tokens[1..<addressTokenIndex].joined(separator: " ")
        let address = String(tokens[addressTokenIndex])
        guard addressTokenIndex + 1 < tokens.count else { return nil }
        var remainder = tokens[(addressTokenIndex + 1)...].joined(separator: " ")

        var filePath: String?
        var lineNumber: Int?
        var columnNumber: Int?

        // Optional trailing `(File.swift:42)` or `(File.swift:42:8)`
        if remainder.hasSuffix(")"), let openParen = remainder.lastIndex(of: "(") {
            let inside = String(remainder[remainder.index(after: openParen)..<remainder.index(before: remainder.endIndex)])
            let loc = parseLocation(inside)
            if loc.lineNumber != nil, let path = loc.filePath, !path.isEmpty {
                filePath = path
                lineNumber = loc.lineNumber
                columnNumber = loc.columnNumber
                remainder = String(remainder[..<openParen]).trimmingCharacters(in: .whitespaces)
            }
        }

        // Optional trailing ` + 148` offset
        if let plusRange = remainder.range(of: " + ", options: .backwards) {
            let offsetPart = remainder[plusRange.upperBound...].trimmingCharacters(in: .whitespaces)
            if !offsetPart.isEmpty && offsetPart.allSatisfy({ $0.isNumber }) {
                remainder = String(remainder[..<plusRange.lowerBound]).trimmingCharacters(in: .whitespaces)
            }
        }

        let symbol = remainder.isEmpty ? "<unknown>" : remainder
        let origin = AIStackTraceClassifier.classify(
            symbol: symbol,
            module: module,
            filePath: filePath,
            appModules: appModules
        )

        return AIStackFrame(
            index: frameIndex,
            symbol: symbol,
            module: module,
            filePath: filePath,
            lineNumber: lineNumber,
            columnNumber: columnNumber,
            address: address,
            origin: origin,
            rawLine: rawLine
        )
    }

    // MARK: - Go two-line frames (`pkg.Func(...)` + `\t/path/file.go:42 +0x1a`)

    private static func parseGoFramePair(
        symbolLine: String,
        locationLine: String,
        nextIndex: Int,
        appModules: Set<String>
    ) -> AIStackFrame? {
        guard locationLine.hasPrefix("\t") || locationLine.hasPrefix("    ") else { return nil }
        let locTrimmed = locationLine.trimmingCharacters(in: .whitespaces)
        guard locTrimmed.contains(".go:") else { return nil }

        let symbolTrimmed = symbolLine.trimmingCharacters(in: .whitespaces)
        guard !symbolTrimmed.isEmpty, symbolTrimmed.contains("(") else { return nil }

        let symbol: String
        if let openParen = symbolTrimmed.firstIndex(of: "(") {
            symbol = String(symbolTrimmed[..<openParen])
        } else {
            symbol = symbolTrimmed
        }

        let locationToken = locTrimmed.split(separator: " ").first.map { String($0) } ?? locTrimmed
        let loc = parseLocation(locationToken)
        guard let filePath = loc.filePath, loc.lineNumber != nil else { return nil }

        let origin = AIStackTraceClassifier.classify(
            symbol: symbol,
            module: nil,
            filePath: filePath,
            appModules: appModules
        )

        return AIStackFrame(
            index: nextIndex,
            symbol: symbol,
            filePath: filePath,
            lineNumber: loc.lineNumber,
            columnNumber: loc.columnNumber,
            origin: origin,
            rawLine: "\(symbolLine)\n\(locationLine)"
        )
    }

    // MARK: - Shared location helpers

    private static func isHexAddress(_ token: String) -> Bool {
        guard token.hasPrefix("0x") || token.hasPrefix("0X"), token.count > 2 else { return false }
        return token.dropFirst(2).allSatisfy { $0.isHexDigit }
    }

    private static func parseLocation(_ raw: String) -> (filePath: String?, lineNumber: Int?, columnNumber: Int?) {
        var working = raw.trimmingCharacters(in: .whitespaces)
        if working.hasPrefix("file://") {
            working = String(working.dropFirst("file://".count))
        }
        guard !working.isEmpty else { return (nil, nil, nil) }

        var trailingInts: [Int] = []
        for _ in 0..<2 {
            guard let colon = working.lastIndex(of: ":") else { break }
            let suffix = working[working.index(after: colon)...]
            guard !suffix.isEmpty, suffix.allSatisfy({ $0.isNumber }), let number = Int(suffix) else {
                break
            }
            trailingInts.append(number)
            working = String(working[..<colon])
        }

        let filePath = working.isEmpty ? nil : working
        if trailingInts.count == 2 {
            return (filePath, trailingInts[1], trailingInts[0])
        } else if trailingInts.count == 1 {
            return (filePath, trailingInts[0], nil)
        }
        return (filePath, nil, nil)
    }
}

/// A native, Liquid Glass stack trace viewer with structured error header,
/// app-vs-framework frame classification, inline group collapsing, and copy.
public struct AIStackTrace: View {
    private let parsed: AIParsedStackTrace
    private let onSelectFrame: ((AIStackFrame) -> Void)?

    @State private var showAllFrames: Bool
    @State private var expandedGroupIDs: Set<String> = []
    @State private var isCopied = false
    @State private var copyTrigger = 0
    @State private var toggleTrigger = 0
    @State private var resetTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 13
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 12

    public init(
        _ rawTrace: String,
        appModules: Set<String> = [],
        collapseFrameworkFrames: Bool = true,
        onSelectFrame: ((AIStackFrame) -> Void)? = nil
    ) {
        let parsed = AIStackTraceParser.parse(rawTrace, appModules: appModules)
        self.init(
            parsed: parsed,
            collapseFrameworkFrames: collapseFrameworkFrames,
            onSelectFrame: onSelectFrame
        )
    }

    public init(
        parsed: AIParsedStackTrace,
        collapseFrameworkFrames: Bool = true,
        onSelectFrame: ((AIStackFrame) -> Void)? = nil
    ) {
        self.parsed = parsed
        self.onSelectFrame = onSelectFrame
        let defaultShowAll = !collapseFrameworkFrames || parsed.applicationFrameCount == 0
        _showAllFrames = State(initialValue: defaultShowAll)
    }

    private var segments: [AIStackTraceSegment] {
        AIStackTraceParser.groupFrames(parsed.frames, collapseNonAppFrames: !showAllFrames)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Rectangle().fill(theme.border).frame(height: 1)
            frameList
        }
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
            value: showAllFrames
        )
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
            value: expandedGroupIDs
        )
        .sensoryFeedback(.selection, trigger: toggleTrigger)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .onDisappear { resetTask?.cancel() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Stack trace: \(parsed.headerTitle)")
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(.red)
                .padding(.top, 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                if let errorType = parsed.errorType, !errorType.isEmpty {
                    Text(errorType)
                        .font(.system(.footnote, design: .monospaced).weight(.semibold))
                        .foregroundStyle(.red)
                        .lineLimit(2)
                }
                if let message = parsed.message, !message.isEmpty {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if parsed.errorType == nil {
                    Text("Stack Trace")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                frameCountSummary
            }

            Spacer(minLength: 8)

            headerControls
        }
        .padding(.horizontal, padding)
        .padding(.vertical, 10)
        .liquidGlassSurface(cornerRadius: 12)
    }

    private var frameCountSummary: some View {
        HStack(spacing: 6) {
            Text("\(parsed.frames.count) \(parsed.frames.count == 1 ? "frame" : "frames")")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(theme.muted)
            if parsed.hasHiddenFrames && parsed.applicationFrameCount > 0 {
                Text("·")
                    .font(.caption2)
                    .foregroundStyle(theme.muted)
                    .accessibilityHidden(true)
                Text("\(parsed.applicationFrameCount) app, \(parsed.collapsedFrameCount) system")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.muted)
            }
        }
    }

    private var headerControls: some View {
        HStack(spacing: 0) {
            if parsed.hasHiddenFrames && parsed.applicationFrameCount > 0 {
                Button {
                    toggleTrigger += 1
                    showAllFrames.toggle()
                    if !showAllFrames {
                        expandedGroupIDs.removeAll()
                    }
                } label: {
                    Image(systemName: showAllFrames ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                        .font(.system(size: iconSize, weight: .medium))
                        .foregroundStyle(showAllFrames ? theme.accent : theme.muted)
                        .frame(
                            minWidth: AIHIG.hitTargetSize(for: 0, minimum: theme.minimumInteractiveSize),
                            minHeight: AIHIG.hitTargetSize(for: 0, minimum: theme.minimumInteractiveSize)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showAllFrames ? "Hide framework and system frames" : "Show all frames")
                .accessibilityValue(showAllFrames ? "Showing all frames" : "Showing application frames")
                .accessibilityHint("Toggles visibility of collapsed framework and system stack frames")
            }

            Button {
                copyTrace()
            } label: {
                Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(isCopied ? Color.green : theme.accent)
                    .frame(
                        minWidth: AIHIG.hitTargetSize(for: 0, minimum: theme.minimumInteractiveSize),
                        minHeight: AIHIG.hitTargetSize(for: 0, minimum: theme.minimumInteractiveSize)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isCopied ? "Copied stack trace" : "Copy stack trace")
            .accessibilityHint("Copies the full stack trace to the clipboard")
        }
    }

    // MARK: - Frame List

    @ViewBuilder
    private var frameList: some View {
        if parsed.frames.isEmpty {
            Text("No stack frames available")
                .font(.footnote)
                .foregroundStyle(theme.muted)
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(segments.enumerated()), id: \.element.id) { idx, segment in
                    if idx > 0 {
                        Rectangle().fill(theme.border.opacity(0.6)).frame(height: 1)
                    }
                    switch segment {
                    case .frame(let frame):
                        frameRow(frame)
                    case .collapsedGroup(let groupID, let groupFrames):
                        collapsedGroupSection(groupID: groupID, frames: groupFrames)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func collapsedGroupSection(groupID: String, frames: [AIStackFrame]) -> some View {
        let isExpanded = expandedGroupIDs.contains(groupID)
        let summary = AIStackTraceParser.collapsedGroupLabel(for: frames)

        VStack(alignment: .leading, spacing: 0) {
            Button {
                toggleTrigger += 1
                if isExpanded {
                    expandedGroupIDs.remove(groupID)
                } else {
                    expandedGroupIDs.insert(groupID)
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .foregroundStyle(theme.muted)
                    Text(isExpanded ? "Hide \(summary)" : "Show \(summary)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(theme.muted)
                    Spacer(minLength: 4)
                }
                .padding(.horizontal, padding)
                .frame(maxWidth: .infinity, minHeight: AIHIG.hitTargetSize(for: 0, minimum: theme.minimumInteractiveSize), alignment: .leading)
                .background(theme.surface)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(summary)
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
            .accessibilityHint(isExpanded ? "Collapses these non-application frames" : "Expands these non-application frames")

            if isExpanded {
                ForEach(frames) { frame in
                    Rectangle().fill(theme.border.opacity(0.4)).frame(height: 1)
                    frameRow(frame)
                }
            }
        }
    }

    @ViewBuilder
    private func frameRow(_ frame: AIStackFrame) -> some View {
        let content = HStack(alignment: .top, spacing: 10) {
            Text("\(frame.index)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(theme.muted)
                .frame(minWidth: 22, alignment: .trailing)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(frame.displaySymbol)
                        .font(.system(.footnote, design: .monospaced).weight(frame.origin.isDimmed ? .regular : .semibold))
                        .foregroundStyle(frame.origin.isDimmed ? theme.muted : Color.primary)
                        .lineLimit(2)
                        .aiTextSelectionEnabled()

                    if let module = frame.module, !module.isEmpty {
                        Text(module)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(frame.origin.isDimmed ? theme.muted : theme.accent)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(
                                (frame.origin.isDimmed ? theme.border : theme.accent.opacity(0.12)),
                                in: Capsule()
                            )
                            .lineLimit(1)
                    } else if frame.origin.isDimmed {
                        Text(frame.origin.label)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(theme.muted)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(theme.border.opacity(0.7), in: Capsule())
                    }
                }

                if let location = frame.formattedLocation {
                    Text(location)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(frame.origin.isDimmed ? theme.muted.opacity(0.8) : theme.muted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                } else if let address = frame.address {
                    Text(address)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(theme.muted.opacity(0.75))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, padding)
        .padding(.vertical, 8)
        .opacity(frame.origin.isDimmed ? 0.72 : 1.0)
        .frame(maxWidth: .infinity, alignment: .leading)

        if let onSelectFrame {
            Button {
                onSelectFrame(frame)
            } label: {
                content
                    .frame(minHeight: AIHIG.hitTargetSize(for: 0, minimum: theme.minimumInteractiveSize))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(frame.accessibilitySummary)
            .accessibilityHint("Opens this stack frame")
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(frame.accessibilitySummary)
        }
    }

    // MARK: - Actions

    private func copyTrace() {
        AIPasteboard.copy(AIStackTraceParser.formatForClipboard(parsed, includeCollapsed: true))
        copyTrigger += 1
        isCopied = true
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            isCopied = false
        }
    }
}

#if DEBUG
#Preview("Stack trace") {
    let jsTrace = """
    TypeError: Cannot read properties of undefined (reading 'tokens')
        at computeBudget (/app/src/context/meter.ts:42:18)
        at renderPanel (/app/src/ui/ContextCard.tsx:19:9)
        at renderWithHooks (/app/node_modules/react-dom/cjs/react-dom.development.js:15486:18)
        at mountIndeterminateComponent (/app/node_modules/react-dom/cjs/react-dom.development.js:20103:13)
        at Module._compile (node:internal/modules/cjs/loader:1358:14)
        at bootstrap (/app/src/index.ts:8:3)
    """

    let swiftTrace = """
    Fatal error: Index out of range
    0   MyApp                    0x0000000104a1b2c0 ChatViewModel.selectBranch(at:) + 148 (ChatViewModel.swift:84)
    1   SwiftUI                  0x00000001a2b3c4d0 closure #1 in ButtonAction.perform() + 64
    2   libswiftCore.dylib       0x0000000190001234 _assertionFailure(_:_:file:line:flags:) + 264
    """

    return ScrollView {
        VStack(spacing: 16) {
            AIStackTrace(jsTrace)
            AIStackTrace(swiftTrace, appModules: ["MyApp"])
        }
        .padding(24)
    }
    .frame(width: 580, height: 680)
}
#endif
