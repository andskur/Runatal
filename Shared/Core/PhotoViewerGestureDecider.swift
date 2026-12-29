// Adapted from wurda-dictionary-ui 2.0.0 (MIT License, Copyright (c) 2026 Wurda contributors).

#if !os(watchOS)
import CoreGraphics
import Foundation

/// Locked axis of a single-finger drag in the full-screen photo viewer.
public enum PhotoViewerDragAxis: Equatable, Sendable {
    case undecided
    case horizontal
    case verticalDown
    case panZoomed
}

/// Action chosen when a photo viewer drag or trackpad swipe ends.
public enum PhotoViewerGestureOutcome: Equatable, Sendable {
    case moveZoomed
    case nextPhoto
    case previousPhoto
    case closeViewer
    case springBack
}

/// Snapshot of gesture state passed to ``PhotoViewerGestureDecider``.
public struct PhotoViewerGestureMetrics: Equatable, Sendable {
    public let translation: CGSize
    public let velocity: CGSize
    public let containerSize: CGSize
    public let zoomScale: CGFloat
    public let currentIndex: Int
    public let photoCount: Int
    public let lockedAxis: PhotoViewerDragAxis

    public init(
        translation: CGSize,
        velocity: CGSize,
        containerSize: CGSize,
        zoomScale: CGFloat,
        currentIndex: Int,
        photoCount: Int,
        lockedAxis: PhotoViewerDragAxis
    ) {
        self.translation = translation
        self.velocity = velocity
        self.containerSize = containerSize
        self.zoomScale = zoomScale
        self.currentIndex = currentIndex
        self.photoCount = photoCount
        self.lockedAxis = lockedAxis
    }
}

/// Pure rules that resolve paging, dismiss, and zoomed panning without gesture fighting.
public enum PhotoViewerGestureDecider {
    public static let zoomedThreshold: CGFloat = 1.02

    public static func isZoomed(_ zoomScale: CGFloat) -> Bool {
        zoomScale > zoomedThreshold
    }

    public static func lockAxis(
        translation: CGSize,
        zoomScale: CGFloat,
        photoCount: Int,
        currentAxis: PhotoViewerDragAxis
    ) -> PhotoViewerDragAxis {
        _ = photoCount
        if isZoomed(zoomScale) {
            return .panZoomed
        }
        if currentAxis != .undecided {
            return currentAxis
        }
        if hypot(translation.width, translation.height) < 8 {
            return .undecided
        }
        if translation.height > 0 && abs(translation.height) >= abs(translation.width) * 1.15 {
            return .verticalDown
        }
        if abs(translation.width) > abs(translation.height) {
            return .horizontal
        }
        return .undecided
    }

    public static func horizontalDisplayOffset(
        translationX: CGFloat,
        containerWidth: CGFloat,
        currentIndex: Int,
        photoCount: Int
    ) -> CGFloat {
        let isOutOfBounds = photoCount <= 1
            || (currentIndex <= 0 && translationX > 0)
            || (currentIndex >= photoCount - 1 && translationX < 0)
        if !isOutOfBounds {
            return translationX
        }
        let limit = max(containerWidth * 0.25, 60)
        let sign: CGFloat = translationX < 0 ? -1 : 1
        let mag = abs(translationX)
        return sign * (limit * mag) / (mag + limit * 1.8)
    }

    public static func dismissBackdropOpacity(
        translationY: CGFloat,
        containerHeight: CGFloat
    ) -> Double {
        let dragY = max(0, translationY)
        let denom = max(containerHeight * 0.45, 220)
        return max(0.0, min(1.0, 1.0 - Double(dragY / denom)))
    }

    public static func dismissPhotoScale(
        translationY: CGFloat,
        containerHeight: CGFloat
    ) -> CGFloat {
        let dragY = max(0, translationY)
        let denom = max(containerHeight * 3.5, 1200)
        return max(0.88, 1.0 - dragY / denom)
    }

    public static func decideOutcome(_ metrics: PhotoViewerGestureMetrics) -> PhotoViewerGestureOutcome {
        if isZoomed(metrics.zoomScale) || metrics.lockedAxis == .panZoomed {
            return .moveZoomed
        }

        switch metrics.lockedAxis {
        case .verticalDown:
            guard metrics.translation.height > 0 else { return .springBack }
            let distanceThreshold = max(100, metrics.containerSize.height * 0.16)
            if (metrics.translation.height >= distanceThreshold && metrics.velocity.height >= -200)
                || (metrics.velocity.height >= 700 && metrics.translation.height >= 36)
            {
                return .closeViewer
            }
            return .springBack

        case .horizontal:
            guard metrics.photoCount > 1 else { return .springBack }
            let distanceThreshold = max(60, metrics.containerSize.width * 0.22)
            if metrics.translation.width < 0 {
                guard metrics.currentIndex < metrics.photoCount - 1 else { return .springBack }
                if (-metrics.translation.width >= distanceThreshold && metrics.velocity.width <= 200)
                    || (metrics.velocity.width <= -500 && -metrics.translation.width >= 24)
                {
                    return .nextPhoto
                }
                return .springBack
            }
            if metrics.translation.width > 0 {
                guard metrics.currentIndex > 0 else { return .springBack }
                if (metrics.translation.width >= distanceThreshold && metrics.velocity.width >= -200)
                    || (metrics.velocity.width >= 500 && metrics.translation.width >= 24)
                {
                    return .previousPhoto
                }
                return .springBack
            }
            return .springBack

        case .undecided, .panZoomed:
            return .springBack
        }
    }

    public static func decideMacTrackpadSwipe(
        accumulatedDeltaX: CGFloat,
        accumulatedDeltaY: CGFloat,
        zoomScale: CGFloat,
        currentIndex: Int,
        photoCount: Int
    ) -> PhotoViewerGestureOutcome {
        if isZoomed(zoomScale) {
            return .moveZoomed
        }
        guard photoCount > 1 else {
            return .springBack
        }
        if abs(accumulatedDeltaX) <= abs(accumulatedDeltaY) * 1.1 {
            return .springBack
        }
        if accumulatedDeltaX <= -60 {
            return currentIndex < photoCount - 1 ? .nextPhoto : .springBack
        }
        if accumulatedDeltaX >= 60 {
            return currentIndex > 0 ? .previousPhoto : .springBack
        }
        return .springBack
    }
}
#endif
