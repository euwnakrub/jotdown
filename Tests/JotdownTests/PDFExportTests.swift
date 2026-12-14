import Testing
import AppKit
import PDFKit
@testable import Jotdown

@MainActor @Suite(.serialized) struct PDFExportTests {
    static let a4 = NSSize(width: 595, height: 842)

    func pdf(_ md: String, base: URL? = nil, widths: [[CGFloat]?] = []) async throws -> PDFDocument {
        _ = NSApplication.shared
        let data = try #require(await PDFExporter(markdown: md, title: "ทดสอบ", imageBase: base, linkBase: base, tableWidths: widths, paper: Self.a4).export())
        return try #require(PDFDocument(data: data))
    }

    func save(_ d: PDFDocument, _ name: String) throws {
        for i in 0..<d.pageCount {
            let p = d.page(at: i)!, s: CGFloat = 1.5
            let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(595 * s), pixelsHigh: Int(842 * s), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
            let ctx = try #require(NSGraphicsContext(bitmapImageRep: rep)).cgContext
            ctx.setFillColor(.white); ctx.fill(CGRect(x: 0, y: 0, width: 2000, height: 2000)); ctx.scaleBy(x: s, y: s)
            p.draw(with: .mediaBox, to: ctx)
            try #require(rep.representation(using: .png, properties: [:])).write(to: SnapshotDir.url.appendingPathComponent("\(name)-\(i + 1).png"))
        }
    }

    @Test func everyBlockKind() async throws {
        let dir = try tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
        try makePNG(dir.appendingPathComponent("tall.png"), 600, 3000, color: .systemTeal)
        let d = try await pdf("""
        # แผนเที่ยวเกียวโต

        ย่อหน้ามี **ตัวหนา** *เอียง* ~~ขีดฆ่า~~ `code` และ [ลิงก์เว็บ](https://example.com/page) กับ [ไฟล์](notes.md)

        - รายการ
          - ย่อย
        1. หนึ่ง
        2. สอง
        - [x] เสร็จแล้ว
        - [ ] ยังไม่เสร็จ

        > คำพูดที่ยกมา

        ---

        ```swift
        let greeting = "สวัสดี"  // ทักทาย
        print(greeting)
        ```

        | รายการ | ราคา | หมายเหตุ |
        | --- | ---: | --- |
        | โรงแรม | 4,500 | รวมอาหารเช้าสำหรับสองคน |
        | รถไฟ | 1,200 | ตั๋ววันเดียว |

        ![](tall.png)

        จบเอกสาร
        """, base: dir, widths: [[60, 20, 20]])
        try save(d, "pdf-blocks")
        let text = try #require(d.string)
        for s in ["code", "print(greeting)", "4,500", "Swift"] { #expect(text.contains(s), "\(s)") }
        #expect(!text.contains("▾"))
        let links = (0..<d.pageCount).flatMap { d.page(at: $0)!.annotations }.compactMap { $0.url?.absoluteString ?? ($0.action as? PDFActionURL)?.url?.absoluteString }
        #expect(links == ["https://example.com/page"])
        #expect(d.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String == "ทดสอบ")
        #expect(d.page(at: 0)!.bounds(for: .mediaBox).size == Self.a4)
    }

    @Test func longDocumentHasEveryLineExactlyOnce() async throws {
        var md = ""
        for i in 0..<60 { md += "Line\(i)x some words\n\n" }
        md += "| a | b |\n| --- | --- |\n"
        for i in 0..<60 { md += "| Row\(i)x | \(i % 7 == 0 ? TableLayoutTests.longThai + TableLayoutTests.longThai : "v") |\n" }
        md += "\n```\n"
        for i in 0..<90 { md += "Code\(i)x\n" }
        md += "```\n\nท้าย\n"
        let d = try await pdf(md)
        try save(d, "pdf-long")
        #expect(d.pageCount > 3)
        let text = try #require(d.string)
        for (p, n) in [("Line", 60), ("Row", 60), ("Code", 90)] {
            for i in 0..<n { #expect(text.components(separatedBy: "\(p)\(i)x").count == 2, "\(p)\(i)") }
        }
    }

    /// รูปจริงต้องถูกวาด (path สัมพัทธ์) ไม่ใช่กรอบ "Image not found" และรูปสูงถูกย่อให้อยู่ในหน้าเดียว
    @Test func localImagesAreDrawn() async throws {
        let dir = try tempDir(); defer { try? FileManager.default.removeItem(at: dir) }
        try makePNG(dir.appendingPathComponent("red.png"), 600, 3000, color: .red)
        let d = try await pdf("![](red.png)\n", base: dir)
        try save(d, "pdf-image")
        #expect(d.pageCount == 1)
        #expect(d.string?.contains("not found") != true)
        let png = SnapshotDir.url.appendingPathComponent("pdf-image-1.png")
        let rep = try #require(NSBitmapImageRep(data: Data(contentsOf: png)))
        // รูปจาก makePNG ไล่สี + วงกลมขาวตรงกลาง: มุมล่างซ้ายเป็นสีเต็ม
        let c = try #require(rep.colorAt(x: 100, y: 1130)?.usingColorSpace(.sRGB))
        #expect(c.redComponent > 0.8 && c.greenComponent < 0.35 && c.blueComponent < 0.35, "\(c)")
    }

    @Test func paginationKeepsSpansWhole() {
        let lines = (0..<30).map { CGFloat($0) * 10...CGFloat($0) * 10 + 9 }
        var s = PDFExporter.Spans(lines: lines)
        s.groups = [80...119]                       // คร่อมท้ายหน้าแรก: ย้ายทั้งกลุ่มไปหน้าถัดไป
        let pages = PDFExporter.paginate(s, pageHeight: 100)
        #expect(pages[0].upperBound == 79 && pages[1].lowerBound == 80)
        for l in lines { #expect(pages.filter { $0.lowerBound <= l.lowerBound && $0.upperBound >= l.upperBound }.count == 1) }
        // กลุ่มสูงเกินหน้า + บรรทัดสูงเกินหน้า ต้องจบและไม่วนไม่รู้จบ
        #expect(PDFExporter.paginate(.init(lines: lines, groups: [0...299]), pageHeight: 100).count >= 3)
        #expect(PDFExporter.paginate(.init(lines: [0...1000]), pageHeight: 100).count == 10)
        #expect(PDFExporter.paginate(.init(), pageHeight: 100).count == 1)
    }

    @Test func zoomDoesNotAffectExportAndDocumentIsUntouched() async throws {
        let (doc, _) = makeEditor("# หัวข้อ\n\nเนื้อหา\n")
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).pdf")
        defer { Theme.setZoom(1, persist: false); try? FileManager.default.removeItem(at: file) }
        let md = doc.currentMarkdown
        Theme.setZoom(2, persist: false)
        try await doc.exportPDF(to: file)
        #expect(Theme.zoom == 2)
        #expect(doc.currentMarkdown == md && !doc.isDocumentEdited)
        let page = try #require(PDFDocument(url: file)?.page(at: 0))
        let h = page.characterBounds(at: 0).height
        #expect(h < 45, "\(h)")
    }

    @Test func emptyDocumentMakesOnePage() async throws { #expect(try await pdf("").pageCount == 1) }

    @Test func menuItemIsInFileMenu() {
        _ = NSApplication.shared
        let i = MainMenu.build().items.first { $0.title == "File" }!.submenu!.items.first { $0.title == "Export as PDF…" }
        #expect(i?.action == #selector(JotdownDocument.jotExportPDF(_:)))
    }
}
