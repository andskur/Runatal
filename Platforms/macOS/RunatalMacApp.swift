import SwiftUI
import WurdaDesign

@main
struct RunatalMacApp: App {
    @State private var store = RunatalStore()

    init() {
        WurdaFonts.registerAll()
    }

    var body: some Scene {
        WindowGroup {
            RunatalRootView()
                .environment(store)
                .frame(minWidth: 820, minHeight: 560)
        }
        .commands {
            CommandMenu("Navigate") {
                Button("Runes") { store.selectedTab = .runes }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Poems") { store.selectedTab = .poems }
                    .keyboardShortcut("2", modifiers: .command)
                Button("Write") { store.selectedTab = .write }
                    .keyboardShortcut("3", modifiers: .command)
                Button("Finds") { store.selectedTab = .finds }
                    .keyboardShortcut("4", modifiers: .command)
                Button("More") { store.selectedTab = .more }
                    .keyboardShortcut("5", modifiers: .command)
                Divider()
                Button("Elder Futhark") {
                    store.selectedTab = .runes
                    store.selectedScriptTab = .elder
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                Button("Younger Futhark") {
                    store.selectedTab = .runes
                    store.selectedScriptTab = .younger
                }
                .keyboardShortcut("y", modifiers: [.command, .shift])
                Button("Anglo-Saxon runes") {
                    store.selectedTab = .runes
                    store.selectedScriptTab = .angloSaxon
                }
                .keyboardShortcut("a", modifiers: [.command, .shift])
            }
        }
    }
}
