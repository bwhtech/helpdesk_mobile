import XCTest

@MainActor
final class TicketCommentTests: XCTestCase {
    private let app = XCUIApplication()
    private let timeout: TimeInterval = 60

    func testCommentPostsToTheTicket() async throws {
        continueAfterFailure = false
        let site = try TestSite.fromEnvironment()
        let ticketId = try await site.newestOpenTicketId()
        let content = "Checked the billing logs; the refund went out on Tuesday."
        addTeardownBlock {
            for name in try await site.commentNames(ticketId: ticketId, content: content) {
                try await site.deleteComment(name)
            }
        }

        app.launch()
        if app.isSignedOut {
            app.signIn(with: site)
        }
        XCTAssertTrue(app.waitForDashboard(timeout: timeout))
        app.open(try XCTUnwrap(URL(string: "helpdesk://ticket/\(ticketId)")))
        XCTAssertTrue(app.staticTexts["Details"].waitForExistence(timeout: timeout))

        app.buttons["Comment"].tap()
        let composer = app.textFields["Add an internal comment..."]
        composer.tap()
        composer.typeText(content)
        app.buttons["Post"].tap()
        XCTAssertTrue(app.staticTexts["Comment added"].waitForExistence(timeout: timeout))

        let posted = try await site.commentNames(ticketId: ticketId, content: content)
        XCTAssertEqual(posted.count, 1)
    }
}
