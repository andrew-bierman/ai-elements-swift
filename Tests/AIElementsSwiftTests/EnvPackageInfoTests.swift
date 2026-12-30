import Foundation
import Testing
@testable import AIElementsSwift

// MARK: - AIEnvironmentVariables Tests

@Suite("Environment variable secret detection and masking")
struct AIEnvironmentSecretTests {
    @Test("Detects standard secret key keywords across naming styles")
    func detectsSecretKeys() {
        let secretKeys = [
            "TOKEN",
            "GITHUB_TOKEN",
            "OPENAI_API_KEY",
            "AWS_SECRET_ACCESS_KEY",
            "DATABASE_PASSWORD",
            "REDIS_PASSWD",
            "BASIC_AUTH",
            "AUTHORIZATION",
            "OAUTH_CLIENT_ID",
            "GOOGLE_APPLICATION_CREDENTIALS",
            "SERVICE_CREDENTIAL",
            "clientSecret",
            "apiKey",
            "authToken",
            "dbPassword",
            "signingKey",
            "JWT_SIGNING",
            "BEARER_HEADER",
            "my-secret-value",
            "service.api.key"
        ]

        for key in secretKeys {
            #expect(AIEnvironmentFormatter.isLikelySecretKey(key), "Expected \(key) to be detected as secret")
        }
    }

    @Test("Avoids common false positives for non-secret keys")
    func ignoresNonSecretKeys() {
        let plainKeys = [
            "",
            "   ",
            "PORT",
            "HOST",
            "NODE_ENV",
            "LOG_LEVEL",
            "API_BASE_URL",
            "REGION",
            "TIMEOUT_MS",
            "KEYBOARD_LAYOUT",
            "AUTHOR_NAME",
            "AUTHOR_EMAIL",
            "MONKEY_MODE",
            "APP_NAME"
        ]

        for key in plainKeys {
            #expect(!AIEnvironmentFormatter.isLikelySecretKey(key), "Expected \(key) not to be treated as secret")
        }
    }

    @Test("Explicit isSecret override takes precedence over automatic detection")
    func explicitSecretOverride() {
        let autoSecret = AIEnvironmentVariable(key: "STRIPE_API_KEY", value: "sk_test_123")
        #expect(autoSecret.isSecret)

        let forcedPlain = AIEnvironmentVariable(key: "STRIPE_API_KEY", value: "pk_public", isSecret: false)
        #expect(!forcedPlain.isSecret)

        let forcedSecret = AIEnvironmentVariable(key: "INTERNAL_URL", value: "https://internal.local", isSecret: true)
        #expect(forcedSecret.isSecret)
    }

    @Test("Masks secret values without leaking length or short secrets")
    func maskingPolicy() {
        #expect(AIEnvironmentFormatter.mask("") == "")
        #expect(AIEnvironmentFormatter.mask("a") == "••••••••")
        #expect(AIEnvironmentFormatter.mask("sk-live-very-long-secret-value") == "••••••••")

        // Suffix mode only reveals when enough characters remain hidden.
        #expect(AIEnvironmentFormatter.mask("short", visibleSuffixCount: 4) == "••••••••")
        #expect(AIEnvironmentFormatter.mask("12345678", visibleSuffixCount: 4) == "••••••••")
        #expect(AIEnvironmentFormatter.mask("123456789", visibleSuffixCount: 4) == "••••6789")
        #expect(AIEnvironmentFormatter.mask("sk-live-9876", visibleSuffixCount: -2) == "••••••••")

        let secret = AIEnvironmentVariable(key: "API_TOKEN", value: "tok-1234567890")
        #expect(secret.displayValue(revealed: false) == "••••••••")
        #expect(secret.displayValue(revealed: false, visibleSuffixCount: 4) == "••••7890")
        #expect(secret.displayValue(revealed: true) == "tok-1234567890")

        let plain = AIEnvironmentVariable(key: "PORT", value: "8080")
        #expect(plain.displayValue(revealed: false) == "8080")
    }
}

@Suite("Environment .env parsing, quoting, export, and filtering")
struct AIEnvironmentDotEnvTests {
    @Test("Quotes and escapes special characters safely")
    func quotingAndEscaping() {
        #expect(AIEnvironmentFormatter.quoteValue("") == "")
        #expect(AIEnvironmentFormatter.quoteValue("production") == "production")
        #expect(AIEnvironmentFormatter.quoteValue("https://api.example.com/v1?a=1&b=2") == "https://api.example.com/v1?a=1&b=2")
        #expect(AIEnvironmentFormatter.quoteValue("hello world") == "\"hello world\"")
        #expect(AIEnvironmentFormatter.quoteValue("color #ff00aa") == "\"color #ff00aa\"")
        #expect(AIEnvironmentFormatter.quoteValue("#ff00aa") == "\"#ff00aa\"")
        #expect(AIEnvironmentFormatter.quoteValue("line1\nline2") == "\"line1\\nline2\"")
        #expect(AIEnvironmentFormatter.quoteValue("tab\there") == "\"tab\\there\"")
        #expect(AIEnvironmentFormatter.quoteValue("say \"hi\"") == "\"say \\\"hi\\\"\"")
        #expect(AIEnvironmentFormatter.quoteValue("C:\\Users\\dev") == "\"C:\\\\Users\\\\dev\"")
        #expect(AIEnvironmentFormatter.quoteValue("O'Brien") == "\"O'Brien\"")
        #expect(AIEnvironmentFormatter.quoteValue("$HOME/bin") == "\"$HOME/bin\"")
    }

    @Test("Parses standard .env syntax including comments, export prefix, quotes, and overrides")
    func parsesDotEnv() {
        let input = """
        # Leading comment
        APP_ENV=production
        export PORT=8080 # HTTP port
        export_dir=/var/data
        EMPTY=
        QUOTED_DOUBLE="line1\\nline2\\t\\"quoted\\"\\\\end"
        QUOTED_SINGLE='literal \\n value # not a comment'
        MULTILINE="first line
        second line"
        URL=https://example.com/path?a=1&b=2#fragment
        INVALID_LINE
        =missing_key
        API_KEY=old-key
        API_KEY="new-secret-key"
        """

        let parsed = AIEnvironmentFormatter.parseDotEnv(input)
        let byKey = Dictionary(uniqueKeysWithValues: parsed.map { ($0.key, $0) })

        #expect(parsed.count == 9)
        #expect(byKey["APP_ENV"]?.value == "production")
        #expect(byKey["PORT"]?.value == "8080")
        #expect(byKey["export_dir"]?.value == "/var/data")
        #expect(byKey["EMPTY"]?.value == "")
        #expect(byKey["QUOTED_DOUBLE"]?.value == "line1\nline2\t\"quoted\"\\end")
        #expect(byKey["QUOTED_SINGLE"]?.value == "literal \\n value # not a comment")
        #expect(byKey["MULTILINE"]?.value == "first line\nsecond line")
        #expect(byKey["URL"]?.value == "https://example.com/path?a=1&b=2#fragment")
        #expect(byKey["API_KEY"]?.value == "new-secret-key")
        #expect(byKey["API_KEY"]?.isSecret == true)
        #expect(byKey["APP_ENV"]?.isSecret == false)
    }

    @Test("Handles CRLF line endings, unterminated quotes, and empty inputs cleanly")
    func handlesCRLFAndEmpty() {
        #expect(AIEnvironmentFormatter.parseDotEnv("").isEmpty)
        #expect(AIEnvironmentFormatter.parseDotEnv("   \n# comment only\n").isEmpty)

        let crlf = "HOST=localhost\r\nTOKEN=abc123\r\n"
        let parsed = AIEnvironmentFormatter.parseDotEnv(crlf)
        #expect(parsed.map(\.key) == ["HOST", "TOKEN"])
        #expect(parsed.map(\.value) == ["localhost", "abc123"])

        let unterminated = AIEnvironmentFormatter.parseDotEnv("BROKEN=\"unterminated value")
        #expect(unterminated.count == 1)
        #expect(unterminated[0].key == "BROKEN")
        #expect(unterminated[0].value == "unterminated value")
    }

    @Test("Exports redacted and raw .env blocks with lossless raw round-trip")
    func exportAndRoundTrip() {
        let variables: [AIEnvironmentVariable] = [
            AIEnvironmentVariable(key: "APP_NAME", value: "AI Elements"),
            AIEnvironmentVariable(key: "OPENAI_API_KEY", value: "sk-live-secret-123"),
            AIEnvironmentVariable(key: "MULTILINE_NOTE", value: "line1\nline2\\raw\"quote\""),
            AIEnvironmentVariable(key: "EMPTY_VAR", value: "")
        ]

        let redacted = AIEnvironmentFormatter.formatDotEnv(variables, mode: .redacted)
        #expect(redacted.contains("OPENAI_API_KEY=REDACTED"))
        #expect(!redacted.contains("sk-live-secret-123"))
        #expect(redacted.contains("APP_NAME=\"AI Elements\""))

        let customRedacted = AIEnvironmentFormatter.formatDotEnv(
            [AIEnvironmentVariable(key: "API_SECRET", value: "top-secret")],
            mode: .redacted,
            redactionPlaceholder: "<your secret here>"
        )
        #expect(customRedacted == "API_SECRET=\"<your secret here>\"")

        let withExport = AIEnvironmentFormatter.formatDotEnv(
            [AIEnvironmentVariable(key: "PORT", value: "3000")],
            mode: .raw,
            includeExportPrefix: true
        )
        #expect(withExport == "export PORT=3000")

        let raw = AIEnvironmentFormatter.formatDotEnv(variables, mode: .raw)
        let roundTripped = AIEnvironmentFormatter.parseDotEnv(raw)
        #expect(roundTripped.map(\.key) == variables.map(\.key))
        #expect(roundTripped.map(\.value) == variables.map(\.value))
    }

    @Test("Filters variables without leaking masked secret values into search")
    func filteringAndSummary() {
        let variables: [AIEnvironmentVariable] = [
            AIEnvironmentVariable(key: "API_TOKEN", value: "super-hidden-canary", scope: "production"),
            AIEnvironmentVariable(key: "APP_ENV", value: "staging", scope: "staging", description: "Deployment tier"),
            AIEnvironmentVariable(key: "EMPTY_FLAG", value: "")
        ]

        let summary = AIEnvironmentFormatter.summarize(variables)
        #expect(summary.totalCount == 3)
        #expect(summary.secretCount == 1)
        #expect(summary.plainCount == 2)
        #expect(summary.emptyCount == 1)
        #expect(summary.headline == "3 variables")
        #expect(summary.secretBadgeLabel == "1 secret")

        // Masked secret value must NOT match by default.
        let secretProbe = AIEnvironmentFormatter.filter(variables, query: "canary")
        #expect(secretProbe.isEmpty)

        // Opt-in searchSecretValues matches when explicitly requested.
        let optInProbe = AIEnvironmentFormatter.filter(variables, query: "canary", searchSecretValues: true)
        #expect(optInProbe.map(\.key) == ["API_TOKEN"])

        // Plain values, keys, scopes, and descriptions match case-insensitively.
        #expect(AIEnvironmentFormatter.filter(variables, query: "production token").map(\.key) == ["API_TOKEN"])
        #expect(AIEnvironmentFormatter.filter(variables, query: "deployment").map(\.key) == ["APP_ENV"])
        #expect(AIEnvironmentFormatter.filter(variables, filter: .secrets).map(\.key) == ["API_TOKEN"])
        #expect(AIEnvironmentFormatter.filter(variables, filter: .plain).map(\.key) == ["APP_ENV", "EMPTY_FLAG"])

        let a11y = AIEnvironmentFormatter.accessibilitySummary(
            title: "Config",
            summary: summary,
            revealedSecretCount: 0
        )
        #expect(a11y == "Config: 3 variables, 1 secret, 0 revealed")
    }
}

// MARK: - AIPackageInfo & SemVer Tests

@Suite("Package SemVer parsing, comparison, and bump classification")
struct AIPackageVersionTests {
    @Test("Parses valid SemVer 2.0.0 strings including v-prefix, prerelease, and build metadata")
    func parsesValidSemVer() {
        let basic = AIPackageVersion.parse("1.2.3")
        #expect(basic == AIPackageVersion(major: 1, minor: 2, patch: 3))
        #expect(basic?.description == "1.2.3")
        #expect(basic?.isPrerelease == false)

        let vPrefixed = AIPackageVersion.parse(" v0.14.2 ")
        #expect(vPrefixed == AIPackageVersion(major: 0, minor: 14, patch: 2))

        let full = AIPackageVersion.parse("V2.0.0-beta.1+exp.sha.5114f85")
        #expect(full?.major == 2)
        #expect(full?.minor == 0)
        #expect(full?.patch == 0)
        #expect(full?.prerelease == ["beta", "1"])
        #expect(full?.buildMetadata == ["exp", "sha", "5114f85"])
        #expect(full?.isPrerelease == true)
        #expect(full?.description == "2.0.0-beta.1+exp.sha.5114f85")

        // Build metadata containing hyphens must not be confused with prerelease.
        let hyphenBuild = AIPackageVersion.parse("1.0.0+20261229-build.1")
        #expect(hyphenBuild?.prerelease.isEmpty == true)
        #expect(hyphenBuild?.buildMetadata == ["20261229-build", "1"])

        // Alphanumeric prerelease identifiers and build metadata may start with zero.
        let zeroLeading = AIPackageVersion.parse("0.0.0-0a+01")
        #expect(zeroLeading?.major == 0)
        #expect(zeroLeading?.prerelease == ["0a"])
        #expect(zeroLeading?.buildMetadata == ["01"])
    }

    @Test("Rejects malformed SemVer strings")
    func rejectsInvalidSemVer() {
        let invalid = [
            "",
            "   ",
            "v",
            "1",
            "1.2",
            "1.2.3.4",
            "01.2.3",
            "1.02.3",
            "1.2.03",
            "-1.0.0",
            "1.2.3-",
            "1.2.3+",
            "1.2.3-01",
            "1.2.3-beta..1",
            "1.2.3+build..1",
            "1.2.3-beta_1",
            "999999999999999999999999.0.0",
            "latest"
        ]

        for raw in invalid {
            #expect(AIPackageVersion.parse(raw) == nil, "Expected \(raw) to be rejected")
        }
    }

    @Test("Follows SemVer 2.0.0 precedence ordering and ignores build metadata")
    func semverPrecedence() {
        let orderedStrings = [
            "1.0.0-alpha",
            "1.0.0-alpha.1",
            "1.0.0-alpha.beta",
            "1.0.0-beta",
            "1.0.0-beta.2",
            "1.0.0-beta.11",
            "1.0.0-rc.1",
            "1.0.0",
            "1.0.1",
            "1.1.0",
            "2.0.0-alpha.1",
            "2.0.0"
        ]

        let versions = orderedStrings.compactMap(AIPackageVersion.parse)
        #expect(versions.count == orderedStrings.count)

        for idx in 0..<(versions.count - 1) {
            #expect(versions[idx] < versions[idx + 1], "Expected \(versions[idx]) < \(versions[idx + 1])")
            #expect(!(versions[idx + 1] < versions[idx]))
        }

        // Large numeric prerelease identifiers compare numerically without overflow.
        let smallNum = AIPackageVersion.parse("1.0.0-99999999999999999999")
        let largeNum = AIPackageVersion.parse("1.0.0-100000000000000000000")
        #expect(smallNum != nil && largeNum != nil)
        if let smallNum, let largeNum {
            #expect(smallNum < largeNum)
        }

        // Build metadata does not change precedence, equality, or hashing.
        let buildA = AIPackageVersion.parse("1.2.3+build.1")
        let buildB = AIPackageVersion.parse("1.2.3+build.2")
        #expect(buildA == buildB)
        if let buildA, let buildB {
            #expect(!(buildA < buildB))
            #expect(!(buildB < buildA))
            #expect(Set([buildA, buildB]).count == 1)
        }
    }

    @Test("Classifies major, minor, patch, prerelease, unchanged, and downgrade diffs")
    func bumpClassification() {
        let major = AIPackageVersion.diff(from: "1.4.2", to: "2.0.0")
        #expect(major?.bump == .major)
        #expect(major?.isUpgrade == true)
        #expect(major?.isBreaking == true)
        #expect(major?.badgeLabel == "Major")

        let minor = AIPackageVersion.diff(from: "1.4.2", to: "1.5.0")
        #expect(minor?.bump == .minor)
        #expect(minor?.isUpgrade == true)
        #expect(minor?.isBreaking == false)
        #expect(minor?.badgeLabel == "Minor")

        let patch = AIPackageVersion.diff(from: "1.4.2", to: "1.4.3")
        #expect(patch?.bump == .patch)
        #expect(patch?.isUpgrade == true)
        #expect(patch?.badgeLabel == "Patch")

        let prerelease = AIPackageVersion.diff(from: "1.4.2-beta.1", to: "1.4.2")
        #expect(prerelease?.bump == .prerelease)
        #expect(prerelease?.isUpgrade == true)
        #expect(prerelease?.badgeLabel == "Prerelease")

        let unchanged = AIPackageVersion.diff(from: "1.4.2+a", to: "1.4.2+b")
        #expect(unchanged?.bump == .unchanged)
        #expect(unchanged?.isUpgrade == false)
        #expect(unchanged?.isDowngrade == false)
        #expect(unchanged?.badgeLabel == "Unchanged")

        let downgrade = AIPackageVersion.diff(from: "2.1.0", to: "1.9.4")
        #expect(downgrade?.bump == .major)
        #expect(downgrade?.isDowngrade == true)
        #expect(downgrade?.isUpgrade == false)
        #expect(downgrade?.isBreaking == false)
        #expect(downgrade?.badgeLabel == "Downgrade")

        #expect(AIPackageVersion.diff(from: "invalid", to: "1.0.0") == nil)
        #expect(AIPackageVersion.diff(from: nil, to: "1.0.0") == nil)
    }
}

@Suite("Package ecosystem metadata, byte formatting, and advisories")
struct AIPackageInfoFormatterTests {
    @Test("All ecosystems expose unique labels and non-empty SF Symbols")
    func ecosystemMetadata() {
        #expect(AIPackageEcosystem.allCases.count == 7)
        let labels = AIPackageEcosystem.allCases.map(\.label)
        #expect(labels.count == Set(labels).count)
        #expect(AIPackageEcosystem.allCases.allSatisfy { !$0.systemName.isEmpty })
    }

    @Test("Formats byte sizes deterministically and rejects negative values")
    func byteSizeFormatting() {
        #expect(AIPackageInfoFormatter.formatByteSize(nil) == nil)
        #expect(AIPackageInfoFormatter.formatByteSize(-1) == nil)
        #expect(AIPackageInfoFormatter.formatByteSize(0) == "0 B")
        #expect(AIPackageInfoFormatter.formatByteSize(512) == "512 B")
        #expect(AIPackageInfoFormatter.formatByteSize(1_000) == "1 KB")
        #expect(AIPackageInfoFormatter.formatByteSize(12_450) == "12.5 KB")
        #expect(AIPackageInfoFormatter.formatByteSize(1_840_000) == "1.8 MB")
        #expect(AIPackageInfoFormatter.formatByteSize(2_000_000_000) == "2 GB")
        #expect(AIPackageInfoFormatter.formatByteSize(Int64.max) != nil)
    }

    @Test("Computes highest advisory severity, pills, package specs, and accessibility summaries")
    func advisoriesAndSummary() {
        let advisories = [
            AIPackageAdvisory(id: "CVE-1", title: "Minor leak", severity: .low),
            AIPackageAdvisory(id: "CVE-2", title: "Remote execution", severity: .critical, patchedVersion: "2.0.0"),
            AIPackageAdvisory(id: "CVE-3", title: "Header injection", severity: .moderate)
        ]

        #expect(AIPackageInfoFormatter.highestSeverity(in: []) == nil)
        #expect(AIPackageInfoFormatter.highestSeverity(in: advisories) == .critical)
        #expect(AIPackageInfoFormatter.advisoryPillLabel(for: []) == nil)
        #expect(AIPackageInfoFormatter.advisoryPillLabel(for: [advisories[0]]) == "1 advisory · Low")
        #expect(AIPackageInfoFormatter.advisoryPillLabel(for: advisories) == "3 advisories · Critical")

        #expect(AIPackageInfoFormatter.packageSpec(name: "swift-nio", version: "2.72.0") == "swift-nio@2.72.0")
        #expect(AIPackageInfoFormatter.packageSpec(name: "swift-nio", version: nil) == "swift-nio")
        #expect(AIPackageInfoFormatter.packageSpec(name: "swift-nio", version: "   ") == "swift-nio")

        let diff = AIPackageVersion.diff(from: "1.0.0", to: "2.0.0")
        let summary = AIPackageInfoFormatter.accessibilitySummary(
            name: "next",
            ecosystem: .npm,
            currentVersion: "1.0.0",
            targetVersion: "2.0.0",
            diff: diff,
            license: "MIT",
            sizeBytes: 1_500_000,
            advisories: [advisories[1]]
        )
        #expect(summary == "npm package: next, version 1.0.0 to 2.0.0, Major, license MIT, size 1.5 MB, 1 advisory · Critical")
    }
}
