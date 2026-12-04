import XCTest

@MainActor
final class OAuthSignInTests: XCTestCase {
    private let app = XCUIApplication()
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private let timeout: TimeInterval = 60

    func testBrowserSignInReachesTheDashboard() throws {
        continueAfterFailure = false
        let env = ProcessInfo.processInfo.environment
        guard let siteUrl = env["HELPDESK_SITE_URL"], let email = env["HELPDESK_USER_EMAIL"], let password = env["HELPDESK_PASSWORD"] else {
            throw XCTSkip("HELPDESK_SITE_URL, HELPDESK_USER_EMAIL and HELPDESK_PASSWORD are not set")
        }

        app.launch()
        if !app.isSignedOut {
            app.disconnect()
        }
        XCTAssertTrue(app.buttons["Use an API key instead"].waitForExistence(timeout: timeout))
        addTeardownBlock { @MainActor in
            if self.app.tabBars.buttons["Settings"].exists {
                self.app.disconnect()
            }
        }

        app.enterSiteUrl(siteUrl)
        app.buttons["Sign in"].tap()

        let continueButton = springboard.buttons["Continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: timeout))
        continueButton.tap()

        let emailField = app.webViews.textFields.firstMatch
        if emailField.waitForExistence(timeout: 15) {
            emailField.tap()
            emailField.typeText(email)
            let passwordField = app.webViews.secureTextFields.firstMatch
            passwordField.tap()
            passwordField.typeText(password)
            app.webViews.buttons["Continue"].tap()
            let notNow = app.alerts.buttons["Not Now"]
            if notNow.waitForExistence(timeout: 10) {
                notNow.tap()
            }
        }
        let allow = app.webViews.buttons["Allow"]
        if allow.waitForExistence(timeout: 15) {
            allow.tap()
        }

        XCTAssertTrue(app.waitForDashboard(timeout: timeout))
    }
}
