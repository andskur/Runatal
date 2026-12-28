import SwiftUI
import WurdaDesign

@main
struct RunatalApp: App {
    @State private var store = RunatalStore()

    init() {
        WurdaFonts.registerAll()
        StavelessFont.registerIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            RunatalRootView()
                .environment(store)
        }
    }
}
