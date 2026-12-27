import SwiftUI
import Wurda
import WurdaDesign

@main
struct RunatalWatchApp: App {
    @State private var store = RunatalStore()

    init() {
        WurdaFonts.registerAll()
    }

    var body: some Scene {
        WindowGroup {
            WatchRunesRootView()
                .environment(store)
        }
    }
}

struct WatchRunesRootView: View {
    @Environment(RunatalStore.self) private var store
    #if DEBUG
    @State private var debugRuneId: String?
    @State private var debugTab: RuneScriptTab?
    #endif

    var body: some View {
        NavigationStack {
            Group {
                switch store.loadState {
                case .loading:
                    ProgressView("Runes")
                case .failed(let message):
                    Text(message)
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                case .ready:
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(RuneScriptTab.allCases) { tab in
                                NavigationLink(value: tab) {
                                    HStack {
                                        Text(tab.title)
                                            .font(WurdaTypography.bodySemibold)
                                        Spacer()
                                        Text("\(store.letters(for: tab.defaultScriptId).count)")
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                    }
                    .navigationTitle("Runes")
                    .navigationDestination(for: RuneScriptTab.self) { tab in
                        WatchRuneGridView(tab: tab)
                    }
                    #if DEBUG
                    .navigationDestination(item: $debugTab) { tab in
                        WatchRuneGridView(tab: tab)
                    }
                    .navigationDestination(item: $debugRuneId) { id in
                        if let block = store.runeBlock(for: id) {
                            WatchRuneDetailView(block: block)
                        }
                    }
                    #endif
                }
            }
        }
        .tint(WurdaColor.accent)
        .task {
            await store.loadIfNeeded()
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if let idx = args.firstIndex(of: "--watch-script"), idx + 1 < args.count {
                switch args[idx + 1] {
                case "elder": debugTab = .elder
                case "younger": debugTab = .younger
                case "anglo": debugTab = .angloSaxon
                default: break
                }
            } else if let idx = args.firstIndex(of: "--rune"), idx + 1 < args.count {
                debugRuneId = args[idx + 1]
            }
            #endif
        }
    }
}

struct WatchRuneGridView: View {
    @Environment(RunatalStore.self) private var store
    let tab: RuneScriptTab

    var body: some View {
        let letters = store.letters(for: tab.defaultScriptId)
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                ForEach(letters, id: \.id) { letter in
                    NavigationLink(value: letter.id) {
                        VStack(spacing: 1) {
                            Text(letter.char ?? "")
                                .wurdaRunicFont(baseSize: 22, relativeTo: .title3)
                            Text(RunatalStore.primaryName(for: letter))
                                .font(.caption2)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                        }
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(RunatalStore.spokenName(for: letter))
                }
            }
            .padding(.horizontal, 2)
        }
        .navigationTitle(tab.title)
        .navigationDestination(for: String.self) { id in
            if let block = store.runeBlock(for: id) {
                WatchRuneDetailView(block: block)
            }
        }
    }
}

struct WatchRuneDetailView: View {
    let block: RuneBlock

    var body: some View {
        let name = RunatalStore.primaryName(for: block)
        let gloss = block.meaning?.meanings["en"]?.gloss
        let stanza = block.stanzas.first

        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Text(block.char ?? "")
                        .wurdaRunicFont(baseSize: 34, relativeTo: .largeTitle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name)
                            .font(WurdaTypography.heading)
                        if let gloss, !gloss.isEmpty {
                            Text(gloss)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else if block.meaning?.status == "disputed" {
                            Text("disputed")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if let stanza {
                    Text(stanza.stanza.editionText)
                        .font(WurdaTypography.lemmaForm)
                    if let tr = stanza.stanza.translations["en"]?.text, !tr.isEmpty {
                        Text(tr)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
        }
        .navigationTitle(name)
    }
}
