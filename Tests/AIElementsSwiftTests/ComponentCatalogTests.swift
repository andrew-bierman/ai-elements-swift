import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Component catalog registry, filtering, and grouping")
struct AIComponentCatalogTests {
    @Test("All categories expose unique labels and icons and are populated in the registry")
    func categoryCoverage() {
        let labels = AIComponentCategory.allCases.map(\.label)
        #expect(labels.count == Set(labels).count)

        let ids = AIComponentCatalogRegistry.allComponents.map(\.id)
        #expect(ids.count == Set(ids).count)
        #expect(AIComponentCatalogRegistry.allComponents.count >= 30)

        let populatedCategories = Set(AIComponentCatalogRegistry.allComponents.map(\.category))
        #expect(populatedCategories == Set(AIComponentCategory.allCases))
    }

    @Test("Filters by multi-term query, category, and Liquid Glass flag")
    func catalogFiltering() {
        let streaming = AIComponentCatalogRegistry.filter(query: "streaming cursor")
        #expect(streaming.map(\.name).contains("AIStreamingText"))

        let models = AIComponentCatalogRegistry.filter(category: .models)
        #expect(models.allSatisfy { $0.category == .models })
        #expect(models.map(\.name).contains("AIModelPicker"))

        let glassOnly = AIComponentCatalogRegistry.filter(liquidGlassOnly: true)
        #expect(glassOnly.allSatisfy { $0.usesLiquidGlass })
        #expect(!glassOnly.isEmpty)
    }

    @Test("Groups components deterministically in canonical category order")
    func sectionGrouping() {
        let sections = AIComponentCatalogRegistry.groupedSections(AIComponentCatalogRegistry.allComponents)
        #expect(sections.map(\.category) == AIComponentCategory.allCases)
        #expect(sections.allSatisfy { !$0.components.isEmpty })
    }
}
