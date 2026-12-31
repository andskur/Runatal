import CoreGraphics
import Foundation

struct RuneBubbleState: Equatable, Sendable {
    let touchID: Int
    let key: RuneKey
    let keyFrame: CGRect
    let bubbleFrame: CGRect
}

struct RuneAlternatesState: Equatable, Sendable {
    let touchID: Int
    let anchorKey: RuneKey
    let anchorFrame: CGRect
    let options: [String]
    var selectedIndex: Int?
    let containerFrame: CGRect
    let itemFrames: [CGRect]
}

enum TouchEffect: Equatable, Sendable {
    case playClick
    case insert(String)
    case scheduleHoldTimer(touchID: Int, keyID: String)
    case cancelHoldTimer
}

/// Pure, UIKit-free touch state machine for the rune keyboard.
/// Supports immediate touch-down bubble, sliding to neighbor keys, hold-and-slide alternates
/// with cancel on slide-away, and two-thumb fast typing rollover without dropping letters.
struct RuneKeyboardTouchEngine: Equatable, Sendable {
    private(set) var activeTouchID: Int?
    private(set) var activeKey: PositionedRuneKey?
    private(set) var activeBubble: RuneBubbleState?
    private(set) var activeAlternates: RuneAlternatesState?
    private(set) var isSlideCancelled: Bool = false
    /// When non-nil, join mode is active and only runes in this set can be inserted.
    var allowedJoinRunes: Set<String>? = nil

    private func isKeyEnabled(_ key: RuneKey) -> Bool {
        guard let allowed = allowedJoinRunes else { return true }
        return RuneBindruneController.canJoinKey(key, allowed: allowed)
    }

    private func isOptionEnabled(_ glyph: String) -> Bool {
        guard let allowed = allowedJoinRunes else { return true }
        return allowed.contains(glyph)
    }

    var pressedRuneKeyId: String? {
        if let alts = activeAlternates {
            return alts.anchorKey.id
        }
        if !isSlideCancelled {
            return activeKey?.key.id
        }
        return nil
    }

    mutating func reset() {
        activeTouchID = nil
        activeKey = nil
        activeBubble = nil
        activeAlternates = nil
        isSlideCancelled = false
    }

    mutating func touchBegan(
        id: Int,
        at point: CGPoint,
        layout: RuneKeyboardLayout
    ) -> [TouchEffect] {
        // Ignore new rune touches while selecting from an open alternates popup.
        if activeAlternates != nil {
            return []
        }

        guard let target = layout.runeKey(at: point), isKeyEnabled(target.key) else {
            return []
        }

        var effects: [TouchEffect] = []

        // Two-thumb fast typing rollover: commit the earlier held rune immediately
        // so tapping a second key before releasing the first never loses a letter.
        if let previousKey = activeKey, !isSlideCancelled {
            effects.append(.cancelHoldTimer)
            if isOptionEnabled(previousKey.key.rune) {
                effects.append(.insert(previousKey.key.rune))
            }
        }

        activeTouchID = id
        activeKey = target
        isSlideCancelled = false
        activeBubble = layout.viewport.usesKeyBubbles
            ? RuneBubbleState(
                touchID: id,
                key: target.key,
                keyFrame: target.frame,
                bubbleFrame: layout.bubbleFrame(for: target.frame)
            )
            : nil

        effects.append(.playClick)
        if !target.key.alternates.isEmpty {
            effects.append(.scheduleHoldTimer(touchID: id, keyID: target.key.id))
        }
        return effects
    }

    mutating func touchMoved(
        id: Int,
        to point: CGPoint,
        layout: RuneKeyboardLayout
    ) -> [TouchEffect] {
        // Case 1: sliding within or away from open alternates popup.
        if var alts = activeAlternates, alts.touchID == id {
            let popupZone = alts.containerFrame.insetBy(dx: -44, dy: -44)
            let anchorZone = alts.anchorFrame.insetBy(dx: -36, dy: -36)
            let bridgeZone = popupZone.union(anchorZone)

            if bridgeZone.contains(point) {
                alts.selectedIndex = nearestOptionIndex(x: point.x, itemFrames: alts.itemFrames)
                activeAlternates = alts
            } else {
                // Finger slid well away: immediately close the alternates row and cancel insertion.
                activeAlternates = nil
                activeKey = nil
                activeBubble = nil
                isSlideCancelled = true
            }
            return []
        }

        // Case 2: normal press moving across keys before hold triggers.
        guard activeTouchID == id else { return [] }

        let cancelZone = layout.gridFrame.insetBy(dx: -48, dy: -48)
        if !cancelZone.contains(point) {
            if !isSlideCancelled {
                isSlideCancelled = true
                activeBubble = nil
                return [.cancelHoldTimer]
            }
            return []
        }

        guard let neighbor = layout.runeKey(at: point) else {
            return []
        }

        if !isKeyEnabled(neighbor.key) {
            if !isSlideCancelled {
                isSlideCancelled = true
                activeBubble = nil
                return [.cancelHoldTimer]
            }
            return []
        }

        if !isSlideCancelled && neighbor.key.id == activeKey?.key.id {
            return []
        }

        activeKey = neighbor
        isSlideCancelled = false
        activeBubble = layout.viewport.usesKeyBubbles
            ? RuneBubbleState(
                touchID: id,
                key: neighbor.key,
                keyFrame: neighbor.frame,
                bubbleFrame: layout.bubbleFrame(for: neighbor.frame)
            )
            : nil

        var effects: [TouchEffect] = [.cancelHoldTimer]
        if !neighbor.key.alternates.isEmpty {
            effects.append(.scheduleHoldTimer(touchID: id, keyID: neighbor.key.id))
        }
        return effects
    }

    mutating func holdTimerFired(
        touchID: Int,
        keyID: String,
        layout: RuneKeyboardLayout
    ) -> Bool {
        guard activeTouchID == touchID,
              !isSlideCancelled,
              let keyPos = activeKey,
              keyPos.key.id == keyID,
              !keyPos.key.alternates.isEmpty
        else {
            return false
        }

        let options = [keyPos.key.rune] + keyPos.key.alternates
        let geom = layout.alternatesGeometry(for: keyPos.frame, optionCount: options.count)
        let initialIndex = options.firstIndex(where: { isOptionEnabled($0) }) ?? 0
        activeBubble = nil
        activeAlternates = RuneAlternatesState(
            touchID: touchID,
            anchorKey: keyPos.key,
            anchorFrame: keyPos.frame,
            options: options,
            selectedIndex: initialIndex,
            containerFrame: geom.container,
            itemFrames: geom.itemFrames
        )
        return true
    }

    mutating func touchEnded(
        id: Int,
        at point: CGPoint,
        layout: RuneKeyboardLayout
    ) -> [TouchEffect] {
        // Case 1: release ends an open alternates interaction.
        if let alts = activeAlternates, alts.touchID == id {
            let popupZone = alts.containerFrame.insetBy(dx: -44, dy: -44)
            let anchorZone = alts.anchorFrame.insetBy(dx: -36, dy: -36)
            let chosenIndex: Int?
            if popupZone.union(anchorZone).contains(point) {
                chosenIndex = alts.selectedIndex ?? nearestOptionIndex(x: point.x, itemFrames: alts.itemFrames)
            } else {
                chosenIndex = nil
            }
            activeAlternates = nil
            activeTouchID = nil
            activeKey = nil
            activeBubble = nil
            isSlideCancelled = false
            if let idx = chosenIndex, alts.options.indices.contains(idx) {
                let chosen = alts.options[idx]
                if isOptionEnabled(chosen) {
                    return [.insert(chosen)]
                }
            }
            return []
        }

        // Case 2: normal release.
        guard activeTouchID == id else { return [] }
        let candidate = isSlideCancelled ? nil : activeKey?.key.rune
        let keyToInsert = candidate.flatMap { isOptionEnabled($0) ? $0 : nil }
        activeTouchID = nil
        activeKey = nil
        activeBubble = nil
        isSlideCancelled = false

        var effects: [TouchEffect] = [.cancelHoldTimer]
        if let text = keyToInsert {
            effects.append(.insert(text))
        }
        return effects
    }

    mutating func touchCancelled(id: Int) -> [TouchEffect] {
        if activeAlternates?.touchID == id || activeTouchID == id {
            reset()
            return [.cancelHoldTimer]
        }
        return []
    }

    private func nearestOptionIndex(x: CGFloat, itemFrames: [CGRect]) -> Int {
        guard !itemFrames.isEmpty else { return 0 }
        var bestIdx = 0
        var bestDist = CGFloat.greatestFiniteMagnitude
        for (idx, frame) in itemFrames.enumerated() {
            let dist = abs(x - frame.midX)
            if dist < bestDist {
                bestDist = dist
                bestIdx = idx
            }
        }
        return bestIdx
    }
}
