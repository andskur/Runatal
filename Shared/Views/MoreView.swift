import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct MoreView: View {
    @Environment(RunatalStore.self) private var store

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                SectionCard {
                    NavigationLink(value: AppRoute.moreKeyboard) {
                        moreRow("Rune keyboard", subtitle: "How to turn it on and use it in other apps")
                    }
                    .buttonStyle(.plain)
                    Divider()
                    NavigationLink(value: AppRoute.moreKennings) {
                        moreRow("Kennings", subtitle: "What a kenning is, with examples")
                    }
                    .buttonStyle(.plain)
                    Divider()
                    NavigationLink(value: AppRoute.moreSources) {
                        moreRow("Sources and licences", subtitle: "Poems, Rundata (ODbL), RuneS, photos, and fonts")
                    }
                    .buttonStyle(.plain)
                    Divider()
                    if let reportURL = URL(string: "https://github.com/wurdanet/Runatal/issues/new") {
                        Link(destination: reportURL) {
                            moreRow("Report a mistake", subtitle: "Opens an issue form in your browser")
                        }
                        .buttonStyle(.plain)
                    }
                }

                SectionCard(title: "Wurda") {
                    Text("Dictionary of Proto-Germanic and Old Norse")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                    if let url = URL(string: "https://app.wurda.net") {
                        Link("Open app.wurda.net", destination: url)
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.accent)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    let version = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "2.1.1"
                    Text("Runatal \(version)")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                    Text("Everything works offline. No account and no tracking.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle("More")
    }

    private func moreRow(_ title: String, subtitle: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(WurdaTypography.bodySemibold)
                    .foregroundStyle(WurdaColor.textPrimary)
                Text(subtitle)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.footnote)
                .foregroundStyle(WurdaColor.textMuted)
        }
        .padding(.vertical, WurdaSpace.s1)
        .contentShape(Rectangle())
    }
}

public struct MoreKeyboardGuideView: View {
    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                SectionCard(title: "Setup") {
                    Text("Open Settings, General, Keyboard, Keyboards, Add New Keyboard, then select Runatal.")
                        .font(WurdaTypography.body)
                    Text("Full access is not needed. The keyboard never uses the network and stores no typed text.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
                SectionCard(title: "Tips") {
                    Text("Tap Elder, Younger, Medieval, or Anglo-Saxon at the top to switch rows. In Younger, switch between Long-branch and Short-twig. Tap abc to show or hide Latin letters. Hold keys with a small dot and slide to choose another form.")
                        .font(WurdaTypography.body)
                    Text("Bindrunes show as one sign in Runatal. Most other apps show the runes one by one.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle("Rune keyboard")
    }
}

public struct MoreKenningsGuideView: View {
    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                SectionCard {
                    Text("A kenning is a poetic two-part phrase that names a thing indirectly. In the Icelandic rune poem, wealth (fé) is called flæðar viti (beacon of the flood-tide) and grafseiðs gata (path of the grave-fish).")
                        .font(WurdaTypography.body)
                    Text("Each rune page shows kennings first, followed by plain descriptions from the rune poems and inscriptions under Descriptions. Younger and medieval runes show Nordic phrases; Anglo-Saxon runes show Old English phrases; Elder runes gather phrases from their later forms.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                    Text("When present, phrases from the later Icelandic manuscripts JS 43 4to (1660 to 1680) and ÍBR 23 8vo (18th to 19th century) appear separately below under Later manuscripts.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle("Kennings")
    }
}

public struct MoreSourcesView: View {
    @Environment(RunatalStore.self) private var store

    public init() {}

    public var body: some View {
        let stavelessCredit = StavelessFont.creditMetadata()
        let photoSummary = store.photoStore.summary
        return ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                SectionCard(title: "Licence") {
                    Text(store.packLicence)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                    Text("Scandinavian inscription records come from Samnordisk runtextdatabas (Rundata 3.1), Uppsala University, under ODbL 1.0 and DbCL 1.0.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                    Text("Continental early runic and Old English records come from RuneS-Datenbank (Göttingen Academy of Sciences and Humanities, CC BY-SA 4.0).")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                    Text("Later Icelandic manuscript kenning witnesses (when included): JS 43 4to (1660 to 1680) and ÍBR 23 8vo (18th to 19th century), preserved at the National and University Library of Iceland (handrit.is). No manuscript page images are bundled.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                    Text("Map outline: Natural Earth (public domain). Find places: Rundata (ODbL 1.0 / DbCL 1.0); towns and sites: Wikidata (CC0). Filter data: derived from Rundata (ODbL 1.0 / DbCL 1.0) and RuneS (CC BY-SA 4.0).")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                    Text("Names starting with an asterisk (*), such as *fehu, are rebuilt by scholars from later rune names and related languages.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
                #if !os(watchOS)
                if let photoSummary, photoSummary.photoCount > 0 {
                    SectionCard(title: "Inscription photos") {
                        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                            Text("\(InscriptionsFormatting.formatCount(photoSummary.photoCount)) bundled photos of \(InscriptionsFormatting.formatCount(photoSummary.inscriptionsWithPhotosCount)) inscriptions, plus \(InscriptionsFormatting.formatCount(photoSummary.remoteOnlyCount)) Wikimedia-only links.")
                                .font(WurdaTypography.body)
                                .foregroundStyle(WurdaColor.textPrimary)
                            if !photoSummary.licences.isEmpty {
                                Text("Licences: \(photoSummary.licences.joined(separator: ", ")).")
                                    .font(WurdaTypography.small)
                                    .foregroundStyle(WurdaColor.textSecondary)
                            }
                            Text("All bundled photos and drawings are resized to at most 800 px (with 160 px list thumbnails) and stored offline as AVIF inside this app on iPhone, iPad, and Mac. No photos are loaded from a network. Each page shows the creator, institution, licence, changes, and source.")
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textMuted)
                            if let url = URL(string: "https://pub.raa.se/") {
                                Link("Swedish National Heritage Board (Riksantikvarieämbetet)", destination: url)
                                    .font(WurdaTypography.label)
                                    .foregroundStyle(WurdaColor.accent)
                                    .multilineTextAlignment(.leading)
                            }
                            if let url = URL(string: "https://samlinger.natmus.dk/") {
                                Link("National Museum of Denmark (Nationalmuseet)", destination: url)
                                    .font(WurdaTypography.label)
                                    .foregroundStyle(WurdaColor.accent)
                                    .multilineTextAlignment(.leading)
                            }
                            if let url = URL(string: "https://samlingar.shm.se/") {
                                Link("Swedish History Museum (Historiska museet)", destination: url)
                                    .font(WurdaTypography.label)
                                    .foregroundStyle(WurdaColor.accent)
                                    .multilineTextAlignment(.leading)
                            }
                            if let url = URL(string: "https://www.khm.uio.no/") {
                                Link("Museum of Cultural History, University of Oslo (Kulturhistorisk museum, UiO)", destination: url)
                                    .font(WurdaTypography.label)
                                    .foregroundStyle(WurdaColor.accent)
                                    .multilineTextAlignment(.leading)
                            }
                            if let url = URL(string: "https://commons.wikimedia.org/") {
                                Link("Wikimedia Commons", destination: url)
                                    .font(WurdaTypography.label)
                                    .foregroundStyle(WurdaColor.accent)
                                    .multilineTextAlignment(.leading)
                            }
                            if let url = URL(string: "https://github.com/wurdanet/wurda-inscriptions/releases/tag/photos-2026.12.28-2") {
                                Link("Photo collection (photos-2026.12.28-2)", destination: url)
                                    .font(WurdaTypography.label)
                                    .foregroundStyle(WurdaColor.accent)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                    }
                }
                #endif
                SectionCard(title: "Fonts") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("BabelStone Runic Staveless")
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.textPrimary)
                        Text(stavelessCredit.version)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                        Text(stavelessCredit.copyright)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                        Text("SIL Open Font License 1.1. Staveless runes share Unicode code points with short-twig runes (m at U+16D8, R at U+16E6).")
                            .font(WurdaTypography.label)
                            .foregroundStyle(WurdaColor.textMuted)
                        HStack(spacing: WurdaSpace.s3) {
                            if let site = URL(string: "https://www.babelstone.co.uk/Fonts/Runic.html") {
                                Link("Font page", destination: site)
                                    .font(WurdaTypography.label)
                                    .foregroundStyle(WurdaColor.accent)
                            }
                            if let ofl = stavelessCredit.licenseURL {
                                Link("OFL 1.1", destination: ofl)
                                    .font(WurdaTypography.label)
                                    .foregroundStyle(WurdaColor.accent)
                            }
                        }
                        DisclosureGroup("SIL Open Font License 1.1") {
                            Text(stavelessCredit.license)
                                .font(.caption2)
                                .foregroundStyle(WurdaColor.textMuted)
                                .padding(.top, 4)
                        }
                        .font(WurdaTypography.label)
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Wurda Runes")
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.textPrimary)
                        Text("MIT License — Copyright (c) Wurda contributors")
                            .font(WurdaTypography.label)
                            .foregroundStyle(WurdaColor.textMuted)
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Noto Sans Runic")
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.textPrimary)
                        Text("SIL Open Font License 1.1 (fallback for unmapped signs)")
                            .font(WurdaTypography.label)
                            .foregroundStyle(WurdaColor.textMuted)
                    }
                }
                SectionCard(title: "Sources") {
                    ForEach(Array(store.allSources.enumerated()), id: \.element.id) { idx, work in
                        if idx > 0 {
                            Divider()
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(work.author) (\(work.year))")
                                .font(WurdaTypography.bodySemibold)
                                .foregroundStyle(WurdaColor.textPrimary)
                            Text(work.title)
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textSecondary)
                            Text(work.licence)
                                .font(WurdaTypography.label)
                                .foregroundStyle(WurdaColor.textMuted)
                        }
                    }
                }
                if !store.runeNameSources.isEmpty {
                    SectionCard(title: "Rune name sources") {
                        ForEach(Array(store.runeNameSources.enumerated()), id: \.offset) { idx, label in
                            if idx > 0 {
                                Divider()
                            }
                            Text(label)
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textSecondary)
                        }
                    }
                }
                SectionCard(title: "App code and libraries") {
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        Text("Photo scripts, store, and viewer are adapted from wurda-dictionary-ui 2.0.0 and 2.1.1 (MIT License).")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                        Text("Copyright (c) 2026 Wurda contributors.")
                            .font(WurdaTypography.label)
                            .foregroundStyle(WurdaColor.textMuted)
                        DisclosureGroup("MIT License (wurda-dictionary-ui)") {
                            Text("""
Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
""")
                            .font(.caption2)
                            .foregroundStyle(WurdaColor.textMuted)
                            .padding(.top, 4)
                        }
                        .font(WurdaTypography.label)
                    }
                }
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle("Sources and licences")
    }
}
