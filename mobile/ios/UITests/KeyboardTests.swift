import XCTest

final class KeyboardTests: XCTestCase {
    func testPhoneticCompositionAndLanguageSwitch() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let field = app.textViews["Tolk sinov maydoni"]
        field.tap()
        let firstKey = app.descendants(matching: .any)["key.j"]
        XCTAssertTrue(firstKey.waitForExistence(timeout: 5))
        for letter in "jenshini" {
            app.descendants(matching: .any)["key.\(letter)"].tap()
        }
        app.buttons["Probel"].tap()
        XCTAssertEqual(field.value as? String, "женщины ")

        app.buttons["Tilni almashtirish"].tap()
        for letter in "hello" {
            app.descendants(matching: .any)["key.\(letter)"].tap()
        }
        app.buttons["O‘chirish"].tap()
        XCTAssertEqual(field.value as? String, "женщины hell")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Tolk iPhone"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
