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
                #if DEBUG
                .preferredColorScheme(debugColorScheme)
                #endif
        }
    }

    #if DEBUG
    private var debugColorScheme: ColorScheme? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "--appearance"), i + 1 < args.count else {
            return nil
        }
        switch args[i + 1] {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
    }
    #endif
}
