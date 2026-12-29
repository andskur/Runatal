import SwiftUI
import WurdaDesign

public extension View {
    @ViewBuilder
    func runatalRunicFont(scriptId: String, baseSize: CGFloat, relativeTo style: Font.TextStyle = .body) -> some View {
        if StavelessFont.isStavelessScript(scriptId) {
            self.font(.custom(StavelessFont.postScriptName, size: baseSize, relativeTo: style))
        } else {
            self.font(WurdaTypography.custom(WurdaFonts.notoSansRunic, size: baseSize, relativeTo: style))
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
