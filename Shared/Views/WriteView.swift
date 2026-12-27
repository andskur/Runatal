import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

#if os(macOS)
import AppKit
#else
import UIKit
#endif

public struct WriteView: View {
    @Environment(RunatalStore.self) private var store

    private enum DirectionMode: String, CaseIterable, Identifiable {
        case write = "Letters to runes"
        case read = "Runes to letters"
        var id: String { rawValue }
    }

    @State private var language: WriteLanguage = .oldNorse
    @State private var direction: DirectionMode = .write
    @State private var inputText: String = "konungr"
    @State private var writeOutput: WriteOutput?
    @State private var readOutput: ReadResult?
    @State private var errorMessage: String?
    @State private var copiedFeedback = false
    @State private var shareImage: Image?
    @State private var showShareSheet = false

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                Picker("Language", selection: $language) {
                    ForEach(WriteLanguage.allCases) { lang in
                        Text(lang.title).tag(lang)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: language) { _, newLang in
                    if direction == .write {
                        inputText = newLang.sampleWord
                    }
                    recompute()
                }

                Picker("Direction", selection: $direction) {
                    ForEach(DirectionMode.allCases) { d in
                        Text(d.rawValue).tag(d)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: direction) { _, newDir in
                    if newDir == .write {
                        inputText = language.sampleWord
                    } else {
                        inputText = writeOutput?.primary.text ?? ""
                    }
                    recompute()
                }

                VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                    Text(direction == .write ? language.inputLabel : "Runes")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)

                    TextField(direction == .write ? language.sampleWord : "ᚠᚢᚦᚨᚱᚲ", text: $inputText)
                        .font(direction == .write ? WurdaTypography.lemmaList : WurdaTypography.runeInline(baseSize: 22))
                        .padding(WurdaSpace.s3)
                        .background(
                            RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                .fill(WurdaColor.bgCard)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                .stroke(WurdaColor.border, lineWidth: 1)
                        )
                        #if !os(macOS)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        #endif
                        .onChange(of: inputText) { _, _ in
                            recompute()
                        }

                    Text("English is not turned into runes.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }

                #if os(macOS)
                if direction == .read {
                    macRunePalette
                }
                #endif

                if let errorMessage {
                    Text(errorMessage)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.accent)
                }

                if direction == .write, let output = writeOutput {
                    writeResultCards(output)
                } else if direction == .read, let read = readOutput {
                    readResultCard(read)
                }
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle("Write")
        .onAppear {
            #if DEBUG
            if let debugLang = store.debugWriteLanguage {
                language = debugLang
                inputText = store.debugWriteText ?? debugLang.sampleWord
                store.debugWriteLanguage = nil
                store.debugWriteText = nil
                recompute()
                return
            }
            #endif
            if writeOutput == nil && readOutput == nil {
                recompute()
            }
        }
    }

    @ViewBuilder
    private func writeResultCards(_ output: WriteOutput) -> some View {
        let primary = output.primary
        let status = primary.label.kind.rawValue

        // Dark rune result panel matching Write.png
        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
            Text(primary.text)
                .font(WurdaTypography.custom(WurdaFonts.notoSansRunic, size: 36, relativeTo: .largeTitle))
                .foregroundStyle(WurdaColor.runePanelFg)
                .textSelection(.enabled)

            if !primary.transliteration.isEmpty {
                Text(primary.transliteration)
                    .font(WurdaTypography.lemmaList)
                    .foregroundStyle(WurdaColor.runePanelFg.opacity(0.9))
            }

            HStack(spacing: WurdaSpace.s2) {
                RunatalStatusPill(status, isAttested: status == "attested")
                Text(language.primaryPairingLabel)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.runePanelMeta)
            }
        }
        .padding(WurdaSpace.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                .fill(WurdaColor.runePanelBg)
        )

        HStack(spacing: WurdaSpace.s3) {
            Button(copiedFeedback ? "Copied" : "Copy runes") {
                copyToPasteboard(primary.text)
                copiedFeedback = true
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    copiedFeedback = false
                }
            }
            .buttonStyle(WurdaPrimaryButtonStyle())

            if let rendered = renderRuneCardImage(runes: primary.text, translit: primary.transliteration, subtitle: language.primaryPairingLabel) {
                ShareLink(
                    item: rendered,
                    preview: SharePreview(primary.text, image: rendered)
                ) {
                    Text("Share image")
                }
                .buttonStyle(WurdaSecondaryButtonStyle())
            }
        }

        if !output.variants.isEmpty {
            SectionCard(title: "Variants") {
                ForEach(Array(output.variants.enumerated()), id: \.offset) { idx, item in
                    if idx > 0 {
                        Divider()
                    }
                    HStack {
                        Text(item.label)
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textSecondary)
                        Spacer()
                        Text(item.result.text)
                            .wurdaRunicFont(baseSize: 22, relativeTo: .title3)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .textSelection(.enabled)
                    }
                }
            }
        }

        let spellingNotes = extractSpellingNotes(from: primary)
        if !spellingNotes.isEmpty {
            SectionCard(title: "Spelling") {
                ForEach(Array(spellingNotes.enumerated()), id: \.offset) { idx, note in
                    if idx > 0 {
                        Divider()
                    }
                    Text(note)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
            }
        }
    }

    private func readResultCard(_ read: ReadResult) -> some View {
        SectionCard(title: "Spelling") {
            Text(read.transliteration)
                .font(WurdaTypography.headwordCompact)
                .foregroundStyle(WurdaColor.textPrimary)
                .textSelection(.enabled)
            ForEach(Array(read.warnings.enumerated()), id: \.offset) { _, w in
                Text(w.message)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            }
        }
    }

    #if os(macOS)
    private var macRunePalette: some View {
        let letters = store.letters(for: language == .protoGermanic ? "elder-futhark" : (language == .oldNorse ? "younger-futhark.long-branch" : "anglo-frisian-futhorc"))
        return SectionCard(title: "Rune palette") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 8), spacing: 6) {
                ForEach(letters, id: \.id) { letter in
                    Button {
                        inputText.append(letter.char ?? "")
                    } label: {
                        VStack(spacing: 2) {
                            Text(letter.char ?? "")
                                .wurdaRunicFont(baseSize: 20, relativeTo: .body)
                            Text(letter.translit)
                                .font(.caption2)
                                .foregroundStyle(WurdaColor.textMuted)
                        }
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(RoundedRectangle(cornerRadius: 6).fill(WurdaColor.bgSurface))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(RunatalStore.spokenName(for: letter))
                }
            }
        }
    }
    #endif

    private func extractSpellingNotes(from result: WriteResult) -> [String] {
        var notes: [String] = []
        var seen = Set<String>()
        for step in result.trace {
            let msg = step.note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !msg.isEmpty && seen.insert(msg).inserted {
                notes.append(msg)
            }
        }
        for w in result.warnings {
            let msg = w.message.trimmingCharacters(in: .whitespacesAndNewlines)
            if !msg.isEmpty && seen.insert(msg).inserted {
                notes.append(msg)
            }
        }
        return notes
    }

    private func recompute() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            writeOutput = nil
            readOutput = nil
            errorMessage = nil
            return
        }
        do {
            if direction == .write {
                writeOutput = try store.write(text: trimmed, language: language)
                readOutput = nil
            } else {
                readOutput = try store.read(runes: trimmed, language: language)
                writeOutput = nil
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func copyToPasteboard(_ text: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #else
        UIPasteboard.general.string = text
        #endif
    }

    @MainActor
    private func renderRuneCardImage(runes: String, translit: String, subtitle: String) -> Image? {
        let card = VStack(alignment: .leading, spacing: 12) {
            Text(runes)
                .font(WurdaTypography.custom(WurdaFonts.notoSansRunic, size: 42, relativeTo: .largeTitle))
                .foregroundStyle(.white)
            if !translit.isEmpty {
                Text(translit)
                    .font(WurdaTypography.lemmaList)
                    .foregroundStyle(.white.opacity(0.9))
            }
            Text("\(subtitle) · Runatal")
                .font(WurdaTypography.small)
                .foregroundStyle(.white.opacity(0.65))
        }
        .padding(32)
        .background(Color(red: 0.11, green: 0.10, blue: 0.09))

        let renderer = ImageRenderer(content: card)
        renderer.scale = 3.0
        #if os(macOS)
        if let nsImage = renderer.nsImage {
            return Image(nsImage: nsImage)
        }
        #else
        if let uiImage = renderer.uiImage {
            return Image(uiImage: uiImage)
        }
        #endif
        return nil
    }
}
