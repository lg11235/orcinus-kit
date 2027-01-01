import XCTest

final class HostUITests: XCTestCase {
    @MainActor func testOpenSlicePrint() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["Open cube"].tap()
        forget(app)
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

    /// Several files at once, one of them twice, all end up on one plate.
    @MainActor func testSeveral() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["Open several"].tap()
        sleep(25); shot("several-0")
        print("HOST SEES \(app.buttons.allElementsBoundByIndex.map(\.label)) \(app.staticTexts.allElementsBoundByIndex.map(\.label))")
        forget(app)
        slice(app, "several")
        tap(app.buttons["Print"], 60)
        let printed = app.staticTexts["printed"]
        XCTAssertTrue(printed.waitForExistence(timeout: 90))
        wait("label BEGINSWITH 'Printed'", printed, 60)
        print("HOST SAYS \(printed.label)")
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
        // The switch has no label of its own, so it is the one level with the words.
        let words = app.buttons["Enable support"].firstMatch
        XCTAssertTrue(words.waitForExistence(timeout: 20))
        for _ in 1...6 where words.frame.maxY > app.frame.height * 0.8 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.75)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.4))); sleep(2)
        }
        shot("table-2-support")
        func on() -> XCUIElement? { app.switches.allElementsBoundByIndex.first { abs($0.frame.midY - words.frame.midY) < 12 } }
        let box = try XCTUnwrap(on()).frame, origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: box.midX, dy: box.midY)).tap(); sleep(2)
        XCTAssertEqual(on()?.value as? String, "1")
        sleep(3); shot("table-3-on")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.6)).tap(); sleep(2)
        tap(app.buttons["Slice plate"], 20)
        wait("isSelected == true", app.buttons["Preview"], 60)
        sleep(25); shot("table-4-sliced")
    }

    /// On an iPad: the sidebar stands beside the plate in landscape, and the plate survives turning the iPad.
    @MainActor func testTablet() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        app.launch()
        app.buttons["Open several"].tap()
        forget(app)
        XCTAssertTrue(app.buttons["Slice plate"].waitForExistence(timeout: 180))
        wait("isEnabled == true", app.buttons["Slice plate"], 120)
        sleep(3); shot("tablet-1-landscape")
        print("HOST SEES \(app.buttons.allElementsBoundByIndex.map(\.label))")
        XCUIDevice.shared.orientation = .portrait
        sleep(4); shot("tablet-2-portrait")
        if app.buttons["Expand sidebar"].exists { tap(app.buttons["Expand sidebar"], 10); sleep(2); shot("tablet-3-sidebar"); tap(app.buttons["Collapse sidebar"], 10); sleep(1) }
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(4)
        slice(app, "tablet-slice")
        tap(app.buttons["Print"], 60)
        let printed = app.staticTexts["printed"]
        XCTAssertTrue(printed.waitForExistence(timeout: 90))
        wait("label BEGINSWITH 'Printed'", printed, 60)
        print("HOST SAYS \(printed.label)")
    }

    /// The test before this one left its plate unsaved.
    @MainActor private func forget(_ app: XCUIApplication) {
        let end = Date.now + 150, slice = app.buttons["Slice plate"]
        while Date.now < end {
            if app.staticTexts["Restore"].exists { sleep(2); app.buttons["No"].tap(); return }
            if slice.exists, slice.isEnabled { return }
            sleep(3)
        }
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
