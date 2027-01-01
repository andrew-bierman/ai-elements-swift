import SwiftUI

struct RootView: View {
    @AppStorage("demo.appearance") private var appearance = DemoAppearance.system
    #if os(macOS)
    @State private var selection: DemoDestination? = DemoLaunch.destination
    @State private var query = ""
    #else
    @State private var tab = DemoLaunch.destination.isChat ? "chat" : "components"
    #endif

    var body: some View {
        content
            .environment(\.demoAppearance, $appearance)
            .preferredColorScheme(DemoLaunch.appearance?.colorScheme ?? appearance.colorScheme)
    }

    #if os(macOS)
    private var content: some View {
        NavigationSplitView {
            List(selection: $selection) {
                if query.isEmpty {
                    Label("Chat", systemImage: "bubble.left.and.text.bubble.right").tag(DemoDestination.chat)
                }
                ComponentSections(query: query)
            }
            .searchable(text: $query, placement: .sidebar, prompt: "Components")
        } detail: {
            NavigationStack {
                switch selection {
                case .component(let component): ComponentPage(component: component).id(component.id)
                case .chat, nil: ChatTab()
                }
            }
        }
        .frame(minWidth: 720, minHeight: 480)
    }
    #else
    private var content: some View {
        TabView(selection: $tab) {
            NavigationStack { ChatTab() }
                .tabItem { Label("Chat", systemImage: "bubble.left.and.text.bubble.right") }
                .tag("chat")
            ComponentsTab()
                .tabItem { Label("Components", systemImage: "square.grid.2x2") }
                .tag("components")
        }
    }
    #endif
}

enum DemoDestination: Hashable {
    case chat
    case component(DemoComponent)

    var isChat: Bool { self == .chat }
}

/// Opens the app straight on one page for screenshots, for example `SIMCTL_CHILD_DEMO_COMPONENT=AISources`
/// and `SIMCTL_CHILD_DEMO_APPEARANCE=dark`.
enum DemoLaunch {
    static let component = ProcessInfo.processInfo.environment["DEMO_COMPONENT"]
        .flatMap { name in DemoComponent.all.first { $0.name == name } }
    static let appearance = ProcessInfo.processInfo.environment["DEMO_APPEARANCE"].flatMap(DemoAppearance.init(launchValue:))
    static let destination = component.map(DemoDestination.component) ?? .chat
}

enum DemoAppearance: String, CaseIterable, Identifiable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    init?(launchValue: String) { self.init(rawValue: launchValue.capitalized) }

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

private struct DemoAppearanceKey: EnvironmentKey {
    static let defaultValue = Binding.constant(DemoAppearance.system)
}

extension EnvironmentValues {
    var demoAppearance: Binding<DemoAppearance> {
        get { self[DemoAppearanceKey.self] }
        set { self[DemoAppearanceKey.self] = newValue }
    }
}

/// Light, dark or system, and a link to the source.
struct DemoOptionsMenu: View {
    @Environment(\.demoAppearance) private var appearance

    var body: some View {
        Menu("Options", systemImage: "ellipsis") {
            Picker("Appearance", selection: appearance) {
                ForEach(DemoAppearance.allCases) { Text($0.rawValue).tag($0) }
            }
            Link(destination: DemoData.repoURL) { Label("Source Code", systemImage: "link") }
        }
    }
}
