import SwiftUI

@main
struct FaststartToolApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 580, minHeight: 520)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 620, height: 600)
        .windowResizability(.contentMinSize)
    }
}
