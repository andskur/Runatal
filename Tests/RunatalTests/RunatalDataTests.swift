import Foundation
import Wurda
import XCTest

final class RunatalDataTests: XCTestCase {
    private static func makeEngine() throws -> RunatalEngine {
        guard let dir = ProcessInfo.processInfo.environment["RUNATAL_PACKS_DIR"] else {
            throw XCTSkip("RUNATAL_PACKS_DIR not set")
        }
        let base = URL(fileURLWithPath: dir)
        let items = try FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: nil)
        let rl = items.first { $0.lastPathComponent.hasPrefix("wurda-rune-lore-") && $0.pathExtension == "wpk" }
        let ins = items
            .filter { $0.lastPathComponent.hasPrefix("wurda-inscriptions-") && $0.pathExtension == "wpk" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        return try RunatalEngine.open(runeLoreURL: rl, inscriptionURLs: ins, requireSignedRuneLore: false)
    }

    @MainActor
    private static func makeStore() throws -> RunatalStore {
        let engine = try makeEngine()
        let store = RunatalStore()
        try store.configure(with: engine)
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
    func testPerthoIsMarkedDisputedWithExplanations() throws {
        let store = try Self.makeStore()
        let pertho = try XCTUnwrap(store.runeBlock(for: "elder.pertho"))
        XCTAssertEqual(pertho.meaning?.status, "disputed")
        XCTAssertGreaterThanOrEqual(pertho.meaning?.competingExplanations.count ?? 0, 2)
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
        let find = try XCTUnwrap(store.finds.first { $0.id == "n-a104" })
        XCTAssertEqual(find.spec.proposedReading, "Guðrún")
        let names = store.na104Kennings.map(\.runeName)
        XCTAssertEqual(names, ["kaun", "úr", "þurs", "reið", "úr", "nauðr"])
        XCTAssertFalse(store.icelandicParallels.isEmpty)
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
        XCTAssertEqual(on.variants.count, 2)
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
            ("younger-futhark.long-branch", RuneKeyboardTables.younger),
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

        // Verify required long-press alternates are present on key runes.
        let youngerById = Dictionary(uniqueKeysWithValues: RuneKeyboardTables.younger.map { ($0.id, $0) })
        XCTAssertTrue(try XCTUnwrap(youngerById["yf-lb.ass"]).alternates.contains("ᚭ"))
        XCTAssertTrue(try XCTUnwrap(youngerById["yf-lb.hagall"]).alternates.contains("ᚽ"))
        XCTAssertTrue(try XCTUnwrap(youngerById["yf-lb.sol"]).alternates.contains("ᛌ"))
        XCTAssertTrue(try XCTUnwrap(youngerById["yf-lb.tyr"]).alternates.contains("ᛐ"))
        XCTAssertTrue(try XCTUnwrap(youngerById["yf-lb.yr"]).alternates.contains("ᛧ"))

        let elderById = Dictionary(uniqueKeysWithValues: RuneKeyboardTables.elder.map { ($0.id, $0) })
        XCTAssertTrue(try XCTUnwrap(elderById["elder.hagalaz"]).alternates.contains("ᚻ"))
        XCTAssertTrue(try XCTUnwrap(elderById["elder.sowilo"]).alternates.contains("ᛋ"))
        XCTAssertTrue(try XCTUnwrap(elderById["elder.ingwaz"]).alternates.contains("ᛝ"))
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
}
