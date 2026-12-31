import XCTest

@MainActor
final class InscriptionsMapUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(
            app.tabBars.firstMatch.waitForExistence(timeout: 25) || app.buttons["Inscriptions"].waitForExistence(timeout: 25),
            "App should finish loading bundled packs"
        )
        return app
    }

    private func tapTab(_ app: XCUIApplication, _ name: String) {
        let tabButton = app.tabBars.buttons[name]
        if tabButton.exists {
            tabButton.tap()
            return
        }
        let matching = app.buttons.matching(NSPredicate(format: "label == %@", name))
        XCTAssertTrue(matching.firstMatch.waitForExistence(timeout: 5), "Expected tab \(name)")
        matching.element(boundBy: matching.count - 1).tap()
    }

    private func visibleSheetRows(in app: XCUIApplication) -> [XCUIElement] {
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'map-sheet-row-'")).allElementsBoundByIndex
        let bounds = app.frame
        return rows.filter { el in
            el.exists && el.isHittable
                && el.frame.width > 40
                && el.frame.height >= 40
                && el.frame.minY >= bounds.minY
                && el.frame.maxY <= bounds.maxY
        }
    }

    func testMapSwitchVisibleRowsBackAndEasternEuropeFilter() {
        let app = launchApp()
        tapTab(app, "Inscriptions")

        let mapBtn = app.buttons["inscriptions-view-mode-map"]
        XCTAssertTrue(mapBtn.waitForExistence(timeout: 15), "Expected List / Map switch on Inscriptions")
        let listBtn = app.buttons["inscriptions-view-mode-list"]
        if listBtn.exists && listBtn.isHittable { listBtn.tap() }
        mapBtn.tap()

        let sheetToggle = app.buttons["map-sheet-toggle"].firstMatch
        XCTAssertTrue(sheetToggle.waitForExistence(timeout: 15), "Expected bottom sheet toggle on map")

        // Pan slightly.
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.40, dy: 0.46))
        start.press(forDuration: 0.05, thenDragTo: end)

        // Expand sheet and verify genuinely visible rows.
        sheetToggle.tap()
        let deadline = Date().addingTimeInterval(8)
        var rows: [XCUIElement] = []
        while Date() < deadline {
            rows = visibleSheetRows(in: app)
            if !rows.isEmpty { break }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        XCTAssertGreaterThan(rows.count, 0, "Bottom sheet must display visible, hittable rows with non-zero frames")

        // Open a find and verify Where it was found card appears.
        rows[0].tap()
        let miniMap = app.descendants(matching: .any)["find-where-found-map"].firstMatch
        let whereHeader = app.staticTexts["Where it was found"].firstMatch
        var foundWhere = miniMap.waitForExistence(timeout: 4) || whereHeader.exists
        for _ in 0..<8 where !foundWhere {
            let s = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
            let e = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
            s.press(forDuration: 0.05, thenDragTo: e)
            foundWhere = miniMap.waitForExistence(timeout: 1.5) || whereHeader.exists
        }
        XCTAssertTrue(foundWhere, "Expected Where it was found card on Runatal find page")

        // Go back and confirm map + sheet restored.
        let backToMap = app.buttons["map-back-to-map"].firstMatch
        let navBack = app.navigationBars.buttons.firstMatch
        if backToMap.exists && backToMap.isHittable {
            backToMap.tap()
        } else if navBack.exists && navBack.isHittable {
            navBack.tap()
        } else {
            XCTFail("Expected hittable back button")
        }
        XCTAssertTrue(sheetToggle.waitForExistence(timeout: 6), "Going back must restore the map and sheet")

        // Filter by Eastern Europe and verify 13 finds.
        let filtersBtn = app.buttons["inscriptions-filters-button"].firstMatch
        XCTAssertTrue(filtersBtn.waitForExistence(timeout: 5))
        filtersBtn.tap()
        let eastEurope = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Eastern Europe,'")).firstMatch
        XCTAssertTrue(eastEurope.waitForExistence(timeout: 6), "Expected Eastern Europe choice in Region filter")
        eastEurope.tap()
        let show13 = app.buttons["Show 13 finds"].firstMatch
        XCTAssertTrue(show13.waitForExistence(timeout: 4), "Expected Show 13 finds button for Eastern Europe")
        show13.tap()
        XCTAssertTrue(sheetToggle.waitForExistence(timeout: 6))

        // Clear all via empty search check.
        let searchField = app.textFields.firstMatch
        if searchField.waitForExistence(timeout: 5) {
            searchField.tap()
            searchField.typeText("zzzzqqqq\n")
            XCTAssertTrue(app.staticTexts["No inscriptions match"].waitForExistence(timeout: 6))
            let clearBtn = app.buttons["map-empty-clear-all"].firstMatch
            if clearBtn.exists && clearBtn.isHittable {
                clearBtn.tap()
            } else {
                let listClear = app.buttons["inscriptions-empty-clear-all"].firstMatch
                XCTAssertTrue(listClear.waitForExistence(timeout: 4))
                listClear.tap()
            }
            XCTAssertTrue(sheetToggle.waitForExistence(timeout: 6))
        }

        // Restore default List mode.
        if listBtn.exists && listBtn.isHittable { listBtn.tap() }
    }
}
