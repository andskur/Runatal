import SwiftUI
import WurdaDesign

private struct ScaledRunatalRunicFontModifier: ViewModifier {
    @ScaledMetric private var scaledSize: CGFloat

    init(baseSize: CGFloat, relativeTo style: Font.TextStyle) {
        self._scaledSize = ScaledMetric(wrappedValue: baseSize, relativeTo: style)
    }

    func body(content: Content) -> some View {
        content.font(Font(WurdaTypography.runicCTFont(WurdaFonts.wurdaRunes, size: scaledSize)))
    }
}

public extension View {
    @ViewBuilder
    func runatalRunicFont(scriptId: String, baseSize: CGFloat, relativeTo style: Font.TextStyle = .body) -> some View {
        if StavelessFont.isStavelessScript(scriptId) {
            self.font(.custom(StavelessFont.postScriptName, size: baseSize, relativeTo: style))
        } else {
            self.modifier(ScaledRunatalRunicFontModifier(baseSize: baseSize, relativeTo: style))
        }
    }
}

public extension RuneSnippetFormatter {
    static func highlightedSnippet(
        runes: String,
        targetChar: String,
        isStaveless: Bool,
        maxVisibleChars: Int = 34
    ) -> AttributedString {
        var attr = AttributedString()
        for seg in segments(runes: runes, targetChar: targetChar, isStaveless: isStaveless, maxVisibleChars: maxVisibleChars) {
            var part = AttributedString(seg.text)
            if seg.isHighlighted {
                part.foregroundColor = WurdaColor.accent
            }
            attr.append(part)
        }
        return attr
    }
}
