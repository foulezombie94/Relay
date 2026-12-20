import XCTest

final class RelayUITests: XCTestCase {
    func testLoginScreenIsNative() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.otherElements["login-screen"].waitForExistence(timeout: 8) || app.textFields["Email"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["login-submit"].exists || app.buttons["Se connecter"].exists)
    }
}
