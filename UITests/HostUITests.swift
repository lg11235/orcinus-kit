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

    @MainActor func testTwoColors() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["Open two colors"].tap()
        forget(app)
        slice(app, "two")
        tap(app.buttons["Print"], 60)
        let printed = app.staticTexts["printed"]
        XCTAssertTrue(printed.waitForExistence(timeout: 90))
        wait("label BEGINSWITH 'Printed'", printed, 60)
        print("HOST SAYS \(printed.label)")

        // Another model in the place of the plate asks about it first; then the way back without printing.
        app.buttons["Open cube"].tap()
        sleep(12); shot("two-5-another")
        print("HOST SEES \(app.buttons.allElementsBoundByIndex.map(\.label))")
        for name in ["Don't save", "Don't Save", "Discard", "No"] where app.buttons[name].exists { app.buttons[name].tap(); break }
        sleep(12); shot("two-6-another")
        app.buttons["Back to the app"].tap()
        XCTAssertTrue(app.buttons["Open cube"].waitForExistence(timeout: 20))
        sleep(2); shot("two-7-home")
    }

    @MainActor func testGenericSpools() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["Open cube with generic spools"].tap()
        forget(app)
        slice(app, "generic")
        tap(app.buttons["Print"], 60)
        let printed = app.staticTexts["printed"]
        XCTAssertTrue(printed.waitForExistence(timeout: 90))
        wait("label BEGINSWITH 'Printed'", printed, 60)
        print("HOST SAYS \(printed.label.replacingOccurrences(of: "\n", with: " / "))")
        XCTAssertFalse(printed.label.contains("No preset"))
        XCTAssertTrue(printed.label.contains("Generic PETG #000000, Generic PLA #FFFFFF, Generic PLA #101010"))
        XCTAssertTrue(printed.label.contains("PETG_"))   // the exported file's name says what it prints in
    }

    @MainActor func testSupports() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["Open table"].tap()
        forget(app)
        XCTAssertTrue(app.buttons["Slice plate"].waitForExistence(timeout: 180))
        wait("isEnabled == true", app.buttons["Slice plate"], 120)
        sleep(3); shot("table-1")
        tap(app.buttons["Expand sidebar"], 20)
        sleep(1)
        let support = try XCTUnwrap(app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Support'")).allElementsBoundByIndex.first { $0.isHittable })
        support.tap()
        sleep(2); app.swipeUp(); sleep(2); shot("table-2-support")
        let on = app.switches.matching(NSPredicate(format: "label CONTAINS 'Enable support'")).firstMatch
        XCTAssertTrue(on.waitForExistence(timeout: 5))
        for x in [0.95, 0.85, 0.75, 0.5] where on.value as? String != "1" { on.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap(); sleep(1) }
        XCTAssertEqual(on.value as? String, "1")
        sleep(3); shot("table-3-on")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.6)).tap(); sleep(2)
        tap(app.buttons["Slice plate"], 20)
        wait("isSelected == true", app.buttons["Preview"], 60)
        sleep(25); shot("table-4-sliced")
    }

    /// The test before this one left its plate unsaved.
    @MainActor private func forget(_ app: XCUIApplication) {
        if app.staticTexts["Restore"].waitForExistence(timeout: 45) { sleep(2); app.buttons["No"].tap() }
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
