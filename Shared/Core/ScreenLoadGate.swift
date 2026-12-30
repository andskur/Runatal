import Foundation

/// Tracks whether a screen has already loaded content for a given input key
/// so returning via Back navigation does not clear or reload unchanged content.
public struct ScreenLoadGate<Key: Equatable & Sendable>: Equatable, Sendable {
    public private(set) var loadedKey: Key?
    public private(set) var hasLoadedSuccessfully: Bool = false

    public init() {}

    public func shouldLoad(for key: Key) -> Bool {
        !hasLoadedSuccessfully || loadedKey != key
    }

    public func shouldClearExistingContent(for key: Key) -> Bool {
        loadedKey != nil && loadedKey != key
    }

    public mutating func markLoaded(for key: Key) {
        loadedKey = key
        hasLoadedSuccessfully = true
    }

    public mutating func markFailed(for key: Key) {
        if loadedKey != key {
            loadedKey = nil
        }
        hasLoadedSuccessfully = false
    }

    public mutating func reset() {
        loadedKey = nil
        hasLoadedSuccessfully = false
    }
}
