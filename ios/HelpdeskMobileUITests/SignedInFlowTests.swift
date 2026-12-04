import XCTest

@MainActor
final class SignedInFlowTests: XCTestCase {
    private let app = XCUIApplication()
    private let timeout: TimeInterval = 60

    override func setUp() async throws {
        continueAfterFailure = false
        let site = try TestSite.fromEnvironment()
        app.launch()
        if app.isSignedOut {
            app.signIn(with: site)
        }
        XCTAssertTrue(app.waitForDashboard(timeout: timeout))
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

    private func staticText(containing text: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }
}
