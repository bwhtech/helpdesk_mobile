import XCTest
@testable import Helpdesk

final class HtmlTextTests: XCTestCase {
    func testOnlyALinkTargetIsKeptFromCustomerHtml() {
        let html = #"<p style="background:url(https://tracker.example.net/bg.png)">See <img src="https://tracker.example.net/pixel.png"><a class="mention" href="https://example.com/invoice">the invoice</a></p>"#

        XCTAssertEqual(htmlWithoutResources(html), #"<p>See <img><a href="https://example.com/invoice">the invoice</a></p>"#)
    }
}
