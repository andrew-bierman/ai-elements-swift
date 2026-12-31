import SwiftUI

@main
struct AIElementsDemoApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        #if os(macOS)
        .defaultSize(width: 1120, height: 780)
        #endif
    }
}
