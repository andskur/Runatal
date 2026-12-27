import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct RunatalStatusPill: View {
    public let text: String
    public let isAttested: Bool

    public init(_ text: String, isAttested: Bool = false) {
        self.text = text
        self.isAttested = isAttested
    }

    public var body: some View {
        Text(text)
            .font(WurdaTypography.label)
            .foregroundStyle(isAttested ? WurdaColor.labelAttestedFg : WurdaColor.labelReconstructedFg)
            .padding(.horizontal, WurdaSpace.s2 + 2)
            .padding(.vertical, WurdaSpace.s1)
            .background(
                Capsule().fill(isAttested ? WurdaColor.labelAttestedBg : WurdaColor.labelReconstructedBg)
            )
            .accessibilityLabel("Status: \(text)")
    }
}

public struct RunatalRootView: View {
    @Environment(RunatalStore.self) private var store
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    public init() {}

    public var body: some View {
        Group {
            switch store.loadState {
            case .loading:
                VStack(spacing: WurdaSpace.s4) {
                    ProgressView()
                    Text("Loading runes")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(WurdaColor.bgPage)

            case .failed(let message):
                VStack(spacing: WurdaSpace.s3) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.largeTitle)
                        .foregroundStyle(WurdaColor.accent)
                    Text("Unable to open Runatal data")
                        .font(WurdaTypography.heading)
                        .foregroundStyle(WurdaColor.textPrimary)
                    Text(message)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(WurdaSpace.s6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(WurdaColor.bgPage)

            case .ready:
                adaptiveShell
            }
        }
        .tint(WurdaColor.accent)
        .task {
            await store.loadIfNeeded()
        }
    }

    @ViewBuilder
    private var adaptiveShell: some View {
        #if os(macOS)
        sidebarShell
        #else
        if horizontalSizeClass == .regular {
            sidebarShell
        } else {
            tabShell
        }
        #endif
    }

    private var tabShell: some View {
        @Bindable var bindable = store
        return TabView(selection: $bindable.selectedTab) {
            NavigationStack {
                RunesView(useSplitLayout: false)
                    #if DEBUG
                    .navigationDestination(item: $bindable.debugPushRuneId) { id in
                        if let block = store.runeBlock(for: id) {
                            RuneDetailView(block: block)
                        }
                    }
                    #endif
            }
            .tabItem { Label { Text(AppTab.runes.title) } icon: { Image("RuneTabIcon") } }
            .tag(AppTab.runes)

            NavigationStack {
                PoemsView(useSplitLayout: false)
                    #if DEBUG
                    .navigationDestination(item: $bindable.debugPushPoemId) { id in
                        if let poem = store.loadedPoems[id] {
                            PoemDetailView(poem: poem, sideBySide: false)
                        }
                    }
                    #endif
            }
            .tabItem { Label(AppTab.poems.title, systemImage: AppTab.poems.systemImage) }
            .tag(AppTab.poems)

            NavigationStack {
                WriteView()
            }
            .tabItem { Label(AppTab.write.title, systemImage: AppTab.write.systemImage) }
            .tag(AppTab.write)

            NavigationStack {
                FindsView()
                    #if DEBUG
                    .navigationDestination(item: $bindable.debugPushFindId) { id in
                        if let find = store.finds.first(where: { $0.id == id }) {
                            FindDetailView(find: find)
                        }
                    }
                    #endif
            }
            .tabItem { Label(AppTab.finds.title, systemImage: AppTab.finds.systemImage) }
            .tag(AppTab.finds)

            NavigationStack {
                MoreView()
            }
            .tabItem { Label(AppTab.more.title, systemImage: AppTab.more.systemImage) }
            .tag(AppTab.more)
        }
    }

    private var sidebarShell: some View {
        @Bindable var bindable = store
        return NavigationSplitView {
            List(selection: Binding<AppTab?>(
                get: { bindable.selectedTab },
                set: { if let t = $0 { bindable.selectedTab = t } }
            )) {
                ForEach(AppTab.allCases) { tab in
                    if tab == .runes {
                        Label { Text(tab.title) } icon: { Image("RuneTabIcon") }
                            .tag(tab)
                    } else {
                        Label(tab.title, systemImage: tab.systemImage)
                            .tag(tab)
                    }
                }
            }
            .navigationTitle("Runatal")
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .background(WurdaColor.bgPage)
        } detail: {
            switch store.selectedTab {
            case .runes:
                RunesView(useSplitLayout: true)
            case .poems:
                PoemsView(useSplitLayout: true)
            case .write:
                NavigationStack { WriteView() }
            case .finds:
                NavigationStack { FindsView() }
            case .more:
                NavigationStack { MoreView() }
            }
        }
        .background(WurdaColor.bgPage)
    }
}
