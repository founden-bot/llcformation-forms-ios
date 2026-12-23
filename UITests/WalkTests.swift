import XCTest

/// Fills in forms the way a person does: every answer typed or tapped, the PDF made, signed and kept.
final class WalkTests: XCTestCase {
    private var app = XCUIApplication()

    private func open(_ arguments: [String] = []) {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
    }
    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
    private func start(_ form: String) {
        let card = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "Form \(form).")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 20), form)
        for _ in 0..<4 where !card.isHittable { app.swipeUp() }
        card.tap()
        XCTAssertTrue(app.navigationBars["Form \(form)"].waitForExistence(timeout: 10), form)
    }
    private func reach(_ element: XCUIElement) {
        for _ in 0..<14 {
            if element.exists && element.isHittable { return }
            app.swipeUp(velocity: 500)
        }
        XCTAssertTrue(element.isHittable, "not on the screen: \(element)")
    }
    private func type(_ label: String, _ text: String) {
        let field = app.textFields[label].firstMatch
        reach(field)
        field.tap()
        field.typeText(text)
        app.toolbars.buttons["Done"].tap()
    }
    private func tap(_ label: String) {
        let button = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
        reach(button)
        button.tap()
    }

    func testMakeSignAndKeepAW9() {
        open()
        start("W-9")
        keep("10-empty")
        tap("LLC with one owner")
        type("The owner's own name", "Jordan Avery")
        type("The LLC's name", "Avery Design LLC")
        type("SSN or ITIN", "000123456")
        type("Street and number", "100 Main Street")
        type("City", "Austin")
        type("State", "TX")
        type("ZIP code", "78701")
        keep("11-filled")
        tap("Make my W-9")
        XCTAssertTrue(app.navigationBars["Your W-9"].waitForExistence(timeout: 20))
        tap("Sign it here")
        let pad = app.otherElements["Signature"].exists ? app.otherElements["Signature"].firstMatch : app.images["Signature"].firstMatch
        let from = pad.exists ? pad.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.6)) : app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.74))
        let to = pad.exists ? pad.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.3)) : app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.69))
        from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.05)
        keep("12-signing")
        app.buttons["Sign the form"].tap()
        XCTAssertTrue(app.navigationBars["Your W-9"].waitForExistence(timeout: 10))
        let sent = app.buttons["Send the PDF"].firstMatch
        XCTAssertTrue(sent.waitForExistence(timeout: 10))
        sleep(2)
        keep("13-signed")
        XCTAssertFalse(app.buttons["Sign it here"].exists)
        // It is still there after the app is closed.
        app.terminate()
        app.launch()
        app.tabBars.buttons["Saved"].tap()
        let row = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Avery Design LLC' AND label CONTAINS 'Signed'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        keep("14-saved")
        row.tap()
        XCTAssertTrue(app.buttons["Send the PDF"].waitForExistence(timeout: 15))
        app.buttons["Send the PDF"].tap()
        sleep(4)
        keep("15-share")
    }

    func testAnLLCOwnedFromAbroadGoesToTheW8BEN() {
        open()
        start("W-9")
        tap("LLC with one owner")
        tap("Someone abroad")
        keep("20-abroad")
        tap("Fill in Form W-8BEN")
        XCTAssertTrue(app.navigationBars["Form W-8BEN"].waitForExistence(timeout: 10))
        type("Your full name", "Ana Costa")
        keep("21-w8ben")
    }

    func testASmall1099AsksForTheState() {
        open()
        start("1099-NEC")
        type("Total for the year, $", "900")
        tap("State they live in")
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("Colo")
        keep("30-states")
        app.buttons["Colorado"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Colorado'")).firstMatch.waitForExistence(timeout: 10))
        keep("31-state-answer")
    }

    func testEveryFormMakesItsPDF() {
        for form in ["w9", "nec", "ss4", "f2553", "w8ben"] {
            open(["-demo", "-done", form])
            XCTAssertTrue(app.buttons["Send the PDF"].waitForExistence(timeout: 25), form)
            keep("4-\(form)")
            app.terminate()
        }
    }

    /// The app in four of its languages, one that reads from the right among them: the first screen, the W-8BEN's questions and the finished form.
    func testSpeaksTheLanguageOfThePhone() {
        for (language, forms, question) in [
            ("es", "Formularios de impuestos", "¿A quién le pagan?"),
            ("ar", "نماذج الضرائب", "لمن يُدفع المال؟"),
            ("ja", "税務フォーム", "支払いを受けるのは誰ですか？"),
            ("zh-Hant", "美國稅表", "誰收款？"),
        ] {
            let speaks = ["-AppleLanguages", "(\(language))"]
            open(speaks)
            XCTAssertTrue(app.navigationBars[forms].waitForExistence(timeout: 20), language)
            keep("40-\(language)-forms")
            for (name, pose) in [("questions", ["-demo", "-open", "w8ben"]), ("made", ["-demo", "-done", "w8ben"])] + (language == "es" ? [("w9", ["-demo", "-open", "w9"]), ("sign", ["-demo", "-done", "w9", "-signing"])] : []) {
                open(speaks + pose)
                let bar = app.navigationBars.firstMatch
                XCTAssertTrue(bar.waitForExistence(timeout: 20), language)
                if name == "questions" { XCTAssertTrue(app.staticTexts[question].firstMatch.waitForExistence(timeout: 20), language) }
                sleep(4)
                keep("41-\(language)-\(name)")
            }
        }
    }
}
