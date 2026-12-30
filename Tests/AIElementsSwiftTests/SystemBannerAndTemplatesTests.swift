import Foundation
import Testing
@testable import AIElementsSwift

@Suite("System banner rate-limit countdown formatter")
struct AISystemBannerTests {
    let base = Date(timeIntervalSinceReferenceDate: 10_000)

    @Test("Computes remaining seconds and live timer eligibility cleanly")
    func remainingAndLiveTimer() {
        #expect(AIRateLimitFormatter.remainingSeconds(until: base.addingTimeInterval(45), from: base) == 45)
        #expect(AIRateLimitFormatter.remainingSeconds(until: base.addingTimeInterval(-10), from: base) == 0)
        #expect(AIRateLimitFormatter.requiresLiveCountdown(until: base.addingTimeInterval(1), from: base))
        #expect(!AIRateLimitFormatter.requiresLiveCountdown(until: base, from: base))
        #expect(!AIRateLimitFormatter.requiresLiveCountdown(until: nil, from: base))
    }

    @Test("Formats seconds, minutes, hours, and expired countdown labels")
    func countdownCopy() {
        #expect(AIRateLimitFormatter.countdownLabel(until: base.addingTimeInterval(-5), from: base) == "Ready now")
        #expect(AIRateLimitFormatter.countdownLabel(until: base.addingTimeInterval(45), from: base) == "Resets in 45s")
        #expect(AIRateLimitFormatter.countdownLabel(until: base.addingTimeInterval(120), from: base) == "Resets in 2m")
        #expect(AIRateLimitFormatter.countdownLabel(until: base.addingTimeInterval(252), from: base) == "Resets in 4m 12s")
        #expect(AIRateLimitFormatter.countdownLabel(until: base.addingTimeInterval(7_200), from: base) == "Resets in 2h")
        #expect(AIRateLimitFormatter.countdownLabel(until: base.addingTimeInterval(8_100), from: base) == "Resets in 2h 15m")
    }
}

@Suite("Prompt template variable engine and filtering")
struct AIPromptTemplateEngineTests {
    @Test("Extracts unique placeholder variables in order while ignoring malformed braces")
    func extractVariables() {
        let body = "Compare {{ target }} against {{baseline}} and re-check {{target}} with {{unclosed"
        #expect(AIPromptTemplateEngine.extractVariables(from: body) == ["target", "baseline"])
        #expect(AIPromptTemplateEngine.extractVariables(from: "Plain text without slots").isEmpty)
        #expect(AIPromptTemplateEngine.extractVariables(from: "Empty {{   }} slot").isEmpty)
    }

    @Test("Renders values with default fallbacks and reports unfilled variables")
    func renderAndMissing() {
        let body = "Audit {{file}} for {{goal}} using {{standard}}."
        let defaults = ["standard": "Apple HIG"]
        let values = ["file": "AIMessage.swift"]

        let rendered = AIPromptTemplateEngine.render(body, values: values, defaults: defaults)
        #expect(rendered == "Audit AIMessage.swift for {{goal}} using Apple HIG.")

        let missing = AIPromptTemplateEngine.missingVariables(in: body, values: values, defaults: defaults)
        #expect(missing == ["goal"])

        let complete = AIPromptTemplateEngine.render(
            body,
            values: ["file": "AIMessage.swift", "goal": "accessibility", "standard": "WCAG AA"],
            defaults: defaults
        )
        #expect(complete == "Audit AIMessage.swift for accessibility using WCAG AA.")
        #expect(AIPromptTemplateEngine.missingVariables(
            in: body,
            values: ["file": "AIMessage.swift", "goal": "accessibility"],
            defaults: defaults
        ).isEmpty)
    }

    @Test("Filters templates by category, text, and tags")
    func filterTemplates() {
        let templates = [
            AIPromptTemplate(id: "1", title: "HIG Review", summary: "Accessibility pass", body: "Check {{file}}", category: .review, tags: ["voiceover"]),
            AIPromptTemplate(id: "2", title: "Perf Pass", summary: "Hot-path profiling", body: "Profile {{target}}", category: .coding, tags: ["latency"])
        ]

        #expect(AIPromptTemplateEngine.filter(templates, category: .coding).map { $0.id } == ["2"])
        #expect(AIPromptTemplateEngine.filter(templates, query: "voiceover").map { $0.id } == ["1"])
        #expect(AIPromptTemplateEngine.filter(templates, query: "profiling").map { $0.id } == ["2"])
        #expect(AIPromptTemplateEngine.filter(templates, category: .writing).isEmpty)
    }
}
