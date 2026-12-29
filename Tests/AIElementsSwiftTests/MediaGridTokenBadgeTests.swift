import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Media attachment grid")
struct AIMediaAttachmentGridTests {
    @Test("Column count adapts to width and is clamped")
    func columns() {
        #expect(AIMediaAttachmentLayout.columnCount(width: 0) == 1)
        #expect(AIMediaAttachmentLayout.columnCount(width: 100) == 1)
        #expect(AIMediaAttachmentLayout.columnCount(width: 260) == 2)
        #expect(AIMediaAttachmentLayout.columnCount(width: 392) == 3)
        #expect(AIMediaAttachmentLayout.columnCount(width: 5000) == 4)
        #expect(AIMediaAttachmentLayout.columnCount(width: .infinity) == 1)
    }

    @Test("Lightbox navigation stays within bounds")
    func neighbors() {
        #expect(AIMediaAttachmentLayout.neighbor(of: 0, step: -1, count: 3) == nil)
        #expect(AIMediaAttachmentLayout.neighbor(of: 0, step: 1, count: 3) == 1)
        #expect(AIMediaAttachmentLayout.neighbor(of: 2, step: 1, count: 3) == nil)
        #expect(AIMediaAttachmentLayout.neighbor(of: 5, step: 1, count: 3) == nil)
        #expect(AIMediaAttachmentLayout.neighbor(of: 0, step: 1, count: 0) == nil)
    }

    @Test("Position label is one-based")
    func position() {
        #expect(AIMediaAttachmentLayout.positionLabel(index: 1, count: 5) == "2 of 5")
        #expect(AIMediaAttachmentLayout.positionLabel(index: 0, count: 0) == "")
    }

    @Test("Accessibility description names kind, name, and size")
    func accessibility() {
        let file = AIMediaAttachment(id: "f", name: "a.pdf", kind: .file, byteCount: nil)
        #expect(file.accessibilityDescription == "File, a.pdf")
        let image = AIMediaAttachment(id: "i", name: "p.png", kind: .image)
        #expect(image.accessibilityDescription == "Image, p.png")
        #expect(image.formattedSize == nil)
        #expect(AIMediaAttachment(id: "n", name: "n", byteCount: -1).formattedSize == nil)
        #expect(AIMediaAttachment(id: "s", name: "s", byteCount: 2_000_000).formattedSize != nil)
    }
}

@Suite("Token speed badge")
struct AITokenSpeedBadgeTests {
    private let start = Date(timeIntervalSince1970: 1_000)

    @Test("Speed is measured from the first token")
    func speed() {
        let metrics = AITokenSpeedMetrics(tokenCount: 100, startedAt: start,
                                          firstTokenAt: start.addingTimeInterval(1),
                                          endedAt: start.addingTimeInterval(3))
        #expect(metrics.latency == 1)
        #expect(metrics.tokensPerSecond(now: start.addingTimeInterval(99)) == 50)
        #expect(!metrics.isStreaming)
    }

    @Test("Live speed uses now while streaming")
    func live() {
        let metrics = AITokenSpeedMetrics(tokenCount: 40, startedAt: start, firstTokenAt: start.addingTimeInterval(0.5))
        #expect(metrics.isStreaming)
        #expect(metrics.tokensPerSecond(now: start.addingTimeInterval(2.5)) == 20)
    }

    @Test("Speed is unavailable before it is measurable")
    func unavailable() {
        #expect(AITokenSpeedMetrics(tokenCount: 5, startedAt: start).tokensPerSecond(now: start.addingTimeInterval(5)) == nil)
        let zero = AITokenSpeedMetrics(tokenCount: 5, startedAt: start, firstTokenAt: start)
        #expect(zero.tokensPerSecond(now: start) == nil)
        #expect(AITokenSpeedMetrics(tokenCount: 0, startedAt: start, firstTokenAt: start).tokensPerSecond(now: start.addingTimeInterval(1)) == nil)
    }

    @Test("Formatting")
    func formatting() {
        #expect(AITokenSpeedMetrics.formatSpeed(42.34) == "42.3 tok/s")
        #expect(AITokenSpeedMetrics.formatSpeed(250.4) == "250 tok/s")
        #expect(AITokenSpeedMetrics.formatSpeed(nil) == "– tok/s")
        #expect(AITokenSpeedMetrics.formatLatency(0.32) == "320 ms")
        #expect(AITokenSpeedMetrics.formatLatency(1.25) == "1.2 s" || AITokenSpeedMetrics.formatLatency(1.25) == "1.3 s")
        #expect(AITokenSpeedMetrics.formatLatency(nil) == nil)
        #expect(AITokenSpeedMetrics.formatCost(0.0042) == "$0.0042")
        #expect(AITokenSpeedMetrics.formatCost(1.5) == "$1.50")
        #expect(AITokenSpeedMetrics.formatCost(0) == "$0.00")
        #expect(AITokenSpeedMetrics.formatCost(-1) == nil)
        #expect(AITokenSpeedMetrics.formatCost(nil) == nil)
    }

    @Test("Pricing computes cost per million tokens")
    func pricing() {
        let pricing = AITokenPricing(inputPerMillion: 3, outputPerMillion: 15)
        #expect(pricing.cost(inputTokens: 1_000_000, outputTokens: 1_000_000) == 18)
        #expect(pricing.cost(inputTokens: -5, outputTokens: 0) == 0)
        #expect(AITokenPricing(inputPerMillion: -1, outputPerMillion: 0).cost(inputTokens: 1, outputTokens: 1) == nil)
    }
}
