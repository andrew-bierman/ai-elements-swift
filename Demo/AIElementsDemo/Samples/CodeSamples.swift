import AIElementsSwift
import SwiftUI

// One sample per component file, with the kind of content an app would show.

struct CodeBlockSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            AICodeBlock(
                """
                import SwiftUI

                struct Greeting: View {
                    let name: String  // Displayed in the header

                    var body: some View {
                        Text("Hello, \\(name)!")
                    }
                }
                """,
                language: .swift,
                title: "Greeting.swift"
            )
            AICodeBlock(
                "{\"name\": \"ai-elements-swift\", \"stars\": 42, \"private\": true}",
                language: .json,
                title: "package.json"
            )
        }
    }
}

struct ArtifactSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            AIArtifact(
                title: "Release checklist",
                kind: .markdown,
                content: """
                # Release checklist

                - [x] Freeze the schema
                - [ ] Publish the package
                - [ ] Announce the release
                """,
                metadata: [AIArtifactMetadata(label: "Language", value: "Markdown")],
                onExport: { _ in }
            )
            AIArtifact(
                title: "Release.swift",
                kind: .code,
                content: """
                func release() {
                    print("Shipping")
                }
                """,
                language: .swift,
                metadata: [
                    AIArtifactMetadata(label: "Language", value: "Swift"),
                    AIArtifactMetadata(label: "Lines", value: "3")
                ]
            )
        }
    }
}

struct FileTreeSample: View {
    var body: some View {
        let nodes: [AIFileNode] = [
            .directory("Sources", children: [
                .directory("AIElementsSwift", children: [
                    .file("AIFileTree.swift", path: "Sources/AIElementsSwift/AIFileTree.swift", badge: "A"),
                    .file("AITestResults.swift", path: "Sources/AIElementsSwift/AITestResults.swift", badge: "A"),
                    .file("AIElementsTheme.swift", path: "Sources/AIElementsSwift/AIElementsTheme.swift", badge: "M")
                ])
            ]),
            .directory("Tests", children: [
                .file("FileTreeTestResultsTests.swift", path: "Tests/FileTreeTestResultsTests.swift", badge: "A")
            ]),
            .file("Package.swift", badge: "M"),
            .file("README.md")
        ]
        return AIFileTree(nodes, title: "ai-elements-swift")
    }
}

struct TestResultsSample: View {
    var body: some View {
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
    }
}

struct TerminalOutputSample: View {
    var body: some View {
        let long = (1...30).map { "\u{1B}[90m\($0)\u{1B}[0m line of build output" }.joined(separator: "\n")
        return VStack(spacing: 16) {
            AITerminalOutput("\u{1B}[32m✔\u{1B}[0m 42 tests passed", command: "swift test", exitCode: 0)
            AITerminalOutput("\u{1B}[1;31merror:\u{1B}[0m cannot find 'foo' in scope", command: "swift build", exitCode: 1)
            AITerminalOutput(long, command: "make all", isRunning: true)
        }
    }
}

struct SandboxOutputSample: View {
    var body: some View {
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
    }
}

struct WebPreviewSample: View {
    var body: some View {
        AIWebPreview(url: URL(string: "https://www.example.com/docs?page=1"))
            .frame(height: 420)
    }
}

struct CommitSample: View {
    var body: some View {
        AICommit(
            sha: "bc6e14bad8ae1f65e743ed09b558bcb3dc8538da",
            subject: "✨ feat(components): add AICommit and AISchemaDisplay",
            body: "Adds native Liquid Glass Git commit cards and recursive JSON Schema inspectors.",
            author: "Sam Rivera",
            date: Date().addingTimeInterval(-900),
            branch: "main",
            files: [
                AICommitFileChange(path: "Sources/AIElementsSwift/AICommit.swift", status: .added, additions: 260, deletions: 0),
                AICommitFileChange(path: "Sources/AIElementsSwift/AISchemaDisplay.swift", status: .added, additions: 290, deletions: 0),
                AICommitFileChange(path: "README.md", status: .modified, additions: 4, deletions: 1)
            ],
            initiallyExpanded: true,
            onSelectFile: { _ in }
        )
    }
}

struct SchemaDisplaySample: View {
    var body: some View {
        AISchemaDisplay(
            title: "search_workspace",
            jsonSchema: """
            {
              "type": "object",
              "required": ["query"],
              "properties": {
                "query": { "type": "string", "description": "Search pattern or symbol name." },
                "mode": { "type": "string", "enum": ["regex", "literal", "fuzzy"], "default": "fuzzy" },
                "options": {
                  "type": "object",
                  "required": ["maxResults"],
                  "properties": {
                    "maxResults": { "type": "integer", "default": 50, "description": "Maximum matches returned." },
                    "caseSensitive": { "type": "boolean", "default": false }
                  }
                }
              }
            }
            """
        )
    }
}

struct JSONInspectorSample: View {
    var body: some View {
        AIJSONInspector(
            """
            {
              "model": "atlas-reason",
              "usage": {
                "input_tokens": 12400,
                "cached": true,
                "cost_usd": 0.0185
              },
              "tools": ["search_files", "run_tests"],
              "error": null
            }
            """,
            title: "Tool response payload"
        )
    }
}

struct StackTraceSample: View {
    var body: some View {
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

        return VStack(spacing: 16) {
            AIStackTrace(jsTrace)
            AIStackTrace(swiftTrace, appModules: ["MyApp"])
        }
    }
}

struct DiffViewSample: View {
    var body: some View {
        let sampleDiff = """
        diff --git a/Sources/AIElementsSwift/AIElementsTheme.swift b/Sources/AIElementsSwift/AIElementsTheme.swift
        index 1a2b3c4..5d6e7f8 100644
        --- a/Sources/AIElementsSwift/AIElementsTheme.swift
        +++ b/Sources/AIElementsSwift/AIElementsTheme.swift
        @@ -14,7 +14,8 @@ public struct AIElementsTheme {
             public init(
                 surface: Color = .primary.opacity(0.045),
                 border: Color = .primary.opacity(0.10),
        -        accent: Color = .accentColor,
        +        accent: Color = .indigo,
                 muted: Color = .secondary,
        +        glassCornerRadius: CGFloat = 16,
                 minimumInteractiveSize: CGFloat = 44
             ) {
        """

        let multiDiff = """
        diff --git a/README.md b/README.md
        --- a/README.md
        +++ b/README.md
        @@ -1,3 +1,4 @@
         # AIElementsSwift
        +Native SwiftUI AI components.

         ## Install
        diff --git a/Sources/NewFeature.swift b/Sources/NewFeature.swift
        new file mode 100644
        --- /dev/null
        +++ b/Sources/NewFeature.swift
        @@ -0,0 +1,3 @@
        +import SwiftUI
        +
        +public struct NewFeature: Sendable {}
        """

        return VStack(spacing: 16) {
            AIDiffView(sampleDiff)
            AIDiffView(multiDiff)
        }
    }
}

struct ImagePreviewSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AIImagePreview(
                metadata: AIImageMetadata(
                    altText: "Alpine sunrise over granite peaks",
                    caption: "Alpine sunrise over granite peaks with warm mist in the valley.",
                    mediaType: "image/png",
                    dimensions: AIImageDimensions(width: 1920, height: 1080),
                    byteCount: 2_450_000,
                    modelName: "nova-image",
                    fileName: "alpine-sunrise.png"
                ),
                onCopy: {},
                onSave: {},
                onExpand: {}
            ) {
                LinearGradient(
                    colors: [.indigo, .purple, .orange],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            AIImagePreview(
                state: .loading(progress: 0.64, message: "Rendering high-res pass…"),
                metadata: AIImageMetadata(
                    caption: "Architectural diagram of the streaming pipeline.",
                    mediaType: "image/webp",
                    dimensions: AIImageDimensions(width: 1024, height: 1024),
                    modelName: "atlas-image"
                )
            )

            AIImagePreview(
                state: .failed(message: "Image generation timed out"),
                metadata: AIImageMetadata(
                    caption: "Retry to generate the requested concept sketch.",
                    dimensions: AIImageDimensions(width: 1200, height: 900)
                ),
                onRetry: {}
            )
        }
    }
}

struct SnippetSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            AISnippet("swift package resolve")
            AISnippet("npm install @ai-sdk/openai", prefix: "$ ")
            AISnippet(
                "sk-live-9876543210abcdef9876",
                prefix: nil,
                label: "OpenAI API key",
                isRedacted: true
            )
            AISnippet(
                "https://api.example.com/v1/responses/resp_01JABC9XYZ",
                prefix: nil,
                maxDisplayLength: 32,
                truncation: .middle
            )
            AISnippet("git status --short", prefix: "> ")
        }
    }
}

struct EnvironmentVariablesSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AIEnvironmentVariables(
                [
                    AIEnvironmentVariable(
                        key: "MODEL_API_KEY",
                        value: "example-secret-9876",
                        scope: "production",
                        description: "Primary model inference key"
                    ),
                    AIEnvironmentVariable(
                        key: "GITHUB_TOKEN",
                        value: "example-token-123456",
                        scope: "CI"
                    ),
                    AIEnvironmentVariable(
                        key: "DATABASE_PASSWORD",
                        value: "s3cur3#pass word",
                        scope: "production"
                    ),
                    AIEnvironmentVariable(
                        key: "API_BASE_URL",
                        value: "https://api.example.com/v1",
                        scope: "production"
                    ),
                    AIEnvironmentVariable(
                        key: "LOG_LEVEL",
                        value: "info",
                        scope: "local",
                        description: "Structured diagnostics verbosity"
                    ),
                    AIEnvironmentVariable(
                        key: "OPTIONAL_WEBHOOK_URL",
                        value: ""
                    )
                ],
                title: "Runtime Configuration"
            )

            AIEnvironmentVariables(
                dotEnv: """
                # Service environment
                export APP_ENV=staging
                PORT=8080 # HTTP listener
                AUTH_SECRET="super secret value"
                """,
                title: ".env.staging",
                showsSearch: false
            )
        }
    }
}

struct PackageInfoSample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AIPackageInfo(
                name: "swift-nio",
                ecosystem: .swift,
                currentVersion: "2.68.0",
                targetVersion: "2.72.0",
                summary: "Event-driven network application framework for Swift.",
                license: "Apache-2.0",
                sizeBytes: 1_840_000,
                repositoryURL: URL(string: "https://github.com/apple/swift-nio"),
                dependencies: [
                    AIPackageDependency(name: "swift-atomics", requirement: ">= 1.1.0"),
                    AIPackageDependency(name: "swift-collections", requirement: ">= 1.1.0"),
                    AIPackageDependency(name: "swift-system", requirement: ">= 1.2.1", scope: .transitive)
                ],
                changelogNotes: [
                    "Adds Swift 6 strict concurrency annotations across core channel handlers.",
                    "Improves HTTP/2 header frame allocation throughput under high contention."
                ],
                initiallyExpanded: true,
                onUpdate: {}
            )

            AIPackageInfo(
                name: "next",
                ecosystem: .npm,
                currentVersion: "14.2.5",
                targetVersion: "15.1.0",
                summary: "The React Framework for the Web.",
                license: "MIT",
                sizeBytes: 12_450_000,
                advisories: [
                    AIPackageAdvisory(
                        id: "GHSA-example-9999",
                        title: "Request header bypass in middleware matcher",
                        severity: .critical,
                        patchedVersion: "15.1.0",
                        summary: "Upgrade immediately to enforce normalized middleware routing checks."
                    )
                ],
                changelogNotes: [
                    "Breaking: minimum React peer dependency updated to 19.0.0."
                ],
                initiallyExpanded: true,
                onUpdate: {}
            )

            AIPackageInfo(
                name: "serde",
                ecosystem: .cargo,
                currentVersion: "1.0.214",
                targetVersion: "1.0.215",
                license: "MIT OR Apache-2.0",
                sizeBytes: 78_500
            )

            AIPackageInfo(
                name: "httpx",
                ecosystem: .pypi,
                currentVersion: "0.28.0-rc.1",
                targetVersion: "0.28.0",
                license: "BSD-3-Clause",
                sizeBytes: 142_000
            )

            AIPackageInfo(
                name: "gh",
                ecosystem: .homebrew,
                currentVersion: "2.63.1",
                targetVersion: "2.63.1",
                license: "MIT",
                sizeBytes: 14_200_000
            )
        }
    }
}
