import SwiftUI

/// Lightweight rune keyboard view. Zero Wurda/WurdaFFI or pack dependencies;
/// reads only compile-time generated `RuneKeyboardTables`.
struct RuneKeyboardView: View {
    private static let rowKey = "runatal_keyboard_row"
    private static let showLatinKey = "runatal_keyboard_show_latin"

    @AppStorage(Self.rowKey) private var selectedRowRaw: String = RuneKeyboardRow.elder.rawValue
    @AppStorage(Self.showLatinKey) private var showLatin: Bool = true
    @Environment(\.colorScheme) private var colorScheme

    @State private var keyPress = RuneKeyPressState()
    @State private var longPressTask: Task<Void, Never>?
    @State private var deleteTask: Task<Void, Never>?
    @State private var isDeleteDown: Bool = false
    @State private var didRepeatDelete: Bool = false

    let needsGlobeKey: Bool
    let onInsert: (String) -> Void
    let onDelete: () -> Void
    let onReturn: () -> Void
    let onAdvanceInputMode: () -> Void

    private var selectedRow: RuneKeyboardRow {
        RuneKeyboardRow(rawValue: selectedRowRaw) ?? .elder
    }

    private var accentColor: Color {
        colorScheme == .dark
            ? Color(red: 0.90, green: 0.45, blue: 0.36)
            : Color(red: 0.61, green: 0.20, blue: 0.14)
    }

    private var bgColor: Color {
        colorScheme == .dark
            ? Color(red: 0.11, green: 0.10, blue: 0.09)
            : Color(red: 0.95, green: 0.93, blue: 0.90)
    }

    private var keyFill: Color {
        colorScheme == .dark
            ? Color(red: 0.18, green: 0.17, blue: 0.15)
            : Color.white
    }

    private var keyText: Color {
        colorScheme == .dark
            ? Color(red: 0.95, green: 0.93, blue: 0.90)
            : Color(red: 0.12, green: 0.11, blue: 0.10)
    }

    private var mutedText: Color {
        colorScheme == .dark
            ? Color(red: 0.66, green: 0.62, blue: 0.58)
            : Color(red: 0.42, green: 0.39, blue: 0.36)
    }

    private var keyBorder: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.10)
            : Color.black.opacity(0.10)
    }

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 6) {
                topBar
                keyRows
                bottomBar
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 6)
            .background(bgColor)

            if let active = keyPress.activeAlternatesKey, !active.alternates.isEmpty {
                alternatesOverlay(for: active)
            }
        }
        .onDisappear {
            cancelLongPress()
            cancelDelete()
        }
    }

    private var topBar: some View {
        HStack(spacing: 6) {
            ForEach(RuneKeyboardRow.allCases) { row in
                Button {
                    selectedRowRaw = row.rawValue
                    keyPress.dismissAlternates()
                } label: {
                    Text(row.title)
                        .font(.system(size: 13, weight: selectedRow == row ? .semibold : .medium))
                        .foregroundStyle(selectedRow == row ? keyText : mutedText)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(selectedRow == row ? keyFill : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }

            Button {
                showLatin.toggle()
            } label: {
                Text("abc")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(showLatin ? Color.white : keyText)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(showLatin ? accentColor : keyFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(showLatin ? Color.clear : keyBorder, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showLatin ? "Hide Latin letters" : "Show Latin letters")
        }
    }

    private var keyRows: some View {
        let keys = selectedRow.keys
        let chunkSize = selectedRow.columnsPerRow
        let rows: [[RuneKey]] = stride(from: 0, to: keys.count, by: chunkSize).map {
            Array(keys[$0..<min($0 + chunkSize, keys.count)])
        }

        return VStack(spacing: 5) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, rowKeys in
                HStack(spacing: 4) {
                    ForEach(rowKeys) { key in
                        runeButton(key)
                    }
                    if rowKeys.count < chunkSize {
                        ForEach(0..<(chunkSize - rowKeys.count), id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
                }
            }
        }
    }

    private func runeButton(_ key: RuneKey) -> some View {
        let hasAlts = !key.alternates.isEmpty
        return ZStack(alignment: .topTrailing) {
            VStack(spacing: showLatin ? 1 : 0) {
                Text(key.rune)
                    .font(.custom("NotoSansRunic-Regular", size: showLatin ? 21 : 25))
                    .foregroundStyle(keyText)
                    .minimumScaleFactor(0.75)
                if showLatin {
                    Text(key.latin)
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(mutedText)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44)

            if hasAlts {
                Circle()
                    .fill(accentColor)
                    .frame(width: 4.5, height: 4.5)
                    .padding(4)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(keyFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(keyBorder, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if keyPress.pressedKeyId != key.id {
                        beginRunePress(key)
                    }
                    if abs(value.translation.width) > 36 || abs(value.translation.height) > 36 {
                        cancelLongPress()
                    }
                }
                .onEnded { value in
                    cancelLongPress()
                    let withinBounds = abs(value.translation.width) <= 44 && abs(value.translation.height) <= 44
                    if let text = keyPress.endPress(key: key, withinBounds: withinBounds) {
                        onInsert(text)
                    }
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(key.spokenName.replacingOccurrences(of: "*", with: "")) \(key.latin)")
        .accessibilityHint(hasAlts ? "Long press for alternate forms" : "")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            onInsert(key.rune)
        }
        .accessibilityAction(named: Text(hasAlts ? "Show alternate forms" : "")) {
            if hasAlts {
                keyPress.activeAlternatesKey = key
            }
        }
    }

    private func alternatesOverlay(for key: RuneKey) -> some View {
        let options = [key.rune] + key.alternates
        return VStack {
            HStack(spacing: 6) {
                ForEach(options, id: \.self) { form in
                    Button {
                        onInsert(keyPress.selectAlternate(form))
                    } label: {
                        Text(form)
                            .font(.custom("NotoSansRunic-Regular", size: 24))
                            .foregroundStyle(form == key.rune ? keyText : Color.white)
                            .frame(width: 42, height: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(form == key.rune ? keyFill : accentColor)
                            )
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    keyPress.dismissAlternates()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(mutedText)
                        .frame(width: 28, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close alternate forms")
            }
            .padding(6)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(keyFill)
                    .shadow(color: .black.opacity(0.22), radius: 8, y: 2)
            )
            .padding(.top, 2)
            Spacer()
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 5) {
            if needsGlobeKey {
                Button(action: onAdvanceInputMode) {
                    Image(systemName: "globe")
                        .font(.system(size: 16))
                        .foregroundStyle(keyText)
                        .frame(width: 38, height: 42)
                        .background(RoundedRectangle(cornerRadius: 7).fill(keyFill))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(keyBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Next keyboard")
            }

            punctButton("᛫", spoken: "single punctuation dot")
            punctButton("᛬", spoken: "double punctuation dot")

            Button {
                onInsert(" ")
            } label: {
                Text("space")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(keyText)
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .background(RoundedRectangle(cornerRadius: 7).fill(keyFill))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(keyBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Image(systemName: "delete.left")
                .font(.system(size: 16))
                .foregroundStyle(keyText)
                .frame(width: 48, height: 42)
                .background(RoundedRectangle(cornerRadius: 7).fill(keyFill))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(keyBorder, lineWidth: 1))
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            beginDeletePress()
                        }
                        .onEnded { _ in
                            endDeletePress()
                        }
                )
                .onDisappear {
                    cancelDelete()
                }
                .accessibilityLabel("Delete")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction {
                    onDelete()
                }

            Button(action: onReturn) {
                Image(systemName: "return")
                    .font(.system(size: 16))
                    .foregroundStyle(keyText)
                    .frame(width: 48, height: 42)
                    .background(RoundedRectangle(cornerRadius: 7).fill(keyFill))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(keyBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Return")
        }
    }

    private func punctButton(_ glyph: String, spoken: String) -> some View {
        Button {
            onInsert(glyph)
        } label: {
            Text(glyph)
                .font(.custom("NotoSansRunic-Regular", size: 22))
                .foregroundStyle(keyText)
                .frame(width: 38, height: 42)
                .background(RoundedRectangle(cornerRadius: 7).fill(keyFill))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(keyBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken)
    }

    private func beginRunePress(_ key: RuneKey) {
        cancelLongPress()
        keyPress.beginPress(key: key)
        guard !key.alternates.isEmpty else { return }
        longPressTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            _ = keyPress.triggerLongPress(key: key)
        }
    }

    private func cancelLongPress() {
        longPressTask?.cancel()
        longPressTask = nil
    }

    private func beginDeletePress() {
        guard !isDeleteDown else { return }
        isDeleteDown = true
        didRepeatDelete = false
        deleteTask?.cancel()
        deleteTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled, isDeleteDown else { return }
            didRepeatDelete = true
            while !Task.isCancelled && isDeleteDown {
                onDelete()
                try? await Task.sleep(nanoseconds: 80_000_000)
            }
        }
    }

    private func endDeletePress() {
        let shouldSingleDelete = isDeleteDown && !didRepeatDelete
        cancelDelete()
        if shouldSingleDelete {
            onDelete()
        }
    }

    private func cancelDelete() {
        isDeleteDown = false
        didRepeatDelete = false
        deleteTask?.cancel()
        deleteTask = nil
    }
}
