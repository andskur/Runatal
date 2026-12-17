//
//  DataMigrationTests.swift
//  RunatalTests
//

import XCTest
@testable import Runatal

private enum StrictJSONValidationError: Error, Equatable {
    case invalidUTF8
    case trailingComma
}

final class DataMigrationTests: XCTestCase {
    private func validateStrictRFC8259JSON(data: Data) throws {
        guard let text = String(data: data, encoding: .utf8) else {
            throw StrictJSONValidationError.invalidUTF8
        }

        // Reject trailing commas before closing brackets or braces outside string literals.
        var inString = false
        var isEscaped = false
        var lastNonWhitespace: Character?

        for character in text {
            if inString {
                if isEscaped {
                    isEscaped = false
                } else if character == "\\" {
                    isEscaped = true
                } else if character == "\"" {
                    inString = false
                    lastNonWhitespace = character
                }
                continue
            }

            if character == "\"" {
                inString = true
                continue
            }

            if character == " " || character == "\t" || character == "\n" || character == "\r" {
                continue
            }

            if (character == "]" || character == "}") && lastNonWhitespace == "," {
                throw StrictJSONValidationError.trailingComma
            }

            lastNonWhitespace = character
        }

        _ = try JSONSerialization.jsonObject(with: data, options: [])
    }

    private func validateStrictRFC8259Resource(_ resource: String, bundle: Bundle = .main) throws {
        let url = try XCTUnwrap(bundle.url(forResource: resource, withExtension: "json"))
        let data = try Data(contentsOf: url)
        try validateStrictRFC8259JSON(data: data)
    }

    func testStrictJSONValidatorAllowsCommasInsideStrings() throws {
        let validJSON = #"{"text": "Hello, ] world, } \" , }"}"#
        let data = Data(validJSON.utf8)

        XCTAssertNoThrow(try validateStrictRFC8259JSON(data: data))
    }

    func testStrictJSONValidatorRejectsTrailingCommas() {
        let trailingArrayComma = Data(#"[{"name": "Test"},]"#.utf8)
        XCTAssertThrowsError(try validateStrictRFC8259JSON(data: trailingArrayComma)) { error in
            XCTAssertEqual(error as? StrictJSONValidationError, .trailingComma)
        }

        let trailingObjectComma = Data(#"{"name": "Test",}"#.utf8)
        XCTAssertThrowsError(try validateStrictRFC8259JSON(data: trailingObjectComma)) { error in
            XCTAssertEqual(error as? StrictJSONValidationError, .trailingComma)
        }
    }

    func testBundledJSONAssetsPassStrictRFC8259Validation() throws {
        try validateStrictRFC8259Resource("ElderFuthark")
        try validateStrictRFC8259Resource("RunePoems")
    }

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
        // Relies on RunatalApp.init() having populated the shared Core Data store via TEST_HOST.
        XCTAssertNil(DataMigration.shared.migrationErrorMessage)

        let poemsController = RunePoemsController()
        XCTAssertEqual(poemsController.loadedRunePoems.count, 4)
        for poem in poemsController.loadedRunePoems {
            XCTAssertGreaterThan(poem.strophes?.count ?? 0, 0)
            XCTAssertNotNil(poem.strophes as? Set<Strophe>, "Expected poem.strophes to bridge to Set<Strophe>")
        }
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
