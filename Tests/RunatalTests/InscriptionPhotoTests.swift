// Adapted from wurda-dictionary-ui 2.1.1 (MIT License, Copyright (c) 2026 Wurda contributors).

import Foundation
import Wurda
import XCTest

#if !os(watchOS)
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
#endif

final class InscriptionPhotoTests: XCTestCase {
    private func makeTempFolder() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("runatal-photos-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func writeJSON(_ object: String, to folder: URL) throws {
        try Data(object.utf8).write(to: folder.appendingPathComponent("photos.json"))
    }

    private func makeFixtureCollection(in folder: URL) throws -> InscriptionPhotos {
        let files = ["dr-42-1.webp", "n-kj72-1.webp", "n-kj72-2.webp", "n-kj72-3.webp", "dr-12-1.webp", "dr-draw-1.webp"]
        for name in files {
            try Data([0x01, 0x02]).write(to: folder.appendingPathComponent(name))
        }

        let json = """
        {
          "format_version": 1,
          "version": "2026.12.28-2",
          "counts": {"photos": 6, "inscriptions_with_photos": 4, "links": 1},
          "inscriptions": {
            "dr-42": {
              "signum": "DR 42",
              "photos": [{
                "file": "dr-42-1.webp", "remote_url": null, "width": 600, "height": 800,
                "bytes": 2, "sha256": "00", "kind": "photo", "caption": "Jelling 2",
                "creator": "Photographer One", "institution": "Nationalmuseet",
                "licence": "CC BY-SA 4.0", "licence_url": "https://creativecommons.org/licenses/by-sa/4.0/",
                "source_name": "National Museum of Denmark", "source_url": "https://samlinger.natmus.dk/do/asset/1",
                "changes": "resized", "also_shows": []
              }],
              "link": null
            },
            "n-kj72": {
              "signum": "N KJ72",
              "photos": [
                {
                  "file": "n-kj72-1.webp", "remote_url": null, "width": 750, "height": 1000,
                  "bytes": 2, "sha256": "01", "kind": "photo", "caption": "Tune I",
                  "creator": "Creator A", "institution": null,
                  "licence": "CC BY-SA 2.5", "licence_url": "https://creativecommons.org/licenses/by-sa/2.5/",
                  "source_name": "Wikimedia Commons", "source_url": "https://commons.wikimedia.org/wiki/File:1.JPG",
                  "changes": "resized", "also_shows": []
                },
                {
                  "file": "n-kj72-2.webp", "remote_url": null, "width": 750, "height": 1000,
                  "bytes": 2, "sha256": "02", "kind": "photo", "caption": "Tune II",
                  "creator": "Creator A", "institution": null,
                  "licence": "CC BY-SA 2.5", "licence_url": "https://creativecommons.org/licenses/by-sa/2.5/",
                  "source_name": "Wikimedia Commons", "source_url": "https://commons.wikimedia.org/wiki/File:2.JPG",
                  "changes": "resized", "also_shows": []
                },
                {
                  "file": "n-kj72-3.webp", "remote_url": null, "width": 750, "height": 1000,
                  "bytes": 2, "sha256": "03", "kind": "photo", "caption": "Tune detail",
                  "creator": "Creator A", "institution": null,
                  "licence": "CC BY-SA 2.5", "licence_url": "https://creativecommons.org/licenses/by-sa/2.5/",
                  "source_name": "Wikimedia Commons", "source_url": "https://commons.wikimedia.org/wiki/File:3.JPG",
                  "changes": "resized", "also_shows": ["N KJ73"]
                }
              ],
              "link": null
            },
            "dr-12": {
              "signum": "DR 12",
              "photos": [{
                "file": "dr-12-1.webp", "remote_url": null, "width": 1000, "height": 667,
                "bytes": 2, "sha256": "04", "kind": "copy", "caption": "Horn copy",
                "creator": "Photographer Two", "institution": "Nationalmuseet",
                "licence": "CC BY-SA 4.0", "licence_url": "https://creativecommons.org/licenses/by-sa/4.0/",
                "source_name": "National Museum of Denmark", "source_url": "https://samlinger.natmus.dk/do/asset/14770",
                "changes": "resized", "also_shows": []
              }],
              "link": null
            },
            "dr-draw": {
              "signum": "DR 126",
              "photos": [{
                "file": "dr-draw-1.webp", "remote_url": null, "width": 573, "height": 800,
                "bytes": 2, "sha256": "05", "kind": "drawing", "caption": "Drawing",
                "creator": null, "institution": null,
                "licence": "Public Domain Mark 1.0", "licence_url": "https://creativecommons.org/publicdomain/mark/1.0/",
                "source_name": "National Museum of Denmark", "source_url": "https://samlinger.natmus.dk/do/asset/99",
                "changes": "cropped and resized", "also_shows": []
              }],
              "link": null
            },
            "og-136": {
              "signum": "Ög 136",
              "photos": [],
              "link": {"label": "Swedish National Heritage Board", "url": "https://pub.raa.se/dokumentation/84b1b47e"}
            },
            "u-933": {
              "signum": "U 933",
              "photos": [{
                "file": null,
                "remote_url": "https://upload.wikimedia.org/wikipedia/commons/1/13/U933.jpg",
                "width": 231, "height": 435, "bytes": 0, "sha256": null,
                "kind": "photo", "caption": "U933", "creator": "Contributor",
                "institution": null, "licence": "CC BY-SA 3.0",
                "licence_url": "https://creativecommons.org/licenses/by-sa/3.0/",
                "source_name": "Wikimedia Commons",
                "source_url": "https://commons.wikimedia.org/wiki/File:U933.jpg",
                "changes": "unchanged", "also_shows": []
              }],
              "link": null
            },
            "missing-file": {
              "signum": "X 1",
              "photos": [{
                "file": "does-not-exist.webp", "remote_url": null, "width": 600, "height": 600,
                "bytes": 2, "sha256": "06", "kind": "photo", "caption": null,
                "creator": "Creator M", "institution": null,
                "licence": "CC0 1.0", "licence_url": "https://creativecommons.org/publicdomain/zero/1.0/",
                "source_name": "Wikimedia Commons", "source_url": "https://commons.wikimedia.org/wiki/File:Missing.jpg",
                "changes": "resized", "also_shows": []
              }],
              "link": null
            }
          }
        }
        """
        try writeJSON(json, to: folder)
        return try InscriptionPhotos(folder: folder)
    }

    func testResolveCases() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let collection = try makeFixtureCollection(in: folder)

        if case .photos(let one) = InscriptionPhotoResolver.resolve(inscriptionID: "dr-42", in: collection) {
            XCTAssertEqual(one.count, 1)
            XCTAssertEqual(one[0].fileURL.lastPathComponent, "dr-42-1.webp")
        } else {
            XCTFail("Expected 1 photo for dr-42")
        }

        if case .photos(let three) = InscriptionPhotoResolver.resolve(inscriptionID: "n-kj72", in: collection) {
            XCTAssertEqual(three.count, 3)
            XCTAssertEqual(three.map(\.id), ["n-kj72-1.webp", "n-kj72-2.webp", "n-kj72-3.webp"])
        } else {
            XCTFail("Expected 3 photos for n-kj72")
        }

        if case .linkOnly(let link) = InscriptionPhotoResolver.resolve(inscriptionID: "og-136", in: collection) {
            XCTAssertEqual(link.label, "Swedish National Heritage Board")
            XCTAssertEqual(link.url.absoluteString, "https://pub.raa.se/dokumentation/84b1b47e")
            XCTAssertEqual(link.reason, .noOpenPhoto)
        } else {
            XCTFail("Expected linkOnly for og-136")
        }

        if case .linkOnly(let link) = InscriptionPhotoResolver.resolve(inscriptionID: "u-933", in: collection) {
            XCTAssertEqual(link.label, "Wikimedia Commons")
            XCTAssertEqual(link.url.absoluteString, "https://commons.wikimedia.org/wiki/File:U933.jpg")
            XCTAssertEqual(link.reason, .notBundled)
        } else {
            XCTFail("Expected linkOnly with sourceURL for remote-only u-933")
        }

        XCTAssertEqual(InscriptionPhotoResolver.resolve(inscriptionID: "missing-file", in: collection), .none)
        XCTAssertEqual(InscriptionPhotoResolver.resolve(inscriptionID: "g-1", in: collection), .none)
        XCTAssertEqual(InscriptionPhotoResolver.resolve(inscriptionID: "DR 42", in: collection), .none)
    }

    func testMissingOrBrokenFolder() async throws {
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("runatal-missing-\(UUID().uuidString)", isDirectory: true)
        let missingStore = InscriptionPhotoStore.loadFromFolder(missing)
        XCTAssertNil(missingStore.summary)
        let missingContent = await missingStore.content(for: "dr-42")
        XCTAssertEqual(missingContent, .none)

        let broken = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: broken) }
        try Data("not-json".utf8).write(to: broken.appendingPathComponent("photos.json"))
        let brokenStore = InscriptionPhotoStore.loadFromFolder(broken)
        XCTAssertNil(brokenStore.summary)
        let brokenContent = await brokenStore.content(for: "dr-42")
        XCTAssertEqual(brokenContent, .none)
    }

    func testStoreSummaryCounts() async throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try makeFixtureCollection(in: folder)

        let store = InscriptionPhotoStore.loadFromFolder(folder)
        let summary = try XCTUnwrap(store.summary)
        XCTAssertEqual(summary.version, "2026.12.28-2")
        XCTAssertEqual(summary.photoCount, 6)
        XCTAssertEqual(summary.inscriptionsWithPhotosCount, 4)
        XCTAssertEqual(summary.linksOnlyCount, 1)
        XCTAssertEqual(summary.licences, ["CC BY-SA 2.5", "CC BY-SA 4.0", "Public Domain Mark 1.0"])
        if case .photos(let list) = await store.content(for: "dr-42") {
            XCTAssertEqual(list.count, 1)
        } else {
            XCTFail("Expected loaded store to resolve dr-42")
        }
    }

    func testCaptionAndAccessibilityFormatting() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let collection = try makeFixtureCollection(in: folder)

        let copyPhoto = try XCTUnwrap(collection.photos(for: "dr-12").first)
        let copyCaption = InscriptionPhotoCaptionBuilder.caption(for: copyPhoto)
        let copyText = String(copyCaption.characters)
        XCTAssertTrue(copyText.contains("Modern copy."))
        XCTAssertTrue(copyText.contains(copyPhoto.credit))
        XCTAssertTrue(copyText.contains("Source"))
        let copyLinks = copyCaption.runs.compactMap(\.link)
        XCTAssertTrue(copyLinks.contains(copyPhoto.licenceURL))
        XCTAssertTrue(copyLinks.contains(copyPhoto.sourceURL))
        XCTAssertTrue(
            InscriptionPhotoCaptionBuilder.accessibilityLabel(signum: "DR 12", photo: copyPhoto)
                .contains("Photo of a modern copy of DR 12")
        )

        let drawingPhoto = try XCTUnwrap(collection.photos(for: "dr-draw").first)
        let drawingCaption = InscriptionPhotoCaptionBuilder.caption(for: drawingPhoto)
        let drawingText = String(drawingCaption.characters)
        XCTAssertTrue(drawingText.contains("Drawing:"))
        XCTAssertTrue(drawingText.contains("cropped and resized"))
        let drawingLinks = drawingCaption.runs.compactMap(\.link)
        XCTAssertTrue(drawingLinks.contains(drawingPhoto.licenceURL))
        XCTAssertTrue(drawingLinks.contains(drawingPhoto.sourceURL))
        XCTAssertTrue(
            InscriptionPhotoCaptionBuilder.accessibilityLabel(signum: "DR 126", photo: drawingPhoto)
                .contains("Drawing of DR 126")
        )

        let alsoShowsPhoto = try XCTUnwrap(collection.photos(for: "n-kj72").last)
        let alsoCaption = InscriptionPhotoCaptionBuilder.caption(for: alsoShowsPhoto)
        XCTAssertTrue(String(alsoCaption.characters).contains("The picture also shows N KJ73."))
        let alsoA11y = InscriptionPhotoCaptionBuilder.accessibilityLabel(
            signum: "N KJ72",
            photo: alsoShowsPhoto,
            index: 2,
            total: 3
        )
        XCTAssertTrue(alsoA11y.contains("3 of 3"))
        XCTAssertTrue(alsoA11y.contains("N KJ73"))
    }

    func testLinkNoticeWording() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let collection = try makeFixtureCollection(in: folder)

        guard case .linkOnly(let og136) = InscriptionPhotoResolver.resolve(inscriptionID: "og-136", in: collection) else {
            XCTFail("Expected linkOnly for og-136")
            return
        }
        let og136Notice = InscriptionPhotoCaptionBuilder.linkNotice(for: og136)
        XCTAssertEqual(
            String(og136Notice.characters),
            "We have no openly licensed photo of this find. See its pictures at Swedish National Heritage Board"
        )
        XCTAssertEqual(og136Notice.runs.compactMap(\.link), [URL(string: "https://pub.raa.se/dokumentation/84b1b47e")!])

        guard case .linkOnly(let u933) = InscriptionPhotoResolver.resolve(inscriptionID: "u-933", in: collection) else {
            XCTFail("Expected linkOnly for u-933")
            return
        }
        let u933Notice = InscriptionPhotoCaptionBuilder.linkNotice(for: u933)
        let u933Text = String(u933Notice.characters)
        XCTAssertEqual(u933Text, "The photo of this find is not in the app. See its pictures at Wikimedia Commons")
        XCTAssertFalse(u933Text.contains("We have no openly licensed photo of this find"))
        XCTAssertEqual(u933Notice.runs.compactMap(\.link), [URL(string: "https://commons.wikimedia.org/wiki/File:U933.jpg")!])
    }

    #if !os(watchOS)
    func testImageCacheDownsamples() async throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let fileURL = folder.appendingPathComponent("sample.png")

        let width = 800
        let height = 400
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let ctx = try XCTUnwrap(CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.setFillColor(red: 0.4, green: 0.3, blue: 0.2, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(ctx.makeImage())
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(
            fileURL as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        ))
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))

        let cache = InscriptionPhotoImageCache(countLimit: 4, totalCostLimitBytes: 4 * 1024 * 1024)
        let maybeDecoded = await cache.image(for: fileURL, maxPixelSize: 256)
        let decoded = try XCTUnwrap(maybeDecoded)
        XCTAssertLessThanOrEqual(max(decoded.width, decoded.height), 256)
    }

    func testStoreBundledPhotoIDsAndThumbnails() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let thumbsDir = folder.appendingPathComponent("thumbs", isDirectory: true)
        try FileManager.default.createDirectory(at: thumbsDir, withIntermediateDirectories: true)

        try Data([0x01]).write(to: folder.appendingPathComponent("dr-42-1.webp"))
        try Data([0x02]).write(to: thumbsDir.appendingPathComponent("dr-42.webp"))
        try Data([0x03]).write(to: folder.appendingPathComponent("dr-draw-1.webp"))
        // Intentionally omit thumbs/dr-draw.webp (missing thumb file).
        try Data([0x04]).write(to: folder.appendingPathComponent("dr-legacy-1.webp"))
        try Data([0x05]).write(to: folder.appendingPathComponent("bad-thumb-1.webp"))
        try Data([0x06]).write(to: thumbsDir.appendingPathComponent("secret.webp"))

        let json = """
        {
          "format_version": 1,
          "version": "2026.12.28-2",
          "counts": {"photos": 4, "inscriptions_with_photos": 4, "links": 0, "thumbs": 2},
          "inscriptions": {
            "dr-42": {
              "signum": "DR 42",
              "photos": [{
                "file": "dr-42-1.webp", "remote_url": null, "width": 600, "height": 800,
                "kind": "photo", "licence": "CC BY-SA 4.0",
                "licence_url": "https://creativecommons.org/licenses/by-sa/4.0/",
                "source_name": "National Museum of Denmark",
                "source_url": "https://samlinger.natmus.dk/do/asset/1",
                "changes": "resized", "also_shows": []
              }],
              "link": null,
              "thumb": {"file": "thumbs/dr-42.webp"}
            },
            "dr-draw": {
              "signum": "DR 126",
              "photos": [{
                "file": "dr-draw-1.webp", "remote_url": null, "width": 500, "height": 700,
                "kind": "drawing", "licence": "Public Domain Mark 1.0",
                "licence_url": "https://creativecommons.org/publicdomain/mark/1.0/",
                "source_name": "National Museum of Denmark",
                "source_url": "https://samlinger.natmus.dk/do/asset/2",
                "changes": "resized", "also_shows": []
              }],
              "link": null,
              "thumb": {"file": "thumbs/dr-draw.webp"}
            },
            "dr-legacy": {
              "signum": "DR 1",
              "photos": [{
                "file": "dr-legacy-1.webp", "remote_url": null, "width": 500, "height": 500,
                "kind": "photo", "licence": "CC0 1.0",
                "licence_url": "https://creativecommons.org/publicdomain/zero/1.0/",
                "source_name": "National Museum of Denmark",
                "source_url": "https://samlinger.natmus.dk/do/asset/3",
                "changes": "resized", "also_shows": []
              }],
              "link": null
            },
            "bad-thumb": {
              "signum": "X 2",
              "photos": [{
                "file": "bad-thumb-1.webp", "remote_url": null, "width": 500, "height": 500,
                "kind": "photo", "licence": "CC0 1.0",
                "licence_url": "https://creativecommons.org/publicdomain/zero/1.0/",
                "source_name": "National Museum of Denmark",
                "source_url": "https://samlinger.natmus.dk/do/asset/4",
                "changes": "resized", "also_shows": []
              }],
              "link": null,
              "thumb": {"file": "thumbs/../dr-42-1.webp"}
            },
            "nested-thumb": {
              "signum": "X 3",
              "photos": [],
              "link": null,
              "thumb": {"file": "thumbs/sub/secret.webp"}
            },
            "u-933": {
              "signum": "U 933",
              "photos": [{
                "file": null, "remote_url": "https://upload.wikimedia.org/wikipedia/commons/1/13/U933.jpg",
                "width": 231, "height": 435, "kind": "photo", "licence": "CC BY-SA 3.0",
                "licence_url": "https://creativecommons.org/licenses/by-sa/3.0/",
                "source_name": "Wikimedia Commons",
                "source_url": "https://commons.wikimedia.org/wiki/File:U933.jpg",
                "changes": "unchanged", "also_shows": []
              }],
              "link": null,
              "thumb": {"file": "thumbs/dr-42.webp"}
            }
          }
        }
        """
        try writeJSON(json, to: folder)
        let store = InscriptionPhotoStore.loadFromFolder(folder)

        XCTAssertTrue(store.hasLocalPhoto(for: "dr-42"))
        XCTAssertEqual(store.thumbnailURL(for: "dr-42")?.lastPathComponent, "dr-42.webp")
        XCTAssertEqual(store.thumbnailURL(for: "dr-42")?.deletingLastPathComponent().lastPathComponent, "thumbs")

        // Missing thumb falls back to first local photo URL.
        XCTAssertEqual(store.thumbnailURL(for: "dr-draw")?.lastPathComponent, "dr-draw-1.webp")
        XCTAssertEqual(store.thumbnailURL(for: "dr-legacy")?.lastPathComponent, "dr-legacy-1.webp")

        // Path traversal and nested paths must be rejected from thumbnailURLByID.
        XCTAssertNil(store.thumbnailURLByID["bad-thumb"])
        XCTAssertNil(store.thumbnailURLByID["nested-thumb"])
        XCTAssertEqual(store.thumbnailURL(for: "bad-thumb")?.lastPathComponent, "bad-thumb-1.webp")
        XCTAssertNil(store.thumbnailURL(for: "nested-thumb"))

        // Remote-only entry has no local photo and must not return a thumbnail URL.
        XCTAssertFalse(store.hasLocalPhoto(for: "u-933"))
        XCTAssertNil(store.thumbnailURL(for: "u-933"))
    }

    func testThumbnailCacheIndependentFromPageCache() async throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let fileURL = folder.appendingPathComponent("thumb-source.png")

        let width = 300
        let height = 300
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let ctx = try XCTUnwrap(CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.setFillColor(red: 0.2, green: 0.5, blue: 0.7, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(ctx.makeImage())
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(
            fileURL as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        ))
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))

        let pageCache = InscriptionPhotoImageCache(countLimit: 4, totalCostLimitBytes: 4 * 1024 * 1024)
        let thumbCache = InscriptionPhotoImageCache(countLimit: 10, totalCostLimitBytes: 2 * 1024 * 1024)
        pageCache.clear()
        thumbCache.clear()

        let pageDecoded = await pageCache.image(for: fileURL, maxPixelSize: 256)
        let pageCG = try XCTUnwrap(pageDecoded)
        XCTAssertLessThanOrEqual(max(pageCG.width, pageCG.height), 256)

        let thumbDecoded = await thumbCache.image(for: fileURL, maxPixelSize: 132)
        let thumbCG = try XCTUnwrap(thumbDecoded)
        XCTAssertLessThanOrEqual(max(thumbCG.width, thumbCG.height), 192)
        XCTAssertNotNil(thumbCache.cachedImage(for: fileURL, maxPixelSize: 132))

        pageCache.clear()
        XCTAssertNotNil(thumbCache.cachedImage(for: fileURL, maxPixelSize: 132))

        thumbCache.clear()
        XCTAssertNil(thumbCache.cachedImage(for: fileURL, maxPixelSize: 132))
    }

    func testThumbnailConcurrentFanOutAndCancellation() async throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }

        var urls: [URL] = []
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        for idx in 0..<20 {
            let fileURL = folder.appendingPathComponent("fanout-\(idx).png")
            let ctx = try XCTUnwrap(CGContext(
                data: nil,
                width: 200,
                height: 200,
                bitsPerComponent: 8,
                bytesPerRow: 200 * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))
            ctx.setFillColor(red: CGFloat(idx) / 20.0, green: 0.4, blue: 0.6, alpha: 1.0)
            ctx.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
            let image = try XCTUnwrap(ctx.makeImage())
            let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(
                fileURL as CFURL,
                UTType.png.identifier as CFString,
                1,
                nil
            ))
            CGImageDestinationAddImage(dest, image, nil)
            XCTAssertTrue(CGImageDestinationFinalize(dest))
            urls.append(fileURL)
        }

        let thumbCache = InscriptionPhotoImageCache(countLimit: 32, totalCostLimitBytes: 8 * 1024 * 1024)
        let decodedCount = await withTaskGroup(of: Bool.self) { group in
            for url in urls {
                group.addTask {
                    await thumbCache.image(for: url, maxPixelSize: 144) != nil
                }
            }
            var ok = 0
            for await success in group where success {
                ok += 1
            }
            return ok
        }
        XCTAssertEqual(decodedCount, 20)

        let cancelURL = urls[0]
        let freshCache = InscriptionPhotoImageCache(countLimit: 4, totalCostLimitBytes: 1024 * 1024)
        let cancelledResult = await Task { () -> CGImage? in
            withUnsafeCurrentTask { $0?.cancel() }
            return await freshCache.image(for: cancelURL, maxPixelSize: 144)
        }.value
        XCTAssertNil(cancelledResult)
    }

    func testPhotoViewerGestureDecisions() {
        let size = CGSize(width: 400, height: 800)

        // Zoomed state always pans regardless of direction or speed.
        for scale: CGFloat in [1.05, 2.0, 4.0] {
            XCTAssertTrue(PhotoViewerGestureDecider.isZoomed(scale))
            XCTAssertEqual(
                PhotoViewerGestureDecider.lockAxis(
                    translation: CGSize(width: -160, height: 0),
                    zoomScale: scale,
                    photoCount: 3,
                    currentAxis: .undecided
                ),
                .panZoomed
            )
            XCTAssertEqual(
                PhotoViewerGestureDecider.lockAxis(
                    translation: CGSize(width: 0, height: 220),
                    zoomScale: scale,
                    photoCount: 3,
                    currentAxis: .undecided
                ),
                .panZoomed
            )
            XCTAssertEqual(
                PhotoViewerGestureDecider.decideOutcome(
                    PhotoViewerGestureMetrics(
                        translation: CGSize(width: -180, height: 260),
                        velocity: CGSize(width: -900, height: 1200),
                        containerSize: size,
                        zoomScale: scale,
                        currentIndex: 1,
                        photoCount: 3,
                        lockedAxis: .horizontal
                    )
                ),
                .moveZoomed
            )
        }

        // Unzoomed axis locking and deadzone.
        XCTAssertFalse(PhotoViewerGestureDecider.isZoomed(1.0))
        XCTAssertFalse(PhotoViewerGestureDecider.isZoomed(1.01))
        XCTAssertEqual(
            PhotoViewerGestureDecider.lockAxis(
                translation: CGSize(width: 3, height: 4),
                zoomScale: 1.0,
                photoCount: 3,
                currentAxis: .undecided
            ),
            .undecided
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.lockAxis(
                translation: CGSize(width: -24, height: 6),
                zoomScale: 1.0,
                photoCount: 3,
                currentAxis: .undecided
            ),
            .horizontal
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.lockAxis(
                translation: CGSize(width: 6, height: 30),
                zoomScale: 1.0,
                photoCount: 3,
                currentAxis: .undecided
            ),
            .verticalDown
        )
        // Upward drag never locks to dismiss.
        XCTAssertEqual(
            PhotoViewerGestureDecider.lockAxis(
                translation: CGSize(width: 4, height: -40),
                zoomScale: 1.0,
                photoCount: 3,
                currentAxis: .undecided
            ),
            .undecided
        )
        // Locked axis stays sticky.
        XCTAssertEqual(
            PhotoViewerGestureDecider.lockAxis(
                translation: CGSize(width: 0, height: 200),
                zoomScale: 1.0,
                photoCount: 3,
                currentAxis: .horizontal
            ),
            .horizontal
        )
        // Single photo sideways locks horizontal and springs back (never closes).
        XCTAssertEqual(
            PhotoViewerGestureDecider.lockAxis(
                translation: CGSize(width: -40, height: 5),
                zoomScale: 1.0,
                photoCount: 1,
                currentAxis: .undecided
            ),
            .horizontal
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: -180, height: 10),
                    velocity: CGSize(width: -800, height: 0),
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 0,
                    photoCount: 1,
                    lockedAxis: .horizontal
                )
            ),
            .springBack
        )

        // Horizontal paging: long drag, fast flick, short drag, edge bounce.
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: -120, height: 0),
                    velocity: .zero,
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 0,
                    photoCount: 3,
                    lockedAxis: .horizontal
                )
            ),
            .nextPhoto
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: -36, height: 0),
                    velocity: CGSize(width: -750, height: 0),
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 1,
                    photoCount: 3,
                    lockedAxis: .horizontal
                )
            ),
            .nextPhoto
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: 120, height: 0),
                    velocity: .zero,
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 2,
                    photoCount: 3,
                    lockedAxis: .horizontal
                )
            ),
            .previousPhoto
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: 32, height: 0),
                    velocity: CGSize(width: 680, height: 0),
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 1,
                    photoCount: 3,
                    lockedAxis: .horizontal
                )
            ),
            .previousPhoto
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: -40, height: 0),
                    velocity: CGSize(width: -80, height: 0),
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 0,
                    photoCount: 3,
                    lockedAxis: .horizontal
                )
            ),
            .springBack
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: 180, height: 0),
                    velocity: CGSize(width: 900, height: 0),
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 0,
                    photoCount: 3,
                    lockedAxis: .horizontal
                )
            ),
            .springBack
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: -180, height: 0),
                    velocity: CGSize(width: -900, height: 0),
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 2,
                    photoCount: 3,
                    lockedAxis: .horizontal
                )
            ),
            .springBack
        )

        // Vertical dismiss: long pull, fast flick, single photo, short pull, reversed flick.
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: 0, height: 180),
                    velocity: .zero,
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 0,
                    photoCount: 3,
                    lockedAxis: .verticalDown
                )
            ),
            .closeViewer
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: 0, height: 180),
                    velocity: .zero,
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 0,
                    photoCount: 1,
                    lockedAxis: .verticalDown
                )
            ),
            .closeViewer
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: 0, height: 48),
                    velocity: CGSize(width: 0, height: 850),
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 0,
                    photoCount: 1,
                    lockedAxis: .verticalDown
                )
            ),
            .closeViewer
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: 0, height: 60),
                    velocity: CGSize(width: 0, height: 120),
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 0,
                    photoCount: 3,
                    lockedAxis: .verticalDown
                )
            ),
            .springBack
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideOutcome(
                PhotoViewerGestureMetrics(
                    translation: CGSize(width: 0, height: 160),
                    velocity: CGSize(width: 0, height: -400),
                    containerSize: size,
                    zoomScale: 1.0,
                    currentIndex: 0,
                    photoCount: 3,
                    lockedAxis: .verticalDown
                )
            ),
            .springBack
        )

        // Rubber-band and backdrop fade helpers.
        XCTAssertEqual(
            PhotoViewerGestureDecider.horizontalDisplayOffset(
                translationX: -120,
                containerWidth: 400,
                currentIndex: 0,
                photoCount: 3
            ),
            -120
        )
        let edgeOffset = PhotoViewerGestureDecider.horizontalDisplayOffset(
            translationX: 120,
            containerWidth: 400,
            currentIndex: 0,
            photoCount: 3
        )
        XCTAssertGreaterThan(edgeOffset, 0)
        XCTAssertLessThan(edgeOffset, 120)
        XCTAssertEqual(PhotoViewerGestureDecider.dismissBackdropOpacity(translationY: 0, containerHeight: 800), 1.0)
        let midFade = PhotoViewerGestureDecider.dismissBackdropOpacity(translationY: 180, containerHeight: 800)
        XCTAssertGreaterThan(midFade, 0.0)
        XCTAssertLessThan(midFade, 1.0)
        XCTAssertEqual(PhotoViewerGestureDecider.dismissBackdropOpacity(translationY: 500, containerHeight: 800), 0.0)

        // macOS trackpad swipe decisions.
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideMacTrackpadSwipe(
                accumulatedDeltaX: -90,
                accumulatedDeltaY: 10,
                zoomScale: 1.0,
                currentIndex: 0,
                photoCount: 3
            ),
            .nextPhoto
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideMacTrackpadSwipe(
                accumulatedDeltaX: 90,
                accumulatedDeltaY: 10,
                zoomScale: 1.0,
                currentIndex: 2,
                photoCount: 3
            ),
            .previousPhoto
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideMacTrackpadSwipe(
                accumulatedDeltaX: -90,
                accumulatedDeltaY: 0,
                zoomScale: 2.0,
                currentIndex: 0,
                photoCount: 3
            ),
            .moveZoomed
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideMacTrackpadSwipe(
                accumulatedDeltaX: 90,
                accumulatedDeltaY: 0,
                zoomScale: 1.0,
                currentIndex: 0,
                photoCount: 3
            ),
            .springBack
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideMacTrackpadSwipe(
                accumulatedDeltaX: -90,
                accumulatedDeltaY: 0,
                zoomScale: 1.0,
                currentIndex: 2,
                photoCount: 3
            ),
            .springBack
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideMacTrackpadSwipe(
                accumulatedDeltaX: -30,
                accumulatedDeltaY: 0,
                zoomScale: 1.0,
                currentIndex: 1,
                photoCount: 3
            ),
            .springBack
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideMacTrackpadSwipe(
                accumulatedDeltaX: -80,
                accumulatedDeltaY: 100,
                zoomScale: 1.0,
                currentIndex: 1,
                photoCount: 3
            ),
            .springBack
        )
        XCTAssertEqual(
            PhotoViewerGestureDecider.decideMacTrackpadSwipe(
                accumulatedDeltaX: -120,
                accumulatedDeltaY: 0,
                zoomScale: 1.0,
                currentIndex: 0,
                photoCount: 1
            ),
            .springBack
        )
    }

    func testDecodeThumbnailMaterializesBitmap() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }

        let width = 64
        let height = 48
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            XCTFail("Failed to allocate synthetic bitmap context")
            return
        }
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.7, alpha: 1.0))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        guard let synthetic = context.makeImage() else {
            XCTFail("Failed to render synthetic CGImage")
            return
        }

        let fileURL = folder.appendingPathComponent("synthetic.png")
        guard let destination = CGImageDestinationCreateWithURL(
            fileURL as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            XCTFail("Failed to create CGImageDestination")
            return
        }
        CGImageDestinationAddImage(destination, synthetic, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))

        guard let decoded = InscriptionPhotoImageCache.decodeThumbnail(at: fileURL, maxPixelSize: 64) else {
            XCTFail("decodeThumbnail returned nil for synthetic PNG")
            return
        }

        XCTAssertGreaterThan(decoded.width, 0)
        XCTAssertLessThanOrEqual(decoded.width, 64)
        XCTAssertGreaterThan(decoded.height, 0)
        XCTAssertLessThanOrEqual(decoded.height, 64)
        XCTAssertEqual(decoded.bitsPerComponent, 8)
        let data = decoded.dataProvider?.data as Data?
        XCTAssertGreaterThanOrEqual(data?.count ?? 0, decoded.bytesPerRow * decoded.height)
    }
    #endif
}
