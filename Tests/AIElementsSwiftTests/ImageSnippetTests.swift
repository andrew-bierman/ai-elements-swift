import Foundation
import SwiftUI
import Testing
@testable import AIElementsSwift

// MARK: - AIImagePreview Tests

@Suite("AIImageDimensions and aspect ratio formatting")
struct AIImageDimensionsTests {
    @Test("Positive dimensions report validity, aspect ratio, orientation, and formatted size")
    func validDimensions() {
        let landscape = AIImageDimensions(width: 1920, height: 1080)
        #expect(landscape.isValid == true)
        #expect(landscape.orientation == .landscape)
        #expect(landscape.formattedDimensions == "1920 × 1080")
        #expect(landscape.aspectRatioLabel == "16:9")
        #expect(landscape.aspectRatio != nil)

        let square = AIImageDimensions(width: 1024, height: 1024)
        #expect(square.orientation == .square)
        #expect(square.aspectRatioLabel == "1:1")
        #expect(square.aspectRatio == 1.0)

        let portrait = AIImageDimensions(width: 1080, height: 1920)
        #expect(portrait.orientation == .portrait)
        #expect(portrait.aspectRatioLabel == "9:16")
    }

    @Test("Zero and negative dimensions clamp safely and report invalid")
    func invalidDimensions() {
        let clamped = AIImageDimensions(width: -400, height: 0)
        #expect(clamped.width == 0)
        #expect(clamped.height == 0)
        #expect(clamped.isValid == false)
        #expect(clamped.aspectRatio == nil)
        #expect(clamped.orientation == nil)
        #expect(clamped.formattedDimensions == nil)
        #expect(clamped.aspectRatioLabel == nil)
    }

    @Test("GCD handles zero, negative values, and coprime pairs")
    func greatestCommonDivisor() {
        #expect(AIImageFormatting.greatestCommonDivisor(1920, 1080) == 120)
        #expect(AIImageFormatting.greatestCommonDivisor(0, 42) == 42)
        #expect(AIImageFormatting.greatestCommonDivisor(42, 0) == 42)
        #expect(AIImageFormatting.greatestCommonDivisor(0, 0) == 0)
        #expect(AIImageFormatting.greatestCommonDivisor(-12, 18) == 6)
        #expect(AIImageFormatting.greatestCommonDivisor(17, 13) == 1)
    }

    @Test("Aspect ratio formatting covers exact ratios, near-standard snapping, and decimal fallbacks")
    func aspectRatioFormatting() {
        #expect(AIImageFormatting.aspectRatioLabel(width: 1200, height: 900) == "4:3")
        #expect(AIImageFormatting.aspectRatioLabel(width: 1792, height: 1024) == "7:4")
        #expect(AIImageFormatting.aspectRatioLabel(width: 1366, height: 768) == "16:9")
        #expect(AIImageFormatting.aspectRatioLabel(width: 1200, height: 628) == "1.91:1")
        #expect(AIImageFormatting.aspectRatioLabel(width: 628, height: 1200) == "1:1.91")
        #expect(AIImageFormatting.aspectRatioLabel(width: 0, height: 100) == nil)
    }

    @Test("Clamped layout aspect ratio honors explicit override, dimensions, fallback, and bounds")
    func clampedAspectRatio() {
        let fromExplicit = AIImageFormatting.clampedAspectRatio(
            explicit: 1.5,
            dimensions: AIImageDimensions(width: 1000, height: 1000)
        )
        #expect(fromExplicit == 1.5)

        let fromDimensions = AIImageFormatting.clampedAspectRatio(
            dimensions: AIImageDimensions(width: 1024, height: 1024)
        )
        #expect(fromDimensions == 1.0)

        let ultraWide = AIImageFormatting.clampedAspectRatio(
            dimensions: AIImageDimensions(width: 4000, height: 400),
            minRatio: 0.5,
            maxRatio: 2.5
        )
        #expect(ultraWide == 2.5)

        let ultraTall = AIImageFormatting.clampedAspectRatio(
            dimensions: AIImageDimensions(width: 200, height: 2000),
            minRatio: 0.5,
            maxRatio: 2.5
        )
        #expect(ultraTall == 0.5)

        let nonFinite = AIImageFormatting.clampedAspectRatio(
            explicit: .nan,
            dimensions: nil,
            fallback: 1.25
        )
        #expect(nonFinite == 1.25)
    }
}

@Suite("AIImageFormatting metadata and state helpers")
struct AIImageMetadataTests {
    @Test("Byte counts format cleanly across B, KB, MB, and GB")
    func byteCountFormatting() {
        #expect(AIImageFormatting.formatByteCount(-10) == "0 B")
        #expect(AIImageFormatting.formatByteCount(0) == "0 B")
        #expect(AIImageFormatting.formatByteCount(512) == "512 B")
        #expect(AIImageFormatting.formatByteCount(1_500) == "1.5 KB")
        #expect(AIImageFormatting.formatByteCount(2_460_000) == "2.5 MB")
        #expect(AIImageFormatting.formatByteCount(1_200_000_000) == "1.2 GB")
    }

    @Test("Media types normalize into short uppercase badges")
    func shortFormatLabels() {
        #expect(AIImageFormatting.shortFormatLabel(for: "image/png") == "PNG")
        #expect(AIImageFormatting.shortFormatLabel(for: "image/jpeg") == "JPEG")
        #expect(AIImageFormatting.shortFormatLabel(for: "image/jpg") == "JPEG")
        #expect(AIImageFormatting.shortFormatLabel(for: "image/webp; quality=90") == "WEBP")
        #expect(AIImageFormatting.shortFormatLabel(for: "image/svg+xml") == "SVG")
        #expect(AIImageFormatting.shortFormatLabel(for: "heic") == "HEIC")
        #expect(AIImageFormatting.shortFormatLabel(for: "image/") == nil)
        #expect(AIImageFormatting.shortFormatLabel(for: "; charset=utf-8") == nil)
        #expect(AIImageFormatting.shortFormatLabel(for: "   ") == nil)
        #expect(AIImageFormatting.shortFormatLabel(for: nil) == nil)
    }

    @Test("Metadata composes overlay badge, summary, and ordered badge items")
    func metadataComposition() {
        let metadata = AIImageMetadata(
            altText: "Sunset ridge",
            caption: "Golden hour over the ridge",
            mediaType: "image/png",
            dimensions: AIImageDimensions(width: 1920, height: 1080),
            byteCount: 2_400_000,
            modelName: "gpt-image-1",
            fileName: "ridge.png"
        )
        #expect(metadata.shortFormatLabel == "PNG")
        #expect(metadata.formattedByteCount == "2.4 MB")
        #expect(metadata.overlayBadge == "PNG · 16:9")
        #expect(metadata.metadataSummary == "1920 × 1080 · 2.4 MB · gpt-image-1")
        #expect(
            AIImageFormatting.badgeItems(for: metadata)
                == ["PNG", "16:9", "1920 × 1080", "2.4 MB", "gpt-image-1"]
        )
    }

    @Test("Negative byte counts clamp to zero on metadata initialization")
    func metadataClampsNegativeBytes() {
        let metadata = AIImageMetadata(byteCount: -128)
        #expect(metadata.byteCount == 0)
        #expect(metadata.formattedByteCount == "0 B")
    }

    @Test("Preview states expose flags, clamped progress, icons, and accessibility labels")
    func previewStates() {
        let loading = AIImagePreviewState.loading(progress: 0.456, message: "Upscaling…")
        #expect(loading.isLoading == true)
        #expect(loading.isReady == false)
        #expect(loading.isFailed == false)
        #expect(loading.normalizedProgress == 0.456)
        #expect(loading.progressPercentage == 46)
        #expect(loading.statusLabel == "Upscaling…")
        #expect(loading.iconName == .loaderCircle)
        #expect(loading.accessibilityLabel == "Upscaling…, 46 percent")

        let overflow = AIImagePreviewState.loading(progress: 1.8)
        #expect(overflow.normalizedProgress == 1.0)
        #expect(overflow.progressPercentage == 100)

        let nanProgress = AIImagePreviewState.loading(progress: .nan)
        #expect(nanProgress.normalizedProgress == nil)
        #expect(nanProgress.progressPercentage == nil)
        #expect(nanProgress.accessibilityLabel == "Loading image")

        let ready = AIImagePreviewState.ready
        #expect(ready.isReady == true)
        #expect(ready.iconName == .image)
        #expect(ready.accessibilityLabel == "Image ready")

        let failed = AIImagePreviewState.failed(message: "Content policy blocked")
        #expect(failed.isFailed == true)
        #expect(failed.iconName == .circleAlert)
        #expect(failed.statusLabel == "Content policy blocked")
        #expect(failed.accessibilityLabel == "Image failed: Content policy blocked")
    }

    @Test("Accessibility descriptions combine title, state, and metadata without leaking empty fields")
    func accessibilityDescriptions() {
        let metadata = AIImageMetadata(
            altText: "Architecture diagram",
            mediaType: "image/webp",
            dimensions: AIImageDimensions(width: 1024, height: 1024),
            byteCount: 840_000,
            modelName: "imagen-3"
        )
        let readyDescription = AIImageFormatting.accessibilityDescription(
            state: .ready,
            metadata: metadata
        )
        #expect(readyDescription.contains("Architecture diagram"))
        #expect(readyDescription.contains("WEBP"))
        #expect(readyDescription.contains("1024 by 1024 pixels"))
        #expect(readyDescription.contains("840.0 KB"))
        #expect(readyDescription.contains("imagen-3"))

        let loadingDescription = AIImageFormatting.accessibilityDescription(
            state: .loading(progress: 0.5),
            metadata: metadata
        )
        #expect(loadingDescription == "Architecture diagram. Loading image, 50 percent")

        let emptyFailed = AIImageFormatting.accessibilityDescription(
            state: .failed(message: nil),
            metadata: AIImageMetadata()
        )
        #expect(emptyFailed == "Failed to load image")
    }

    @Test("Invalid or empty image bytes return nil from decoders")
    func invalidImageBytes() {
        #expect(AIImageFormatting.decodeImage(from: Data()) == nil)
        #expect(AIImageFormatting.decodeImage(from: Data("not-an-image".utf8)) == nil)
        #expect(AIImageFormatting.decodeDimensions(from: Data()) == nil)
        #expect(AIImageFormatting.decodeDimensions(from: Data([0x00, 0x01, 0x02])) == nil)
    }
}

// MARK: - AISnippet Tests

@Suite("AISnippetFormatting sanitization, truncation, and redaction")
struct AISnippetFormattingTests {
    @Test("Sanitization trims outer whitespace and collapses line breaks into single spaces")
    func sanitization() {
        #expect(AISnippetFormatting.sanitizedText("  swift test\n") == "swift test")
        #expect(
            AISnippetFormatting.sanitizedText("curl -s \\\r\n  https://example.com\n")
                == "curl -s \\ https://example.com"
        )
        #expect(AISnippetFormatting.sanitizedText("   \n\t  ") == "")
        #expect(AISnippetFormatting.sanitizedText("echo \"a   b\"") == "echo \"a   b\"")
    }

    @Test("Truncation supports tail, middle, head, none, and grapheme clusters")
    func truncationModes() {
        #expect(
            AISnippetFormatting.truncated("swift package resolve", maxLength: 10, style: .tail)
                == "swift pac…"
        )
        #expect(
            AISnippetFormatting.truncated("sk_live_1234567890abcdef", maxLength: 12, style: .middle)
                == "sk_liv…bcdef"
        )
        #expect(
            AISnippetFormatting.truncated("/Users/dev/project/App.swift", maxLength: 12, style: .head)
                == "…t/App.swift"
        )
        #expect(
            AISnippetFormatting.truncated("short", maxLength: 20, style: .tail) == "short"
        )
        #expect(
            AISnippetFormatting.truncated("swift package resolve", maxLength: 10, style: .none)
                == "swift package resolve"
        )
        #expect(
            AISnippetFormatting.truncated("hello", maxLength: 0, style: .tail) == ""
        )
        #expect(
            AISnippetFormatting.truncated("hello", maxLength: 1, style: .tail) == "h"
        )
        #expect(
            AISnippetFormatting.truncated("🎉🚀✨🔥🌟", maxLength: 4, style: .middle) == "🎉🚀…🌟"
        )
    }

    @Test("Token redaction preserves edge characters and masks short secrets completely")
    func tokenRedaction() {
        #expect(
            AISnippetFormatting.redactedToken("sk-live-9876543210abcdef") == "sk-l••••cdef"
        )
        #expect(
            AISnippetFormatting.redactedToken("short", visiblePrefix: 4, visibleSuffix: 4) == "•••••"
        )
        #expect(
            AISnippetFormatting.redactedToken("ab", visiblePrefix: 4, visibleSuffix: 4) == "••••"
        )
        #expect(AISnippetFormatting.redactedToken("   ") == "")
    }

    @Test("Copy payload omits prompt prefix by default and can optionally include it")
    func copyPayload() {
        #expect(
            AISnippetFormatting.copyPayload(text: "swift build\n", prefix: "$ ") == "swift build"
        )
        #expect(
            AISnippetFormatting.copyPayload(
                text: "swift build\n",
                prefix: "$ ",
                includePrefixWhenCopying: true
            ) == "$ swift build"
        )
        #expect(
            AISnippetFormatting.copyPayload(text: "   \n", prefix: "$ ", includePrefixWhenCopying: true)
                == ""
        )
    }

    @Test("Display text combines prefix, redaction, and truncation consistently")
    func displayText() {
        #expect(
            AISnippetFormatting.displayText(
                text: "swift test --filter ImageSnippet",
                prefix: "$ ",
                maxLength: 14,
                truncation: .tail
            ) == "$ swift test --…"
        )
        #expect(
            AISnippetFormatting.displayText(
                text: "sk-live-9876543210abcdef",
                prefix: nil,
                isRedacted: true
            ) == "sk-l••••cdef"
        )
        #expect(
            AISnippetFormatting.displayText(text: "   ", prefix: "$ ") == ""
        )
    }

    @Test("Accessibility labels describe commands, generic snippets, and hide redacted secrets")
    func accessibilityLabels() {
        #expect(
            AISnippetFormatting.accessibilityLabel(text: "swift test", prefix: "$ ")
                == "Command: swift test"
        )
        #expect(
            AISnippetFormatting.accessibilityLabel(text: "abc-123", prefix: nil)
                == "Snippet: abc-123"
        )
        #expect(
            AISnippetFormatting.accessibilityLabel(
                text: "sk-secret-value-1234",
                prefix: nil,
                isRedacted: true
            ) == "Redacted snippet"
        )
        #expect(
            AISnippetFormatting.accessibilityLabel(
                text: "sk-secret-value-1234",
                prefix: nil,
                label: "API key",
                isRedacted: true
            ) == "API key"
        )
        #expect(
            AISnippetFormatting.accessibilityLabel(text: "  ", prefix: "$ ") == "Empty snippet"
        )
    }

    @Test("Truncation styles map to SwiftUI text truncation modes")
    func swiftUITruncationModes() {
        #expect(AISnippetTruncationStyle.allCases.count == 4)
        #expect(AISnippetTruncationStyle.tail.textTruncationMode == .tail)
        #expect(AISnippetTruncationStyle.middle.textTruncationMode == .middle)
        #expect(AISnippetTruncationStyle.head.textTruncationMode == .head)
        #expect(AISnippetTruncationStyle.none.textTruncationMode == .tail)
    }
}
