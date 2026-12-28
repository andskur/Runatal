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
