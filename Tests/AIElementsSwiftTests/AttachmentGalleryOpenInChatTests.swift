import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Attachment gallery formatting and kind inference")
struct AIAttachmentGalleryTests {
    @Test("Attachment kinds expose distinct SF Symbols and labels")
    func kindMetadata() {
        let icons = AIAttachmentKind.allCases.map(\.iconName)
        #expect(icons.count == Set(icons).count)
        #expect(AIAttachmentKind.allCases.allSatisfy { !$0.label.isEmpty })
    }

    @Test("Infers attachment kinds from common file extensions")
    func extensionInference() {
        #expect(AIAttachmentFormatting.inferredKind(forFilename: "hero.png") == .image)
        #expect(AIAttachmentFormatting.inferredKind(forFilename: "voice.M4A") == .audio)
        #expect(AIAttachmentFormatting.inferredKind(forFilename: "clip.mp4") == .video)
        #expect(AIAttachmentFormatting.inferredKind(forFilename: "App.swift") == .code)
        #expect(AIAttachmentFormatting.inferredKind(forFilename: "bundle.zip") == .archive)
        #expect(AIAttachmentFormatting.inferredKind(forFilename: "notes.pdf") == .document)
    }

    @Test("Formats byte sizes and aggregate gallery summaries cleanly")
    func fileSizeAndSummary() {
        #expect(AIAttachmentFormatting.formatFileSize(nil) == nil)
        #expect(AIAttachmentFormatting.formatFileSize(-10) == nil)
        #expect(AIAttachmentFormatting.formatFileSize(512) == "512 B")
        #expect(AIAttachmentFormatting.formatFileSize(2_048) == "2 KB")
        #expect(AIAttachmentFormatting.formatFileSize(1_572_864) == "1.5 MB")
        #expect(AIAttachmentFormatting.formatFileSize(1_073_741_824) == "1 GB")

        let entries = [
            AIAttachmentEntry(id: "1", title: "a.png", byteSize: 1_024),
            AIAttachmentEntry(id: "2", title: "b.swift", byteSize: 1_024)
        ]
        let total = AIAttachmentFormatting.totalBytes(entries)
        #expect(total == 2_048)
        #expect(AIAttachmentFormatting.summaryLabel(count: 2, totalBytes: total) == "2 attachments · 2 KB")
        #expect(AIAttachmentFormatting.summaryLabel(count: 0, totalBytes: nil) == "No attachments")
    }

    @Test("Clamps upload progress and exposes readable status labels")
    func uploadProgressClamping() {
        #expect(AIAttachmentUploadState.ready.clampedProgress == nil)
        #expect(AIAttachmentUploadState.uploading(-0.5).clampedProgress == 0)
        #expect(AIAttachmentUploadState.uploading(1.4).clampedProgress == 1)
        #expect(AIAttachmentUploadState.uploading(0.5).label == "Uploading 50%")
        #expect(AIAttachmentUploadState.failed("Too large").label == "Too large")
        #expect(AIAttachmentUploadState.failed(nil).label == "Upload failed")
    }
}

@Suite("Open in chat safe deep-link builder")
struct AIOpenInChatLinkBuilderTests {
    @Test("Allows http/https and approved custom schemes while rejecting unsafe schemes")
    func schemeValidation() {
        #expect(AIOpenInChatLinkBuilder.isAllowedScheme("https"))
        #expect(AIOpenInChatLinkBuilder.isAllowedScheme("HTTP"))
        #expect(!AIOpenInChatLinkBuilder.isAllowedScheme("javascript"))
        #expect(!AIOpenInChatLinkBuilder.isAllowedScheme("data"))
        #expect(!AIOpenInChatLinkBuilder.isAllowedScheme("file"))
        #expect(!AIOpenInChatLinkBuilder.isAllowedScheme("hare"))
        #expect(AIOpenInChatLinkBuilder.isAllowedScheme("hare", allowedCustomSchemes: ["hare"]))
        #expect(!AIOpenInChatLinkBuilder.isAllowedScheme("javascript", allowedCustomSchemes: ["javascript"]))
    }

    @Test("Combines prompt and context and enforces length limits")
    func promptCombination() {
        #expect(AIOpenInChatLinkBuilder.combinedPrompt(prompt: "  Explain  ", context: "  code  ") == "Explain\n\ncode")
        #expect(AIOpenInChatLinkBuilder.combinedPrompt(prompt: "Explain", context: "   ") == "Explain")
        #expect(AIOpenInChatLinkBuilder.combinedPrompt(prompt: "abcdefghij", context: nil, maxLength: 4) == "abcd")
    }

    @Test("Builds percent-encoded handoff URLs while preserving existing query items")
    func buildsSafeURLs() throws {
        let target = AIChatHandoffTarget(
            name: "Chat",
            baseURL: try #require(URL(string: "https://example.com/chat?mode=fast")),
            queryParameter: "q"
        )
        let built = try #require(AIOpenInChatLinkBuilder.buildURL(target: target, prompt: "Hello world"))
        let components = try #require(URLComponents(url: built, resolvingAgainstBaseURL: false))
        #expect(components.queryItems?.contains(URLQueryItem(name: "mode", value: "fast")) == true)
        #expect(components.queryItems?.contains(URLQueryItem(name: "q", value: "Hello world")) == true)

        let unsafe = AIChatHandoffTarget(
            name: "Bad",
            baseURL: try #require(URL(string: "javascript:alert(1)"))
        )
        #expect(AIOpenInChatLinkBuilder.buildURL(target: unsafe, prompt: "test") == nil)
    }
}
