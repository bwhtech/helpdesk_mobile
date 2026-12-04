import SwiftUI
import UIKit

// Frappe rich-text fields are HTML: keeps paragraphs, breaks, bold, italic, underline, strike,
// list bullets and links; drops the importer's fonts and colours so the caller's style and
// Dynamic Type apply.
struct HtmlText: View {
    let html: String
    @State private var rendered: AttributedString?

    init(html: String) {
        self.html = html
        _rendered = State(initialValue: HtmlCache.shared.cached(html))
    }

    var body: some View {
        Text(rendered ?? AttributedString(htmlPlainText(html)))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .task(id: html) {
                if rendered == nil { rendered = HtmlCache.shared.render(html) }
            }
    }
}

func htmlHasContent(_ html: String) -> Bool {
    !htmlPlainText(html).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
}

private func htmlPlainText(_ html: String) -> String {
    html.replacing(/<[^>]+>/, with: " ")
        .replacing("&nbsp;", with: " ")
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

// The importer fetches every image, stylesheet and CSS url() it is given, and waits for each
// on the main thread. Customers author this HTML, so no attribute reaches it but a link's
// target, and no style or script block.
func htmlWithoutResources(_ html: String) -> String {
    let blocks = /<(style|script)\b[^>]*>.*?<\/\1\s*>/.ignoresCase().dotMatchesNewlines()
    let comments = /<!--.*?-->/.dotMatchesNewlines()
    let tags = /<(\/?[a-zA-Z][a-zA-Z0-9]*)\b([^>]*)>/
    let linkTarget = /\shref\s*=\s*("[^"]*"|'[^']*')/.ignoresCase()
    let unclosedTag = /<[a-zA-Z\/!?][^>]*$/
    return html.replacing(blocks, with: "")
        .replacing(comments, with: "")
        .replacing(tags) { tag -> String in
            let target = tag.1.lowercased() == "a" ? tag.2.firstMatch(of: linkTarget) : nil
            return "<\(tag.1)\(target.map { " href=\($0.1)" } ?? "")>"
        }
        .replacing(unclosedTag, with: "")
}

// The HTML importer runs WebKit on the main thread, so each body is converted once, outside
// view updates, and reused.
@MainActor
private final class HtmlCache {
    static let shared = HtmlCache()
    private let cache = NSCache<NSString, Box>()

    private final class Box {
        let value: AttributedString
        init(_ value: AttributedString) { self.value = value }
    }

    func cached(_ html: String) -> AttributedString? {
        cache.object(forKey: html as NSString)?.value
    }

    func render(_ html: String) -> AttributedString {
        if let hit = cached(html) { return hit }
        let value = convert(html)
        cache.setObject(Box(value), forKey: html as NSString)
        return value
    }

    private func convert(_ html: String) -> AttributedString {
        guard let data = htmlWithoutResources(html).data(using: .utf8),
              let imported = try? NSAttributedString(
                  data: data,
                  options: [.documentType: NSAttributedString.DocumentType.html, .characterEncoding: String.Encoding.utf8.rawValue],
                  documentAttributes: nil
              )
        else { return AttributedString(htmlPlainText(html)) }

        let end = imported.length - trailingWhitespaceLength(imported.string)
        let source = imported.attributedSubstring(from: NSRange(location: 0, length: max(0, end)))

        var result = AttributedString(source.string)
        source.enumerateAttributes(in: NSRange(location: 0, length: source.length)) { attributes, range, _ in
            guard let stringRange = Range(range, in: source.string),
                  let lower = AttributedString.Index(stringRange.lowerBound, within: result),
                  let upper = AttributedString.Index(stringRange.upperBound, within: result)
            else { return }
            let span = lower..<upper
            var intent: InlinePresentationIntent = []
            if let font = attributes[.font] as? UIFont {
                if font.fontDescriptor.symbolicTraits.contains(.traitBold) { intent.insert(.stronglyEmphasized) }
                if font.fontDescriptor.symbolicTraits.contains(.traitItalic) { intent.insert(.emphasized) }
            }
            if (attributes[.strikethroughStyle] as? Int ?? 0) != 0 { intent.insert(.strikethrough) }
            if !intent.isEmpty { result[span].inlinePresentationIntent = intent }
            if (attributes[.underlineStyle] as? Int ?? 0) != 0 { result[span].underlineStyle = .single }
            if let link = attributes[.link] as? URL ?? (attributes[.link] as? String).flatMap(URL.init(string:)) {
                result[span].link = link
                result[span].underlineStyle = .single
            }
        }
        return result
    }

    private func trailingWhitespaceLength(_ string: String) -> Int {
        var count = 0
        for scalar in string.unicodeScalars.reversed() {
            guard CharacterSet.whitespacesAndNewlines.contains(scalar) else { break }
            count += scalar.utf16.count
        }
        return count
    }
}
