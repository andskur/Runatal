import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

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
                    Button("Try again") {
                        Task { await store.retryLoad() }
                    }
                    .buttonStyle(WurdaPrimaryButtonStyle())
                    .padding(.top, WurdaSpace.s2)
                }
                .padding(WurdaSpace.s6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(WurdaColor.bgPage)

            case .ready:
                adaptiveShell
            }
        }
        .tint(WurdaColor.accent)
        .onChange(of: horizontalSizeClass, initial: true) { _, newClass in
            #if os(macOS)
            let isWide = true
            #else
            let isWide = (newClass == .regular)
            #endif
            store.handleLayoutChange(isWide: isWide)
        }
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

    private func pathBinding(for tab: AppTab) -> Binding<[AppRoute]> {
        Binding(
            get: { store.path(for: tab) },
            set: { store.setPath($0, for: tab) }
        )
    }

    private var tabSelectionBinding: Binding<AppTab> {
        Binding(
            get: { store.selectedTab },
            set: { newTab in
                if newTab == store.selectedTab {
                    store.popToRoot(for: newTab)
                } else {
                    store.selectedTab = newTab
                }
            }
        )
    }

    private var tabShell: some View {
        TabView(selection: tabSelectionBinding) {
            NavigationStack(path: pathBinding(for: .runes)) {
                RunesView(useSplitLayout: false)
                    .runatalRouteDestinations(sideBySidePoems: false, showInlineInscriptionTitle: false)
            }
            .tabItem { Label { Text(AppTab.runes.title) } icon: { Image("RuneTabIcon") } }
            .tag(AppTab.runes)

            NavigationStack(path: pathBinding(for: .poems)) {
                PoemsView(useSplitLayout: false)
                    .runatalRouteDestinations(sideBySidePoems: false, showInlineInscriptionTitle: false)
            }
            .tabItem { Label(AppTab.poems.title, systemImage: AppTab.poems.systemImage) }
            .tag(AppTab.poems)

            NavigationStack(path: pathBinding(for: .write)) {
                WriteView()
                    .runatalRouteDestinations(sideBySidePoems: false, showInlineInscriptionTitle: false)
            }
            .tabItem { Label(AppTab.write.title, systemImage: AppTab.write.systemImage) }
            .tag(AppTab.write)

            NavigationStack(path: pathBinding(for: .inscriptions)) {
                InscriptionsView(useSplitLayout: false)
                    .runatalRouteDestinations(sideBySidePoems: false, showInlineInscriptionTitle: false)
            }
            .tabItem { Label(AppTab.inscriptions.title, systemImage: AppTab.inscriptions.systemImage) }
            .tag(AppTab.inscriptions)

            NavigationStack(path: pathBinding(for: .more)) {
                MoreView()
                    .runatalRouteDestinations(sideBySidePoems: false, showInlineInscriptionTitle: false)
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
            .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 260)
        } detail: {
            switch store.selectedTab {
            case .runes:
                RunesView(useSplitLayout: true)
            case .poems:
                PoemsView(useSplitLayout: true)
            case .write:
                NavigationStack(path: pathBinding(for: .write)) {
                    WriteView()
                        .runatalRouteDestinations(sideBySidePoems: true, showInlineInscriptionTitle: true)
                }
            case .inscriptions:
                InscriptionsView(useSplitLayout: true)
            case .more:
                NavigationStack(path: pathBinding(for: .more)) {
                    MoreView()
                        .runatalRouteDestinations(sideBySidePoems: true, showInlineInscriptionTitle: true)
                }
            }
        }
        .background(WurdaColor.bgPage)
    }
}
