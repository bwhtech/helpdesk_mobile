import XCTest

struct TestSite {
    let url: String
    let apiKey: String
    let apiSecret: String

    static func fromEnvironment() throws -> TestSite {
        let env = ProcessInfo.processInfo.environment
        guard let url = env["HELPDESK_SITE_URL"], let key = env["HELPDESK_API_KEY"], let secret = env["HELPDESK_API_SECRET"] else {
            throw XCTSkip("HELPDESK_SITE_URL, HELPDESK_API_KEY and HELPDESK_API_SECRET are not set")
        }
        return TestSite(url: url, apiKey: key, apiSecret: secret)
    }

    func newestOpenTicketId() async throws -> String {
        let rows = try await list("HD Ticket", filters: [["status", "=", "Open"]], fields: ["name"], orderBy: "modified desc", limit: 1)
        return try XCTUnwrap(rows.first?["name"] as? String)
    }

    func commentNames(ticketId: String, content: String) async throws -> [String] {
        let rows = try await list(
            "Comment",
            filters: [
                ["reference_doctype", "=", "HD Ticket"],
                ["reference_name", "=", ticketId],
                ["comment_type", "=", "Comment"],
                ["content", "like", "%\(content)%"],
            ],
            fields: ["name"],
            orderBy: "creation desc",
            limit: 20
        )
        return rows.compactMap { $0["name"] as? String }
    }

    func deleteComment(_ name: String) async throws {
        var request = try request(path: "/api/resource/Comment/\(name)")
        request.httpMethod = "DELETE"
        let (_, response) = try await URLSession.shared.data(for: request)
        XCTAssertTrue((200..<300).contains((response as? HTTPURLResponse)?.statusCode ?? 0))
    }

    private func list(_ doctype: String, filters: [[String]], fields: [String], orderBy: String, limit: Int) async throws -> [[String: Any]] {
        var request = try request(path: "/api/resource/\(doctype)")
        var components = try XCTUnwrap(URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false))
        components.queryItems = [
            URLQueryItem(name: "filters", value: try json(filters)),
            URLQueryItem(name: "fields", value: try json(fields)),
            URLQueryItem(name: "order_by", value: orderBy),
            URLQueryItem(name: "limit_page_length", value: String(limit)),
        ]
        request.url = components.url
        let (data, response) = try await URLSession.shared.data(for: request)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try XCTUnwrap(body["data"] as? [[String: Any]])
    }

    private func request(path: String) throws -> URLRequest {
        var request = URLRequest(url: try XCTUnwrap(URL(string: url)).appending(path: path))
        request.setValue("token \(apiKey):\(apiSecret)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func json(_ value: Any) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: value), as: UTF8.self)
    }
}

extension XCUIApplication {
    var isSignedOut: Bool { buttons["Use an API key instead"].waitForExistence(timeout: 5) }

    func signIn(with site: TestSite) {
        buttons["Use an API key instead"].tap()
        enterSiteUrl(site.url)
        textFields["Enter API key"].tap()
        textFields["Enter API key"].typeText(site.apiKey)
        secureTextFields.firstMatch.tap()
        secureTextFields.firstMatch.typeText(site.apiSecret)
        buttons["Sign in"].tap()
        dismissSavePassword()
    }

    func dismissSavePassword() {
        let notNow = buttons["Not Now"].firstMatch
        guard notNow.waitForExistence(timeout: 10), wait(for: notNow, toMatch: "isHittable == true", timeout: 5) else { return }
        notNow.tap()
        XCTAssertTrue(wait(for: notNow, toMatch: "exists == false", timeout: 5))
    }

    func enterSiteUrl(_ url: String) {
        let siteField = textFields.firstMatch
        siteField.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        siteField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: (siteField.value as? String)?.count ?? 0))
        siteField.typeText(url)
    }

    func waitForDashboard(timeout: TimeInterval) -> Bool {
        staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Hi, ")).firstMatch.waitForExistence(timeout: timeout)
            && wait(for: tabBars.buttons["Analytics"], toMatch: "isHittable == true", timeout: timeout)
    }

    func wait(for element: XCUIElement, toMatch predicate: String, timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: predicate), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    func disconnect() {
        tabBars.buttons["Settings"].tap()
        let disconnect = buttons["Disconnect"].firstMatch
        while !disconnect.isHittable { swipeUp() }
        disconnect.tap()
        alerts.buttons["Disconnect"].tap()
        XCTAssertTrue(buttons["Use an API key instead"].waitForExistence(timeout: 60))
    }
}
