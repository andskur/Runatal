// Adapted from wurda-dictionary-ui 2.1.1 (MIT License, Copyright (c) 2026 Wurda contributors).

import Foundation
import Wurda

#if !os(watchOS)
import CoreGraphics
import ImageIO
#endif

/// A locally bundled inscription photo paired with its resolved file URL.
public struct ResolvedInscriptionPhoto: Equatable, Sendable, Identifiable {
    public var id: String { fileURL.lastPathComponent }
    public let photo: InscriptionPhoto
    public let fileURL: URL

    public init(photo: InscriptionPhoto, fileURL: URL) {
        self.photo = photo
        self.fileURL = fileURL
    }
}

/// External link to pictures of an inscription that has no local photo in the app.
public struct ResolvedPhotoLink: Equatable, Sendable {
    public enum Reason: Equatable, Sendable {
        /// No openly licensed photo is available; only an external reference link exists.
        case noOpenPhoto
        /// An openly licensed photo exists at the source but is not bundled in the app.
        case notBundled
    }

    public let label: String
    public let url: URL
    public let reason: Reason

    public init(label: String, url: URL, reason: Reason = .noOpenPhoto) {
        self.label = label
        self.url = url
        self.reason = reason
    }
}

/// Resolved photo presentation for a single inscription.
public enum InscriptionPhotoContent: Equatable, Sendable {
    case photos([ResolvedInscriptionPhoto])
    case linkOnly(ResolvedPhotoLink)
    case none
}

/// Summary statistics computed once from a bundled `photos.json`.
public struct InscriptionPhotoSummary: Equatable, Sendable {
    public let version: String
    public let photoCount: Int
    public let inscriptionsWithPhotosCount: Int
    public let linksOnlyCount: Int
    public let remoteOnlyCount: Int
    public let licences: [String]

    public init(
        version: String,
        photoCount: Int,
        inscriptionsWithPhotosCount: Int,
        linksOnlyCount: Int,
        remoteOnlyCount: Int = 0,
        licences: [String]
    ) {
        self.version = version
        self.photoCount = photoCount
        self.inscriptionsWithPhotosCount = inscriptionsWithPhotosCount
        self.linksOnlyCount = linksOnlyCount
        self.remoteOnlyCount = remoteOnlyCount
        self.licences = licences
    }
}

/// Pure resolver mapping an `InscriptionResult.id` to local photos or an external link.
/// Never exposes or loads `remoteURL` image bytes.
public enum InscriptionPhotoResolver {
    public static func isSafeHTTPS(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && url.host != nil
    }

    public static func resolve(
        inscriptionID: String,
        in collection: InscriptionPhotos,
        fileExists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
    ) -> InscriptionPhotoContent {
        let rawPhotos = collection.photos(for: inscriptionID)
        var localPhotos: [ResolvedInscriptionPhoto] = []
        localPhotos.reserveCapacity(rawPhotos.count)

        for photo in rawPhotos {
            guard let fileURL = collection.fileURL(for: photo), fileExists(fileURL) else {
                continue
            }
            localPhotos.append(ResolvedInscriptionPhoto(photo: photo, fileURL: fileURL))
        }

        if !localPhotos.isEmpty {
            return .photos(localPhotos)
        }

        if let remoteOnly = rawPhotos.first(where: { $0.file == nil }), isSafeHTTPS(remoteOnly.sourceURL) {
            return .linkOnly(ResolvedPhotoLink(label: remoteOnly.sourceName, url: remoteOnly.sourceURL, reason: .notBundled))
        }

        if let link = collection.link(for: inscriptionID), isSafeHTTPS(link.url) {
            return .linkOnly(ResolvedPhotoLink(label: link.label, url: link.url, reason: .noOpenPhoto))
        }

        return .none
    }
}

/// Builds attributed captions and VoiceOver labels using `InscriptionPhoto.credit`.
public enum InscriptionPhotoCaptionBuilder {
    public static func linkNotice(for link: ResolvedPhotoLink) -> AttributedString {
        let lead: String
        switch link.reason {
        case .noOpenPhoto:
            lead = "We have no openly licensed photo of this find. "
        case .notBundled:
            lead = "The photo of this find is not in the app. "
        }
        var text = AttributedString(lead)
        var linkText = AttributedString("See its pictures at \(link.label)")
        linkText.link = link.url
        text.append(linkText)
        return text
    }

    public static func caption(for photo: InscriptionPhoto) -> AttributedString {
        var result = AttributedString()

        if photo.kind == .copy {
            result.append(AttributedString("Modern copy. "))
        }
        if !photo.alsoShows.isEmpty {
            let joined = photo.alsoShows.joined(separator: ", ")
            result.append(AttributedString("The picture also shows \(joined). "))
        }

        var creditText = AttributedString(photo.credit)
        if InscriptionPhotoResolver.isSafeHTTPS(photo.licenceURL),
           let range = creditText.range(of: photo.licence, options: .backwards) {
            creditText[range].link = photo.licenceURL
        }
        result.append(creditText)

        if InscriptionPhotoResolver.isSafeHTTPS(photo.sourceURL) {
            result.append(AttributedString(" "))
            var sourceLink = AttributedString("Source")
            sourceLink.link = photo.sourceURL
            result.append(sourceLink)
        }

        return result
    }

    public static func kindDescription(for photo: InscriptionPhoto) -> String {
        switch photo.kind {
        case .drawing:
            return "Drawing"
        case .copy:
            return "Photo of a modern copy"
        case .photo:
            return "Photo"
        }
    }

    public static func accessibilityLabel(
        signum: String,
        photo: InscriptionPhoto,
        index: Int? = nil,
        total: Int? = nil
    ) -> String {
        var parts: [String] = []
        parts.append("\(kindDescription(for: photo)) of \(signum)")
        if let index, let total, total > 1 {
            parts.append("\(index + 1) of \(total)")
        }
        if !photo.alsoShows.isEmpty {
            parts.append("The picture also shows \(photo.alsoShows.joined(separator: ", "))")
        }
        parts.append(photo.credit)
        return parts.joined(separator: ". ")
    }
}

/// Loads an optional offline `Photos` directory once off the main thread.
/// Missing or malformed collections never throw or block inscription screens.
public actor InscriptionPhotoStore {
    private let collection: InscriptionPhotos?
    public nonisolated let summary: InscriptionPhotoSummary?
    public nonisolated let firstLocalPhotoURLByID: [String: URL]
    public nonisolated let thumbnailURLByID: [String: URL]

    public init(
        collection: InscriptionPhotos?,
        summary: InscriptionPhotoSummary?,
        firstLocalPhotoURLByID: [String: URL] = [:],
        thumbnailURLByID: [String: URL] = [:]
    ) {
        self.collection = collection
        self.summary = summary
        self.firstLocalPhotoURLByID = firstLocalPhotoURLByID
        self.thumbnailURLByID = thumbnailURLByID
    }

    public static let empty = InscriptionPhotoStore(
        collection: nil,
        summary: nil,
        firstLocalPhotoURLByID: [:],
        thumbnailURLByID: [:]
    )

    public nonisolated func hasLocalPhoto(for inscriptionID: String) -> Bool {
        firstLocalPhotoURLByID[inscriptionID] != nil
    }

    public nonisolated func thumbnailURL(for inscriptionID: String) -> URL? {
        thumbnailURLByID[inscriptionID] ?? firstLocalPhotoURLByID[inscriptionID]
    }

    /// Loads `Photos` from a bundle subdirectory off the main thread.
    /// Always returns `.empty` on watchOS.
    public static func loadFromBundle(
        subdirectory: String? = "Photos",
        bundle: Bundle = .main
    ) -> InscriptionPhotoStore {
        #if os(watchOS)
        return .empty
        #else
        guard let subdirectory, !subdirectory.isEmpty else {
            return .empty
        }
        guard let folderURL = bundle.resourceURL?.appendingPathComponent(subdirectory, isDirectory: true) else {
            return .empty
        }
        return loadFromFolder(folderURL)
        #endif
    }

    /// Loads `Photos` from a directory URL. Returns `.empty` on any missing or broken file.
    public static func loadFromFolder(_ folderURL: URL) -> InscriptionPhotoStore {
        #if os(watchOS)
        return .empty
        #else
        let indexURL = folderURL.appendingPathComponent("photos.json")
        guard FileManager.default.fileExists(atPath: indexURL.path) else {
            return .empty
        }
        guard let collection = try? InscriptionPhotos(folder: folderURL),
              let data = try? Data(contentsOf: indexURL),
              let parsed = parseSummary(from: data, version: collection.version, folderURL: folderURL) else {
            return .empty
        }
        return InscriptionPhotoStore(
            collection: collection,
            summary: parsed.summary,
            firstLocalPhotoURLByID: parsed.firstLocalPhotoURLByID,
            thumbnailURLByID: parsed.thumbnailURLByID
        )
        #endif
    }

    public func content(for inscriptionID: String) -> InscriptionPhotoContent {
        guard let collection else { return .none }
        return InscriptionPhotoResolver.resolve(inscriptionID: inscriptionID, in: collection)
    }

    private struct RawIndex: Decodable {
        struct RawPhoto: Decodable {
            let file: String?
            let licence: String
        }
        struct RawThumb: Decodable {
            let file: String?
        }
        struct RawEntry: Decodable {
            let photos: [RawPhoto]
            let thumb: RawThumb?
            let link: InscriptionPhotoLink?
        }
        let inscriptions: [String: RawEntry]
    }

    private static func parseSummary(
        from data: Data,
        version: String,
        folderURL: URL
    ) -> (summary: InscriptionPhotoSummary, firstLocalPhotoURLByID: [String: URL], thumbnailURLByID: [String: URL])? {
        guard let decoded = try? JSONDecoder().decode(RawIndex.self, from: data) else {
            return nil
        }
        let fm = FileManager.default
        var photoCount = 0
        var inscriptionsWithPhotos = 0
        var linksOnly = 0
        var remoteOnly = 0
        var licences = Set<String>()
        var firstLocal: [String: URL] = [:]
        var thumbURLs: [String: URL] = [:]
        firstLocal.reserveCapacity(2700)
        thumbURLs.reserveCapacity(2700)

        for (insID, entry) in decoded.inscriptions {
            var localCount = 0
            var entryHasRemoteOnly = false
            for photo in entry.photos {
                guard let file = photo.file else {
                    entryHasRemoteOnly = true
                    remoteOnly += 1
                    continue
                }
                guard !file.contains("/"), !file.hasPrefix(".") else {
                    continue
                }
                let fileURL = folderURL.appendingPathComponent(file)
                if fm.fileExists(atPath: fileURL.path) {
                    if firstLocal[insID] == nil {
                        firstLocal[insID] = fileURL
                    }
                    localCount += 1
                    licences.insert(photo.licence)
                }
            }
            if localCount > 0,
               let tFile = entry.thumb?.file,
               tFile.hasPrefix("thumbs/"),
               !tFile.contains(".."),
               tFile.components(separatedBy: "/").count == 2 {
                let tURL = folderURL.appendingPathComponent(tFile)
                if fm.fileExists(atPath: tURL.path) {
                    thumbURLs[insID] = tURL
                }
            }
            if localCount > 0 {
                photoCount += localCount
                inscriptionsWithPhotos += 1
            } else if !entryHasRemoteOnly, entry.link != nil {
                linksOnly += 1
            }
        }

        let summary = InscriptionPhotoSummary(
            version: version,
            photoCount: photoCount,
            inscriptionsWithPhotosCount: inscriptionsWithPhotos,
            linksOnlyCount: linksOnly,
            remoteOnlyCount: remoteOnly,
            licences: licences.sorted()
        )
        return (summary, firstLocal, thumbURLs)
    }
}

#if !os(watchOS)
/// Bounded off-main-thread thumbnail decoder and cache using ImageIO so only
/// visible photos are decoded at their display size.
///
/// Decoding is serialized on a dedicated queue outside Swift Concurrency's
/// cooperative thread pool because concurrent ImageIO/VideoToolbox AV1 (AVIF)
/// decodes can deadlock inside `AV1SW.videodecoder` and starve cooperative workers.
public final class InscriptionPhotoImageCache: @unchecked Sendable {
    public static let shared = InscriptionPhotoImageCache(countLimit: 12, totalCostLimitBytes: 16 * 1024 * 1024)
    public static let thumbnailCache = InscriptionPhotoImageCache(countLimit: 120, totalCostLimitBytes: 24 * 1024 * 1024)

    private static let decodeQueue = DispatchQueue(
        label: "net.wurda.inscription-photo-decode",
        qos: .userInitiated
    )

    private final class DecodeRequestState: @unchecked Sendable {
        private let lock = NSLock()
        private var cancelled = false
        private var continuation: CheckedContinuation<CGImage?, Never>?

        func install(_ continuation: CheckedContinuation<CGImage?, Never>) -> Bool {
            lock.lock()
            if cancelled {
                lock.unlock()
                return false
            }
            self.continuation = continuation
            lock.unlock()
            return true
        }

        func isCancelled() -> Bool {
            lock.lock()
            let value = cancelled
            lock.unlock()
            return value
        }

        func cancel() {
            lock.lock()
            cancelled = true
            let pending = continuation
            continuation = nil
            lock.unlock()
            pending?.resume(returning: nil)
        }

        func complete(with image: CGImage?) {
            lock.lock()
            let pending = continuation
            continuation = nil
            lock.unlock()
            pending?.resume(returning: image)
        }
    }

    private let cache = NSCache<NSString, CGImage>()

    public init(countLimit: Int = 12, totalCostLimitBytes: Int = 16 * 1024 * 1024) {
        cache.countLimit = countLimit
        cache.totalCostLimit = totalCostLimitBytes
    }

    /// Rounds requested pixel size to multiples of 64 to keep row thumbnails crisp
    /// while reducing redundant cache entries across minor resizes.
    public static func bucketedPixelSize(_ requested: CGFloat) -> Int {
        let clamped = max(64, min(Int(ceil(requested)), 2400))
        return ((clamped + 63) / 64) * 64
    }

    /// Decodes a thumbnail serially on the dedicated background queue off the
    /// Swift Concurrency cooperative pool. Cancellation resolves immediately and
    /// skips queued disk/ImageIO work.
    public static func decodeThumbnailOffMainThread(at url: URL, maxPixelSize: Int) async -> CGImage? {
        if Task.isCancelled {
            return nil
        }
        let state = DecodeRequestState()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard state.install(continuation) else {
                    continuation.resume(returning: nil)
                    return
                }
                decodeQueue.async {
                    guard !state.isCancelled() else {
                        state.complete(with: nil)
                        return
                    }
                    let image = Self.decodeThumbnail(at: url, maxPixelSize: maxPixelSize)
                    state.complete(with: image)
                }
            }
        } onCancel: {
            state.cancel()
        }
    }

    public func cachedImage(for fileURL: URL, maxPixelSize: Int) -> CGImage? {
        let bucket = Self.bucketedPixelSize(CGFloat(maxPixelSize))
        let key = "\(fileURL.path)#\(bucket)" as NSString
        return cache.object(forKey: key)
    }

    public func image(for fileURL: URL, maxPixelSize: Int) async -> CGImage? {
        if Task.isCancelled {
            return nil
        }
        let bucket = Self.bucketedPixelSize(CGFloat(maxPixelSize))
        let key = "\(fileURL.path)#\(bucket)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        let decoded = await Self.decodeThumbnailOffMainThread(at: fileURL, maxPixelSize: bucket)

        guard !Task.isCancelled, let decoded else {
            return nil
        }
        let cost = decoded.bytesPerRow * decoded.height
        cache.setObject(decoded, forKey: key, cost: cost)
        return decoded
    }

    public func clear() {
        cache.removeAllObjects()
    }

    public static func decodeThumbnail(at url: URL, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(64, maxPixelSize),
        ]
        guard let rawImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        // Materialize on the serial decode queue to detach the CGImage from ImageIO's
        // lazy IIOImageProviderInfo backing. Otherwise, AVIF/HEIF thumbnails can still
        // defer decoding until Core Animation / com.apple.SwiftUI.prepare-image calls
        // copyIOSurface concurrently across threads and deadlock inside AV1SW.videodecoder.
        return materializeBitmap(rawImage) ?? rawImage
    }

    private static func materializeBitmap(_ image: CGImage) -> CGImage? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else {
            return nil
        }
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let alphaInfo: CGImageAlphaInfo
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast:
            alphaInfo = .noneSkipFirst
        default:
            alphaInfo = .premultipliedFirst
        }
        let bitmapInfo = alphaInfo.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }
}
#endif
