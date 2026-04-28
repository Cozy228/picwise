//
//  picwiseUITestsLaunchTests.swift
//  picwiseUITests
//
//  Created by Ziyu Cai on 2026/4/27.
//

import XCTest

final class picwiseUITestsLaunchTests: XCTestCase {
    private let runLaunchSmokeTestsMarker = "/tmp/picwise-run-ui-launch-tests"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunchWhenEnabled() throws {
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: runLaunchSmokeTestsMarker),
            "Create \(runLaunchSmokeTestsMarker) to run launch smoke tests."
        )

        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.staticTexts["Hello, world!"].waitForExistence(timeout: 3))
    }
}
