import SwiftUI
import AIElementsSwift

struct GalleryTab: View {
    private let components = AIComponentCatalogRegistry.allComponents
    private let categories = AIComponentCategory.allCases

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Component gallery")
                    .font(.title2.weight(.semibold))
                Text("Search, filter, and expand all \(components.count) components in the library. Every row opens a live SwiftUI preview.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    statPill("\(components.count)", label: "components")
                    statPill("\(components.filter(\.usesLiquidGlass).count)", label: "Liquid Glass")
                    statPill("\(categories.count)", label: "categories")
                }
                .padding(.top, 2)
            }
            AIComponentCatalog(components: components)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .demoReadableWidth(820)
        .navigationTitle("Gallery")
    }

    private func statPill(_ value: String, label: String) -> some View {
        HStack(spacing: 4) {
            Text(value)
                .font(.caption.weight(.semibold).monospacedDigit())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.secondary.opacity(0.12), in: Capsule())
    }
}
