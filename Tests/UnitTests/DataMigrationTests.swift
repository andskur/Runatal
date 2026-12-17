//
//  DataMigrationTests.swift
//  RunatalTests
//
//  Created by Codex on 17.12.26.
//

import XCTest
@testable import Runatal

final class DataMigrationTests: XCTestCase {
    func testDecodeElderFutharkJSON() throws {
        let runes = try DataMigration.loadJSON([RuneJSON].self, fromResource: "ElderFuthark", bundle: .main)

        XCTAssertEqual(runes.count, 24)
        for rune in runes {
            XCTAssertFalse(rune.Symbol.isEmpty)
            XCTAssertFalse(rune.Name.isEmpty)
            XCTAssertFalse(rune.Sound.isEmpty)
            XCTAssertFalse(rune.Meaning.English.isEmpty)
            XCTAssertFalse(rune.Meaning.Russian.isEmpty)
        }
    }

    func testDecodeRunePoemsJSON() throws {
        let poems = try DataMigration.loadJSON([RunePoemJSON].self, fromResource: "RunePoems", bundle: .main)

        XCTAssertEqual(poems.count, 4)
        for poem in poems {
            XCTAssertFalse(poem.name.isEmpty)
            XCTAssertFalse(poem.origin.isEmpty)
            XCTAssertFalse(poem.strophes.isEmpty)
        }
    }

    func testRunePoemsControllerLoadedAfterStartupMigration() {
        XCTAssertNil(DataMigration.shared.migrationErrorMessage)

        let poemsController = RunePoemsController()
        XCTAssertEqual(poemsController.loadedRunePoems.count, 4)
    }

    func testLoadJSONThrowsWhenResourceMissing() {
        XCTAssertThrowsError(
            try DataMigration.loadJSON([RuneJSON].self, fromResource: "MissingAsset", bundle: .main)
        ) { error in
            guard case DataMigrationError.resourceNotFound(let resourceName) = error else {
                XCTFail("Expected resourceNotFound error, got \(error)")
                return
            }
            XCTAssertEqual(resourceName, "MissingAsset.json")
        }
    }

    func testLoadJSONThrowsOnMalformedJSON() throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("json")
        let malformedJSON = "{ invalid json"
        try malformedJSON.write(to: tempURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        XCTAssertThrowsError(try DataMigration.loadJSON([RunePoemJSON].self, from: tempURL)) { error in
            XCTAssertTrue(error is DecodingError, "Expected DecodingError, got \(error)")
        }
    }

    func testMigrateAllSurfacesErrorWhenResourceMissing() {
        let migration = DataMigration()
        let testBundle = Bundle(for: DataMigrationTests.self)

        migration.migrateAll(bundle: testBundle)

        XCTAssertNotNil(migration.migrationErrorMessage)
        XCTAssertTrue(migration.migrationErrorMessage?.contains("ElderFuthark.json") == true)
    }
}
