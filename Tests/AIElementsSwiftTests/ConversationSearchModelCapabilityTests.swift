import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Conversation search")
struct AIConversationSearchTests {
    private let messages = [
        AISearchableMessage(id: "1", author: .user, text: "When is the Launch?"),
        AISearchableMessage(id: "2", author: .assistant, text: "launch Friday; launch review Thursday"),
        AISearchableMessage(id: "3", author: .tool, text: "café résumé"),
    ]

    @Test("Empty or whitespace query matches nothing")
    func emptyQuery() {
        #expect(AIConversationSearch.matches(in: messages, query: "").isEmpty)
        #expect(AIConversationSearch.matches(in: messages, query: "   ").isEmpty)
    }

    @Test("Matching is case-insensitive and counts occurrences")
    func caseInsensitive() {
        let found = AIConversationSearch.matches(in: messages, query: "launch")
        #expect(found.map(\.messageID) == ["1", "2"])
        #expect(found.map(\.occurrences) == [1, 2])
    }

    @Test("Matching ignores diacritics")
    func diacritics() {
        #expect(AIConversationSearch.matches(in: messages, query: "cafe").map(\.messageID) == ["3"])
    }

    @Test("Filters restrict by author")
    func filters() {
        #expect(AIConversationSearch.matches(in: messages, query: "launch", filter: .user).map(\.messageID) == ["1"])
        #expect(AIConversationSearch.matches(in: messages, query: "launch", filter: .assistant).map(\.messageID) == ["2"])
        #expect(AIConversationSearch.matches(in: messages, query: "launch", filter: .tools).isEmpty)
    }

    @Test("Navigation wraps in both directions")
    func navigation() {
        #expect(AIConversationSearch.next(after: nil, count: 3) == 0)
        #expect(AIConversationSearch.next(after: 2, count: 3) == 0)
        #expect(AIConversationSearch.previous(before: nil, count: 3) == 2)
        #expect(AIConversationSearch.previous(before: 0, count: 3) == 2)
        #expect(AIConversationSearch.next(after: 0, count: 0) == nil)
        #expect(AIConversationSearch.previous(before: 0, count: 0) == nil)
    }

    @Test("Counter label states")
    func counter() {
        #expect(AIConversationSearch.counterLabel(query: "", current: nil, count: 0) == "")
        #expect(AIConversationSearch.counterLabel(query: "x", current: nil, count: 0) == "No results")
        #expect(AIConversationSearch.counterLabel(query: "x", current: nil, count: 4) == "4 results")
        #expect(AIConversationSearch.counterLabel(query: "x", current: 1, count: 7) == "2 of 7")
        #expect(AIConversationSearch.counterLabel(query: "x", current: 9, count: 3) == "3 of 3")
    }

    @Test("Every filter has a unique label")
    func filterLabels() {
        let labels = AIConversationSearchFilter.allCases.map(\.label)
        #expect(Set(labels).count == labels.count)
    }
}

@Suite("Model capability sheet")
struct AIModelCapabilityTests {
    @Test("Token labels abbreviate K and M")
    func tokenLabels() {
        #expect(AIModelCapabilityProfile.tokenLabel(512) == "512")
        #expect(AIModelCapabilityProfile.tokenLabel(200_000) == "200K")
        #expect(AIModelCapabilityProfile.tokenLabel(1_000_000) == "1M")
        #expect(AIModelCapabilityProfile.tokenLabel(1_500_000) == "1.5M")
    }

    @Test("Price labels handle whole, fractional and missing prices")
    func priceLabels() {
        let priced = AIModelCapabilityProfile(id: "a", name: "A", provider: "P", contextWindow: 1,
                                       inputPricePerMillion: 3, outputPricePerMillion: 0.5)
        #expect(priced.priceLabel == "$3 in · $0.50 out")
        let unpriced = AIModelCapabilityProfile(id: "b", name: "B", provider: "P", contextWindow: 1)
        #expect(unpriced.priceLabel == "Pricing n/a")
    }

    @Test("Modalities sort in canonical order")
    func modalityOrder() {
        let model = AIModelCapabilityProfile(id: "a", name: "A", provider: "P", contextWindow: 1,
                                      inputModalities: [.pdf, .text, .audio])
        #expect(model.sortedModalities == [.text, .audio, .pdf])
        #expect(AIModelModality.allCases.allSatisfy { !$0.label.isEmpty && !$0.systemImage.isEmpty })
    }

    @Test("Comparison picks largest context and cheapest priced model")
    func comparison() {
        let models = [
            AIModelCapabilityProfile(id: "a", name: "A", provider: "P", contextWindow: 100_000,
                              inputPricePerMillion: 1, outputPricePerMillion: 2),
            AIModelCapabilityProfile(id: "b", name: "B", provider: "P", contextWindow: 900_000,
                              inputPricePerMillion: 4, outputPricePerMillion: 8),
            AIModelCapabilityProfile(id: "c", name: "C", provider: "P", contextWindow: 10),
        ]
        let result = AIModelComparison(models: models)
        #expect(result.largestContextID == "b")
        #expect(result.cheapestInputID == "a")
        #expect(AIModelComparison(models: []).largestContextID == nil)
    }
}
