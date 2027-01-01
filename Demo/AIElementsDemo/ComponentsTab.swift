import SwiftUI

/// Every component in the library, grouped and searchable.
struct ComponentSections: View {
    let query: String

    var body: some View {
        ForEach(DemoCategory.allCases) { category in
            let components = DemoComponent.all.filter { $0.category == category && $0.matches(query) }
            if !components.isEmpty {
                Section(category.title) {
                    ForEach(components) { component in
                        VStack(alignment: .leading) {
                            Text(component.name)
                            #if os(iOS)
                            Text(component.summary).font(.subheadline).foregroundStyle(.secondary)
                            #endif
                        }
                        .tag(DemoDestination.component(component))
                    }
                }
            }
        }
    }
}

#if os(iOS)
struct ComponentsTab: View {
    @State private var selection: DemoDestination? = DemoLaunch.component.map(DemoDestination.component)
    @State private var query = ""

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ComponentSections(query: query)
            }
            .overlay {
                if !DemoComponent.all.contains(where: { $0.matches(query) }) {
                    ContentUnavailableView.search(text: query)
                }
            }
            .searchable(text: $query)
            .navigationTitle("Components")
            .toolbar { DemoOptionsMenu() }
        } detail: {
            NavigationStack {
                if case .component(let component) = selection {
                    ComponentPage(component: component).id(component.id)
                } else {
                    ContentUnavailableView("Choose a Component", systemImage: "square.grid.2x2")
                }
            }
        }
    }
}
#endif

/// One component with sample content, as a host app would show it.
struct ComponentPage: View {
    let component: DemoComponent

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                component.sample
                Text(component.summary).font(.footnote).foregroundStyle(.secondary)
                if !component.related.isEmpty {
                    Text("Also shown: \(component.related.formatted())").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding()
            .demoReadableWidth()
        }
        .navigationTitle(component.name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        #endif
        .toolbar { DemoOptionsMenu() }
    }
}
