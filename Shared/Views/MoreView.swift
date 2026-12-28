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
                        moreRow("Sources and licences", subtitle: "Editions of the poems, and Rundata (ODbL)")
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
        return ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                SectionCard(title: "Licence") {
                    Text(store.packLicence)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                    Text("Scandinavian inscription records come from Samnordisk runtextdatabas (Rundata 3.1), Uppsala University, under ODbL 1.0 and DbCL 1.0.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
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
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle("Sources and licences")
    }
}
