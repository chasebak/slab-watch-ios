import XCTest

// Walks through the whole demo the way a person would. The video in the README is a recording of this test.
final class DemoTourTests: XCTestCase {
    // DEMO_PAUSE (seconds) slows the walk down for recording; 0 in a normal test run
    private let pause = Double(ProcessInfo.processInfo.environment["DEMO_PAUSE"] ?? "") ?? 0

    private func wait() {
        if pause > 0 {
            Thread.sleep(forTimeInterval: pause)
        }
    }

    @MainActor
    func testTheWholeDemo() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        // 1. scan a slab that is on the list
        let scan = app.buttons["scanButton"]
        XCTAssertTrue(scan.waitForExistence(timeout: 20))
        wait()
        scan.tap()
        let name = app.staticTexts["cardName"]
        XCTAssertTrue(name.waitForExistence(timeout: 20))
        XCTAssertEqual(name.label, "Emberfox")
        XCTAssertEqual(app.staticTexts["paid"].label, "$44.00")
        wait()
        let tryPrice = app.textFields["tryPrice"]
        app.swipeUp()
        tryPrice.tap()
        tryPrice.typeText("60")
        XCTAssertTrue(app.staticTexts["+$16.00 profit · 36.4%"].waitForExistence(timeout: 5))
        wait()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // 2. lose the server
        app.tabBars.buttons["Sync"].tap()
        let reach = app.switches["serverSwitch"].switches.firstMatch
        XCTAssertTrue(reach.waitForExistence(timeout: 5))
        wait()
        reach.tap()
        wait()

        // 3. scan a new slab: its label fills the form
        app.tabBars.buttons["Scan"].tap()
        XCTAssertTrue(scan.waitForExistence(timeout: 5))
        let camera = app.staticTexts["EMBERFOX"].firstMatch
        camera.swipeLeft()
        XCTAssertTrue(app.staticTexts["TIDEWYRM"].firstMatch.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)    // a tap while the page still slides only stops the slide
        wait()
        scan.tap()
        let nameBox = app.textFields["nameBox"]
        XCTAssertTrue(nameBox.waitForExistence(timeout: 20))
        XCTAssertEqual(nameBox.value as? String, "Tidewyrm (JP)")
        XCTAssertEqual(app.textFields["numberBox"].value as? String, "088")
        XCTAssertEqual(app.textFields["gradeBox"].value as? String, "9")
        wait()
        let paid = app.textFields["paidBox"]
        paid.tap()
        paid.typeText("52")
        wait()
        app.buttons["saveSlab"].tap()
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        XCTAssertEqual(name.label, "Tidewyrm (JP)")
        XCTAssertTrue(app.staticTexts["1 waiting"].exists || app.otherElements["1 waiting"].exists)
        wait()

        // 4. sell it, still with no server
        app.buttons["soldButton"].tap()
        let price = app.textFields["sellPrice"]
        XCTAssertTrue(price.waitForExistence(timeout: 5))
        price.tap()
        price.typeText("75")
        wait()
        app.buttons["saveSale"].tap()
        XCTAssertTrue(app.staticTexts["soldLine"].waitForExistence(timeout: 5))
        wait()

        // 5. the server is back: both changes go out
        app.tabBars.buttons["Sync"].tap()
        wait()
        reach.tap()
        let upToDate = NSPredicate(format: "label CONTAINS 'Up to date'")
        XCTAssertTrue(app.staticTexts.containing(upToDate).firstMatch.waitForExistence(timeout: 10))
        wait()

        // 6. the list
        app.tabBars.buttons["My slabs"].tap()
        XCTAssertTrue(app.staticTexts["Mossback Titan"].waitForExistence(timeout: 5))
        wait()
        app.buttons["Sold"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Tidewyrm (JP)"].waitForExistence(timeout: 5))
        wait()
    }
}

// Every made-up label, read from its picture by the real text recognition.
final class LabelReadingTests: XCTestCase {
    @MainActor
    func testTheThirdLabelIsRead() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let first = app.staticTexts["EMBERFOX"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 20))
        first.swipeLeft()
        Thread.sleep(forTimeInterval: 1)
        app.staticTexts["TIDEWYRM"].firstMatch.swipeLeft()
        Thread.sleep(forTimeInterval: 1)
        app.buttons["scanButton"].tap()
        let nameBox = app.textFields["nameBox"]
        XCTAssertTrue(nameBox.waitForExistence(timeout: 20))
        XCTAssertEqual(nameBox.value as? String, "Thunderhorn")
        XCTAssertEqual(app.textFields["numberBox"].value as? String, "131")
        XCTAssertEqual(app.textFields["gradeBox"].value as? String, "10")
    }

    @MainActor
    func testATypedCertThatIsTooShortSaysWhy() {
        let app = XCUIApplication()
        app.launch()
        let box = app.textFields["certBox"]
        XCTAssertTrue(box.waitForExistence(timeout: 20))
        box.tap()
        box.typeText("9000001\n")
        XCTAssertTrue(app.staticTexts["Read 9000001: 7 digits. A cert has 8 to 10."].waitForExistence(timeout: 5))
    }
}
