import CoreGraphics
import Foundation

struct KeyboardViewport: Equatable, Sendable {
    let width: CGFloat
    let isPad: Bool
    let isLandscape: Bool
    let isCompactWidth: Bool

    var usesKeyBubbles: Bool {
        !isPad
    }

    var usesInlineYoungerToggle: Bool {
        !isCompactWidth || isLandscape
    }
}

enum RuneKeyboardMetrics {
    /// Fixed keyboard height per size class and orientation.
    /// Never varies with alphabet, younger form, or Latin hint toggle.
    static func height(for viewport: KeyboardViewport) -> CGFloat {
        if viewport.isCompactWidth {
            return viewport.isLandscape ? 210 : 272
        } else {
            return viewport.isLandscape ? 346 : 306
        }
    }

    static func horizontalPadding(for viewport: KeyboardViewport) -> CGFloat {
        viewport.isCompactWidth ? 4 : 8
    }

    static func keyGap(for viewport: KeyboardViewport) -> CGFloat {
        if viewport.isCompactWidth {
            return viewport.isLandscape ? 4 : 3
        }
        return 6
    }

    static func rowGap(for viewport: KeyboardViewport) -> CGFloat {
        if viewport.isCompactWidth {
            return viewport.isLandscape ? 4 : 6
        }
        return 8
    }
}

enum KeyboardControlID: Equatable, Hashable, Sendable {
    case alphabet(RuneKeyboardRow)
    case youngerForm(RuneKeyboardYoungerForm)
    case toggleLatin
    case globe
    case punctSingle
    case punctDouble
    case joinBindrune
    case space
    case delete
    case returnKey

    var isRuneBarControl: Bool {
        switch self {
        case .alphabet, .youngerForm, .toggleLatin: return true
        default: return false
        }
    }
}

struct PositionedRuneKey: Equatable, Sendable {
    let key: RuneKey
    let frame: CGRect
    let hitFrame: CGRect
    let rowIndex: Int
    let columnIndex: Int
}

struct PositionedControl: Equatable, Sendable {
    let id: KeyboardControlID
    let frame: CGRect
}

struct RuneKeyboardLayout: Equatable, Sendable {
    let viewport: KeyboardViewport
    let bounds: CGRect
    let row: RuneKeyboardRow
    let youngerForm: RuneKeyboardYoungerForm
    let showLatin: Bool
    let needsGlobeKey: Bool

    let topBarFrame: CGRect
    let youngerSubBarFrame: CGRect?
    let gridFrame: CGRect
    let bottomBarFrame: CGRect

    let runeKeys: [PositionedRuneKey]
    let controls: [PositionedControl]

    static func compute(
        viewport: KeyboardViewport,
        row: RuneKeyboardRow,
        youngerForm: RuneKeyboardYoungerForm,
        showLatin: Bool,
        needsGlobeKey: Bool
    ) -> RuneKeyboardLayout {
        let totalHeight = RuneKeyboardMetrics.height(for: viewport)
        let bounds = CGRect(x: 0, y: 0, width: max(viewport.width, 1), height: totalHeight)
        let hPad = RuneKeyboardMetrics.horizontalPadding(for: viewport)
        let keyGap = RuneKeyboardMetrics.keyGap(for: viewport)
        let rowGap = RuneKeyboardMetrics.rowGap(for: viewport)

        let topPad: CGFloat = viewport.isCompactWidth ? (viewport.isLandscape ? 4 : 6) : (viewport.isLandscape ? 8 : 6)
        let bottomPad: CGFloat = topPad
        let topBarHeight: CGFloat = viewport.isCompactWidth ? (viewport.isLandscape ? 30 : 36) : (viewport.isLandscape ? 42 : 38)
        let bottomBarHeight: CGFloat = viewport.isCompactWidth ? (viewport.isLandscape ? 36 : 44) : (viewport.isLandscape ? 54 : 48)
        let sectionGap: CGFloat = viewport.isCompactWidth ? (viewport.isLandscape ? 4 : 6) : 8

        let contentWidth = max(bounds.width - hPad * 2, 1)
        let topBarFrame = CGRect(x: hPad, y: topPad, width: contentWidth, height: topBarHeight)
        let bottomBarFrame = CGRect(
            x: hPad,
            y: bounds.height - bottomPad - bottomBarHeight,
            width: contentWidth,
            height: bottomBarHeight
        )

        let fullGridTop = topBarFrame.maxY + sectionGap
        let fullGridHeight = max(bottomBarFrame.minY - sectionGap - fullGridTop, 1)

        var controls: [PositionedControl] = []

        // Top bar layout: [Elder | Younger | Medieval | Anglo-Saxon] [optional inline Long/Short] [abc]
        let inlineYounger = row == .younger && viewport.usesInlineYoungerToggle
        let abcWidth: CGFloat = viewport.isCompactWidth ? (viewport.isLandscape ? 44 : 42) : 54
        let inlineYoungerWidth: CGFloat = inlineYounger ? (viewport.isCompactWidth ? 116 : 168) : 0
        let topSpacing: CGFloat = viewport.isCompactWidth ? 4 : 6
        let tabsWidth = max(
            contentWidth - abcWidth - (inlineYounger ? inlineYoungerWidth + topSpacing : 0) - topSpacing,
            1
        )

        // Proportional weights so "Anglo-Saxon" gets room without truncating on 375 pt width.
        let tabWeights: [CGFloat] = [0.85, 1.0, 1.05, 1.38]
        let weightSum = tabWeights.reduce(0, +)
        let tabInset: CGFloat = 2
        let tabGap: CGFloat = 2
        let tabHeight = max(topBarFrame.height - tabInset * 2, 1)
        let usableTabsWidth = max(tabsWidth - tabInset * 2 - tabGap * CGFloat(RuneKeyboardRow.allCases.count - 1), 1)
        var tabX = topBarFrame.minX + tabInset
        for (idx, r) in RuneKeyboardRow.allCases.enumerated() {
            let w = usableTabsWidth * (tabWeights[idx] / weightSum)
            controls.append(PositionedControl(
                id: .alphabet(r),
                frame: CGRect(x: tabX, y: topBarFrame.minY + tabInset, width: w, height: tabHeight)
            ))
            tabX += w + tabGap
        }

        if inlineYounger {
            let yStartX = topBarFrame.minX + tabsWidth + topSpacing
            let segW = max((inlineYoungerWidth - tabInset * 2 - tabGap) / 2, 1)
            for (idx, form) in RuneKeyboardYoungerForm.allCases.enumerated() {
                controls.append(PositionedControl(
                    id: .youngerForm(form),
                    frame: CGRect(
                        x: yStartX + tabInset + CGFloat(idx) * (segW + tabGap),
                        y: topBarFrame.minY + tabInset,
                        width: segW,
                        height: tabHeight
                    )
                ))
            }
        }

        controls.append(PositionedControl(
            id: .toggleLatin,
            frame: CGRect(x: topBarFrame.maxX - abcWidth, y: topBarFrame.minY, width: abcWidth, height: topBarFrame.height)
        ))

        // Optional compact Younger sub-bar inside the fixed grid height budget.
        var youngerSubBarFrame: CGRect?
        var runeAreaTop = fullGridTop
        var runeAreaHeight = fullGridHeight
        if row == .younger && !viewport.usesInlineYoungerToggle {
            let subBarHeight: CGFloat = 26
            let subGap: CGFloat = 6
            let subRect = CGRect(x: hPad, y: fullGridTop, width: contentWidth, height: subBarHeight)
            youngerSubBarFrame = subRect
            let segW = max((subRect.width - tabInset * 2 - tabGap) / 2, 1)
            for (idx, form) in RuneKeyboardYoungerForm.allCases.enumerated() {
                controls.append(PositionedControl(
                    id: .youngerForm(form),
                    frame: CGRect(
                        x: subRect.minX + tabInset + CGFloat(idx) * (segW + tabGap),
                        y: subRect.minY + tabInset,
                        width: segW,
                        height: max(subRect.height - tabInset * 2, 1)
                    )
                ))
            }
            runeAreaTop = subRect.maxY + subGap
            runeAreaHeight = max(bottomBarFrame.minY - sectionGap - runeAreaTop, 1)
        }

        let gridFrame = CGRect(x: hPad, y: runeAreaTop, width: contentWidth, height: runeAreaHeight)

        // 3 rune rows with uniform key width determined by maxColumns.
        let keyRows = row.rows(youngerForm: youngerForm)
        let rowCount = keyRows.count
        let maxCols = row.maxColumns
        let keyWidth = max((contentWidth - keyGap * CGFloat(maxCols - 1)) / CGFloat(maxCols), 1)
        let keyHeight = max((runeAreaHeight - rowGap * CGFloat(rowCount - 1)) / CGFloat(rowCount), 1)

        var positionedKeys: [PositionedRuneKey] = []
        for (rIdx, rowKeys) in keyRows.enumerated() {
            let rowWidth = CGFloat(rowKeys.count) * keyWidth + CGFloat(max(rowKeys.count - 1, 0)) * keyGap
            let rowStartX = hPad + (contentWidth - rowWidth) / 2
            let rowY = runeAreaTop + CGFloat(rIdx) * (keyHeight + rowGap)

            for (cIdx, key) in rowKeys.enumerated() {
                let x = rowStartX + CGFloat(cIdx) * (keyWidth + keyGap)
                let frame = CGRect(x: x, y: rowY, width: keyWidth, height: keyHeight)

                // Expand hit frame across half of inter-key gaps (and to screen edges for outer keys)
                // so fast taps never hit dead air.
                let hitLeft = cIdx == 0 ? (rowKeys.count == maxCols ? 0 : x - keyGap) : x - keyGap / 2
                let hitRight = cIdx == rowKeys.count - 1 ? (rowKeys.count == maxCols ? bounds.width : frame.maxX + keyGap) : frame.maxX + keyGap / 2
                let hitTop = rIdx == 0 ? rowY - sectionGap / 2 : rowY - rowGap / 2
                let hitBottom = rIdx == rowCount - 1 ? frame.maxY + sectionGap / 2 : frame.maxY + rowGap / 2
                let hitFrame = CGRect(x: hitLeft, y: hitTop, width: hitRight - hitLeft, height: hitBottom - hitTop)

                positionedKeys.append(PositionedRuneKey(
                    key: key,
                    frame: frame,
                    hitFrame: hitFrame,
                    rowIndex: rIdx,
                    columnIndex: cIdx
                ))
            }
        }

        // Bottom bar: [optional globe] [᛫] [᛬] [ᛆ‍ᚱ] [space] [delete] [return]
        let bGap: CGFloat = viewport.isCompactWidth ? 4 : 6
        let isVeryNarrow = viewport.isCompactWidth && !viewport.isLandscape && viewport.width < 360
        let globeW: CGFloat = needsGlobeKey ? (viewport.isCompactWidth ? (isVeryNarrow ? 34 : 38) : 50) : 0
        let punctW: CGFloat = viewport.isCompactWidth ? (viewport.isLandscape ? 42 : (isVeryNarrow ? 32 : 36)) : 50
        let joinW: CGFloat = viewport.isCompactWidth ? (viewport.isLandscape ? 44 : (isVeryNarrow ? 36 : 38)) : 54
        let deleteW: CGFloat = viewport.isCompactWidth ? (viewport.isLandscape ? 58 : (isVeryNarrow ? 44 : 48)) : 68
        let returnW: CGFloat = viewport.isCompactWidth ? (viewport.isLandscape ? 64 : (isVeryNarrow ? 44 : 48)) : 78

        var fixedW = punctW * 2 + joinW + deleteW + returnW
        var itemCount = 6
        if needsGlobeKey {
            fixedW += globeW
            itemCount += 1
        }
        let spaceW = max(contentWidth - fixedW - bGap * CGFloat(itemCount - 1), 44)

        var bx = bottomBarFrame.minX
        if needsGlobeKey {
            controls.append(PositionedControl(id: .globe, frame: CGRect(x: bx, y: bottomBarFrame.minY, width: globeW, height: bottomBarHeight)))
            bx += globeW + bGap
        }
        controls.append(PositionedControl(id: .punctSingle, frame: CGRect(x: bx, y: bottomBarFrame.minY, width: punctW, height: bottomBarHeight)))
        bx += punctW + bGap
        controls.append(PositionedControl(id: .punctDouble, frame: CGRect(x: bx, y: bottomBarFrame.minY, width: punctW, height: bottomBarHeight)))
        bx += punctW + bGap
        controls.append(PositionedControl(id: .joinBindrune, frame: CGRect(x: bx, y: bottomBarFrame.minY, width: joinW, height: bottomBarHeight)))
        bx += joinW + bGap
        controls.append(PositionedControl(id: .space, frame: CGRect(x: bx, y: bottomBarFrame.minY, width: spaceW, height: bottomBarHeight)))
        bx += spaceW + bGap
        controls.append(PositionedControl(id: .delete, frame: CGRect(x: bx, y: bottomBarFrame.minY, width: deleteW, height: bottomBarHeight)))
        bx += deleteW + bGap
        controls.append(PositionedControl(id: .returnKey, frame: CGRect(x: bx, y: bottomBarFrame.minY, width: returnW, height: bottomBarHeight)))

        return RuneKeyboardLayout(
            viewport: viewport,
            bounds: bounds,
            row: row,
            youngerForm: youngerForm,
            showLatin: showLatin,
            needsGlobeKey: needsGlobeKey,
            topBarFrame: topBarFrame,
            youngerSubBarFrame: youngerSubBarFrame,
            gridFrame: gridFrame,
            bottomBarFrame: bottomBarFrame,
            runeKeys: positionedKeys,
            controls: controls
        )
    }

    func runeKey(at point: CGPoint) -> PositionedRuneKey? {
        if let exact = runeKeys.first(where: { $0.hitFrame.contains(point) }) {
            return exact
        }
        return nil
    }

    func control(at point: CGPoint) -> PositionedControl? {
        controls.first(where: { $0.frame.contains(point) })
    }

    /// Elevated key-preview bubble clamped strictly inside the keyboard's bounds.
    func bubbleFrame(for keyFrame: CGRect) -> CGRect {
        let safeBounds = bounds.insetBy(dx: 2, dy: 2)
        let bubbleW = min(max(keyFrame.width * 1.48, 48), 64)
        let bubbleH: CGFloat = viewport.isLandscape ? 44 : 50
        let gap: CGFloat = 4
        var x = keyFrame.midX - bubbleW / 2
        var y = keyFrame.minY - bubbleH - gap
        // Clamp horizontally and vertically so top-row & edge bubbles stay fully visible.
        x = max(safeBounds.minX, min(x, safeBounds.maxX - bubbleW))
        y = max(safeBounds.minY, min(y, safeBounds.maxY - bubbleH))
        return CGRect(x: x, y: y, width: bubbleW, height: bubbleH)
    }

    /// Horizontal alternates row clamped strictly inside the keyboard's bounds.
    func alternatesGeometry(for keyFrame: CGRect, optionCount: Int) -> (container: CGRect, itemFrames: [CGRect]) {
        let safeBounds = bounds.insetBy(dx: 4, dy: 2)
        let pad: CGFloat = 4
        let itemGap: CGFloat = 4
        let itemW: CGFloat = viewport.isCompactWidth ? 44 : 50
        let itemH: CGFloat = viewport.isLandscape ? 38 : 44
        let count = max(optionCount, 1)
        let containerW = min(CGFloat(count) * itemW + CGFloat(count - 1) * itemGap + pad * 2, safeBounds.width)
        let actualItemW = (containerW - pad * 2 - CGFloat(count - 1) * itemGap) / CGFloat(count)
        let containerH = itemH + pad * 2
        let gap: CGFloat = 6

        var x = keyFrame.midX - containerW / 2
        var y = keyFrame.minY - containerH - gap
        if y < safeBounds.minY {
            y = safeBounds.minY
        }
        x = max(safeBounds.minX, min(x, safeBounds.maxX - containerW))
        y = min(y, safeBounds.maxY - containerH)

        let container = CGRect(x: x, y: y, width: containerW, height: containerH)
        let items = (0..<count).map { idx in
            CGRect(
                x: container.minX + pad + CGFloat(idx) * (actualItemW + itemGap),
                y: container.minY + pad,
                width: actualItemW,
                height: itemH
            )
        }
        return (container, items)
    }
}
