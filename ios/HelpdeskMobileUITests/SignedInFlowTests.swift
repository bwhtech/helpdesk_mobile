import XCTest

@MainActor
final class SignedInFlowTests: XCTestCase {
    private let app = XCUIApplication()
    private let timeout: TimeInterval = 60

    override func setUp() async throws {
        continueAfterFailure = false
        let env = ProcessInfo.processInfo.environment
        guard let site = env["HELPDESK_SITE_URL"], let key = env["HELPDESK_API_KEY"], let secret = env["HELPDESK_API_SECRET"] else {
            throw XCTSkip("HELPDESK_SITE_URL, HELPDESK_API_KEY and HELPDESK_API_SECRET are not set")
        }
        app.launch()
        if app.buttons["Use an API key instead"].waitForExistence(timeout: 5) {
            signIn(site: site, key: key, secret: secret)
        }
        XCTAssertTrue(app.tabBars.buttons["Dashboard"].waitForExistence(timeout: timeout))
    }

    func testDashboardGreetsTheSignedInAgent() {
        XCTAssertTrue(staticText(containing: "Hi, ").waitForExistence(timeout: timeout))
    }

    func testTicketListOpensTicketDetail() {
        app.tabBars.buttons["Tickets"].tap()
        let firstTicket = app.cells.firstMatch
        XCTAssertTrue(firstTicket.waitForExistence(timeout: timeout))
        firstTicket.tap()
        XCTAssertTrue(app.staticTexts["Details"].waitForExistence(timeout: timeout))
    }

    func testAnalyticsShowsTotals() {
        app.tabBars.buttons["Analytics"].tap()
        XCTAssertTrue(app.staticTexts["Total"].waitForExistence(timeout: timeout))
    }

    func testRankingListsAgents() {
        app.tabBars.buttons["Ranking"].tap()
        XCTAssertTrue(staticText(containing: " resolved").waitForExistence(timeout: timeout))
    }

    func testSummaryReportSavesToTheList() {
        app.tabBars.buttons["Settings"].tap()
        let reports = app.staticTexts["Reports"]
        while !reports.exists { app.swipeUp() }
        reports.tap()
        app.buttons["New report"].firstMatch.tap()
        app.buttons["Summary"].tap()
        XCTAssertTrue(staticText(containing: "group").waitForExistence(timeout: timeout))

        app.buttons["Save"].firstMatch.tap()
        let name = app.alerts.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.typeText("Open by status")
        app.alerts.buttons["Save"].tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Open by status"].waitForExistence(timeout: 5))
    }

    private func signIn(site: String, key: String, secret: String) {
        app.buttons["Use an API key instead"].tap()
        let siteField = app.textFields.firstMatch
        siteField.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        siteField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: (siteField.value as? String)?.count ?? 0))
        siteField.typeText(site)
        app.textFields["Enter API key"].tap()
        app.textFields["Enter API key"].typeText(key)
        app.secureTextFields.firstMatch.tap()
        app.secureTextFields.firstMatch.typeText(secret)
        app.buttons["Sign in"].tap()
    }

    private func staticText(containing text: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }
}
