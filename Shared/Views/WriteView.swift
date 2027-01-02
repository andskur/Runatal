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
    @State private var oldNorseScript: OldNorseWriteScript = .longBranch
    @State private var direction: DirectionMode = .write
    @State private var inputText: String = "konungr"
    @State private var writeOutput: WriteOutput?
    @State private var readOutput: RunatalReadOutput?
    @State private var errorMessage: String?
    @State private var copiedFeedback = false
    @State private var copiedStavelessNotice = false
    @State private var copiedVariantId: String?
    @State private var useBindrunes = false
    @State private var preserveInputOnDirectionChange = false
    @FocusState private var isInputFocused: Bool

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

                if language == .oldNorse {
                    Picker("Runes", selection: $oldNorseScript) {
                        ForEach(OldNorseWriteScript.allCases) { script in
                            Text(script.title).tag(script)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: oldNorseScript) { _, _ in
                        copiedStavelessNotice = false
                        recompute()
                    }
                }

                Picker("Direction", selection: $direction) {
                    ForEach(DirectionMode.allCases) { d in
                        Text(d.rawValue).tag(d)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: direction) { _, newDir in
                    if preserveInputOnDirectionChange {
                        preserveInputOnDirectionChange = false
                        recompute()
                        return
                    }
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
                        .focused($isInputFocused)
                        .submitLabel(.done)
                        .onSubmit {
                            isInputFocused = false
                        }
                        #if !os(macOS)
                        .textContentType(direction == .read ? UITextContentType(rawValue: "net.wurda.runes") : nil)
                        .id(direction)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        #endif
                        .onChange(of: inputText) { _, newVal in
                            if newVal.contains("\n") && direction == .write {
                                inputText = newVal.replacingOccurrences(of: "\n", with: "")
                                isInputFocused = false
                                return
                            }
                            recompute()
                        }

                    if direction == .write {
                        Text("English is not turned into runes.")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textMuted)
                    }
                }

                #if os(macOS)
                if direction == .read {
                    macRunePalette
                }
                #endif

                if let errorMessage {
                    RuneAwareText.smallText(errorMessage)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.accent)
                }

                if direction == .write, let output = writeOutput {
                    writeResultCards(output)
                } else if direction == .read, let read = readOutput, !read.segments.isEmpty {
                    readResultCard(read)
                }
            }
            .padding(WurdaSpace.s4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                isInputFocused = false
            }
        }
        #if os(iOS)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    isInputFocused = false
                }
            }
        }
        #endif
        .background(WurdaColor.bgPage)
        .navigationTitle("Write")
        .onAppear {
            #if DEBUG
            if let debugLang = store.debugWriteLanguage {
                language = debugLang
                if let ws = store.debugWriteScript {
                    oldNorseScript = ws
                }
                if ProcessInfo.processInfo.arguments.contains("--write-read") && direction != .read {
                    preserveInputOnDirectionChange = true
                    direction = .read
                }
                if ProcessInfo.processInfo.arguments.contains("--write-focus") {
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(500))
                        isInputFocused = true
                    }
                }
                inputText = store.debugWriteText ?? debugLang.sampleWord
                store.debugWriteLanguage = nil
                store.debugWriteText = nil
                store.debugWriteScript = nil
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
        let isStaveless = StavelessFont.isStavelessScript(output.primaryScriptId)
        let displayedText = isStaveless ? StavelessFont.displayText(primary.text) : primary.text
        let pairingLabel = language.primaryPairingLabel(oldNorseScript: oldNorseScript)

        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
            Text(displayedText)
                .runatalRunicFont(scriptId: output.primaryScriptId, baseSize: 36, relativeTo: .largeTitle)
                .foregroundStyle(WurdaColor.runePanelFg)
                .textSelection(.enabled)

            if !primary.transliteration.isEmpty {
                Text(primary.transliteration)
                    .font(WurdaTypography.lemmaList)
                    .foregroundStyle(WurdaColor.runePanelFg.opacity(0.9))
            }

            Text(pairingLabel)
                .font(WurdaTypography.small)
                .foregroundStyle(WurdaColor.runePanelMeta)
        }
        .padding(WurdaSpace.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                .fill(WurdaColor.runePanelBg)
        )

        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
            HStack(spacing: WurdaSpace.s3) {
                Button(copiedFeedback ? "Copied" : "Copy runes") {
                    copyToPasteboard(displayedText)
                    copiedFeedback = true
                    if isStaveless {
                        copiedStavelessNotice = true
                    }
                    Task {
                        try? await Task.sleep(for: .seconds(1.8))
                        copiedFeedback = false
                    }
                }
                .buttonStyle(WurdaPrimaryButtonStyle())

                if let rendered = renderRuneCardImage(
                    runes: displayedText,
                    translit: primary.transliteration,
                    subtitle: pairingLabel,
                    scriptId: output.primaryScriptId
                ) {
                    ShareLink(
                        item: rendered,
                        preview: SharePreview(displayedText, image: rendered)
                    ) {
                        Text("Share image")
                    }
                    .buttonStyle(WurdaSecondaryButtonStyle())
                }
            }

            if copiedStavelessNotice {
                Text(StavelessFont.copyNotice)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            }

            if canUseBindrunes && useBindrunes {
                Text(BindruneHelper.copyNotice)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            }
        }

        if canUseBindrunes {
            BindrunesToggleCard(isOn: $useBindrunes)
                .onChange(of: useBindrunes) { _, _ in
                    recompute()
                }
        }

        if !output.variants.isEmpty {
            SectionCard(title: "Variants") {
                ForEach(Array(output.variants.enumerated()), id: \.offset) { idx, item in
                    if idx > 0 {
                        Divider()
                    }
                    let varIsStaveless = StavelessFont.isStavelessScript(item.scriptId)
                    let varText = varIsStaveless ? StavelessFont.displayText(item.result.text) : item.result.text
                    HStack(spacing: WurdaSpace.s2) {
                        Text(item.label)
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textSecondary)
                        Spacer()
                        Text(varText)
                            .runatalRunicFont(scriptId: item.scriptId, baseSize: 22, relativeTo: .title3)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .textSelection(.enabled)
                        Button {
                            copyToPasteboard(varText)
                            copiedVariantId = item.scriptId
                            if varIsStaveless {
                                copiedStavelessNotice = true
                            }
                            Task {
                                try? await Task.sleep(for: .seconds(1.5))
                                if copiedVariantId == item.scriptId {
                                    copiedVariantId = nil
                                }
                            }
                        } label: {
                            Image(systemName: copiedVariantId == item.scriptId ? "checkmark" : "doc.on.doc")
                                .font(.caption)
                                .foregroundStyle(WurdaColor.textMuted)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Copy \(item.label) runes")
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
                    RuneAwareText.bodyText(note)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
            }
        }
    }

    private func readResultCard(_ read: RunatalReadOutput) -> some View {
        SectionCard(title: "Spelling") {
            RuneAwareText(
                attributedReadText(read.segments),
                size: WurdaFontMetrics.headwordCompactSize,
                relativeTo: .largeTitle
            )
                .font(WurdaTypography.headwordCompact)
                .foregroundStyle(WurdaColor.textPrimary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)

            if let foreign = read.foreignMessage {
                RuneAwareText.smallText(foreign)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let suggestion = read.suggestedSwitch {
                Button(suggestion.label) {
                    language = suggestion.language
                    oldNorseScript = suggestion.oldNorseScript
                    recompute()
                }
                .font(WurdaTypography.bodySemibold)
                .foregroundStyle(WurdaColor.accent)
                .buttonStyle(.plain)
            }

            ForEach(Array(read.warnings.enumerated()), id: \.offset) { _, msg in
                RuneAwareText.smallText(msg)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            }
        }
    }

    private func attributedReadText(_ segments: [ReadSegment]) -> AttributedString {
        var result = AttributedString()
        for seg in segments {
            switch seg {
            case .text(let s):
                result.append(AttributedString(s))
            case .unrecognized(let ch):
                var part = AttributedString(String(ch))
                part.foregroundColor = WurdaColor.accent
                result.append(part)
            }
        }
        return result
    }

    #if os(macOS)
    private var macRunePalette: some View {
        let scriptId = language.primaryScriptId(oldNorseScript: oldNorseScript)
        let letters = store.letters(for: scriptId)
        return SectionCard(title: "Rune palette") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 8), spacing: 6) {
                ForEach(letters, id: \.id) { letter in
                    let glyph = StavelessFont.isStavelessScript(scriptId)
                        ? StavelessFont.displayText(letter.char ?? "")
                        : (letter.char ?? "")
                    Button {
                        inputText.append(glyph)
                    } label: {
                        VStack(spacing: 2) {
                            Text(glyph)
                                .runatalRunicFont(scriptId: scriptId, baseSize: 20, relativeTo: .body)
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

    private var canUseBindrunes: Bool {
        BindruneHelper.supportsBindrunes(scriptId: language.primaryScriptId(oldNorseScript: oldNorseScript))
    }

    private func recompute() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            writeOutput = nil
            readOutput = nil
            errorMessage = nil
            return
        }
        if direction == .write {
            readOutput = nil
            let recovered = store.writeWithRecovery(
                text: trimmed,
                language: language,
                oldNorseScript: oldNorseScript,
                bindrunes: canUseBindrunes && useBindrunes
            )
            writeOutput = recovered.output
            errorMessage = recovered.errorMessage
        } else {
            writeOutput = nil
            do {
                readOutput = try store.readRunes(
                    input: inputText,
                    language: language,
                    oldNorseScript: oldNorseScript
                )
                errorMessage = nil
            } catch {
                readOutput = nil
                errorMessage = RunatalErrorFormatter.readMessage(for: error)
            }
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
    private func renderRuneCardImage(runes: String, translit: String, subtitle: String, scriptId: String) -> Image? {
        let card = VStack(alignment: .leading, spacing: 12) {
            Text(runes)
                .runatalRunicFont(scriptId: scriptId, baseSize: 42, relativeTo: .largeTitle)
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
