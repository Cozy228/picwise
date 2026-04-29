//
//  picwiseUITestsLaunchTests.swift
//  picwiseUITests
//
//  Created by Ziyu Cai on 2026/4/27.
//

import XCTest

final class picwiseUITestsLaunchTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testHomeScreenShowsCoreMVPOnly() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.buttons["Select Photos"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Privacy"].exists)
        XCTAssertTrue(app.buttons["Clear Local Data"].exists)
        XCTAssertFalse(app.staticTexts["Filters"].exists)
        XCTAssertFalse(app.staticTexts["Retouch"].exists)
    }

    @MainActor
    func testPickingCanOpenAndCancelWithoutLeavingHome() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.buttons["Select Photos"].waitForExistence(timeout: 3))
        app.buttons["Select Photos"].tap()

        let cancelButton = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(cancelButton.waitForExistence(timeout: 5))
        cancelButton.tap()

        XCTAssertTrue(app.buttons["Select Photos"].waitForExistence(timeout: 3))
        let clearButton = app.buttons["Clear Local Data"]
        if !clearButton.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(clearButton.waitForExistence(timeout: 3))
        clearButton.tap()
        XCTAssertTrue(app.buttons["Select Photos"].exists)
    }
}
