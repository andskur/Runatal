import CoreText
import Foundation
import Wurda
import WurdaDesign
import WurdaMapUI
import XCTest

final class RunatalDataTests: XCTestCase {
    private static func makeEngine() throws -> RunatalEngine {
        guard let dir = ProcessInfo.processInfo.environment["RUNATAL_PACKS_DIR"] else {
            if ProcessInfo.processInfo.environment["CI"] != nil {
                XCTFail("RUNATAL_PACKS_DIR must be set in CI")
            }
            throw XCTSkip("RUNATAL_PACKS_DIR not set")
        }
        let base = URL(fileURLWithPath: dir)
        let items = try FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: nil)
        let rl = items.first { $0.lastPathComponent.hasPrefix("wurda-rune-lore-") && $0.pathExtension == "wpk" }
        let ins = items
            .filter { $0.lastPathComponent.hasPrefix("wurda-inscriptions-") && $0.pathExtension == "wpk" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        return try RunatalEngine.open(runeLoreURL: rl, inscriptionURLs: ins, requireSignedRuneLore: true)
    }

    @MainActor
    private static func makeStore(withPhotos: Bool = false) throws -> RunatalStore {
        let engine = try makeEngine()
        let store = RunatalStore()
        var photoURL: URL?
        if withPhotos, let pDir = ProcessInfo.processInfo.environment["RUNATAL_PHOTOS_DIR"] {
            photoURL = URL(fileURLWithPath: pDir)
        }
        try store.configure(with: engine, photoFolderURL: photoURL)
        return store
    }

    @MainActor
    func testFehuHasNamesAllFourPoemsAndThreeKennings() throws {
        let store = try Self.makeStore()
        let elder = try XCTUnwrap(store.runeBlock(for: "elder.fehu"))
        let younger = try XCTUnwrap(store.runeBlock(for: "yf-lb.fe"))
        let anglo = try XCTUnwrap(store.runeBlock(for: "fu.feoh"))

        XCTAssertEqual(RunatalStore.primaryName(for: elder), "*fehu")
        XCTAssertEqual(RunatalStore.primaryName(for: younger), "fé")
        XCTAssertEqual(RunatalStore.primaryName(for: anglo), "feoh")

        let poemIds = Set(younger.stanzas.map(\.poemId) + anglo.stanzas.map(\.poemId))
        XCTAssertTrue(poemIds.contains("old-english"))
        XCTAssertTrue(poemIds.contains("norwegian"))
        XCTAssertTrue(poemIds.contains("icelandic"))
        XCTAssertTrue(poemIds.contains("swedish"))

        let kennings = younger.kennings.filter { $0.kind == "kenning" }.map(\.normalised)
        XCTAssertEqual(kennings, ["frænda róg", "flæðar viti", "grafseiðs gata"])
    }

    @MainActor
    func testPerthoHasCompetingExplanations() throws {
        let store = try Self.makeStore()
        let pertho = try XCTUnwrap(store.runeBlock(for: "elder.pertho"))
        let explanations = pertho.meaning?.competingExplanations ?? []
        XCTAssertGreaterThanOrEqual(explanations.count, 2)
        for exp in explanations {
            XCTAssertFalse(exp.proposal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(exp.proposedBy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    @MainActor
    func testDagazHasNoYoungerPartner() throws {
        let store = try Self.makeStore()
        let dagaz = try XCTUnwrap(store.runeBlock(for: "elder.dagaz"))
        let links = store.allResolvedLinks(for: dagaz)
        XCTAssertFalse(links.contains { $0.scriptId.hasPrefix("younger-futhark") })
        XCTAssertTrue(links.contains { $0.letterId == "fu.daeg" })
    }

    @MainActor
    func testOtherAlphabetsFollowsLongBranchFromShortTwigStavelessAndMedieval() throws {
        let store = try Self.makeStore()

        // Short-twig, staveless, and medieval `fé` must reach both Elder `*fehu` and Anglo-Saxon `feoh`.
        for id in ["yf-st.fe", "yf-sl.fe", "med.fe"] {
            let blk = try XCTUnwrap(store.runeBlock(for: id), "missing block \(id)")
            let other = store.otherAlphabetLinks(for: blk)
            let ids = Set(other.map(\.letterId))
            XCTAssertTrue(ids.contains("elder.fehu"), "\(id) did not reach elder.fehu via long-branch")
            XCTAssertTrue(ids.contains("fu.feoh"), "\(id) did not reach fu.feoh via long-branch")
        }

        // `þurs` must reach `*þurisaz` and `þorn`.
        for id in ["yf-st.thurs", "yf-sl.thurs", "med.thurs"] {
            let blk = try XCTUnwrap(store.runeBlock(for: id))
            let ids = Set(store.otherAlphabetLinks(for: blk).map(\.letterId))
            XCTAssertTrue(ids.contains("elder.thurisaz"), "\(id) did not reach elder.thurisaz")
            XCTAssertTrue(ids.contains("fu.thorn"), "\(id) did not reach fu.thorn")
        }

        // `áss` / medieval `óss` must reach `*ansuz` and its Anglo-Saxon split (`ōs`, `æsċ`, `āc`).
        for id in ["yf-st.ass", "yf-sl.ass", "med.os"] {
            let blk = try XCTUnwrap(store.runeBlock(for: id))
            let ids = Set(store.otherAlphabetLinks(for: blk).map(\.letterId))
            XCTAssertTrue(ids.contains("elder.ansuz"), "\(id) did not reach elder.ansuz")
            XCTAssertTrue(ids.contains("fu.os"), "\(id) did not reach fu.os")
            XCTAssertTrue(ids.contains("fu.aesc"), "\(id) did not reach fu.aesc")
            XCTAssertTrue(ids.contains("fu.ac"), "\(id) did not reach fu.ac")
        }

        // `ýr` must reach both `*ī(h)waz` (`name`) and `*algiz` (`sign`).
        for id in ["yf-st.yr", "yf-sl.yr", "med.yr"] {
            let blk = try XCTUnwrap(store.runeBlock(for: id))
            let ids = Set(store.otherAlphabetLinks(for: blk).map(\.letterId))
            XCTAssertTrue(ids.contains("elder.eihwaz"), "\(id) did not reach elder.eihwaz")
            XCTAssertTrue(ids.contains("elder.algiz"), "\(id) did not reach elder.algiz")
        }
    }

    @MainActor
    func testNA104LinksToExpectedSixRunesInOrder() throws {
        let store = try Self.makeStore()
        XCTAssertNotNil(store.inscriptionsById["n-a104"])
        XCTAssertEqual(InscriptionsFormatting.featuredTitles["n-a104"], "Bø church")
        XCTAssertEqual(InscriptionsFormatting.featuredTitles["g-88"], "Kylver stone")
        XCTAssertEqual(InscriptionsFormatting.featuredTitles["og-178"], "Vadstena bracteate")
        XCTAssertEqual(InscriptionsFormatting.proposedReadings["n-a104"], "Guðrún")
        let names = store.na104Kennings.map(\.runeName)
        XCTAssertEqual(names, ["kaun", "úr", "þurs", "reið", "úr", "nauðr"])
        XCTAssertFalse(store.icelandicParallels.isEmpty)
    }

    @MainActor
    func testAllSixPacksLoadedAndFiltersMatchWebsiteRules() throws {
        let store = try Self.makeStore(withPhotos: true)
        let counts = InscriptionsCatalog.countByAge(store.allInscriptions)
        XCTAssertGreaterThan(store.allInscriptions.count, 6500)
        XCTAssertGreaterThan(counts[.early, default: 0], 400)
        XCTAssertGreaterThan(counts[.viking, default: 0], 3000)
        XCTAssertGreaterThan(counts[.medieval, default: 0], 2500)
        XCTAssertGreaterThan(counts[.angloSaxon, default: 0], 80)

        // Verify corpus-to-age mapping matches wurda-web/src/lib/inscriptionsFilter.ts
        XCTAssertEqual(InscriptionAgeFilter.age(forCorpus: "scandinavia"), .early)
        XCTAssertEqual(InscriptionAgeFilter.age(forCorpus: "continental"), .early)
        XCTAssertEqual(InscriptionAgeFilter.age(forCorpus: "viking-age"), .viking)
        XCTAssertEqual(InscriptionAgeFilter.age(forCorpus: "medieval"), .medieval)
        XCTAssertEqual(InscriptionAgeFilter.age(forCorpus: "gotland-medieval"), .medieval)
        XCTAssertEqual(InscriptionAgeFilter.age(forCorpus: "old-english"), .angloSaxon)
        XCTAssertNil(InscriptionAgeFilter.age(forCorpus: "unknown-corpus"))

        // Verify region grouping matches wurda-web/src/lib/inscriptionsFilter.ts
        XCTAssertEqual(InscriptionRegionFilter.region(corpus: "viking-age", countryCode: "SE"), .sweden)
        XCTAssertEqual(InscriptionRegionFilter.region(corpus: "viking-age", countryCode: "DK"), .denmark)
        XCTAssertEqual(InscriptionRegionFilter.region(corpus: "viking-age", countryCode: "NO"), .norway)
        XCTAssertEqual(InscriptionRegionFilter.region(corpus: "old-english", countryCode: "GB"), .britishIsles)
        XCTAssertEqual(InscriptionRegionFilter.region(corpus: "viking-age", countryCode: "IM"), .britishIsles)
        XCTAssertEqual(InscriptionRegionFilter.region(corpus: "medieval", countryCode: "GL"), .northAtlantic)
        XCTAssertEqual(InscriptionRegionFilter.region(corpus: "continental", countryCode: "PL"), .germany)
        XCTAssertEqual(InscriptionRegionFilter.region(corpus: "viking-age", countryCode: "NL"), .germany)
        XCTAssertEqual(InscriptionRegionFilter.region(corpus: "viking-age", countryCode: "RU"), .other)
        XCTAssertEqual(InscriptionRegionFilter.region(corpus: "viking-age", countryCode: nil), .other)

        // Natural signum ordering: DR 42 comes before DR 207
        let dr42Idx = try XCTUnwrap(store.allInscriptions.firstIndex(where: { $0.id == "dr-42" }))
        let dr207Idx = try XCTUnwrap(store.allInscriptions.firstIndex(where: { $0.id == "dr-207" }))
        XCTAssertLessThan(dr42Idx, dr207Idx)

        // Search by place, signum, and text
        let jelling = InscriptionsCatalog.filter(store.allInscriptions, query: "Jelling", age: .all, region: .all, withPhotoOnly: false)
        XCTAssertTrue(jelling.contains(where: { $0.id == "dr-42" }))

        let g88 = InscriptionsCatalog.filter(store.allInscriptions, query: "G 88", age: .early, region: .sweden, withPhotoOnly: false)
        XCTAssertTrue(g88.contains(where: { $0.id == "g-88" }))

        // Rune pages keep their links to inscriptions (med.kaun -> n-a104, etc.)
        let kaunLinks = store.inscriptionsMentioning(letterId: "med.kaun")
        XCTAssertTrue(kaunLinks.contains(where: { $0.id == "n-a104" }), "Expected n-a104 link on med.kaun")
        let allRuneLinkedCount = store.runeBlocksById.values.reduce(0) { $0 + $1.inscriptions.count }
        XCTAssertGreaterThan(allRuneLinkedCount, 0)
        print("COUNTS total=\(store.allInscriptions.count) early=\(counts[.early, default: 0]) viking=\(counts[.viking, default: 0]) medieval=\(counts[.medieval, default: 0]) anglo=\(counts[.angloSaxon, default: 0]) runeLinks=\(allRuneLinkedCount)")
    }

    @MainActor
    func testPlaceholderClassificationAndNoRunesReasons() throws {
        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: "runestone"), .stone)
        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: "stick"), .woodBone)
        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: "bracteate"), .metal)
        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: "coin"), .metal)
        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: "brooch"), .metal)
        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: "spindle whorl", materialEn: "soapstone"), .stone)
        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: "spindle whorl", materialEn: "bone"), .woodBone)
        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: "Piece of slate shaped like a knife"), .stone)
        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: nil), .other)

        XCTAssertEqual(InscriptionsFormatting.formatNoRunesReason("contains_latin_letters"), "Carved in Latin letters.")
        XCTAssertEqual(InscriptionsFormatting.formatNoRunesReason("frisian_or_non_elder_futhark_runes"), "Uses runes outside the Elder Futhark.")
        XCTAssertEqual(InscriptionsFormatting.formatNoRunesReason("letter_without_rune"), "The reading has a letter with no known rune.")
        XCTAssertEqual(InscriptionsFormatting.formatNoRunesReason("no_certain_runes"), "No rune is read with certainty.")
        XCTAssertEqual(InscriptionsFormatting.formatNoRunesReason("rune_shapes_disputed"), "The rune shapes are disputed.")
        XCTAssertEqual(InscriptionsFormatting.formatNoRunesReason(nil), "No readable runes.")

        let store = try Self.makeStore(withPhotos: true)
        let og136 = try XCTUnwrap(store.inscriptionsById["og-136"])
        XCTAssertEqual(og136.placeholderKind, .stone)
        let n611 = try XCTUnwrap(store.inscriptionsById["n-611"])
        XCTAssertEqual(n611.placeholderKind, .woodBone)
        let nb13 = try XCTUnwrap(store.inscriptionsById["n-b13"])
        XCTAssertEqual(nb13.placeholderKind, .woodBone)
        let og178 = try XCTUnwrap(store.inscriptionsById["og-178"])
        XCTAssertEqual(og178.placeholderKind, .metal)

        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: "spindle whorl"), .woodBone)
        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: "lance shaft"), .woodBone)
        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: "stave church graffiti"), .woodBone)
        XCTAssertEqual(InscriptionPlaceholderKind.classify(objectTypeEn: "graffiti", materialTypeEn: "wood"), .woodBone)

        var missingRunes = 0
        for item in store.allInscriptions {
            if item.runesText == nil {
                missingRunes += 1
                let reason = try XCTUnwrap(item.noRunesReason, "missing noRunesReason for \(item.id)")
                XCTAssertFalse(reason.isEmpty, "empty noRunesReason for \(item.id)")
            }
        }
        print("NO_RUNES_COUNT=\(missingRunes) TOTAL=\(store.allInscriptions.count)")
        XCTAssertEqual(missingRunes, 230)

        // Verify background material enrichment makes every photo-less list row match its detail page.
        let wurda = try XCTUnwrap(store.engine?.wurda)
        let overrides = InscriptionsCatalog.placeholderOverrides(for: store.allInscriptions, using: wurda)
        var listVsDetailMismatch = 0
        for item in store.allInscriptions where !item.hasPhoto {
            let det = try XCTUnwrap(try? wurda.inscription(item.id))
            let listKind = overrides[item.id] ?? item.placeholderKind
            let detKind = InscriptionPlaceholderKind.classify(
                objectTypeEn: det.object.objectTypeEn,
                materialEn: det.object.materialEn,
                materialTypeEn: det.object.materialTypeEn
            )
            if listKind != detKind {
                listVsDetailMismatch += 1
            }
        }
        XCTAssertEqual(listVsDetailMismatch, 0, "Expected zero list-vs-detail placeholder mismatches after enrichment")
        print("PLACEHOLDER_OVERRIDES=\(overrides.count) MISMATCHES=\(listVsDetailMismatch)")
    }

    @MainActor
    func testFontGlyphCoverageAcrossAllInscriptions() throws {
        let store = try Self.makeStore()
        let bundle = Bundle.main

        // Locate bundled fonts in the repo tree or app bundle.
        func findFontURL(named fileName: String) -> URL? {
            let root = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
            let roots = [
                root.appendingPathComponent("Shared/Resources"),
                root.appendingPathComponent("Keyboard/Resources"),
                root.appendingPathComponent("Resources/Fonts"),
            ]
            for dir in roots {
                let url = dir.appendingPathComponent(fileName)
                if FileManager.default.fileExists(atPath: url.path) { return url }
            }
            if let resourceRoot = bundle.resourceURL {
                let enumerator = FileManager.default.enumerator(at: resourceRoot, includingPropertiesForKeys: nil)
                while let next = enumerator?.nextObject() as? URL {
                    if next.lastPathComponent == fileName { return next }
                }
            }
            return nil
        }

        func makeCTFont(at url: URL) throws -> CTFont {
            let data = try Data(contentsOf: url)
            let provider = try XCTUnwrap(CGDataProvider(data: data as CFData))
            let cgFont = try XCTUnwrap(CGFont(provider))
            return CTFontCreateWithGraphicsFont(cgFont, 24, nil, nil)
        }

        func missingScalars(in font: CTFont, from scalars: Set<Unicode.Scalar>) -> [(String, String, Int)] {
            var missing: [(String, String, Int)] = []
            for scalar in scalars.sorted() {
                if scalar.properties.isWhitespace || scalar.value == 0x200D { continue }
                let str = String(scalar)
                var chars = Array(str.utf16)
                var glyphs = [CGGlyph](repeating: 0, count: chars.count)
                let ok = CTFontGetGlyphsForCharacters(font, &chars, &glyphs, chars.count)
                if !ok || glyphs.contains(0) {
                    missing.append((String(format: "U+%04X", scalar.value), str, Int(scalar.value)))
                }
            }
            return missing
        }

        var regularScalars: Set<Unicode.Scalar> = []
        var stavelessScalars: Set<Unicode.Scalar> = []
        for item in store.allInscriptions {
            guard let runes = item.runesText else { continue }
            if item.isStaveless {
                for s in StavelessFont.displayText(runes).unicodeScalars { stavelessScalars.insert(s) }
            } else {
                for s in runes.unicodeScalars { regularScalars.insert(s) }
            }
        }

        let stavelessURL = try XCTUnwrap(findFontURL(named: "BabelStoneRunicStaveless.ttf"), "Missing BabelStoneRunicStaveless.ttf")
        let stavelessFont = try makeCTFont(at: stavelessURL)
        let missingSL = missingScalars(in: stavelessFont, from: stavelessScalars)
        print("FONT_CHECK BabelStoneRunicStaveless scalars=\(stavelessScalars.count) missing=\(missingSL.map { "\($0.0)(\($0.1))" }.joined(separator: ","))")
        // Known fallback glyphs: punctuation and non-staveless runic forms rendered via system/Noto fallback.
        XCTAssertEqual(
            Set(missingSL.map(\.0)),
            Set(["U+00A4", "U+00D7", "U+00F7", "U+16A4", "U+16B5", "U+16BC", "U+16C2", "U+16CB", "U+2026"])
        )

        let wurdaURL = try XCTUnwrap(findFontURL(named: "WurdaRunes-Regular.ttf"), "Missing WurdaRunes-Regular.ttf")
        let wurdaFont = try makeCTFont(at: wurdaURL)
        let missingWurda = missingScalars(in: wurdaFont, from: regularScalars)
        print("FONT_CHECK WurdaRunes scalars=\(regularScalars.count) missing=\(missingWurda.map { "\($0.0)(\($0.1))" }.joined(separator: ","))")

        let notoURL = try XCTUnwrap(findFontURL(named: "NotoSansRunic-Regular.ttf"), "Missing NotoSansRunic-Regular.ttf")
        let notoFont = try makeCTFont(at: notoURL)
        let missingNoto = missingScalars(in: notoFont, from: regularScalars)
        print("FONT_CHECK NotoSansRunic scalars=\(regularScalars.count) missing=\(missingNoto.map { "\($0.0)(\($0.1))" }.joined(separator: ","))")
        // Zero missing runic signs across Wurda Runes + Noto Sans Runic fallback; only U+00A4 (¤) falls back beyond Noto.
        XCTAssertEqual(Set(missingNoto.map(\.0)), Set(["U+00A4"]))
        // Verify every scalar missing from Wurda Runes (except non-runic signs beyond Noto) is covered by Noto Sans Runic.
        let wurdaMissingRunicOnly = Set(missingWurda.filter { (0x16A0...0x16FF).contains($0.2) }.map(\.0))
        print("FONT_CHECK WurdaRunes missing runic (covered by Noto)=\(wurdaMissingRunicOnly.sorted().joined(separator: ","))")
        XCTAssertTrue(wurdaMissingRunicOnly.isDisjoint(with: Set(missingNoto.map(\.0))))
    }

    @MainActor
    func testPhotoStoreLoadsRealCollectionAndCaptionRules() async throws {
        guard let pDir = ProcessInfo.processInfo.environment["RUNATAL_PHOTOS_DIR"] else {
            if ProcessInfo.processInfo.environment["CI"] != nil {
                XCTFail("RUNATAL_PHOTOS_DIR must be set in CI")
            }
            throw XCTSkip("RUNATAL_PHOTOS_DIR not set")
        }
        let photoStore = InscriptionPhotoStore.loadFromFolder(URL(fileURLWithPath: pDir))
        let summary = try XCTUnwrap(photoStore.summary)
        XCTAssertEqual(summary.version, "2026.12.28-2")
        XCTAssertEqual(summary.photoCount, 2723)
        XCTAssertEqual(summary.inscriptionsWithPhotosCount, 2666)
        XCTAssertEqual(summary.linksOnlyCount, 3983)
        XCTAssertEqual(summary.remoteOnlyCount, 6)

        // DR 42 has a local photo with credit mentioning "resized" and a bundled thumbnail.
        let dr42Thumb = try XCTUnwrap(photoStore.thumbnailURL(for: "dr-42"))
        XCTAssertEqual(dr42Thumb.deletingLastPathComponent().lastPathComponent, "thumbs")
        XCTAssertTrue(FileManager.default.fileExists(atPath: dr42Thumb.path))

        let dr42Content = await photoStore.content(for: "dr-42")
        guard case .photos(let dr42Photos) = dr42Content, let first = dr42Photos.first else {
            XCTFail("Expected local photo for dr-42")
            return
        }
        XCTAssertTrue(first.photo.changes.contains("resized"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.fileURL.path))
        let captionString = String(InscriptionPhotoCaptionBuilder.caption(for: first.photo).characters)
        XCTAssertTrue(captionString.contains("resized"))
        XCTAssertTrue(captionString.contains("Source"))

        // Remote-only Wikimedia photo (u-933) must NOT say "no openly licensed photo"
        let u933Content = await photoStore.content(for: "u-933")
        guard case .linkOnly(let u933Link) = u933Content else {
            XCTFail("Expected .linkOnly(.notBundled) for u-933")
            return
        }
        XCTAssertEqual(u933Link.reason, .notBundled)
        let u933Notice = String(InscriptionPhotoCaptionBuilder.linkNotice(for: u933Link).characters)
        XCTAssertFalse(u933Notice.lowercased().contains("no openly licensed photo"))
        XCTAssertTrue(u933Notice.contains("not in the app"))

        // Verify an inscription with multiple photos exists and resolves all local files
        let nkj72 = await photoStore.content(for: "n-kj72")
        if case .photos(let items) = nkj72 {
            XCTAssertGreaterThanOrEqual(items.count, 2)
        }
    }

    @MainActor
    func testApprovedTranslationsHaveNoUnreviewedStatusAndNordicAnimismKeepsCredit() throws {
        let store = try Self.makeStore()
        XCTAssertEqual(store.poemSummaries.count, 5)
        for (_, poem) in store.loadedPoems {
            for st in poem.stanzas {
                if let en = st.translations["en"] {
                    XCTAssertNotEqual(en.status, "unreviewed_wurda_translation", "unreviewed stanza \(st.id)")
                    if poem.id == "swedish" {
                        XCTAssertEqual(en.status, "third_party_permission")
                        XCTAssertNotNil(en.credit)
                        XCTAssertNotNil(en.sourceUrl)
                    }
                }
            }
        }
    }

    @MainActor
    func testWriteAndReadAcrossAllThreeLanguages() throws {
        let store = try Self.makeStore()
        let pg = try store.write(text: "wulfaz", language: .protoGermanic)
        XCTAssertEqual(pg.primary.text, "ᚹᚢᛚᚠᚨᛉ")
        let on = try store.write(text: "konungr", language: .oldNorse)
        XCTAssertFalse(on.primary.text.isEmpty)
        XCTAssertEqual(on.variants.count, 3)
        for v in on.variants {
            XCTAssertFalse(v.result.text.isEmpty, "empty variant \(v.label)")
        }
        let oe = try store.write(text: "beorn", language: .oldEnglish)
        XCTAssertFalse(oe.primary.text.isEmpty)
        let readBack = try store.read(runes: "ᚹᚢᛚᚠᚨᛉ", language: .protoGermanic)
        XCTAssertFalse(readBack.transliteration.isEmpty)
    }

    func testKeyboardTablesMatchEngineScriptsAndRequiredAlternates() throws {
        let engine = try Self.makeEngine()
        let scripts = try engine.wurda.scripts()
        let byId = Dictionary(uniqueKeysWithValues: scripts.map { ($0.id, $0) })

        let mappings: [(scriptId: String, keys: [RuneKey])] = [
            ("elder-futhark", RuneKeyboardTables.elder),
            ("younger-futhark.long-branch", RuneKeyboardTables.youngerLongBranch),
            ("younger-futhark.short-twig", RuneKeyboardTables.youngerShortTwig),
            ("medieval-runes", RuneKeyboardTables.medieval),
            ("anglo-frisian-futhorc", RuneKeyboardTables.angloSaxon),
        ]

        for (scriptId, keys) in mappings {
            let script = try XCTUnwrap(byId[scriptId], "missing script \(scriptId)")
            XCTAssertEqual(keys.count, script.letters.count, "count mismatch for \(scriptId)")
            for (key, letter) in zip(keys, script.letters) {
                XCTAssertEqual(key.id, letter.id, "id mismatch in \(scriptId)")
                XCTAssertEqual(key.rune, letter.char ?? "", "rune mismatch for \(letter.id)")
                XCTAssertEqual(key.latin, letter.translit, "translit mismatch for \(letter.id)")
            }
        }

        // Staveless is intentionally left out of the keyboard.
        XCTAssertFalse(RuneKeyboardRow.allCases.map(\.rawValue).contains("staveless"))

        // Ensure description-only runes fall back to their description name instead of a bare translit glyph.
        let angloById = Dictionary(uniqueKeysWithValues: RuneKeyboardTables.angloSaxon.map { ($0.id, $0) })
        let cealc = try XCTUnwrap(angloById["fu.cealc"])
        XCTAssertNotEqual(cealc.spokenName, cealc.latin)
    }

    func testEveryKeyboardKeyAndItsForms() throws {
        let expectedElder: [(String, [String])] = [
            ("ᚠ", []), ("ᚢ", []), ("ᚦ", []), ("ᚨ", ["ᛡ"]),
            ("ᚱ", []), ("ᚲ", ["ᚴ"]), ("ᚷ", []), ("ᚹ", []),
            ("ᚺ", ["ᚻ"]), ("ᚾ", []), ("ᛁ", []), ("ᛃ", []),
            ("ᛇ", []), ("ᛈ", []), ("ᛉ", ["ᛣ", "ᛯ"]), ("ᛊ", ["ᛋ"]),
            ("ᛏ", []), ("ᛒ", []), ("ᛖ", []), ("ᛗ", []),
            ("ᛚ", []), ("ᛜ", ["ᛝ"]), ("ᛟ", []), ("ᛞ", []),
        ]
        XCTAssertEqual(RuneKeyboardTables.elder.count, expectedElder.count)
        for (key, expected) in zip(RuneKeyboardTables.elder, expectedElder) {
            XCTAssertEqual(key.rune, expected.0, "Elder rune mismatch for \(key.id)")
            XCTAssertEqual(key.alternates, expected.1, "Elder forms mismatch for \(key.id) (\(key.rune))")
        }

        let expectedYoungerLB: [(String, [String])] = [
            ("ᚠ", []), ("ᚢ", []), ("ᚦ", []), ("ᚬ", ["ᚭ"]),
            ("ᚱ", []), ("ᚴ", []),
            ("ᚼ", ["ᚽ"]), ("ᚾ", ["ᚿ"]), ("ᛁ", []), ("ᛅ", ["ᛆ"]), ("ᛋ", ["ᛌ"]),
            ("ᛏ", ["ᛐ"]), ("ᛒ", ["ᛓ"]), ("ᛘ", ["ᛙ"]), ("ᛚ", []), ("ᛦ", ["ᛧ"]),
        ]
        XCTAssertEqual(RuneKeyboardTables.youngerLongBranch.count, expectedYoungerLB.count)
        for (key, expected) in zip(RuneKeyboardTables.youngerLongBranch, expectedYoungerLB) {
            XCTAssertEqual(key.rune, expected.0, "Younger LB rune mismatch for \(key.id)")
            XCTAssertEqual(key.alternates, expected.1, "Younger LB forms mismatch for \(key.id) (\(key.rune))")
        }

        let expectedYoungerST: [(String, [String])] = [
            ("ᚠ", []), ("ᚢ", []), ("ᚦ", []), ("ᚭ", ["ᚬ"]),
            ("ᚱ", []), ("ᚴ", []),
            ("ᚽ", ["ᚼ"]), ("ᚿ", ["ᚾ"]), ("ᛁ", []), ("ᛆ", ["ᛅ"]), ("ᛌ", ["ᛋ"]),
            ("ᛐ", ["ᛏ"]), ("ᛓ", ["ᛒ"]), ("ᛙ", ["ᛘ"]), ("ᛚ", []), ("ᛧ", ["ᛦ"]),
        ]
        XCTAssertEqual(RuneKeyboardTables.youngerShortTwig.count, expectedYoungerST.count)
        for (key, expected) in zip(RuneKeyboardTables.youngerShortTwig, expectedYoungerST) {
            XCTAssertEqual(key.rune, expected.0, "Younger ST rune mismatch for \(key.id)")
            XCTAssertEqual(key.alternates, expected.1, "Younger ST forms mismatch for \(key.id) (\(key.rune))")
        }

        XCTAssertEqual(RuneKeyboardTables.medieval.count, 29)
        for key in RuneKeyboardTables.medieval {
            XCTAssertEqual(key.alternates, [], "Medieval forms mismatch for \(key.id)")
        }

        let expectedAngloAlts: [String: [String]] = [
            "fu.haegl": ["ᚺ"],
            "fu.ger": ["ᛄ"],
        ]
        XCTAssertEqual(RuneKeyboardTables.angloSaxon.count, 31)
        for key in RuneKeyboardTables.angloSaxon {
            XCTAssertEqual(key.alternates, expectedAngloAlts[key.id] ?? [], "Anglo-Saxon forms mismatch for \(key.id)")
        }
    }

    func testKeyboardRowSplitsAndConstantHeightAcrossAllSwitches() throws {
        XCTAssertEqual(RuneKeyboardRow.elder.rows().map(\.count), [8, 8, 8])
        XCTAssertEqual(RuneKeyboardRow.younger.rows(youngerForm: .longBranch).map(\.count), [6, 5, 5])
        XCTAssertEqual(RuneKeyboardRow.younger.rows(youngerForm: .shortTwig).map(\.count), [6, 5, 5])
        XCTAssertEqual(RuneKeyboardRow.medieval.rows().map(\.count), [10, 10, 9])
        XCTAssertEqual(RuneKeyboardRow.angloSaxon.rows().map(\.count), [11, 10, 10])

        let viewports = [
            KeyboardViewport(width: 375, isPad: false, isLandscape: false, isCompactWidth: true),
            KeyboardViewport(width: 402, isPad: false, isLandscape: false, isCompactWidth: true),
            KeyboardViewport(width: 874, isPad: false, isLandscape: true, isCompactWidth: true),
            KeyboardViewport(width: 1032, isPad: true, isLandscape: false, isCompactWidth: false),
            KeyboardViewport(width: 1376, isPad: true, isLandscape: true, isCompactWidth: false),
        ]

        for vp in viewports {
            let expectedHeight = RuneKeyboardMetrics.height(for: vp)
            for row in RuneKeyboardRow.allCases {
                let forms: [RuneKeyboardYoungerForm] = (row == .younger) ? RuneKeyboardYoungerForm.allCases : [.longBranch]
                for form in forms {
                    for showLatin in [true, false] {
                        let layout = RuneKeyboardLayout.compute(
                            viewport: vp,
                            row: row,
                            youngerForm: form,
                            showLatin: showLatin,
                            needsGlobeKey: true
                        )
                        XCTAssertEqual(layout.bounds.height, expectedHeight, "height changed for \(row) \(form) latin=\(showLatin)")
                        XCTAssertEqual(layout.runeKeys.count, row.keys(youngerForm: form).count)
                        XCTAssertEqual(Set(layout.runeKeys.map(\.rowIndex)), [0, 1, 2], "must always have 3 rows for \(row)")
                        for pk in layout.runeKeys {
                            XCTAssertTrue(layout.bounds.contains(pk.frame), "key \(pk.key.id) clipped on \(vp.width)x\(expectedHeight)")
                            let bubble = layout.bubbleFrame(for: pk.frame)
                            XCTAssertTrue(layout.bounds.contains(bubble), "bubble clipped for \(pk.key.id) on \(vp.width)x\(expectedHeight)")
                            if !pk.key.alternates.isEmpty {
                                let geom = layout.alternatesGeometry(for: pk.frame, optionCount: 1 + pk.key.alternates.count)
                                XCTAssertTrue(layout.bounds.contains(geom.container), "alternates clipped for \(pk.key.id) on \(vp.width)x\(expectedHeight)")
                            }
                        }
                    }
                }
            }
        }

        // Verify iPhone SE (375 pt) key widths across all 4 alphabets.
        let se = KeyboardViewport(width: 375, isPad: false, isLandscape: false, isCompactWidth: true)
        for row in RuneKeyboardRow.allCases {
            let layout = RuneKeyboardLayout.compute(viewport: se, row: row, youngerForm: .longBranch, showLatin: true, needsGlobeKey: true)
            let minVisual = layout.runeKeys.map(\.frame.width).min() ?? 0
            let minHit = layout.runeKeys.map(\.hitFrame.width).min() ?? 0
            XCTAssertGreaterThanOrEqual(minVisual, 29.0, "\(row.title) visual width too small on SE: \(minVisual)")
            XCTAssertGreaterThanOrEqual(minHit, 33.0, "\(row.title) hit width too small on SE: \(minHit)")
        }
    }

    @MainActor
    func testOpenRuneDrivesPhoneNavigationPathAndHandlesIndirectScripts() throws {
        let store = try Self.makeStore()
        let initialScript = store.selectedScriptTab
        let initialForm = store.youngerForm

        // Opening a rune from a link stays in the current tab and does not change
        // the Runes list's selected alphabet or Younger form.
        store.selectedTab = .runes
        store.openRune(letterId: "med.kaun")
        XCTAssertEqual(store.selectedTab, .runes)
        XCTAssertEqual(store.runesPath, [.rune(letterId: "med.kaun")])
        XCTAssertEqual(store.selectedScriptTab, initialScript)
        XCTAssertEqual(store.youngerForm, initialForm)

        store.openRune(letterId: "elder.fehu")
        XCTAssertEqual(store.runesPath, [.rune(letterId: "med.kaun"), .rune(letterId: "elder.fehu")])
        XCTAssertEqual(store.selectedScriptTab, initialScript)

        store.openRune(letterId: "yf-sl.fe")
        XCTAssertEqual(store.runesPath.last, .rune(letterId: "yf-sl.fe"))
        XCTAssertEqual(store.selectedScriptTab, initialScript)
        XCTAssertEqual(store.youngerForm, initialForm)

        // Opening a poem stays in the same tab (runes), not switching to poems.
        store.openPoem(id: "icelandic", stanzaId: "icelandic.1")
        XCTAssertEqual(store.selectedTab, .runes)
        XCTAssertEqual(store.runesPath.last, .poem(id: "icelandic", stanzaId: "icelandic.1"))
    }

    @MainActor
    func testNavigationChainBackThreeTimesAcrossAllTabsAndWideLayout() throws {
        let store = try Self.makeStore()
        let chain: [AppRoute] = [
            .rune(letterId: "elder.fehu"),
            .poem(id: "icelandic", stanzaId: "icelandic.1"),
            .rune(letterId: "elder.fehu"),
            .inscription(id: "dr-42"),
        ]

        // Compact layout: test from every tab, including Write and More.
        store.isWideLayoutActive = false
        for tab in AppTab.allCases {
            store.selectedTab = tab
            store.popToRoot(for: tab)
            store.openRune(letterId: "elder.fehu")
            store.openPoem(id: "icelandic", stanzaId: "icelandic.1")
            store.openRune(letterId: "elder.fehu")
            store.openInscription(id: "dr-42")

            XCTAssertEqual(store.selectedTab, tab, "Link switched tab away from \(tab)")
            XCTAssertEqual(store.path(for: tab), chain, "Unexpected chain on tab \(tab)")

            // Go back three times checking each page (same rune appears twice in chain).
            XCTAssertTrue(store.goBack(isSplitLayout: false))
            XCTAssertEqual(store.path(for: tab).last, .rune(letterId: "elder.fehu"))
            XCTAssertTrue(store.goBack(isSplitLayout: false))
            XCTAssertEqual(store.path(for: tab).last, .poem(id: "icelandic", stanzaId: "icelandic.1"))
            XCTAssertTrue(store.goBack(isSplitLayout: false))
            XCTAssertEqual(store.path(for: tab).last, .rune(letterId: "elder.fehu"))
            XCTAssertTrue(store.goBack(isSplitLayout: false))
            XCTAssertTrue(store.path(for: tab).isEmpty)
            XCTAssertFalse(store.canGoBack(isSplitLayout: false))
        }

        // Switching tabs preserves each tab's path; popToRoot clears only active tab.
        store.selectedTab = .runes
        store.openRune(letterId: "elder.fehu")
        store.selectedTab = .poems
        store.openPoem(id: "norwegian")
        XCTAssertEqual(store.runesPath, [.rune(letterId: "elder.fehu")])
        XCTAssertEqual(store.poemsPath, [.poem(id: "norwegian", stanzaId: nil)])
        store.popToRoot(for: .poems)
        XCTAssertTrue(store.poemsPath.isEmpty)
        XCTAssertEqual(store.runesPath, [.rune(letterId: "elder.fehu")])

        // Wide layout: list selection starts a fresh root; links push on top; Back returns to root.
        store.isWideLayoutActive = true
        for tab in [AppTab.runes, .poems, .inscriptions] {
            store.selectedTab = tab
            let root: AppRoute
            switch tab {
            case .runes: root = .rune(letterId: "elder.uruz")
            case .poems: root = .poem(id: "old-english", stanzaId: nil)
            case .inscriptions: root = .inscription(id: "g-88")
            default: fatalError()
            }
            store.selectSplitRoot(root, for: tab)
            XCTAssertEqual(store.path(for: tab), [root])
            XCTAssertFalse(store.canGoBack(isSplitLayout: true))

            store.openRune(letterId: "elder.fehu")
            store.openPoem(id: "icelandic", stanzaId: "icelandic.1")
            store.openRune(letterId: "elder.fehu")
            store.openInscription(id: "dr-42")
            XCTAssertEqual(store.path(for: tab), [root] + chain)
            XCTAssertTrue(store.canGoBack(isSplitLayout: true))

            XCTAssertTrue(store.goBack(isSplitLayout: true))
            XCTAssertEqual(store.path(for: tab).last, .rune(letterId: "elder.fehu"))
            XCTAssertTrue(store.goBack(isSplitLayout: true))
            XCTAssertEqual(store.path(for: tab).last, .poem(id: "icelandic", stanzaId: "icelandic.1"))
            XCTAssertTrue(store.goBack(isSplitLayout: true))
            XCTAssertEqual(store.path(for: tab).last, .rune(letterId: "elder.fehu"))
            XCTAssertTrue(store.goBack(isSplitLayout: true))
            XCTAssertEqual(store.path(for: tab).last, root)
            XCTAssertFalse(store.canGoBack(isSplitLayout: true))
            XCTAssertFalse(store.goBack(isSplitLayout: true))
        }

        // Write and More on wide layout keep full stack back to root.
        for tab in [AppTab.write, .more] {
            store.selectedTab = tab
            store.popToRoot(for: tab)
            store.openRune(letterId: "elder.fehu")
            store.openPoem(id: "icelandic")
            XCTAssertTrue(store.goBack(isSplitLayout: true))
            XCTAssertEqual(store.path(for: tab).last, .rune(letterId: "elder.fehu"))
            XCTAssertTrue(store.goBack(isSplitLayout: true))
            XCTAssertTrue(store.path(for: tab).isEmpty)
        }

        // Resizing wide -> compact seeds default split root if path was empty.
        store.selectedTab = .runes
        store.selectedRuneId = "elder.uruz"
        store.setPath([], for: .runes)
        store.isWideLayoutActive = true
        store.handleLayoutChange(isWide: false)
        XCTAssertEqual(store.runesPath, [.rune(letterId: "elder.uruz")])

        // Resizing compact -> wide syncs split selection to the stack root and keeps pushed tail.
        store.setPath([.rune(letterId: "elder.fehu"), .poem(id: "icelandic", stanzaId: "icelandic.1")], for: .runes)
        store.handleLayoutChange(isWide: true)
        XCTAssertEqual(store.selectedRuneId, "elder.fehu")
        XCTAssertEqual(store.runesPath, [.rune(letterId: "elder.fehu"), .poem(id: "icelandic", stanzaId: "icelandic.1")])
    }

    @MainActor
    func testStavelessAndMedievalScriptsRuneBlocksAndWrite() throws {
        let store = try Self.makeStore()

        let staveless = store.letters(for: "younger-futhark.staveless")
        XCTAssertEqual(staveless.count, 16)
        XCTAssertEqual(staveless.first { $0.id == "yf-sl.madr" }?.char, "\u{16D8}")
        XCTAssertEqual(staveless.first { $0.id == "yf-sl.yr" }?.char, "\u{16E6}")
        XCTAssertEqual(StavelessFont.displayText("\u{16D9}\u{16E7}"), "\u{16D8}\u{16E6}")

        let medieval = store.letters(for: "medieval-runes")
        XCTAssertEqual(medieval.count, 29)
        let ae = try XCTUnwrap(store.runeBlock(for: "med.ae"))
        let oe = try XCTUnwrap(store.runeBlock(for: "med.oe"))
        let eng = try XCTUnwrap(store.runeBlock(for: "med.eng"))
        XCTAssertFalse(ae.sounds.isEmpty)
        XCTAssertFalse(oe.sounds.isEmpty)
        XCTAssertFalse(eng.sounds.isEmpty)

        // Write Old Norse in staveless and medieval runes.
        let slWrite = try store.write(text: "konungʀ", language: .oldNorse, oldNorseScript: .staveless)
        XCTAssertEqual(slWrite.primaryScriptId, "younger-futhark.staveless")
        XCTAssertEqual(slWrite.primary.text, "ᚴᚢᚿᚢᚴ\u{16E6}")
        XCTAssertTrue(slWrite.primary.text.contains("\u{16E6}"), "Expected U+16E6 for staveless R in '\(slWrite.primary.text)'")

        let slMadr = try store.write(text: "maðr", language: .oldNorse, oldNorseScript: .staveless)
        XCTAssertTrue(slMadr.primary.text.contains("\u{16D8}"), "Expected U+16D8 for staveless m in '\(slMadr.primary.text)'")

        let medWrite = try store.write(text: "konungr", language: .oldNorse, oldNorseScript: .medieval)
        XCTAssertEqual(medWrite.primaryScriptId, "medieval-runes")
        XCTAssertEqual(medWrite.primary.text, "ᚴᚮᚿᚢᚿᚵᚱ")
    }

    @MainActor
    func testSpokenNameOmitsStatusLabelAndKeepsAsterisk() throws {
        let store = try Self.makeStore()
        let elderFehu = try XCTUnwrap(store.letters(for: "elder-futhark").first { $0.id == "elder.fehu" })
        XCTAssertEqual(RunatalStore.primaryName(for: elderFehu), "*fehu")
        XCTAssertFalse(RunatalStore.spokenName(for: elderFehu).lowercased().contains("uncertain"))
        let cealc = try XCTUnwrap(store.letters(for: "anglo-frisian-futhorc").first { $0.id == "fu.cealc" })
        XCTAssertFalse(RunatalStore.primaryName(for: cealc).isEmpty)
        XCTAssertFalse(RunatalStore.spokenName(for: cealc).lowercased().contains("uncertain"))
        XCTAssertFalse(RuneScriptTab.elder.caption.lowercased().contains("reconstructed"))
    }

    func testSignedRuneLoreRequiredRejectsMissingAndTamperedSignature() throws {
        guard let dir = ProcessInfo.processInfo.environment["RUNATAL_PACKS_DIR"] else {
            if ProcessInfo.processInfo.environment["CI"] != nil {
                XCTFail("RUNATAL_PACKS_DIR must be set in CI")
            }
            throw XCTSkip("RUNATAL_PACKS_DIR not set")
        }
        let base = URL(fileURLWithPath: dir)
        let items = try FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: nil)
        let rl = try XCTUnwrap(items.first { $0.lastPathComponent.hasPrefix("wurda-rune-lore-") && $0.pathExtension == "wpk" })
        let ins = items
            .filter { $0.lastPathComponent.hasPrefix("wurda-inscriptions-") && $0.pathExtension == "wpk" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }

        // Unsigned rune-lore pack must fail under strict default.
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("runatal-sig-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let unsignedRL = tmpDir.appendingPathComponent(rl.lastPathComponent)
        try FileManager.default.copyItem(at: rl, to: unsignedRL)
        XCTAssertThrowsError(try RunatalEngine.open(runeLoreURL: unsignedRL, inscriptionURLs: ins, requireSignedRuneLore: true))

        // Tampered signature must fail.
        let badSig = URL(fileURLWithPath: unsignedRL.path + ".minisig")
        try Data("untrusted comment: fake\nAAAA\n".utf8).write(to: badSig)
        XCTAssertThrowsError(try RunatalEngine.open(runeLoreURL: unsignedRL, inscriptionURLs: ins, requireSignedRuneLore: true))
    }

    func testLegacyDatabaseCleanerRemovesOldSQLiteFiles() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("runatal-legacy-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        for name in ["RunatalModel.sqlite", "RunatalModel.sqlite-shm", "RunatalModel.sqlite-wal"] {
            try Data("old".utf8).write(to: dir.appendingPathComponent(name))
        }
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "runatal-test-\(UUID().uuidString)"))
        LegacyDatabaseCleaner.cleanIfNeeded(userDefaults: defaults, applicationSupportURL: dir)

        for name in ["RunatalModel.sqlite", "RunatalModel.sqlite-shm", "RunatalModel.sqlite-wal"] {
            XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appendingPathComponent(name).path))
        }
    }

    @MainActor
    func testGlossFormatterRemovesOnlyDisputedLabels() throws {
        let store = try Self.makeStore()
        var cleanedCount = 0
        for (id, blk) in store.runeBlocksById {
            guard let raw = blk.meaning?.meanings["en"]?.gloss else { continue }
            let cleaned = try XCTUnwrap(RuneGlossFormatter.clean(raw), "empty gloss for \(id)")
            XCTAssertFalse(cleaned.lowercased().contains("disputed"), "disputed left in \(id): \(cleaned)")
            XCTAssertFalse(cleaned.lowercased().contains("debated"), "debated left in \(id): \(cleaned)")
            if cleaned != raw.trimmingCharacters(in: .whitespacesAndNewlines) {
                cleanedCount += 1
            } else {
                XCTAssertEqual(cleaned, raw.trimmingCharacters(in: .whitespacesAndNewlines))
            }
        }
        XCTAssertGreaterThanOrEqual(cleanedCount, 7, "expected at least 7 glosses cleaned")
        XCTAssertEqual(RuneGlossFormatter.clean("aurochs; or drizzle, rain, water (disputed)"), "aurochs; or drizzle, rain, water")
        XCTAssertEqual(RuneGlossFormatter.clean("untouched gloss"), "untouched gloss")
    }

    @MainActor
    func testMedievalDerivedOriginLinksAndUnknownAngloSaxonRunes() throws {
        let store = try Self.makeStore()
        let noMeaningMed = store.runeBlocksById.values.filter { $0.scriptId == "medieval-runes" && $0.meaning == nil }
        XCTAssertEqual(noMeaningMed.count, 11)

        var derivedCount = 0
        var noOriginIds = Set<String>()
        for blk in noMeaningMed {
            if let origin = store.derivedOriginLink(for: blk) {
                derivedCount += 1
                if blk.letterId == "med.oe" {
                    XCTAssertEqual(origin.base.letterId, "med.os")
                    let note = (origin.link.note ?? "").lowercased()
                    XCTAssertTrue(note.contains("reversed variant"))
                    XCTAssertFalse(note.contains("dotted"))
                } else {
                    XCTAssertTrue((origin.link.note ?? "").lowercased().contains("dotted"), "expected dotted note for \(blk.letterId)")
                }
            } else {
                noOriginIds.insert(blk.letterId)
            }
        }
        XCTAssertEqual(derivedCount, 9)
        XCTAssertEqual(noOriginIds, Set(["med.ae", "med.eng"]))

        for id in ["fu.calc", "fu.cealc"] {
            let blk = try XCTUnwrap(store.runeBlock(for: id))
            XCTAssertNil(RuneGlossFormatter.clean(blk.meaning?.meanings["en"]?.gloss))
            XCTAssertTrue(blk.meaning?.competingExplanations.isEmpty ?? true)
            XCTAssertFalse((blk.meaning?.unknownReason ?? "").isEmpty)
        }
    }

    @MainActor
    func testCrossRunePoemLinksAndElderKennings() throws {
        let store = try Self.makeStore()

        let fehu = try XCTUnwrap(store.runeBlock(for: "elder.fehu"))
        let fehuStanzas = store.resolvedStanzas(for: fehu)
        XCTAssertTrue(fehuStanzas.own.isEmpty)
        XCTAssertEqual(
            fehuStanzas.related.map(\.id),
            ["old-english.1", "norwegian.1", "icelandic.1", "swedish.1", "abecedarium-nordmannicum.1"]
        )
        let fehuKennings = store.resolvedKennings(for: fehu)
        XCTAssertTrue(fehuKennings.own.isEmpty)
        XCTAssertFalse(fehuKennings.related.isEmpty)

        let ansuz = try XCTUnwrap(store.runeBlock(for: "elder.ansuz"))
        let ansuzStanzas = store.resolvedStanzas(for: ansuz)
        XCTAssertTrue(ansuzStanzas.own.isEmpty)
        XCTAssertEqual(ansuzStanzas.related.count, 4)
        XCTAssertFalse(ansuzStanzas.related.contains { $0.match.poemId == "old-english" })

        for id in ["elder.gebo", "elder.wunjo", "elder.eihwaz", "elder.pertho", "elder.algiz", "elder.ehwaz", "elder.ingwaz", "elder.othala", "elder.dagaz"] {
            let blk = try XCTUnwrap(store.runeBlock(for: id))
            let stanzas = store.resolvedStanzas(for: blk)
            XCTAssertTrue(stanzas.own.isEmpty)
            XCTAssertEqual(stanzas.related.count, 1, "expected 1 stanza for \(id), got \(stanzas.related.map(\.id))")
            XCTAssertEqual(stanzas.related.first?.match.poemId, "old-english", "expected Old English for \(id)")
        }

        let yfFe = try XCTUnwrap(store.runeBlock(for: "yf-lb.fe"))
        let yfFeStanzas = store.resolvedStanzas(for: yfFe)
        XCTAssertTrue(yfFeStanzas.related.contains { $0.id == "old-english.1" })

        for id in ["yf-lb.ass", "yf-lb.yr"] {
            let blk = try XCTUnwrap(store.runeBlock(for: id))
            let stanzas = store.resolvedStanzas(for: blk)
            XCTAssertTrue(stanzas.related.isEmpty, "expected no related stanzas for \(id), got \(stanzas.related.map(\.id))")
        }
    }

    @MainActor
    func testAllRuneSourcesAndNameSourcesListedInMoreSources() throws {
        let store = try Self.makeStore()
        let allIds = Set(store.allSources.map(\.id))
        XCTAssertEqual(allIds.count, store.allSources.count, "duplicate works in allSources")
        for (_, works) in store.runeSourcesById {
            for w in works {
                XCTAssertTrue(allIds.contains(w.id), "missing rune source \(w.id) in allSources")
            }
        }
        XCTAssertEqual(Set(store.runeNameSources).count, store.runeNameSources.count, "duplicate name sources")
        for (_, blk) in store.runeBlocksById {
            for n in blk.names {
                let label = RuneGlossFormatter.scriptSourceLabel(for: n.source)
                if !label.isEmpty {
                    XCTAssertTrue(store.runeNameSources.contains(label), "missing name source \(label)")
                }
            }
        }
    }

    @MainActor
    func testRuneInscriptionIndexBracketsCountsAndShortTwigOg136() throws {
        // Bracket handling: [ᚠ] included, <ᚠ> and {ᚠ} excluded.
        let extracted = RuneInscriptionIndex.extractRunes(from: "ᚢ[ᚠ]<ᚦ>{ᚨ}(ᚱ)")
        XCTAssertTrue(extracted.distinct.contains("ᚢ"))
        XCTAssertTrue(extracted.distinct.contains("ᚠ"))
        XCTAssertTrue(extracted.distinct.contains("ᚱ"))
        XCTAssertFalse(extracted.distinct.contains("ᚦ"))
        XCTAssertFalse(extracted.distinct.contains("ᚨ"))
        XCTAssertEqual(extracted.count, 3)

        // Snippet trimming keeps target rune visible and highlighted.
        let longLine = "ᚺᚨᚱᚨᛚᛏᚱ ᚲᚢᚾᚢᚲᛉ ᛒᚨᚦ ᚲᚨᚢᚱᚹᚨ ᚲᚢᛒᛚ ᚦᚨᚢᛊᛁ ᚠ"
        let segs = RuneSnippetFormatter.segments(runes: longLine, targetChar: "ᚠ", isStaveless: false, maxVisibleChars: 34)
        XCTAssertTrue(segs.contains { $0.isHighlighted && $0.text == "ᚠ" })
        XCTAssertTrue(segs.first?.text.hasPrefix("…") == true)

        let store = try Self.makeStore(withPhotos: true)
        let idx = store.runeInscriptionIndex
        let elderF = idx.count(scriptId: "elder-futhark", runeChar: "ᚠ")
        let elderP = idx.count(scriptId: "elder-futhark", runeChar: "ᛈ")
        let lbM = idx.count(scriptId: "younger-futhark.long-branch", runeChar: "ᛘ")
        let stM = idx.count(scriptId: "younger-futhark.short-twig", runeChar: "ᛙ")
        let medF = idx.count(scriptId: "medieval-runes", runeChar: "ᚠ")
        let angF = idx.count(scriptId: "anglo-frisian-futhorc", runeChar: "ᚠ")
        let slTotal = idx.totalInScript("younger-futhark.staveless")
        print("RUNE_INDEX_COUNTS (0.14.0) elder_f=\(elderF) elder_p=\(elderP) lb_m=\(lbM) st_m=\(stM) med_f=\(medF) ang_f=\(angF) sl_total=\(slTotal)")

        XCTAssertGreaterThan(elderF, 40)
        XCTAssertGreaterThan(elderP, 0)
        XCTAssertGreaterThan(lbM, 500)
        XCTAssertGreaterThan(stM, 10)
        XCTAssertGreaterThan(medF, 500)
        XCTAssertGreaterThan(angF, 15)
        XCTAssertEqual(slTotal, 17)

        // Ranking helper checks: no "-", at most two "(", 10...60, closest to 30.
        XCTAssertTrue(RuneInscriptionIndex.hasDash("ᚠ-ᚢ"))
        XCTAssertFalse(RuneInscriptionIndex.hasDash("ᚠᚢᚦ"))
        XCTAssertTrue(RuneInscriptionIndex.hasDash(nil))
        XCTAssertEqual(RuneInscriptionIndex.openParenthesisCount("ᚠ(ᚢ)ᚦ(ᚨ)ᚱ(ᚲ)"), 3)
        XCTAssertEqual(RuneInscriptionIndex.openParenthesisCount("ᚠ(ᚢ)ᚦ(ᚨ)"), 2)
        XCTAssertEqual(RuneInscriptionIndex.openParenthesisCount(nil), Int.max)

        let stMadr = try XCTUnwrap(store.runeBlock(for: "yf-st.madr"))
        let examples = store.topInscriptions(for: stMadr, limit: 3)
        XCTAssertEqual(examples.first?.id, "og-136", "Expected Ög 136 pinned first in short-twig ᛙ examples, got \(examples.map(\.id))")

        // Expected top examples after the updated ranking rule.
        let lbFe = try XCTUnwrap(store.runeBlock(for: "yf-lb.fe"))
        XCTAssertEqual(store.topInscriptions(for: lbFe, limit: 3).map(\.signum), ["Sm 106", "U 795", "Vg 7"])

        let elderFe = try XCTUnwrap(store.runeBlock(for: "elder.fehu"))
        XCTAssertEqual(store.topInscriptions(for: elderFe, limit: 3).map(\.signum), ["Nä 10", "Ög 178", "U 877"])

        let medFe = try XCTUnwrap(store.runeBlock(for: "med.fe"))
        XCTAssertEqual(store.topInscriptions(for: medFe, limit: 3).first?.signum, "N 386")

        // N B39 stays in the list and "Show all" index buckets, but is never in any rune's top 3 examples.
        let nb39 = try XCTUnwrap(store.inscriptionsById["n-b39"])
        let nb39Scripts = RuneInscriptionIndex.scripts(for: nb39.corpus, runeVariant: nb39.summary.runeVariant)
        let nb39Runes = RuneInscriptionIndex.extractRunes(from: nb39.summary.runes ?? "").distinct
        XCTAssertFalse(nb39Runes.isEmpty)
        for scriptId in nb39Scripts {
            for ch in nb39Runes {
                XCTAssertTrue(
                    idx.inscriptionIDs(scriptId: scriptId, runeChar: String(ch)).contains("n-b39"),
                    "Expected n-b39 in Show all bucket for \(scriptId) \(ch)"
                )
            }
        }
        for (_, blk) in store.runeBlocksById {
            XCTAssertFalse(
                store.topInscriptions(for: blk, limit: 3).contains(where: { $0.id == "n-b39" }),
                "n-b39 must not appear in top 3 examples for \(blk.letterId)"
            )
        }

        for lid in ["elder.fehu", "elder.pertho", "yf-lb.fe", "yf-st.madr", "yf-lb.madr", "med.fe", "fu.feoh"] {
            if let blk = store.runeBlock(for: lid) {
                let top = store.topInscriptions(for: blk, limit: 3).map { "\($0.signum)(photo=\($0.hasPhoto))" }
                print("TOP3 \(lid) [total=\(store.inscriptionCount(for: blk))]: \(top.joined(separator: ", "))")
            }
        }
        print("ST_MADR_OWN_STANZAS=\(stMadr.stanzas.count) RELATED=\(store.resolvedStanzas(for: stMadr).related.map(\.id))")
    }

    @MainActor
    func testPoemRuneLinksResolveAndIorStaysPlain() throws {
        let store = try Self.makeStore()
        var foundIor = false
        var foundMultiRuneAbecedarium = false

        for (poemId, poem) in store.loadedPoems {
            for stanza in poem.stanzas {
                if poemId == "abecedarium-nordmannicum" && stanza.runes.count > 1 {
                    let mappedIds = Set(stanza.runes.compactMap(\.letterId))
                    if mappedIds.count > 1 {
                        foundMultiRuneAbecedarium = true
                    }
                }
                for rune in stanza.runes {
                    if stanza.id == "old-english.28" {
                        XCTAssertNil(rune.letterId, "old-english.28 (ior) must have nil letterId")
                        foundIor = true
                    } else if let letterId = rune.letterId {
                        XCTAssertNotNil(
                            store.runeBlock(for: letterId),
                            "Poem \(poemId) stanza \(stanza.id) references missing letterId \(letterId)"
                        )
                    }
                }
            }
        }

        XCTAssertTrue(foundIor, "Expected old-english.28 (ior) stanza")
        XCTAssertTrue(foundMultiRuneAbecedarium, "Expected Abecedarium stanza with multiple distinct letterIds")

        // Opening a rune from Poems stays in Poems tab so Back returns to the poem.
        store.selectedTab = .poems
        store.isWideLayoutActive = false
        store.popToRoot(for: .poems)
        store.openPoem(id: "icelandic", stanzaId: "icelandic.1")
        let icelandic = try XCTUnwrap(store.loadedPoems["icelandic"])
        let firstLetterId = try XCTUnwrap(icelandic.stanzas.first?.runes.first?.letterId)
        store.openRune(letterId: firstLetterId)
        XCTAssertEqual(store.selectedTab, .poems)
        XCTAssertEqual(store.poemsPath, [.poem(id: "icelandic", stanzaId: "icelandic.1"), .rune(letterId: firstLetterId)])
        XCTAssertTrue(store.goBack(isSplitLayout: false))
        XCTAssertEqual(store.poemsPath, [.poem(id: "icelandic", stanzaId: "icelandic.1")])
    }

    @MainActor
    func testRunesToLettersReadsBindrunesRuneByRune() throws {
        let store = try Self.makeStore()
        let joined = try store.readRunes(
            input: "ᚺ\u{200D}ᛚᛒᛁᛃᛖ\u{200D}ᚲᚹᛉᚺᚾᛚ",
            language: .oldNorse,
            oldNorseScript: .longBranch
        )
        let plain = try store.readRunes(
            input: "ᚺᛚᛒᛁᛃᛖᚲᚹᛉᚺᚾᛚ",
            language: .oldNorse,
            oldNorseScript: .longBranch
        )
        XCTAssertEqual(joined, plain)
        let message = try XCTUnwrap(joined.foreignMessage)
        XCTAssertEqual(message.filter { $0 == "ᚺ" }.count, 1, message)
        XCTAssertFalse(message.unicodeScalars.contains(BindruneHelper.zwjScalar))
        XCTAssertEqual(joined.suggestedSwitch?.label, "Read as Elder Futhark")
        XCTAssertEqual(joined.suggestedSwitch?.language, .protoGermanic)

        // Runatal has no dictionary, so the engine's note about missing words is not shown.
        for (language, runes) in [(WriteLanguage.oldNorse, "ᚱᚢᚾᛅᛦ"), (.oldEnglish, "ᚱᚢᚾ"), (.protoGermanic, "ᚱᚢᚾᛟ")] {
            let read = try store.readRunes(input: runes, language: language, oldNorseScript: .longBranch)
            XCTAssertFalse(read.warnings.contains { $0.contains("words are installed") }, "\(read.warnings)")
        }
    }

    func testRunesQuotedInSentencesAreSplitForTheRuneFont() {
        XCTAssertEqual(BindruneHelper.scriptRuns(""), [])
        XCTAssertEqual(BindruneHelper.scriptRuns("plain"), [.init(text: "plain", isRunic: false)])
        XCTAssertEqual(
            BindruneHelper.scriptRuns("ᚺ\u{200D}ᛚ, ᛃ are not in"),
            [
                .init(text: "ᚺ\u{200D}ᛚ", isRunic: true),
                .init(text: ", ", isRunic: false),
                .init(text: "ᛃ", isRunic: true),
                .init(text: " are not in", isRunic: false),
            ]
        )
    }

    @MainActor
    func testRunesToLettersTypingFormsForeignSignsDividersAndErrors() throws {
        let store = try Self.makeStore()

        // 1. Maintainer's exact test case: ᚺᛡᚱᛃᚨᛉ in Proto-Germanic -> harjaz
        let harjaz = try store.readRunes(input: "ᚺᛡᚱᛃᚨᛉ", language: .protoGermanic)
        XCTAssertEqual(harjaz.plainText, "harjaz")
        XCTAssertNil(harjaz.foreignMessage)
        XCTAssertNil(harjaz.suggestedSwitch)

        // 2. Foreign rune ᛦ in Elder Futhark -> kunuk + accented ᛦ + message + switch suggestion
        let kunuk = try store.readRunes(input: "ᚴᚢᚾᚢᚴᛦ", language: .protoGermanic)
        XCTAssertEqual(kunuk.segments.last, .unrecognized("ᛦ"))
        XCTAssertTrue(kunuk.plainText.hasPrefix("kunuk"))
        XCTAssertTrue(kunuk.plainText.hasSuffix("ᛦ"))
        XCTAssertEqual(kunuk.foreignMessage?.hasPrefix("ᛦ is not in Elder Futhark."), true)
        XCTAssertEqual(kunuk.suggestedSwitch?.label, "Read as Younger Futhark")
        XCTAssertEqual(kunuk.suggestedSwitch?.language, .oldNorse)

        // 3. Anglo-Saxon keeps ᛡ as its own rune (does NOT remap to ᚨ)
        XCTAssertEqual(
            RunatalReadService.normalizedRune("ᛡ", language: .oldEnglish, oldNorseScript: .longBranch),
            "ᛡ"
        )

        // 4. Old Norse accepts other Younger forms (ᚿ and ᚾ both accepted)
        let onN = try store.readRunes(input: "ᚿᚾ", language: .oldNorse, oldNorseScript: .longBranch)
        XCTAssertNil(onN.foreignMessage)
        XCTAssertEqual(onN.plainText, "nn")

        // 5. Dividers and line breaks never cause a message
        let divided = try store.readRunes(input: "ᚺᛡᚱ᛫ᛃᚨᛉ᛬ᚺᛡᚱ᛭\nᛃᚨᛉ", language: .protoGermanic)
        XCTAssertNil(divided.foreignMessage)
        XCTAssertTrue(divided.warnings.isEmpty)

        // 6. Every key and alternate form of all 4 keyboards in every language produces zero technical messages
        let allTables: [[RuneKey]] = [
            RuneKeyboardTables.elder,
            RuneKeyboardTables.youngerLongBranch,
            RuneKeyboardTables.youngerShortTwig,
            RuneKeyboardTables.medieval,
            RuneKeyboardTables.angloSaxon,
        ]
        let allTargets: [(WriteLanguage, OldNorseWriteScript)] = [
            (.protoGermanic, .longBranch),
            (.oldNorse, .longBranch),
            (.oldNorse, .shortTwig),
            (.oldNorse, .staveless),
            (.oldNorse, .medieval),
            (.oldEnglish, .longBranch),
        ]
        for table in allTables {
            for key in table {
                for sign in ([key.rune] + key.alternates) {
                    for (lang, script) in allTargets {
                        let out = try store.readRunes(input: sign, language: lang, oldNorseScript: script)
                        if let msg = out.foreignMessage {
                            XCTAssertFalse(msg.contains("WurdaError"), "technical message: \(msg)")
                            XCTAssertFalse(msg.contains("couldn't be completed"), "technical message: \(msg)")
                        }
                    }
                }
            }
        }

        // 7. Empty text, emoji, 5,000 characters (unbroken and spaced), mixed alphabets
        for sample in ["", "   ", "😀🔥", String(repeating: "ᚠ", count: 5000), String(repeating: "ᚺᛡᚱᛃᚨᛉ ", count: 720), "ᚺᛦa1"] {
            do {
                let out = try store.readRunes(input: sample, language: .protoGermanic)
                if let msg = out.foreignMessage {
                    XCTAssertFalse(msg.contains("WurdaError"))
                    XCTAssertFalse(msg.contains("error "))
                }
            } catch {
                let msg = RunatalErrorFormatter.readMessage(for: error)
                XCTAssertFalse(msg.contains("WurdaError"))
                XCTAssertFalse(msg.contains("couldn't be completed"))
                XCTAssertFalse(msg.contains("error "))
                XCTAssertEqual(msg, RunatalErrorFormatter.inputTooLongMessage)
            }
        }
        let longWrite = store.writeWithRecovery(text: String(repeating: "a", count: 5000), language: .protoGermanic)
        XCTAssertNil(longWrite.output)
        XCTAssertEqual(longWrite.errorMessage, RunatalErrorFormatter.inputTooLongMessage)

        // 8. Letters to runes: "q" names q and has no rune; partial recovery writes the rest
        let qOnly = store.writeWithRecovery(text: "q", language: .protoGermanic)
        XCTAssertNil(qOnly.output)
        XCTAssertEqual(qOnly.errorMessage, "q has no rune here.")
        let qPartial = store.writeWithRecovery(text: "wulfaz q", language: .protoGermanic)
        XCTAssertEqual(qPartial.errorMessage, "q has no rune here.")
        XCTAssertNotNil(qPartial.output)

        // 9. Every ErrorCode case produces short plain English with no technical wording
        let allCodes: [ErrorCode] = [
            .invalidInput, .inputTooLong, .notFound, .retired, .unknownLanguage,
            .unknownPairing, .unknownScript, .unmappedInput, .unmappedSound,
            .unknownCharacter, .lemmaClassMismatch, .missingStems, .pack,
            .rulePack, .tablePack, .duplicateLanguage, .notAvailable, .signature,
            .manifest, .incompatible, .packHash, .buildFailed, .validationFailed,
            .unknown("custom_test"),
        ]
        for code in allCodes {
            for isWrite in [true, false] {
                let msg = RunatalErrorFormatter.message(for: code, details: nil, isWrite: isWrite)
                XCTAssertFalse(msg.isEmpty)
                XCTAssertFalse(msg.contains("WurdaError"))
                XCTAssertFalse(msg.contains("couldn't be completed"))
                XCTAssertFalse(msg.contains("error "))
            }
        }
    }

    func testKeyboardTouchEngineTapSlideHoldAndFastTyping() throws {
        let iphoneVP = KeyboardViewport(width: 402, isPad: false, isLandscape: false, isCompactWidth: true)
        let ipadVP = KeyboardViewport(width: 1032, isPad: true, isLandscape: false, isCompactWidth: false)
        let layout = RuneKeyboardLayout.compute(viewport: iphoneVP, row: .elder, youngerForm: .longBranch, showLatin: true, needsGlobeKey: true)
        let ipadLayout = RuneKeyboardLayout.compute(viewport: ipadVP, row: .elder, youngerForm: .longBranch, showLatin: true, needsGlobeKey: true)

        let fehu = try XCTUnwrap(layout.runeKeys.first { $0.key.id == "elder.fehu" })
        let uruz = try XCTUnwrap(layout.runeKeys.first { $0.key.id == "elder.uruz" })
        let algiz = try XCTUnwrap(layout.runeKeys.first { $0.key.id == "elder.algiz" })
        let ipadFehu = try XCTUnwrap(ipadLayout.runeKeys.first { $0.key.id == "elder.fehu" })

        var engine = RuneKeyboardTouchEngine()

        // iPhone touch down shows bubble immediately and plays click; release inserts rune.
        let downEffects = engine.touchBegan(id: 1, at: CGPoint(x: fehu.frame.midX, y: fehu.frame.midY), layout: layout)
        XCTAssertEqual(downEffects, [.playClick])
        XCTAssertEqual(engine.activeBubble?.key.rune, "ᚠ")
        let upEffects = engine.touchEnded(id: 1, at: CGPoint(x: fehu.frame.midX, y: fehu.frame.midY), layout: layout)
        XCTAssertEqual(upEffects, [.cancelHoldTimer, .insert("ᚠ")])
        XCTAssertNil(engine.activeBubble)

        // iPad touch down shows NO bubble (key darkens instead).
        _ = engine.touchBegan(id: 2, at: CGPoint(x: ipadFehu.frame.midX, y: ipadFehu.frame.midY), layout: ipadLayout)
        XCTAssertNil(engine.activeBubble)
        XCTAssertEqual(engine.pressedRuneKeyId, "elder.fehu")
        _ = engine.touchEnded(id: 2, at: CGPoint(x: ipadFehu.frame.midX, y: ipadFehu.frame.midY), layout: ipadLayout)

        // Slide to neighbor moves bubble and inserts neighbor on release.
        _ = engine.touchBegan(id: 3, at: CGPoint(x: fehu.frame.midX, y: fehu.frame.midY), layout: layout)
        _ = engine.touchMoved(id: 3, to: CGPoint(x: uruz.frame.midX, y: uruz.frame.midY), layout: layout)
        XCTAssertEqual(engine.activeBubble?.key.rune, "ᚢ")
        let slideUp = engine.touchEnded(id: 3, at: CGPoint(x: uruz.frame.midX, y: uruz.frame.midY), layout: layout)
        XCTAssertEqual(slideUp, [.cancelHoldTimer, .insert("ᚢ")])

        // Slide far away cancels bubble and inserts nothing.
        _ = engine.touchBegan(id: 4, at: CGPoint(x: fehu.frame.midX, y: fehu.frame.midY), layout: layout)
        _ = engine.touchMoved(id: 4, to: CGPoint(x: fehu.frame.midX, y: -120), layout: layout)
        XCTAssertNil(engine.activeBubble)
        let cancelUp = engine.touchEnded(id: 4, at: CGPoint(x: fehu.frame.midX, y: -120), layout: layout)
        XCTAssertEqual(cancelUp, [.cancelHoldTimer])

        // Hold on algiz: original selected first; releasing on original inserts algiz.
        let holdStart = engine.touchBegan(id: 5, at: CGPoint(x: algiz.frame.midX, y: algiz.frame.midY), layout: layout)
        XCTAssertEqual(holdStart, [.playClick, .scheduleHoldTimer(touchID: 5, keyID: "elder.algiz")])
        XCTAssertTrue(engine.holdTimerFired(touchID: 5, keyID: "elder.algiz", layout: layout))
        XCTAssertNil(engine.activeBubble)
        XCTAssertEqual(engine.activeAlternates?.options, ["ᛉ", "ᛣ", "ᛯ"])
        XCTAssertEqual(engine.activeAlternates?.selectedIndex, 0)
        let origUp = engine.touchEnded(id: 5, at: CGPoint(x: algiz.frame.midX, y: algiz.frame.midY), layout: layout)
        XCTAssertEqual(origUp, [.insert("ᛉ")])
        XCTAssertNil(engine.activeAlternates)

        // Hold on algiz, slide to ᛣ, release inserts ᛣ.
        _ = engine.touchBegan(id: 6, at: CGPoint(x: algiz.frame.midX, y: algiz.frame.midY), layout: layout)
        XCTAssertTrue(engine.holdTimerFired(touchID: 6, keyID: "elder.algiz", layout: layout))
        let alt1Frame = try XCTUnwrap(engine.activeAlternates?.itemFrames[1])
        _ = engine.touchMoved(id: 6, to: CGPoint(x: alt1Frame.midX, y: alt1Frame.midY), layout: layout)
        XCTAssertEqual(engine.activeAlternates?.selectedIndex, 1)
        let altUp = engine.touchEnded(id: 6, at: CGPoint(x: alt1Frame.midX, y: alt1Frame.midY), layout: layout)
        XCTAssertEqual(altUp, [.insert("ᛣ")])
        XCTAssertNil(engine.activeAlternates)

        // Hold on algiz, slide well away immediately closes popup and inserts nothing.
        _ = engine.touchBegan(id: 7, at: CGPoint(x: algiz.frame.midX, y: algiz.frame.midY), layout: layout)
        XCTAssertTrue(engine.holdTimerFired(touchID: 7, keyID: "elder.algiz", layout: layout))
        _ = engine.touchMoved(id: 7, to: CGPoint(x: 10, y: 260), layout: layout)
        XCTAssertNil(engine.activeAlternates)
        let farUp = engine.touchEnded(id: 7, at: CGPoint(x: 10, y: 260), layout: layout)
        XCTAssertEqual(farUp, [.cancelHoldTimer])

        // Two-thumb fast typing rollover: pressing second key commits first without dropping it.
        _ = engine.touchBegan(id: 10, at: CGPoint(x: fehu.frame.midX, y: fehu.frame.midY), layout: layout)
        let secondDown = engine.touchBegan(id: 11, at: CGPoint(x: uruz.frame.midX, y: uruz.frame.midY), layout: layout)
        XCTAssertEqual(secondDown, [.cancelHoldTimer, .insert("ᚠ"), .playClick])
        let firstLift = engine.touchEnded(id: 10, at: CGPoint(x: fehu.frame.midX, y: fehu.frame.midY), layout: layout)
        XCTAssertEqual(firstLift, [])
        let secondLift = engine.touchEnded(id: 11, at: CGPoint(x: uruz.frame.midX, y: uruz.frame.midY), layout: layout)
        XCTAssertEqual(secondLift, [.cancelHoldTimer, .insert("ᚢ")])
    }

    func testScreenLoadGatePreservesLoadedKeyAndAllowsRetry() {
        var gate = ScreenLoadGate<String>()
        XCTAssertTrue(gate.shouldLoad(for: "dr-42"))
        XCTAssertFalse(gate.shouldClearExistingContent(for: "dr-42"))

        gate.markLoaded(for: "dr-42")
        XCTAssertFalse(gate.shouldLoad(for: "dr-42"))
        XCTAssertFalse(gate.shouldClearExistingContent(for: "dr-42"))

        XCTAssertTrue(gate.shouldLoad(for: "g-88"))
        XCTAssertTrue(gate.shouldClearExistingContent(for: "g-88"))

        gate.markFailed(for: "dr-42")
        XCTAssertTrue(gate.shouldLoad(for: "dr-42"))
        XCTAssertFalse(gate.shouldClearExistingContent(for: "dr-42"))
    }

    func testBindruneKeyboardTablesAndController() throws {
        let engine = try Self.makeEngine()
        let mappings: [(scriptId: String, row: RuneKeyboardRow, expectedCount: Int)] = [
            ("elder-futhark", .elder, 11),
            ("younger-futhark", .younger, 53),
            ("medieval-runes", .medieval, 122),
        ]
        for (scriptId, row, expectedCount) in mappings {
            let res = try engine.wurda.bindrunes(scriptId)
            let engineDrawn = Set(res.combinations.filter(\.drawn).map(\.runes))
            let tableDrawn = RuneBindruneTables.drawnCombinations(for: row)
            XCTAssertEqual(tableDrawn.count, expectedCount, "count mismatch for \(scriptId)")
            XCTAssertEqual(tableDrawn, engineDrawn, "table mismatch vs engine for \(scriptId)")
        }
        XCTAssertTrue(RuneBindruneTables.drawnCombinations(for: .angloSaxon).isEmpty)

        // Trailing chain and allowed next runes (2-rune & 3-rune).
        XCTAssertEqual(RuneBindruneController.trailingRuneChain(in: nil), "")
        XCTAssertEqual(RuneBindruneController.trailingRuneChain(in: " "), "")
        XCTAssertEqual(RuneBindruneController.trailingRuneChain(in: "᛬"), "")
        XCTAssertEqual(RuneBindruneController.trailingRuneChain(in: "a"), "")
        XCTAssertEqual(RuneBindruneController.trailingRuneChain(in: "ᛆ\u{200D}"), "")
        XCTAssertEqual(RuneBindruneController.trailingRuneChain(in: "ᛆ\u{200D}ᚱ"), "ᛆᚱ")
        XCTAssertEqual(RuneBindruneController.trailingRuneChain(in: "ᛆ\u{200D}ᚢ\u{200D}ᚴ"), "ᛆᚢᚴ")

        let afterA = RuneBindruneController.allowedNextRunes(after: "ᛆ", in: .younger)
        XCTAssertTrue(afterA.contains("ᚱ"))
        XCTAssertFalse(afterA.contains("ᚦ") && !RuneBindruneTables.younger.contains("ᛆᚦ"))
        XCTAssertTrue(afterA.contains("ᚢ"))
        XCTAssertFalse(afterA.contains("ᛁ"))

        let afterAU = RuneBindruneController.allowedNextRunes(after: "ᛆ\u{200D}ᚢ", in: .younger)
        XCTAssertEqual(afterAU, ["ᚴ"])
        XCTAssertTrue(RuneBindruneController.allowedNextRunes(after: "ᛆ\u{200D}ᚢ\u{200D}ᚴ", in: .younger).isEmpty)
        XCTAssertTrue(RuneBindruneController.allowedNextRunes(after: "ᛆ", in: .angloSaxon).isEmpty)
        XCTAssertTrue(RuneBindruneController.allowedNextRunes(after: "ᛆ ", in: .younger).isEmpty)

        // Touch engine enforces allowedJoinRunes while keeping hold-and-slide alternates working.
        let vp = KeyboardViewport(width: 393, isPad: false, isLandscape: false, isCompactWidth: true)
        let layout = RuneKeyboardLayout.compute(viewport: vp, row: .younger, youngerForm: .longBranch, showLatin: true, needsGlobeKey: true)
        let kaunKey = try XCTUnwrap(layout.runeKeys.first(where: { $0.key.rune == "ᚴ" }))
        let issKey = try XCTUnwrap(layout.runeKeys.first(where: { $0.key.rune == "ᛁ" }))
        let arKey = try XCTUnwrap(layout.runeKeys.first(where: { $0.key.rune == "ᛅ" }))

        var te = RuneKeyboardTouchEngine()
        te.allowedJoinRunes = ["ᚴ"]
        XCTAssertTrue(te.touchBegan(id: 1, at: CGPoint(x: issKey.frame.midX, y: issKey.frame.midY), layout: layout).isEmpty)
        XCTAssertFalse(te.touchBegan(id: 2, at: CGPoint(x: kaunKey.frame.midX, y: kaunKey.frame.midY), layout: layout).isEmpty)
        XCTAssertEqual(te.touchEnded(id: 2, at: CGPoint(x: kaunKey.frame.midX, y: kaunKey.frame.midY), layout: layout), [.cancelHoldTimer, .insert("ᚴ")])

        // When only an alternate form is joinable (e.g. ᛆ on ᛅ key), hold-and-slide inserts ᛆ while quick tap inserts nothing.
        te.allowedJoinRunes = ["ᛆ"]
        XCTAssertTrue(RuneBindruneController.canJoinKey(arKey.key, allowed: ["ᛆ"]))
        _ = te.touchBegan(id: 3, at: CGPoint(x: arKey.frame.midX, y: arKey.frame.midY), layout: layout)
        XCTAssertEqual(te.touchEnded(id: 3, at: CGPoint(x: arKey.frame.midX, y: arKey.frame.midY), layout: layout), [.cancelHoldTimer])
        _ = te.touchBegan(id: 4, at: CGPoint(x: arKey.frame.midX, y: arKey.frame.midY), layout: layout)
        XCTAssertTrue(te.holdTimerFired(touchID: 4, keyID: arKey.key.id, layout: layout))
        let altIdx = try XCTUnwrap(te.activeAlternates?.options.firstIndex(of: "ᛆ"))
        let altFrame = try XCTUnwrap(te.activeAlternates?.itemFrames[altIdx])
        _ = te.touchMoved(id: 4, to: CGPoint(x: altFrame.midX, y: altFrame.midY), layout: layout)
        XCTAssertEqual(te.touchEnded(id: 4, at: CGPoint(x: altFrame.midX, y: altFrame.midY), layout: layout), [.insert("ᛆ")])

        // Safe delete under scalar-deleting host proxy.
        var scalarText = "ᛆ\u{200D}ᚢ\u{200D}ᚴ"
        RuneBindruneController.performDelete(
            readContext: { scalarText },
            deleteBackward: {
                var sv = Array(scalarText.unicodeScalars)
                if !sv.isEmpty { sv.removeLast() }
                scalarText = String(String.UnicodeScalarView(sv))
            },
            insertText: { scalarText.append($0) }
        )
        XCTAssertEqual(scalarText, "ᛆ\u{200D}ᚢ")
        RuneBindruneController.performDelete(
            readContext: { scalarText },
            deleteBackward: {
                var sv = Array(scalarText.unicodeScalars)
                if !sv.isEmpty { sv.removeLast() }
                scalarText = String(String.UnicodeScalarView(sv))
            },
            insertText: { scalarText.append($0) }
        )
        XCTAssertEqual(scalarText, "ᛆ")
        XCTAssertFalse(scalarText.unicodeScalars.contains(RuneBindruneController.zwjScalar))

        // Safe delete under grapheme-cluster-deleting host proxy.
        var clusterText = "ᛆ\u{200D}ᚱ"
        RuneBindruneController.performDelete(
            readContext: { clusterText },
            deleteBackward: {
                if !clusterText.isEmpty { clusterText.removeLast() }
            },
            insertText: { clusterText.append($0) }
        )
        XCTAssertEqual(clusterText, "ᛆ")
        XCTAssertFalse(clusterText.unicodeScalars.contains(RuneBindruneController.zwjScalar))

        // Never leave a stray ZWJ when deleting a trailing ZWJ.
        var strayText = "ᛆ\u{200D}"
        RuneBindruneController.performDelete(
            readContext: { strayText },
            deleteBackward: {
                var sv = Array(strayText.unicodeScalars)
                if !sv.isEmpty { sv.removeLast() }
                strayText = String(String.UnicodeScalarView(sv))
            },
            insertText: { strayText.append($0) }
        )
        XCTAssertFalse(strayText.unicodeScalars.last == RuneBindruneController.zwjScalar)
    }

    func testJoinKeyHostSignalGatingAndDeleteEverywhere() {
        let disabledLabel = "Join bindrune, works only in Wurda apps"
        let enabledLabel = "Join bindrune"

        // 1. No signal (nil): join stays off even after a joinable rune.
        var state = RuneBindruneController.JoinState()
        XCTAssertFalse(RuneBindruneController.hostShowsWurdaFont(contentTypeRawValue: nil))
        state.update(
            contextBeforeInput: "ᛆ",
            hostShowsWurdaFont: RuneBindruneController.hostShowsWurdaFont(contentTypeRawValue: nil),
            row: .younger
        )
        XCTAssertFalse(state.hostShowsWurdaFont)
        XCTAssertFalse(state.allowedJoinRunes.isEmpty)
        XCTAssertFalse(state.canActivateJoin)
        XCTAssertFalse(state.setJoinModeActive(true))
        XCTAssertFalse(state.isJoinModeActive)
        XCTAssertEqual(state.accessibilityLabel, disabledLabel)

        // 2. Unknown value: join stays off.
        for unknown in ["", "net.other.runes", "URL", "net.wurda.runes "] {
            XCTAssertFalse(RuneBindruneController.hostShowsWurdaFont(contentTypeRawValue: unknown), "expected false for \(unknown)")
            state.update(
                contextBeforeInput: "ᛆ",
                hostShowsWurdaFont: RuneBindruneController.hostShowsWurdaFont(contentTypeRawValue: unknown),
                row: .younger
            )
            XCTAssertFalse(state.canActivateJoin)
            XCTAssertFalse(state.isJoinModeActive)
            XCTAssertEqual(state.accessibilityLabel, disabledLabel)
        }

        // 3. Our signal ("net.wurda.runes"): join turns on and can activate.
        XCTAssertTrue(RuneBindruneController.hostShowsWurdaFont(contentTypeRawValue: "net.wurda.runes"))
        let changedToWurda = state.update(
            contextBeforeInput: "ᛆ",
            hostShowsWurdaFont: RuneBindruneController.hostShowsWurdaFont(contentTypeRawValue: "net.wurda.runes"),
            row: .younger
        )
        XCTAssertTrue(changedToWurda)
        XCTAssertTrue(state.hostShowsWurdaFont)
        XCTAssertTrue(state.canActivateJoin)
        XCTAssertEqual(state.accessibilityLabel, enabledLabel)
        XCTAssertTrue(state.setJoinModeActive(true))
        XCTAssertTrue(state.isJoinModeActive)

        // 4. Signal goes away while join mode is on: join mode ends immediately.
        let changedOnLeave = state.update(
            contextBeforeInput: "ᛆ",
            hostShowsWurdaFont: RuneBindruneController.hostShowsWurdaFont(contentTypeRawValue: nil),
            row: .younger
        )
        XCTAssertTrue(changedOnLeave)
        XCTAssertFalse(state.hostShowsWurdaFont)
        XCTAssertFalse(state.canActivateJoin)
        XCTAssertFalse(state.isJoinModeActive)
        XCTAssertEqual(state.accessibilityLabel, disabledLabel)

        // Returning to a Wurda field re-enables the key without auto-re-entering join mode.
        let changedOnReturn = state.update(
            contextBeforeInput: "ᛆ",
            hostShowsWurdaFont: RuneBindruneController.hostShowsWurdaFont(contentTypeRawValue: "net.wurda.runes"),
            row: .younger
        )
        XCTAssertTrue(changedOnReturn)
        XCTAssertTrue(state.canActivateJoin)
        XCTAssertFalse(state.isJoinModeActive)

        // 5. Delete after a joined pair works identically without the host signal.
        state.update(
            contextBeforeInput: "ᛆ\u{200D}ᚱ",
            hostShowsWurdaFont: false,
            row: .younger
        )
        XCTAssertFalse(state.canActivateJoin)

        var scalarPair = "ᛆ\u{200D}ᚱ"
        RuneBindruneController.performDelete(
            readContext: { scalarPair },
            deleteBackward: {
                var sv = Array(scalarPair.unicodeScalars)
                if !sv.isEmpty { sv.removeLast() }
                scalarPair = String(String.UnicodeScalarView(sv))
            },
            insertText: { scalarPair.append($0) }
        )
        XCTAssertEqual(scalarPair, "ᛆ")

        var clusterPair = "ᛆ\u{200D}ᚱ"
        RuneBindruneController.performDelete(
            readContext: { clusterPair },
            deleteBackward: {
                if !clusterPair.isEmpty { clusterPair.removeLast() }
            },
            insertText: { clusterPair.append($0) }
        )
        XCTAssertEqual(clusterPair, "ᛆ")
    }

    func testKeyboardBottomBarWithJoinKeyFitsNarrowestIPhone() throws {
        let viewports = [
            KeyboardViewport(width: 320, isPad: false, isLandscape: false, isCompactWidth: true),
            KeyboardViewport(width: 375, isPad: false, isLandscape: false, isCompactWidth: true),
            KeyboardViewport(width: 393, isPad: false, isLandscape: false, isCompactWidth: true),
            KeyboardViewport(width: 667, isPad: false, isLandscape: true, isCompactWidth: true),
            KeyboardViewport(width: 1032, isPad: true, isLandscape: false, isCompactWidth: false),
        ]
        for vp in viewports {
            let expectedHeight = RuneKeyboardMetrics.height(for: vp)
            for row in RuneKeyboardRow.allCases {
                let layout = RuneKeyboardLayout.compute(viewport: vp, row: row, youngerForm: .longBranch, showLatin: true, needsGlobeKey: true)
                XCTAssertEqual(layout.bounds.height, expectedHeight)
                let joinCtrl = try XCTUnwrap(layout.controls.first(where: { $0.id == .joinBindrune }))
                let spaceCtrl = try XCTUnwrap(layout.controls.first(where: { $0.id == .space }))
                XCTAssertGreaterThanOrEqual(joinCtrl.frame.width, 34)
                XCTAssertGreaterThanOrEqual(spaceCtrl.frame.width, 44)
                XCTAssertTrue(layout.bounds.contains(joinCtrl.frame))
                let bottomControls = layout.controls.filter {
                    switch $0.id {
                    case .globe, .punctSingle, .punctDouble, .joinBindrune, .space, .delete, .returnKey: return true
                    default: return false
                    }
                }.sorted { $0.frame.minX < $1.frame.minX }
                for i in 1..<bottomControls.count {
                    XCTAssertLessThanOrEqual(bottomControls[i - 1].frame.maxX, bottomControls[i].frame.minX + 0.01, "bottom bar overlap on \(vp.width)")
                }
            }
        }
    }

    @MainActor
    func testWriteBindrunesAndReadIgnoresZWJ() throws {
        let store = try Self.makeStore()
        let plain = try store.write(text: "Sigurðr ok Arnar", language: .oldNorse, oldNorseScript: .medieval, bindrunes: false)
        let joined = try store.write(text: "Sigurðr ok Arnar", language: .oldNorse, oldNorseScript: .medieval, bindrunes: true)
        XCTAssertFalse(BindruneHelper.hasBindrune(plain.primary.text))
        XCTAssertTrue(BindruneHelper.hasBindrune(joined.primary.text))
        XCTAssertEqual(BindruneHelper.stripZWJ(joined.primary.text), plain.primary.text)
        let bindRuns = BindruneHelper.splitRuns(joined.primary.text).filter { $0.kind == .bindrune }.map(\.text)
        XCTAssertEqual(bindRuns, ["ᚮ\u{200D}ᚴ", "ᛆ\u{200D}ᚱ", "ᛆ\u{200D}ᚱ"])

        // Read ignores U+200D identically.
        let rPlain = try store.readRunes(input: "ᛆᚱ", language: .oldNorse, oldNorseScript: .medieval)
        let rJoined = try store.readRunes(input: "ᛆ\u{200D}ᚱ", language: .oldNorse, oldNorseScript: .medieval)
        XCTAssertEqual(rJoined.plainText, rPlain.plainText)

        // Search filter ignores U+200D.
        let byPlain = InscriptionsCatalog.filter(store.allInscriptions, query: "ᛆᚱ", age: .all, region: .all, withPhotoOnly: false)
        let byJoined = InscriptionsCatalog.filter(store.allInscriptions, query: "ᛆ\u{200D}ᚱ", age: .all, region: .all, withPhotoOnly: false)
        XCTAssertFalse(byPlain.isEmpty)
        XCTAssertEqual(byJoined.map(\.id), byPlain.map(\.id))

        // RuneInscriptionIndex indexes runes inside bindrunes.
        let extracted = RuneInscriptionIndex.extractRunes(from: "ᛆ\u{200D}ᚱ", isStaveless: false)
        XCTAssertEqual(extracted.count, 2)
        XCTAssertEqual(extracted.distinct, Set(["ᛆ", "ᚱ"]))

        // Snippet formatter highlights the whole bindrune without splitting it.
        let segsA = RuneSnippetFormatter.segments(runes: "ᛏ ᛆ\u{200D}ᚱ ᚴ", targetChar: "ᛆ", isStaveless: false)
        XCTAssertEqual(segsA.filter(\.isHighlighted).map(\.text), ["ᛆ\u{200D}ᚱ"])
        let segsR = RuneSnippetFormatter.segments(runes: "ᛏ ᛆ\u{200D}ᚱ ᚴ", targetChar: "ᚱ", isStaveless: false)
        XCTAssertEqual(segsR.filter(\.isHighlighted).map(\.text), ["ᛆ\u{200D}ᚱ"])
    }

    @MainActor
    func testFindsBindrunesSpotCheck() throws {
        let store = try Self.makeStore()
        for id in ["vr-1", "g-100", "g-99", "g-70", "u-592", "sm-50"] {
            let item = try XCTUnwrap(store.inscriptionsById[id], "missing \(id)")
            let runes = try XCTUnwrap(item.runesText, "missing runes for \(id)")
            XCTAssertTrue(BindruneHelper.hasBindrune(runes), "expected ZWJ bindrune in \(id): \(runes)")
        }
        let staveless = store.allInscriptions.filter(\.isStaveless)
        XCTAssertFalse(staveless.isEmpty)
        for item in staveless {
            if let r = item.runesText {
                XCTAssertFalse(BindruneHelper.hasBindrune(r), "staveless find \(item.id) must not contain ZWJ")
            }
        }
    }

    @MainActor
    func testBundledMapDataCountsEasternEuropeRuneFilterNearbyAndSpeed() throws {
        guard let mapDir = ProcessInfo.processInfo.environment["RUNATAL_MAP_DIR"] else {
            if ProcessInfo.processInfo.environment["CI"] != nil {
                XCTFail("RUNATAL_MAP_DIR must be set in CI")
            }
            throw XCTSkip("RUNATAL_MAP_DIR not set")
        }
        let store = try Self.makeStore(withPhotos: true)
        let mapURL = URL(fileURLWithPath: mapDir)

        // 1. Measure first open (outline + points + facets load + prepare + spot clustering).
        let openStart = CFAbsoluteTimeGetCurrent()
        let gp = try XCTUnwrap(RunatalMapDataStore.loadGeometryAndPoints(fromFolder: mapURL))
        let facets = try XCTUnwrap(RunatalMapDataStore.loadFacets(fromFolder: mapURL))
        store.setMapDataForTesting(geometryAndPoints: gp, facets: facets)
        let openMs = (CFAbsoluteTimeGetCurrent() - openStart) * 1000
        print(String(format: "RUNATAL_MAP_PERF firstOpen=%.1fms spots=%d", openMs, store.mapState.spots.count))
        XCTAssertLessThan(openMs, 500.0, "First opening of map with 6,690 finds should take under 500 ms (got \(openMs) ms)")

        // 2. Exact corpus counts: 6,690 total, 6,422 mapped, 268 unmapped.
        XCTAssertEqual(store.allInscriptions.count, 6690)
        XCTAssertEqual(store.mapState.pointsByID.count, 6422)
        XCTAssertEqual(store.mapState.unmappedInscriptions.count, 268)
        XCTAssertEqual(WurdaMapCopy.missingFromMap(0), "0 finds are not on the map, because we don't know exactly where they were found.")
        XCTAssertEqual(WurdaMapCopy.missingFromMap(1), "1 find is not on the map, because we don't know exactly where it was found.")
        XCTAssertEqual(WurdaMapCopy.missingFromMap(268), "268 finds are not on the map, because we don't know exactly where they were found.")

        // 3. Eastern Europe returns 13 finds, including Staraja Ladoga and Novgorod.
        let filterStart = CFAbsoluteTimeGetCurrent()
        var eastState = InscriptionsFilterState()
        eastState.regions = ["eastern-europe"]
        let eastResult = InscriptionsFilterEngine.evaluate(
            prepared: store.mapState.preparedInscriptions,
            state: eastState
        )
        let filterMs = (CFAbsoluteTimeGetCurrent() - filterStart) * 1000
        print(String(format: "RUNATAL_MAP_PERF filterEval=%.1fms easternEurope=%d", filterMs, eastResult.filtered.count))
        XCTAssertLessThan(filterMs, 100.0, "Filter evaluation should complete within 100 ms (got \(filterMs) ms)")
        XCTAssertEqual(eastResult.filtered.count, 13, "Expected 13 Eastern Europe finds")
        let eastPlaces = eastResult.filtered.compactMap { $0.findPlace.place?.lowercased() }.joined(separator: " | ")
        XCTAssertTrue(eastPlaces.contains("ladoga") || eastResult.filtered.contains(where: { ($0.findPlace.parish ?? "").lowercased().contains("ladoga") }), "Expected Staraja Ladoga in Eastern Europe finds: \(eastPlaces)")
        XCTAssertTrue(eastPlaces.contains("novgorod") || eastResult.filtered.contains(where: { ($0.findPlace.parish ?? "").lowercased().contains("novgorod") }), "Expected Novgorod in Eastern Europe finds: \(eastPlaces)")

        // 4. Region second level (Sweden -> Uppland narrows to Uppland).
        var swedenState = InscriptionsFilterState()
        swedenState.regions = ["sweden/uppland"]
        let uppland = InscriptionsFilterEngine.evaluate(
            prepared: store.mapState.preparedInscriptions,
            state: swedenState
        )
        XCTAssertGreaterThan(uppland.filtered.count, 1000)

        // 5. Rune filter works on the map state.
        let elderFehu = try XCTUnwrap(store.runeBlock(for: "elder.fehu"))
        let fehuIDs = Set(store.runeInscriptionIndex.inscriptionIDs(scriptId: elderFehu.scriptId, runeChar: elderFehu.char ?? ""))
        store.mapState.setRuneFilter(id: elderFehu.letterId, inscriptionIDs: fehuIDs)
        XCTAssertEqual(store.mapState.filteredInscriptions.count, fehuIDs.count)
        XCTAssertGreaterThan(store.mapState.spots.count, 10)
        store.mapState.clearAllFiltersAndSearch()

        // 6. Nearby lookup on DR 42 returns 4 mapped neighbours excluding dr-42.
        let dr42 = try XCTUnwrap(store.inscriptionsById["dr-42"])
        let dr42Pt = try XCTUnwrap(store.mapState.pointsByID[dr42.id])
        let others = store.allInscriptions.filter { $0.id != "dr-42" }.compactMap { store.mapState.inputsByID[$0.id] }
        let nearby = MapNearby.findNearby(
            selfId: "dr-42",
            selfPoint: dr42Pt,
            candidates: others,
            pointsById: store.mapState.pointsByID,
            limit: 4
        )
        XCTAssertEqual(nearby.count, 4)
        XCTAssertFalse(nearby.contains(where: { $0.inscription.id == "dr-42" }))

        // 7. Search through mapState matches ZWJ-stripped runes and featured titles identically to InscriptionsCatalog.
        let byPlainCatalog = InscriptionsCatalog.filter(store.allInscriptions, query: "ᛆᚱ", age: .all, region: .all, withPhotoOnly: false)
        store.mapState.query = "ᛆᚱ"
        let byPlainMap = store.mapState.filteredInscriptions
        XCTAssertEqual(byPlainMap.count, byPlainCatalog.count, "mapState search must match rune text identically to InscriptionsCatalog")
        XCTAssertGreaterThan(byPlainMap.count, 700)
        store.mapState.query = "ᛆ\u{200D}ᚱ"
        XCTAssertEqual(store.mapState.filteredInscriptions.map(\.id), byPlainMap.map(\.id), "mapState search must ignore ZWJ inside bindrunes")
        store.mapState.query = "Kylver stone"
        XCTAssertTrue(store.mapState.filteredInscriptions.contains(where: { $0.id == "g-88" }), "mapState search must match featured titles")
        store.mapState.clearAllFiltersAndSearch()

        // 8. Corrupt / missing map files return nil and flag failure cleanly.
        let tmpBadDir = FileManager.default.temporaryDirectory.appendingPathComponent("runatal-bad-map-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmpBadDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpBadDir) }
        XCTAssertNil(RunatalMapDataStore.loadFacets(fromFolder: tmpBadDir))
        XCTAssertNil(RunatalMapDataStore.loadGeometryAndPoints(fromFolder: tmpBadDir))
        try Data("{not json".utf8).write(to: tmpBadDir.appendingPathComponent("facets.json"))
        try Data("{not json".utf8).write(to: tmpBadDir.appendingPathComponent("outline.json"))
        try Data("{not json".utf8).write(to: tmpBadDir.appendingPathComponent("points.json"))
        XCTAssertNil(RunatalMapDataStore.loadFacets(fromFolder: tmpBadDir))
        XCTAssertNil(RunatalMapDataStore.loadGeometryAndPoints(fromFolder: tmpBadDir))

        // 9. Jumping to a find keeps non-conflicting filters and explains when conflicting filters are cleared.
        store.mapState.selectAge(.viking)
        store.mapState.requestOpenMapForInscription("dr-42") // Viking Age -> keep filter, no notice
        XCTAssertEqual(store.mapState.selectedAge, .viking)
        XCTAssertNil(store.mapState.clearedFiltersNotice)
        store.mapState.selectAge(.early)
        store.mapState.requestOpenMapForInscription("dr-42") // Hidden by Early -> clear filter with notice
        XCTAssertEqual(store.mapState.selectedAge, .all)
        XCTAssertNotNil(store.mapState.clearedFiltersNotice)
        store.mapState.clearAllFiltersAndSearch()
        store.mapState.clearedFiltersNotice = nil

        // 9b. inViewInscriptions excludes finds positioned behind the closed iPhone bottom sheet.
        let drPt = try XCTUnwrap(store.mapState.pointsByID["dr-42"])
        let sheetInset = 68.0
        let viewW = 390.0
        let viewH = 600.0
        let z = 1.0
        let behindY = drPt.y - ((viewH - sheetInset + 10.0) - viewH / 2.0) / z
        store.mapState.viewportSize = CGSize(width: viewW, height: viewH)
        store.mapState.camera = MapCamera(cx: drPt.x, cy: behindY, zoom: z)
        store.mapState.viewportBottomInset = 0
        XCTAssertTrue(store.mapState.inViewInscriptions.contains { $0.id == "dr-42" })
        store.mapState.viewportBottomInset = sheetInset
        XCTAssertFalse(store.mapState.inViewInscriptions.contains { $0.id == "dr-42" })
        store.mapState.viewportBottomInset = 0
        store.mapState.viewportSize = .zero
        store.mapState.camera = nil

        // 10. Measure 60-frame offscreen CoreGraphics canvas render timing across all 6,422 mapped spots.
        let w = 390, h = 640
        let cs = CGColorSpaceCreateDeviceRGB()
        let ctx = try XCTUnwrap(CGContext(
            data: nil,
            width: w * 2,
            height: h * 2,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.scaleBy(x: 2, y: 2)
        let palette = WurdaMapPalette.resolve(isDark: false, accent: .red)
        let baseCache = MapBaseLayerCache()
        let spots = store.mapState.spots
        let baseCam = MapProjection.fitBoundsToCamera(
            bounds: MapProjection.defaultNordicBounds,
            width: Double(w),
            height: Double(h),
            paddingPx: 20,
            minSpan: 260,
            maxZoom: 24,
            minZoom: 0.08
        )
        // Warm cache (frame 0).
        MapCanvasRenderer.render(
            in: ctx, width: Double(w), height: Double(h), scale: 2,
            geometry: gp.geometry, spots: spots, camera: baseCam, palette: palette,
            selectedSpotKey: nil, highlightedSpotKey: nil, hoveredSpotKey: nil,
            excludedRects: [], isMini: false, baseCache: baseCache
        )
        let renderStart = CFAbsoluteTimeGetCurrent()
        for i in 0..<60 {
            let shifted = MapCamera(cx: baseCam.cx + Double(i) * 1.5, cy: baseCam.cy - Double(i) * 0.5, zoom: baseCam.zoom)
            MapCanvasRenderer.render(
                in: ctx, width: Double(w), height: Double(h), scale: 2,
                geometry: gp.geometry, spots: spots, camera: shifted, palette: palette,
                selectedSpotKey: nil, highlightedSpotKey: nil, hoveredSpotKey: nil,
                excludedRects: [], isMini: false, baseCache: baseCache
            )
        }
        let renderMs = (CFAbsoluteTimeGetCurrent() - renderStart) * 1000
        let avgMs = renderMs / 60.0
        print(String(format: "RUNATAL_MAP_PERF pan60Frames=%.1fms avgFrame=%.2fms impliedFPS=%.1f", renderMs, avgMs, 1000.0 / max(avgMs, 0.01)))
    }

    @MainActor
    func testKenningsPresentationRulesAcrossScriptsAndWatch() throws {
        // Synthetic check for manuscript deduplication, "Show all" expansion, and Watch exclusion.
        let sampleWorkJS = LoreWork(
            id: "js-43-4to",
            title: "JS 43 4to",
            author: "Unknown",
            year: "1660-1680",
            publication: "National and University Library of Iceland",
            url: "https://handrit.is/manuscript/view/is/JS04-0043",
            licence: "Public domain",
            opened: true,
            notes: nil
        )
        let sampleWorkIBR = LoreWork(
            id: "ibr-23-8vo",
            title: "ÍBR 23 8vo",
            author: "Unknown",
            year: "18th-19th c.",
            publication: "National and University Library of Iceland",
            url: "https://handrit.is/manuscript/view/is/IBR08-0023",
            licence: "Public domain",
            opened: true,
            notes: nil
        )
        func makeKenning(
            id: String,
            sourceKind: String,
            letterId: String,
            phrase: String,
            meaning: String,
            kind: String,
            stanzaId: String? = nil,
            manuscript: String? = nil,
            workId: String = "js-43-4to"
        ) -> LoreKenning {
            LoreKenning(
                id: id,
                sourceKind: sourceKind,
                stanzaId: stanzaId,
                inscriptionId: nil,
                inscriptionSignum: nil,
                letterId: letterId,
                unmappedReason: nil,
                runeValueNote: nil,
                edition: phrase,
                normalised: phrase,
                manuscript: manuscript,
                kind: kind,
                kindDoubtful: false,
                kindNote: nil,
                readingUncertain: false,
                uncertaintyNote: nil,
                translations: ["en": LoreKenningTranslation(literal: meaning, status: "unreviewed_wurda_translation", reviewedBy: nil, reviewedDate: nil, note: nil)],
                words: [],
                sources: [LoreSourceRef(workId: workId, locator: manuscript, citedVia: nil, note: nil)]
            )
        }
        func makeBlock(_ id: String, script: String, related: [RuneLinkSummary] = []) -> RuneBlock {
            RuneBlock(
                scriptId: script,
                scriptName: script,
                letterId: id,
                char: "ᚠ",
                forms: [],
                translit: "f",
                sounds: ["f"],
                names: [],
                meaning: nil,
                meaningScriptId: nil,
                stanzas: [],
                kennings: [],
                inscriptions: [],
                relatedRunes: related
            )
        }
        let feElder = makeBlock("elder.fehu", script: "elder-futhark", related: [
            RuneLinkSummary(letterId: "med.fe", scriptId: "medieval-runes", char: "ᚠ", name: "fé", kind: .same, direction: .outgoing, sources: [], note: nil),
            RuneLinkSummary(letterId: "fu.feoh", scriptId: "anglo-frisian-futhorc", char: "ᚠ", name: "feoh", kind: .same, direction: .outgoing, sources: [], note: nil),
        ])
        let feMed = makeBlock("med.fe", script: "medieval-runes", related: [
            RuneLinkSummary(letterId: "elder.fehu", scriptId: "elder-futhark", char: "ᚠ", name: "*fehu", kind: .same, direction: .incoming, sources: [], note: nil),
        ])
        let feAnglo = makeBlock("fu.feoh", script: "anglo-frisian-futhorc", related: [
            RuneLinkSummary(letterId: "elder.fehu", scriptId: "elder-futhark", char: "ᚠ", name: "*fehu", kind: .same, direction: .incoming, sources: [], note: nil),
        ])
        let blocks = ["elder.fehu": feElder, "med.fe": feMed, "fu.feoh": feAnglo]
        let works = ["js-43-4to": sampleWorkJS, "ibr-23-8vo": sampleWorkIBR]
        let kenningsMap: [String: [LoreKenning]] = [
            "med.fe": [
                makeKenning(id: "icelandic.1.1", sourceKind: "poem_stanza", letterId: "med.fe", phrase: "frænda róg", meaning: "strife of kinsfolk", kind: "kenning", stanzaId: "icelandic.1"),
                makeKenning(id: "norwegian.1.1", sourceKind: "poem_stanza", letterId: "med.fe", phrase: "frænda róg", meaning: "strife of kinsfolk", kind: "kenning", stanzaId: "norwegian.1"),
                makeKenning(id: "icelandic.1.2", sourceKind: "poem_stanza", letterId: "med.fe", phrase: "flæðar viti", meaning: "beacon of the flood-tide", kind: "kenning", stanzaId: "icelandic.1"),
                makeKenning(id: "icelandic.1.3", sourceKind: "poem_stanza", letterId: "med.fe", phrase: "grafseiðs gata", meaning: "path of the grave-fish", kind: "kenning", stanzaId: "icelandic.1"),
                makeKenning(id: "icelandic.1.4", sourceKind: "poem_stanza", letterId: "med.fe", phrase: "extra phrase", meaning: "fourth poem phrase", kind: "description", stanzaId: "icelandic.1"),
                makeKenning(id: "js43.1", sourceKind: "manuscript", letterId: "med.fe", phrase: "hesta högg", meaning: "blow of horses", kind: "kenning", manuscript: "JS 43 4to, 194v", workId: "js-43-4to"),
                makeKenning(id: "ibr23.1", sourceKind: "manuscript", letterId: "med.fe", phrase: "hesta högg", meaning: "blow of horses", kind: "kenning", manuscript: "ÍBR 23 8vo, p. 131", workId: "ibr-23-8vo"),
                makeKenning(id: "js43.2", sourceKind: "manuscript", letterId: "med.fe", phrase: "aura tala", meaning: "count of coins", kind: "kenning", manuscript: "JS 43 4to, 194v", workId: "js-43-4to"),
                makeKenning(id: "js43.3", sourceKind: "manuscript", letterId: "med.fe", phrase: "manns töf", meaning: "what keeps a man busy", kind: "kenning", manuscript: "JS 43 4to, 195r", workId: "js-43-4to"),
                makeKenning(id: "js43.4", sourceKind: "manuscript", letterId: "med.fe", phrase: "vinur höfðingja", meaning: "friend of chieftains", kind: "kenning", manuscript: "JS 43 4to, 195r", workId: "js-43-4to"),
            ],
            "fu.feoh": [
                makeKenning(id: "old-english.1.1", sourceKind: "poem_stanza", letterId: "fu.feoh", phrase: "frōfur fīra gehwylcum", meaning: "comfort to every person", kind: "kenning", stanzaId: "old-english.1"),
            ],
        ]

        // 1. ᚠ shows `frænda róg` once with both poem sources, and Elder includes Anglo-Saxon.
        let elderPres = RuneKenningsPresenter.present(for: feElder, in: blocks, kenningsByLetterId: kenningsMap, worksById: works)
        XCTAssertTrue(elderPres.isElderOnlyRelated)
        XCTAssertEqual(elderPres.kenningRows.filter { $0.phrase == "frænda róg" }.count, 1)
        XCTAssertEqual(elderPres.kenningRows.first(where: { $0.phrase == "frænda róg" })?.sources.count, 2)
        XCTAssertTrue(elderPres.kenningRows.contains { $0.phrase == "frōfur fīra gehwylcum" })

        // 2. "Show all" reveals every manuscript phrase; duplicate across JS 43 + ÍBR 23 is one row with both sources.
        XCTAssertEqual(elderPres.manuscriptRows.count, 4)
        XCTAssertEqual(elderPres.visibleManuscriptRows(showAll: false).count, 3)
        XCTAssertEqual(elderPres.visibleManuscriptRows(showAll: true).count, 4)
        XCTAssertEqual(elderPres.manuscriptRows.first(where: { $0.phrase == "hesta högg" })?.sources.count, 2)

        // 3. Watch shows at most 3 poem phrases and 0 manuscript phrases.
        let watchRows = elderPres.watchRows(limit: 3)
        XCTAssertEqual(watchRows.count, 3)
        XCTAssertFalse(watchRows.contains { $0.phrase == "hesta högg" })
        XCTAssertFalse(watchRows.contains { $0.phrase == "vinur höfðingja" })

        // 4. Anglo-Saxon shows ONLY Old English phrases and NEVER Nordic or manuscript phrases.
        let angloPres = RuneKenningsPresenter.present(for: feAnglo, in: blocks, kenningsByLetterId: kenningsMap, worksById: works)
        XCTAssertEqual(angloPres.kenningRows.map(\.phrase), ["frōfur fīra gehwylcum"])
        XCTAssertTrue(angloPres.manuscriptRows.isEmpty)
        XCTAssertFalse(angloPres.kenningRows.contains { $0.phrase == "frænda róg" })

        // 5. Synthetic checks for ᛒ (lítit tré) and ᛇ / OE ēoh (hyrde fȳres).
        let bjorkMed = makeBlock("med.bjork", script: "medieval-runes")
        let eihwazElder = makeBlock("elder.eihwaz", script: "elder-futhark", related: [
            RuneLinkSummary(letterId: "fu.eoh", scriptId: "anglo-frisian-futhorc", char: "ᛇ", name: "ēoh", kind: .same, direction: .outgoing, sources: [], note: nil),
        ])
        let eohAnglo = makeBlock("fu.eoh", script: "anglo-frisian-futhorc", related: [
            RuneLinkSummary(letterId: "elder.eihwaz", scriptId: "elder-futhark", char: "ᛇ", name: "*ī(h)waz", kind: .same, direction: .incoming, sources: [], note: nil),
        ])
        let extraBlocks = ["med.bjork": bjorkMed, "elder.eihwaz": eihwazElder, "fu.eoh": eohAnglo]
        let extraKennings: [String: [LoreKenning]] = [
            "med.bjork": [
                makeKenning(id: "icelandic.13.1", sourceKind: "poem_stanza", letterId: "med.bjork", phrase: "lítit tré", meaning: "small tree", kind: "description", stanzaId: "icelandic.13"),
            ],
            "fu.eoh": [
                makeKenning(id: "old-english.13.1", sourceKind: "poem_stanza", letterId: "fu.eoh", phrase: "hyrde fȳres", meaning: "keeper of fire", kind: "kenning", stanzaId: "old-english.13"),
            ],
        ]
        let bjorkSynth = RuneKenningsPresenter.present(for: bjorkMed, in: extraBlocks, kenningsByLetterId: extraKennings, worksById: works)
        XCTAssertTrue(bjorkSynth.descriptionRows.contains { $0.phrase == "lítit tré" }, "ᛒ must show lítit tré")
        let eihwazSynth = RuneKenningsPresenter.present(for: eihwazElder, in: extraBlocks, kenningsByLetterId: extraKennings, worksById: works)
        XCTAssertTrue(eihwazSynth.kenningRows.contains { $0.phrase == "hyrde fȳres" }, "ᛇ must show hyrde fȳres")
        let eohSynth = RuneKenningsPresenter.present(for: eohAnglo, in: extraBlocks, kenningsByLetterId: extraKennings, worksById: works)
        XCTAssertTrue(eohSynth.kenningRows.contains { $0.phrase == "hyrde fȳres" }, "OE ēoh must show hyrde fȳres")

        // 6. Rune without phrases produces empty presentation (no section shown).
        let emptyBlock = makeBlock("fu.thorn", script: "anglo-frisian-futhorc")
        let emptyPres = RuneKenningsPresenter.present(for: emptyBlock, in: ["fu.thorn": emptyBlock], kenningsByLetterId: kenningsMap, worksById: works)
        XCTAssertTrue(emptyPres.isEmpty)

        // 7. Real-pack checks (if RUNATAL_PACKS_DIR is set).
        if let store = try? Self.makeStore() {
            let bjork = try XCTUnwrap(store.runeBlock(for: "med.bjork"))
            let bjorkPres = store.presentedKennings(for: bjork)
            XCTAssertTrue(bjorkPres.descriptionRows.contains { $0.phrase == "lítit tré" }, "ᛒ must show lítit tré")

            let elderB = try XCTUnwrap(store.runeBlock(for: "elder.berkanan"))
            let elderBPres = store.presentedKennings(for: elderB)
            XCTAssertTrue(elderBPres.descriptionRows.contains { $0.phrase == "lítit tré" }, "Elder ᛒ must show lítit tré")

            let elderF = try XCTUnwrap(store.runeBlock(for: "elder.fehu"))
            let elderFPres = store.presentedKennings(for: elderF)
            XCTAssertEqual(elderFPres.kenningRows.filter { $0.phrase == "frænda róg" }.count, 1, "ᚠ must show frænda róg once")

            // Old English phrases arrive with the rune-lore release newer than 2026.12.27-1.
            // Remove this guard when pinning the new signed release.
            if store.coreInfo?.runeLorePack?.dataVersion != "2026.12.27-1" {
                let eihwaz = try XCTUnwrap(store.runeBlock(for: "elder.eihwaz"))
                let eihwazPres = store.presentedKennings(for: eihwaz)
                XCTAssertTrue(eihwazPres.kenningRows.contains { $0.phrase == "hyrde fȳres" }, "Elder ᛇ must show hyrde fȳres")

                let oeEoh = try XCTUnwrap(store.runeBlock(for: "fu.eoh"))
                let oeEohPres = store.presentedKennings(for: oeEoh)
                XCTAssertTrue(oeEohPres.kenningRows.contains { $0.phrase == "hyrde fȳres" }, "OE ēoh must show hyrde fȳres")
            }

            // No Anglo-Saxon page may show a Nordic phrase or manuscript phrase.
            for blk in store.runeBlocksById.values where blk.scriptId == "anglo-frisian-futhorc" {
                let p = store.presentedKennings(for: blk)
                XCTAssertTrue(p.manuscriptRows.isEmpty, "\(blk.letterId) must not show manuscript phrases")
                for row in p.kenningRows + p.descriptionRows {
                    XCTAssertFalse(row.sources.contains { $0.label == "Icelandic" || $0.label == "Norwegian" || $0.label == "Swedish" }, "\(blk.letterId) showed Nordic phrase \(row.phrase)")
                }
            }
        }
    }
}
