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

        XCTAssertTrue(app.buttons["Start Picking"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Select photos. Picwise finds similar shots and recommends the best ones on your device."].exists)
        XCTAssertTrue(app.buttons["Privacy"].exists)
        XCTAssertTrue(app.buttons["Clear Local Data"].exists)
        XCTAssertFalse(app.staticTexts["Filters"].exists)
        XCTAssertFalse(app.staticTexts["Retouch"].exists)
    }

    @MainActor
    func testPickingCanOpenAndCancelWithoutLeavingHome() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.buttons["Start Picking"].waitForExistence(timeout: 3))
        app.buttons["Start Picking"].tap()

        let cancelButton = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(cancelButton.waitForExistence(timeout: 5))
        cancelButton.tap()

        XCTAssertTrue(app.buttons["Start Picking"].waitForExistence(timeout: 3))
        app.buttons["Clear Local Data"].tap()
        XCTAssertTrue(app.buttons["Start Picking"].exists)
    }
}
