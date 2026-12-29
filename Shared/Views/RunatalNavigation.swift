import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

/// Shared destination resolver used by every tab's `NavigationStack` so any link
/// (rune, poem, inscription, rune inscriptions, More guides) opens on top of the
/// current page within the same tab.
public struct RunatalRouteDestinationView: View {
    @Environment(RunatalStore.self) private var store
    public let route: AppRoute
    public let sideBySidePoems: Bool
    public let showInlineInscriptionTitle: Bool

    public init(
        route: AppRoute,
        sideBySidePoems: Bool = false,
        showInlineInscriptionTitle: Bool = false
    ) {
        self.route = route
        self.sideBySidePoems = sideBySidePoems
        self.showInlineInscriptionTitle = showInlineInscriptionTitle
    }

    public var body: some View {
        content
        #if os(macOS)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                if store.canGoBack(isSplitLayout: true) {
                    ToolbarItem(placement: .navigation) {
                        Button {
                            store.goBack(isSplitLayout: true)
                        } label: {
                            Label("Back", systemImage: "chevron.backward")
                        }
                        .accessibilityLabel("Back")
                    }
                }
            }
        #endif
    }

    @ViewBuilder
    private var content: some View {
        switch route {
        case .rune(let letterId):
            if let block = store.runeBlock(for: letterId) {
                RuneDetailView(block: block)
            } else {
                ContentUnavailableView("Rune not found", systemImage: "character")
            }
        case .poem(let id, let stanzaId):
            if let poem = store.loadedPoems[id] {
                PoemDetailView(
                    poem: poem,
                    sideBySide: sideBySidePoems,
                    initialStanzaId: stanzaId
                )
            } else {
                ContentUnavailableView("Poem not found", systemImage: "text.alignleft")
            }
        case .inscription(let id):
            InscriptionDetailView(
                inscriptionId: id,
                showInlineTitle: showInlineInscriptionTitle
            )
        case .runeInscriptions(let letterId):
            InscriptionsView(
                useSplitLayout: false,
                initialRuneFilterId: letterId
            )
        case .moreKeyboard:
            MoreKeyboardGuideView()
        case .moreKennings:
            MoreKenningsGuideView()
        case .moreSources:
            MoreSourcesView()
        }
    }
}

extension View {
    /// Registers `AppRoute` destinations on a tab's `NavigationStack`.
    func runatalRouteDestinations(
        sideBySidePoems: Bool,
        showInlineInscriptionTitle: Bool
    ) -> some View {
        self.navigationDestination(for: AppRoute.self) { route in
            RunatalRouteDestinationView(
                route: route,
                sideBySidePoems: sideBySidePoems,
                showInlineInscriptionTitle: showInlineInscriptionTitle
            )
        }
    }
}
