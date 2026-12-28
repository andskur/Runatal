import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct MoreView: View {
    @Environment(RunatalStore.self) private var store

    public init() {}

    @State private var openSources = false

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                SectionCard {
                    NavigationLink(destination: keyboardGuideView) {
                        moreRow("Rune keyboard", subtitle: "How to turn it on and use it in other apps")
                    }
                    .buttonStyle(.plain)
                    Divider()
                    NavigationLink(destination: labelsGuideView) {
                        moreRow("Labels", subtitle: "Attested, reconstructed, and what the asterisk means")
                    }
                    .buttonStyle(.plain)
                    Divider()
                    NavigationLink(destination: kenningsGuideView) {
                        moreRow("Kennings", subtitle: "What a kenning is, with examples")
                    }
                    .buttonStyle(.plain)
                    Divider()
                    NavigationLink(destination: sourcesView) {
                        moreRow("Sources and licences", subtitle: "Poems, Rundata (ODbL), RuneS, photos, and fonts")
                    }
                    .buttonStyle(.plain)
                    Divider()
                    if let reportURL = URL(string: "https://github.com/andskur/Runatal/issues/new") {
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
                    Text("Runatal 2.0.0")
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
        .navigationDestination(isPresented: $openSources) {
            sourcesView
        }
        #if DEBUG
        .task {
            if store.debugMoreSection == "sources" {
                store.debugMoreSection = nil
                openSources = true
            }
        }
        #endif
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

    private var keyboardGuideView: some View {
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
                }
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle("Rune keyboard")
    }

    private var labelsGuideView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                SectionCard {
                    labelItem("attested", "Recorded directly in historical rune poems, manuscripts, or inscriptions.", attested: true)
                    Divider()
                    labelItem("reconstructed", "Rebuilt by scholars using comparative linguistics. Marked with an asterisk (*), such as *fehu.", attested: false)
                    Divider()
                    labelItem("disputed", "Scholars propose more than one explanation. Runatal lists each proposal and who made it.", attested: false)
                    Divider()
                    labelItem("uncertain", "The name or reading is uncertain in the surviving record.", attested: false)
                }
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle("Labels")
    }

    private func labelItem(_ title: String, _ text: String, attested: Bool) -> some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
            RunatalStatusPill(title, isAttested: attested)
            Text(text)
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.textSecondary)
        }
    }

    private var kenningsGuideView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                SectionCard {
                    Text("A kenning is a poetic two-part phrase that names a thing indirectly. In the Icelandic rune poem, wealth (fé) is called flæðar viti (beacon of the flood-tide) and grafseiðs gata (path of the grave-fish).")
                        .font(WurdaTypography.body)
                    Text("Plain descriptions from poems or inscriptions are kept separate from kennings.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle("Kennings")
    }

    private var sourcesView: some View {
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
                }
                #if !os(watchOS)
                if let photoSummary, photoSummary.photoCount > 0 {
                    SectionCard(title: "Inscription photos") {
                        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                            Text("\(InscriptionsFormatting.formatCount(photoSummary.photoCount)) photos of \(InscriptionsFormatting.formatCount(photoSummary.inscriptionsWithPhotosCount)) inscriptions.")
                                .font(WurdaTypography.body)
                                .foregroundStyle(WurdaColor.textPrimary)
                            if !photoSummary.licences.isEmpty {
                                Text("Licences: \(photoSummary.licences.joined(separator: ", ")).")
                                    .font(WurdaTypography.small)
                                    .foregroundStyle(WurdaColor.textSecondary)
                            }
                            Text("All bundled photos and drawings are resized to at most 800 px and stored offline as AVIF inside this app on iPhone, iPad, and Mac. No photos are loaded from a network. Each page shows the creator, institution, licence, changes, and source.")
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
                            if let url = URL(string: "https://commons.wikimedia.org/") {
                                Link("Wikimedia Commons", destination: url)
                                    .font(WurdaTypography.label)
                                    .foregroundStyle(WurdaColor.accent)
                                    .multilineTextAlignment(.leading)
                            }
                            if let url = URL(string: "https://github.com/andskur/wurda-inscriptions/releases/tag/photos-2026.12.25-5") {
                                Link("Photo collection (photos-2026.12.25-5)", destination: url)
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
                        Text("Noto Sans Runic")
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.textPrimary)
                        Text("SIL Open Font License 1.1")
                            .font(WurdaTypography.label)
                            .foregroundStyle(WurdaColor.textMuted)
                    }
                }
                SectionCard(title: "Sources") {
                    ForEach(Array(store.poemSources.enumerated()), id: \.element.id) { idx, work in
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
                SectionCard(title: "App code and libraries") {
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        Text("Photo scripts, store, views, and rune completeness checks are adapted from wurda-dictionary-ui 1.1.0 (MIT License).")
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
