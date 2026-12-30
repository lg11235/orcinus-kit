import XCTest

final class HostUITests: XCTestCase {
    @MainActor func testOpenSlicePrint() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["Open cube"].tap()
        slice(app, "cube")
        tap(app.buttons["Print"], 60)
        let printed = app.staticTexts["printed"]
        XCTAssertTrue(printed.waitForExistence(timeout: 90))
        wait("label BEGINSWITH 'Printed'", printed, 60)
        print("HOST SAYS \(printed.label)")
        shot("cube-5-back")

        // The plate is still there, and the way back works.
        app.buttons["Back to the plate"].tap()
        XCTAssertTrue(app.buttons["Prepare"].waitForExistence(timeout: 30))
        tap(app.buttons["Prepare"], 10)
        sleep(2); shot("again-1-plate")
        if app.buttons["Expand sidebar"].exists { tap(app.buttons["Expand sidebar"], 10); sleep(2); shot("again-2-sidebar") }
    }

    @MainActor private func slice(_ app: XCUIApplication, _ name: String) {
        let slice = app.buttons["Slice plate"]
        XCTAssertTrue(slice.waitForExistence(timeout: 180))
        shot("\(name)-1-open")
        wait("isEnabled == true", slice, 120)
        sleep(3); shot("\(name)-2-loaded")
        tap(slice, 10)
        wait("isSelected == true", app.buttons["Preview"], 60)
        sleep(20); shot("\(name)-3-sliced")
        let print = app.buttons["Print"]
        if !print.waitForExistence(timeout: 20) { Swift.print(app.debugDescription) }
        wait("isEnabled == true", print, 120)
        shot("\(name)-4-ready")
    }
    @MainActor private func tap(_ e: XCUIElement, _ t: TimeInterval) {
        wait("isEnabled == true", e, t)
        e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }
    @MainActor private func wait(_ p: String, _ e: XCUIElement, _ t: TimeInterval) {
        expectation(for: NSPredicate(format: p), evaluatedWith: e)
        waitForExpectations(timeout: t)
    }
    @MainActor private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }
}
