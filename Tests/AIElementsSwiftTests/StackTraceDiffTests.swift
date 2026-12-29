import Foundation
import Testing
@testable import AIElementsSwift

// MARK: - AIStackTrace Tests

@Suite("Stack trace parser & classifier")
struct AIStackTraceParserTests {
    @Test("Parses JavaScript/Node stack traces and classifies app, framework, and system frames")
    func parsesJavaScriptTrace() {
        let trace = """
        TypeError: Cannot read properties of undefined (reading 'id')
            at formatUser (/app/src/users/format.ts:42:13)
            at async loadProfile (file:///app/src/users/profile.ts:18:5)
            at Layer.handle (/app/node_modules/express/lib/router/layer.js:95:5)
            at Module._compile (node:internal/modules/cjs/loader:1358:14)
            at /app/src/index.ts:7:1
        """

        let parsed = AIStackTraceParser.parse(trace)
        #expect(parsed.errorType == "TypeError")
        #expect(parsed.message == "Cannot read properties of undefined (reading 'id')")
        #expect(parsed.frames.count == 5)

        #expect(parsed.frames[0].symbol == "formatUser")
        #expect(parsed.frames[0].fileName == "format.ts")
        #expect(parsed.frames[0].lineNumber == 42)
        #expect(parsed.frames[0].columnNumber == 13)
        #expect(parsed.frames[0].formattedLocation == "format.ts:42:13")
        #expect(parsed.frames[0].origin == .application)

        #expect(parsed.frames[1].filePath == "/app/src/users/profile.ts")
        #expect(parsed.frames[1].lineNumber == 18)
        #expect(parsed.frames[1].origin == .application)

        #expect(parsed.frames[2].origin == .framework)
        #expect(parsed.frames[3].origin == .system)

        #expect(parsed.frames[4].displaySymbol == "<anonymous>")
        #expect(parsed.frames[4].formattedLocation == "index.ts:7:1")
        #expect(parsed.frames[4].origin == .application)

        #expect(parsed.applicationFrameCount == 3)
        #expect(parsed.collapsedFrameCount == 2)
        #expect(parsed.hasHiddenFrames)
    }

    @Test("Parses Apple/Swift crash frames with module, address, offset, and source location")
    func parsesAppleSwiftTrace() {
        let trace = """
        Fatal error: Unexpectedly found nil while unwrapping an Optional value
        0   MyApp                    0x0000000104a1b2c0 MyViewModel.load() + 148 (MyViewModel.swift:42)
        1   SwiftUI                  0x00000001a2b3c4d0 closure #1 in View.body.getter + 64
        2   libswiftCore.dylib       0x0000000190001234 _assertionFailure(_:_:file:line:flags:) + 264
        """

        let parsed = AIStackTraceParser.parse(trace, appModules: ["MyApp"])
        #expect(parsed.errorType == "Fatal error")
        #expect(parsed.message == "Unexpectedly found nil while unwrapping an Optional value")
        #expect(parsed.frames.count == 3)

        #expect(parsed.frames[0].index == 0)
        #expect(parsed.frames[0].module == "MyApp")
        #expect(parsed.frames[0].address == "0x0000000104a1b2c0")
        #expect(parsed.frames[0].symbol == "MyViewModel.load()")
        #expect(parsed.frames[0].filePath == "MyViewModel.swift")
        #expect(parsed.frames[0].lineNumber == 42)
        #expect(parsed.frames[0].origin == .application)

        #expect(parsed.frames[1].module == "SwiftUI")
        #expect(parsed.frames[1].origin == .framework)

        #expect(parsed.frames[2].module == "libswiftCore.dylib")
        #expect(parsed.frames[2].origin == .system)
    }

    @Test("Parses Python tracebacks with trailing exception line and skips snippet lines")
    func parsesPythonTrace() {
        let trace = """
        Traceback (most recent call last):
          File "/app/server.py", line 104, in dispatch
            return handler(request)
          File "/app/.venv/lib/python3.12/site-packages/starlette/routing.py", line 73, in app
            response = await func(request)
          File "<frozen importlib._bootstrap>", line 1204, in _gcd_import
        ValueError: invalid token format
        """

        let parsed = AIStackTraceParser.parse(trace)
        #expect(parsed.errorType == "ValueError")
        #expect(parsed.message == "invalid token format")
        #expect(parsed.frames.count == 3)

        #expect(parsed.frames[0].symbol == "dispatch")
        #expect(parsed.frames[0].fileName == "server.py")
        #expect(parsed.frames[0].lineNumber == 104)
        #expect(parsed.frames[0].origin == .application)

        #expect(parsed.frames[1].symbol == "app")
        #expect(parsed.frames[1].origin == .framework)

        #expect(parsed.frames[2].origin == .system)
    }

    @Test("Parses Java/Kotlin stack traces including module prefixes and Native Method")
    func parsesJavaTrace() {
        let trace = """
        Exception in thread "main" java.lang.NullPointerException: name is null
        \tat com.example.service.UserService.load(UserService.java:84)
        \tat java.base/java.util.Objects.requireNonNull(Objects.java:233)
        \tat jdk.internal.reflect.NativeMethodAccessorImpl.invoke0(Native Method)
        """

        let parsed = AIStackTraceParser.parse(trace)
        #expect(parsed.errorType == "java.lang.NullPointerException")
        #expect(parsed.message == "name is null")
        #expect(parsed.frames.count == 3)

        #expect(parsed.frames[0].symbol == "com.example.service.UserService.load")
        #expect(parsed.frames[0].formattedLocation == "UserService.java:84")
        #expect(parsed.frames[0].origin == .application)

        #expect(parsed.frames[1].module == "java.base")
        #expect(parsed.frames[1].origin == .system)

        #expect(parsed.frames[2].filePath == nil)
        #expect(parsed.frames[2].origin == .system)
    }

    @Test("Parses Go panic two-line frames")
    func parsesGoTrace() {
        let trace = """
        panic: runtime error: index out of range [3] with length 3

        goroutine 1 [running]:
        main.processOrder(0x1400012a000)
        \t/Users/dev/app/order.go:88 +0x1c4
        runtime.main()
        \t/usr/local/go/src/runtime/proc.go:271 +0x28c
        """

        let parsed = AIStackTraceParser.parse(trace)
        #expect(parsed.errorType == "panic")
        #expect(parsed.message == "runtime error: index out of range [3] with length 3")
        #expect(parsed.frames.count == 2)

        #expect(parsed.frames[0].symbol == "main.processOrder")
        #expect(parsed.frames[0].formattedLocation == "order.go:88")
        #expect(parsed.frames[0].origin == .application)

        #expect(parsed.frames[1].symbol == "runtime.main")
        #expect(parsed.frames[1].origin == .system)
    }

    @Test("Groups contiguous non-application frames into collapsed segments")
    func groupsNonAppFrames() {
        let frames = [
            AIStackFrame(index: 0, symbol: "appTop", origin: .application),
            AIStackFrame(index: 1, symbol: "fwA", origin: .framework),
            AIStackFrame(index: 2, symbol: "sysB", origin: .system),
            AIStackFrame(index: 3, symbol: "appBottom", origin: .application)
        ]

        let collapsed = AIStackTraceParser.groupFrames(frames, collapseNonAppFrames: true)
        #expect(collapsed.count == 3)
        if case .frame(let first) = collapsed[0] {
            #expect(first.symbol == "appTop")
        } else {
            Issue.record("Expected application frame first")
        }
        if case .collapsedGroup(_, let hidden) = collapsed[1] {
            #expect(hidden.count == 2)
            #expect(AIStackTraceParser.collapsedGroupLabel(for: hidden) == "2 framework & system frames")
        } else {
            Issue.record("Expected collapsed group second")
        }
        if case .frame(let last) = collapsed[2] {
            #expect(last.symbol == "appBottom")
        } else {
            Issue.record("Expected application frame last")
        }

        let expanded = AIStackTraceParser.groupFrames(frames, collapseNonAppFrames: false)
        #expect(expanded.count == 4)
    }

    @Test("Classifier respects explicit appModules override")
    func appModulesOverride() {
        let origin = AIStackTraceClassifier.classify(
            symbol: "CustomView.body",
            module: "SwiftUI",
            filePath: nil,
            appModules: ["SwiftUI"]
        )
        #expect(origin == .application)
    }

    @Test("Handles empty input and clipboard formatting gracefully")
    func emptyAndClipboard() {
        let empty = AIStackTraceParser.parse("   \n  ")
        #expect(empty.frames.isEmpty)
        #expect(empty.headerTitle == "Stack Trace")

        let trace = AIParsedStackTrace(
            errorType: "RangeError",
            message: "Out of bounds",
            frames: [
                AIStackFrame(index: 0, symbol: "run", filePath: "/app/main.swift", lineNumber: 12, origin: .application),
                AIStackFrame(index: 1, symbol: "swift_fatal", module: "libswiftCore.dylib", origin: .system)
            ]
        )
        let appOnly = AIStackTraceParser.formatForClipboard(trace, includeCollapsed: false)
        #expect(appOnly.contains("RangeError: Out of bounds"))
        #expect(appOnly.contains("run (main.swift:12)"))
        #expect(!appOnly.contains("swift_fatal"))
    }

    @Test("Formats Windows file paths, singular collapsed labels, and accessibility summaries")
    func formattingAndAccessibility() {
        let frame = AIStackFrame(
            index: 2,
            symbol: "render",
            module: "AppCore",
            filePath: #"C:\Users\dev\project\src\Renderer.ts"#,
            lineNumber: 77,
            columnNumber: 4,
            origin: .application
        )
        #expect(frame.fileName == "Renderer.ts")
        #expect(frame.formattedLocation == "Renderer.ts:77:4")
        #expect(frame.accessibilitySummary == "Frame 2, render, in AppCore, at Renderer.ts line 77 column 4")

        let singleSys = [AIStackFrame(index: 0, symbol: "dyld_start", origin: .system)]
        #expect(AIStackTraceParser.collapsedGroupLabel(for: singleSys) == "1 system frame")

        let twoFw = [
            AIStackFrame(index: 1, symbol: "SwiftUI.body", origin: .framework),
            AIStackFrame(index: 2, symbol: "SwiftUI.layout", origin: .framework)
        ]
        #expect(AIStackTraceParser.collapsedGroupLabel(for: twoFw) == "2 framework frames")
    }
}

// MARK: - AIDiffView Tests

@Suite("Unified diff parser & summary")
struct AIDiffParserTests {
    @Test("Parses hunk headers with optional counts and section headings")
    func parsesHunkHeaders() {
        let full = AIDiffParser.parseHunkHeader("@@ -12,6 +14,9 @@ func load() {")
        #expect(full?.oldStart == 12)
        #expect(full?.oldCount == 6)
        #expect(full?.newStart == 14)
        #expect(full?.newCount == 9)
        #expect(full?.sectionHeading == "func load() {")

        let implicitCount = AIDiffParser.parseHunkHeader("@@ -1 +1,2 @@")
        #expect(implicitCount?.oldStart == 1)
        #expect(implicitCount?.oldCount == 1)
        #expect(implicitCount?.newStart == 1)
        #expect(implicitCount?.newCount == 2)
        #expect(implicitCount?.sectionHeading == nil)

        #expect(AIDiffParser.parseHunkHeader("not a hunk header") == nil)
    }

    @Test("Cleans git path prefixes, quotes, timestamps, and /dev/null")
    func cleansPaths() {
        #expect(AIDiffParser.cleanPath("a/Sources/App.swift") == "Sources/App.swift")
        #expect(AIDiffParser.cleanPath("b/Sources/App.swift\t2026-12-29 12:00:00") == "Sources/App.swift")
        #expect(AIDiffParser.cleanPath("\"b/My File.swift\"") == "My File.swift")
        #expect(AIDiffParser.cleanPath("/dev/null") == nil)
    }

    @Test("Parses single-file unified diff with accurate dual line numbers and counts")
    func parsesSingleFileDiff() {
        let diff = """
        diff --git a/Sources/Greeting.swift b/Sources/Greeting.swift
        index 1111111..2222222 100644
        --- a/Sources/Greeting.swift
        +++ b/Sources/Greeting.swift
        @@ -10,4 +10,5 @@ struct Greeting {
             let name: String
        -    let greeting = "Hi"
        +    let greeting = "Hello"
        +    let punctuation = "!"
             var body: String { greeting }
        \\ No newline at end of file
        """

        let files = AIDiffParser.parse(diff)
        #expect(files.count == 1)

        let file = files[0]
        #expect(file.oldPath == "Sources/Greeting.swift")
        #expect(file.newPath == "Sources/Greeting.swift")
        #expect(file.status == .modified)
        #expect(file.additions == 2)
        #expect(file.deletions == 1)
        #expect(file.totalChangedLines == 3)
        #expect(file.hunks.count == 1)

        let lines = file.hunks[0].lines
        #expect(lines.count == 6)

        #expect(lines[0].kind == .context)
        #expect(lines[0].oldLineNumber == 10)
        #expect(lines[0].newLineNumber == 10)

        #expect(lines[1].kind == .removed)
        #expect(lines[1].oldLineNumber == 11)
        #expect(lines[1].newLineNumber == nil)
        #expect(lines[1].text == "    let greeting = \"Hi\"")

        #expect(lines[2].kind == .added)
        #expect(lines[2].oldLineNumber == nil)
        #expect(lines[2].newLineNumber == 11)

        #expect(lines[3].kind == .added)
        #expect(lines[3].oldLineNumber == nil)
        #expect(lines[3].newLineNumber == 12)

        #expect(lines[4].kind == .context)
        #expect(lines[4].oldLineNumber == 12)
        #expect(lines[4].newLineNumber == 13)

        #expect(lines[5].kind == .metadata)
        #expect(lines[5].oldLineNumber == nil)
        #expect(lines[5].newLineNumber == nil)
    }

    @Test("Parses multi-file diff with added, deleted, renamed, and binary files")
    func parsesMultiFileStatuses() {
        let diff = """
        diff --git a/Sources/Added.swift b/Sources/Added.swift
        new file mode 100644
        --- /dev/null
        +++ b/Sources/Added.swift
        @@ -0,0 +1,2 @@
        +import SwiftUI
        +struct Added {}
        diff --git a/Sources/Removed.swift b/Sources/Removed.swift
        deleted file mode 100644
        --- a/Sources/Removed.swift
        +++ /dev/null
        @@ -1,2 +0,0 @@
        -import Foundation
        -struct Removed {}
        diff --git a/Sources/OldName.swift b/Sources/NewName.swift
        similarity index 95%
        rename from Sources/OldName.swift
        rename to Sources/NewName.swift
        --- a/Sources/OldName.swift
        +++ b/Sources/NewName.swift
        @@ -1,1 +1,1 @@
        -struct OldName {}
        +struct NewName {}
        diff --git a/Assets/Logo.png b/Assets/Logo.png
        Binary files a/Assets/Logo.png and b/Assets/Logo.png differ
        """

        let files = AIDiffParser.parse(diff)
        #expect(files.count == 4)

        #expect(files[0].status == .added)
        #expect(files[0].displayPath == "Sources/Added.swift")
        #expect(files[0].additions == 2)
        #expect(files[0].deletions == 0)

        #expect(files[1].status == .deleted)
        #expect(files[1].displayPath == "Sources/Removed.swift")
        #expect(files[1].additions == 0)
        #expect(files[1].deletions == 2)

        #expect(files[2].status == .renamed)
        #expect(files[2].displayPath == "Sources/OldName.swift → Sources/NewName.swift")
        #expect(files[2].additions == 1)
        #expect(files[2].deletions == 1)

        #expect(files[3].isBinary)
        #expect(files[3].displayPath == "Assets/Logo.png")

        let summary = AIDiffParser.summarize(files)
        #expect(summary.fileCount == 4)
        #expect(summary.additions == 3)
        #expect(summary.deletions == 3)
    }

    @Test("Handles markdown horizontal rules inside an open hunk without splitting files")
    func handlesMarkdownDashesInsideHunk() {
        let diff = [
            "--- a/Docs/Guide.md",
            "+++ b/Docs/Guide.md",
            "@@ -1,3 +1,3 @@",
            " # Title",
            "---- ",
            "+***",
            " Body"
        ].joined(separator: "\n")

        let files = AIDiffParser.parse(diff)
        #expect(files.count == 1)
        #expect(files[0].deletions == 1)
        #expect(files[0].additions == 1)
        #expect(files[0].hunks[0].lines[1].kind == .removed)
        #expect(files[0].hunks[0].lines[1].text == "--- ")
    }

    @Test("Parses multi-file plain diff -u without diff --git headers and builds accessibility summaries")
    func parsesPlainMultiFileAndAccessibility() {
        let diff = """
        --- a/First.swift
        +++ b/First.swift
        @@ -1,2 +1,2 @@
        -let a = 1
        +let a = 2
         let b = 3
        --- a/Second.swift
        +++ b/Second.swift
        @@ -5,1 +5,2 @@ func second()
         return true
        +// trailing
        """

        let files = AIDiffParser.parse(diff)
        #expect(files.count == 2)
        #expect(files[0].displayPath == "First.swift")
        #expect(files[0].accessibilitySummary == "Modified First.swift, 1 addition, 1 deletion")
        #expect(files[1].displayPath == "Second.swift")
        #expect(files[1].hunks[0].sectionHeading == "func second()")
        #expect(files[1].hunks[0].lines[1].accessibilitySummary == "Added line 6: // trailing")

        let summary = AIDiffParser.summarize(files)
        #expect(summary.accessibilitySummary == "2 files changed, 2 additions, 1 deletion")
    }

    @Test("Parses bare hunk snippet with fallback file path and empty input safely")
    func parsesBareHunkAndEmpty() {
        let bare = """
        @@ -1,2 +1,2 @@
        -old
        +new
         same
        """

        let file = AIDiffParser.parseSingle(bare, fallbackPath: "Snippet.swift")
        #expect(file.displayPath == "Snippet.swift")
        #expect(file.additions == 1)
        #expect(file.deletions == 1)

        let emptyFiles = AIDiffParser.parse("  \n\t ")
        #expect(emptyFiles.isEmpty)
    }
}
