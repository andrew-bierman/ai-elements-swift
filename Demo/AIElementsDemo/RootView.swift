import SwiftUI
import AIElementsSwift

struct RootView: View {
    @AppStorage("demo.preset") private var presetRaw = AIThemePreset.standard.rawValue
    @AppStorage("demo.density") private var densityRaw = AIDensity.comfortable.rawValue
    @AppStorage("demo.appearance") private var appearanceRaw = DemoAppearance.system.rawValue
    @State private var selection: DemoSection = RootView.initialSection()

    /// Debug builds can open straight to a tab for screenshots: `SIMCTL_CHILD_DEMO_TAB=gallery`.
    private static func initialSection() -> DemoSection {
        #if DEBUG
        if let raw = ProcessInfo.processInfo.environment["DEMO_TAB"],
           let section = DemoSection(rawValue: raw) {
            return section
        }
        #endif
        return .chat
    }

    private var preset: AIThemePreset { AIThemePreset(rawValue: presetRaw) ?? .standard }
    private var density: AIDensity { AIDensity(rawValue: densityRaw) ?? .comfortable }
    private var appearance: DemoAppearance { DemoAppearance(rawValue: appearanceRaw) ?? .system }

    var body: some View {
        shell
            .aiElementsPreset(preset, density: density)
            .preferredColorScheme(appearance.colorScheme)
    }

    @ViewBuilder private var shell: some View {
        #if os(macOS)
        NavigationSplitView {
            List(DemoSection.allCases, selection: sidebarSelection) { section in
                Label(section.title, systemImage: section.systemImage)
                    .tag(section)
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210)
        } detail: {
            detail(for: selection)
        }
        .frame(minWidth: 860, minHeight: 620)
        #else
        TabView(selection: $selection) {
            ForEach(DemoSection.allCases) { section in
                NavigationStack {
                    detail(for: section)
                }
                .tabItem {
                    Label(section.title, systemImage: section.systemImage)
                }
                .tag(section)
            }
        }
        #endif
    }

    #if os(macOS)
    private var sidebarSelection: Binding<DemoSection?> {
        Binding(
            get: { selection },
            set: { newValue in
                if let newValue { selection = newValue }
            }
        )
    }
    #endif

    @ViewBuilder private func detail(for section: DemoSection) -> some View {
        switch section {
        case .chat:
            ChatTab()
        case .gallery:
            GalleryTab()
        case .workbench:
            WorkbenchTab()
        case .appearance:
            AppearanceTab(presetRaw: $presetRaw, densityRaw: $densityRaw, appearanceRaw: $appearanceRaw)
        }
    }
}
