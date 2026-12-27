import Foundation

/// Pure state machine for rune key press, long-press alternates popup, and tap dismissal.
/// Kept free of Wurda dependencies so the keyboard extension stays completely isolated.
struct RuneKeyPressState: Equatable {
    var activeAlternatesKey: RuneKey?
    var pressedKeyId: String?
    var longPressTriggeredForKeyId: String?

    mutating func beginPress(key: RuneKey) {
        pressedKeyId = key.id
        longPressTriggeredForKeyId = nil
    }

    @discardableResult
    mutating func triggerLongPress(key: RuneKey) -> Bool {
        guard pressedKeyId == key.id, !key.alternates.isEmpty else {
            return false
        }
        longPressTriggeredForKeyId = key.id
        activeAlternatesKey = key
        return true
    }

    mutating func endPress(key: RuneKey, withinBounds: Bool) -> String? {
        guard pressedKeyId == key.id else {
            return nil
        }
        pressedKeyId = nil
        if longPressTriggeredForKeyId == key.id {
            longPressTriggeredForKeyId = nil
            return nil
        }
        guard withinBounds else {
            return nil
        }
        if activeAlternatesKey != nil {
            activeAlternatesKey = nil
            return nil
        }
        return key.rune
    }

    mutating func selectAlternate(_ form: String) -> String {
        pressedKeyId = nil
        longPressTriggeredForKeyId = nil
        activeAlternatesKey = nil
        return form
    }

    mutating func dismissAlternates() {
        pressedKeyId = nil
        longPressTriggeredForKeyId = nil
        activeAlternatesKey = nil
    }
}
