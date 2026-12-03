import CoreTransferable
import UIKit
import UniformTypeIdentifiers
@preconcurrency import Shared

// A report file written only when the share sheet asks for it; the sheet also offers Save to Files.
struct ReportExport: Transferable {
    enum Format: Sendable { case csv, pdf }

    let result: ReportResult
    let reportName: String
    let format: Format
    let csvText: @Sendable (ReportResult) -> String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { export in
            SentTransferredFile(try export.write())
        }
        .exportingCondition { $0.format == .csv }
        FileRepresentation(exportedContentType: .pdf) { export in
            SentTransferredFile(try export.write())
        }
        .exportingCondition { $0.format == .pdf }
    }

    private func write() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appending(path: "reports", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appending(path: "\(fileStem).\(format == .pdf ? "pdf" : "csv")")
        let data = switch format {
        case .csv: Data(csvText(result).utf8)
        case .pdf: ReportPdfRenderer.data(result: result, reportName: reportName)
        }
        try data.write(to: file, options: .atomic)
        return file
    }

    private var fileStem: String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " _-"))
        let trimmed = reportName.trimmingCharacters(in: .whitespaces)
        let kept = String(String.UnicodeScalarView(trimmed.unicodeScalars.filter { $0.isASCII && allowed.contains($0) }))
        let stem = String(kept.replacingOccurrences(of: " ", with: "_").prefix(48))
        return stem.isEmpty ? "report" : stem
    }
}

// Android `ReportExporter.writePdf`: same page sizes, margins, colours and row heights.
enum ReportPdfRenderer {
    static func data(result: ReportResult, reportName: String) -> Data {
        let columns = result.headers
        let landscape = columns.count > 6
        let page = CGRect(x: 0, y: 0, width: landscape ? 842 : 595, height: landscape ? 595 : 842)
        let margin: CGFloat = 36
        let tableWidth = page.width - 2 * margin
        let columnWidth = columns.isEmpty ? tableWidth : tableWidth / CGFloat(columns.count)
        let tableRight = margin + columnWidth * CGFloat(columns.count)
        let headerHeight: CGFloat = 24
        let rowHeight: CGFloat = 22

        let ink = UIColor(red: 31 / 255, green: 33 / 255, blue: 38 / 255, alpha: 1)
        let title = attributes(size: 15, bold: true, color: ink)
        let subtitle = attributes(size: 9, bold: false, color: UIColor(red: 122 / 255, green: 124 / 255, blue: 130 / 255, alpha: 1))
        let headerText = attributes(size: 8.5, bold: true, color: .white)
        let cell = attributes(size: 8.5, bold: false, color: UIColor(red: 55 / 255, green: 58 / 255, blue: 64 / 255, alpha: 1))
        let groupText = attributes(size: 9, bold: true, color: ink)
        let groupFill = UIColor(red: 241 / 255, green: 241 / 255, blue: 242 / 255, alpha: 1)
        let grid = UIColor(red: 224 / 255, green: 225 / 255, blue: 226 / 255, alpha: 1)

        return UIGraphicsPDFRenderer(bounds: page).pdfData { context in
            var y: CGFloat = margin

            func drawHeaderRow() {
                ink.setFill()
                context.fill(CGRect(x: margin, y: y, width: tableRight - margin, height: headerHeight))
                for (index, column) in columns.enumerated() {
                    draw(column, in: CGRect(x: margin + CGFloat(index) * columnWidth + 4, y: y, width: columnWidth - 8, height: headerHeight), headerText)
                }
                y += headerHeight
            }

            func ensureSpace(_ needed: CGFloat) {
                guard y + needed > page.height - margin else { return }
                context.beginPage()
                y = margin
                drawHeaderRow()
            }

            context.beginPage()
            draw(reportName, in: CGRect(x: margin, y: y, width: tableWidth, height: 20), title)
            y += 22
            let generated = Date.now.formatted(.dateTime.year().month(.twoDigits).day(.twoDigits).hour().minute())
            draw("\(result.totalRows) rows, generated \(generated)", in: CGRect(x: margin, y: y - 4, width: tableWidth, height: 14), subtitle)
            y += 14
            drawHeaderRow()

            for group in result.groups {
                if let label = group.label {
                    ensureSpace(rowHeight * 2)
                    groupFill.setFill()
                    context.fill(CGRect(x: margin, y: y, width: tableRight - margin, height: rowHeight))
                    draw("\(label)  (\(group.rows.count))", in: CGRect(x: margin + 4, y: y, width: tableRight - margin - 8, height: rowHeight), groupText)
                    y += rowHeight
                }
                for row in group.rows {
                    ensureSpace(rowHeight)
                    for (index, value) in row.prefix(columns.count).enumerated() {
                        draw(value, in: CGRect(x: margin + CGFloat(index) * columnWidth + 4, y: y, width: columnWidth - 8, height: rowHeight), cell)
                    }
                    grid.setFill()
                    context.fill(CGRect(x: margin, y: y + rowHeight - 0.25, width: tableRight - margin, height: 0.5))
                    y += rowHeight
                }
            }

            if result.totalRows == 0 {
                ensureSpace(rowHeight)
                draw("No rows match the report filters.", in: CGRect(x: margin + 4, y: y, width: tableWidth - 8, height: rowHeight), cell)
            }
        }
    }

    private static func attributes(size: CGFloat, bold: Bool, color: UIColor) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        return [
            .font: UIFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular),
            .foregroundColor: color,
            .paragraphStyle: paragraph,
        ]
    }

    private static func draw(_ text: String, in cell: CGRect, _ attributes: [NSAttributedString.Key: Any]) {
        let string = NSAttributedString(string: text, attributes: attributes)
        let lineHeight = string.size().height
        string.draw(
            with: CGRect(x: cell.minX, y: cell.midY - lineHeight / 2, width: cell.width, height: lineHeight),
            options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
            context: nil
        )
    }
}
