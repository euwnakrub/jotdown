import AppKit

/// แปลงเอกสารเป็น PDF แบบแบ่งหน้า ด้วยตัวแสดงผลเดียวกับหน้าจอ (ข้อความเป็น vector เลือก/ค้นหาได้ ลิงก์กดได้)
/// ธีมสว่าง ซูม 100% และพื้นขาวเสมอ ไม่ว่าหน้าจอจะเป็นโหมดมืดหรือซูมอยู่เท่าไร
@MainActor
final class PDFExporter {
    /// ความกว้างคอลัมน์ตอนจัดหน้า (ย่อให้พอดีกระดาษ: A4 ตัวหนังสือ 14pt -> ราว 10.5pt)
    static let layoutWidth: CGFloat = 650
    static let margin: CGFloat = 54

    let markdown: String
    let title: String
    let imageBase: URL?
    let linkBase: URL?
    /// ความกว้างคอลัมน์ที่ผู้ใช้ลากปรับไว้ ของแต่ละตารางตามลำดับในเอกสาร
    let tableWidths: [[CGFloat]?]
    let paper: NSSize

    init(markdown: String, title: String, imageBase: URL?, linkBase: URL?, tableWidths: [[CGFloat]?] = [], paper: NSSize = NSPrintInfo.shared.paperSize) {
        self.markdown = markdown; self.title = title; self.imageBase = imageBase; self.linkBase = linkBase
        self.tableWidths = tableWidths
        self.paper = paper.width > 200 && paper.height > 200 ? paper : NSSize(width: 595, height: 842)
    }

    convenience init(document: JotdownDocument) {
        self.init(markdown: document.currentMarkdown, title: document.displayName ?? "Untitled", imageBase: document.imageBaseDirectory,
                  linkBase: document.fileURL?.deletingLastPathComponent(), tableWidths: Self.tables(in: document.textStorage).map(\.columnPercents))
    }

    private var scale: CGFloat { (paper.width - 2 * Self.margin) / Self.layoutWidth }
    /// ความสูงเนื้อหาต่อหน้า ในหน่วยของ layout
    private var pageHeight: CGFloat { ((paper.height - 2 * Self.margin) / scale).rounded(.down) }

    static func tables(in s: NSAttributedString) -> [JotTable] {
        var out: [JotTable] = []
        s.enumerateAttribute(.paragraphStyle, in: NSRange(location: 0, length: s.length), options: []) { v, _, _ in
            if let t = ((v as? NSParagraphStyle)?.textBlocks.first as? NSTextTableBlock)?.table as? JotTable, out.last !== t { out.append(t) }
        }
        return out
    }

    private func makeView() -> EditorTextView {
        Fonts.registerAll()
        let storage = NSTextStorage(attributedString: MarkdownParser.parse(markdown))
        for (t, w) in zip(Self.tables(in: storage), tableWidths) { if let w { t.setColumnPercents(w) } }
        let tv = EditorTextView.make(storage: storage)
        tv.isEditable = false
        tv.appearance = NSAppearance(named: .aqua)
        let image = imageBase, link = linkBase
        tv.imageBaseProvider = { image }
        tv.linkBaseProvider = { link }
        tv.maxAttachmentHeight = pageHeight - 20
        (tv.layoutManager as? EditorLayoutManager)?.isExporting = true
        tv.frame = NSRect(x: 0, y: 0, width: Self.layoutWidth + 2 * Theme.columnMinMargin, height: 1000)
        tv.refreshWikiLinks()
        return tv
    }

    // MARK: - รอรูป
    private func isLoading(_ tv: EditorTextView) -> Bool {
        var loading = false
        tv.storage.enumerateAttribute(.attachment, in: NSRange(location: 0, length: tv.storage.length), options: []) { v, _, stop in
            let cell = (v as? NSTextAttachment)?.attachmentCell
            if (cell as? ImageCell)?.isLoading(in: tv) == true || (cell as? VideoCell)?.isLoading == true { loading = true; stop.pointee = true }
        }
        return loading
    }

    /// รอให้รูป/ภาพปกวิดีโอโหลดเสร็จก่อน (ไม่เกิน `timeout` วินาที รูปที่ไม่มาจะเป็นกรอบแทนรูป) แล้วคืนข้อมูล PDF
    func export(timeout: TimeInterval = 10) async -> Data? {
        let probe = makeView()
        let deadline = Date().addingTimeInterval(timeout)
        while isLoading(probe), Date() < deadline { try? await Task.sleep(nanoseconds: 100_000_000) }
        return render()
    }

    // MARK: - จัดหน้า + วาด
    /// ทำรวดเดียวบน main thread: ซูมเป็นค่ากลางของทั้งแอป จึงต้องคืนค่าก่อนให้ส่วนอื่นวาด
    func render() -> Data? {
        let zoom = Theme.zoom
        Theme.setZoom(1, persist: false)
        defer { Theme.setZoom(zoom, persist: false) }
        var out: Data?
        NSAppearance(named: .aqua)!.performAsCurrentDrawingAppearance { out = draw(makeView()) }
        return out
    }

    private func draw(_ tv: EditorTextView) -> Data? {
        guard let lm = tv.layoutManager, let tc = tv.textContainer else { return nil }
        _ = lm.usedRect(for: tc)
        tv.repairTableLayoutIfNeeded()

        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: paper)
        guard let consumer = CGDataConsumer(data: data),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle: title, kCGPDFContextCreator: "Jotdown"] as CFDictionary) else { return nil }
        let links = linkRects(tv)
        let s = scale, m = Self.margin
        let spans = spans(tv)
        for page in Self.paginate(spans, pageHeight: pageHeight) {
            ctx.beginPDFPage(nil)
            ctx.saveGState()
            // พิกัดแบบ text view (y ลงล่าง) ย่อให้พอดีกระดาษ
            ctx.translateBy(x: m, y: paper.height - m)
            ctx.scaleBy(x: s, y: -s)
            ctx.translateBy(x: 0, y: -page.lowerBound)
            ctx.clip(to: CGRect(x: -20, y: page.lowerBound, width: Self.layoutWidth + 40, height: page.upperBound - page.lowerBound))
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
            let g = glyphs(on: page, lm, tc)
            lm.drawBackground(forGlyphRange: g, at: .zero)
            lm.drawGlyphs(forGlyphRange: g, at: .zero)
            // ตารางที่ต่อมาจากหน้าก่อน: เซลล์มีแค่เส้นล่าง จึงเติมเส้นบนสุดให้
            if let top = spans.rowTops.first(where: { abs($0.minY - page.lowerBound) < 0.01 }) {
                Palette.tableBorder.setFill()
                NSRect(x: top.minX, y: top.minY, width: top.width, height: 0.5).fill()
            }
            NSGraphicsContext.restoreGraphicsState()
            ctx.restoreGState()
            for (r, url) in links where r.midY >= page.lowerBound && r.midY < page.upperBound {
                ctx.setURL(url as CFURL, for: CGRect(x: m + r.minX * s, y: paper.height - m - (r.maxY - page.lowerBound) * s, width: r.width * s, height: r.height * s))
            }
            ctx.endPDFPage()
        }
        ctx.closePDF()
        return data as Data
    }

    /// glyph ของหน้านี้ โดยตัดบรรทัดหัว/ท้ายที่แค่มีระยะย่อหน้ายื่นเข้ามา (ไม่งั้นกลายเป็นข้อความซ่อนซ้ำสองหน้าใน PDF)
    private func glyphs(on page: Range<CGFloat>, _ lm: NSLayoutManager, _ tc: NSTextContainer) -> NSRange {
        var g = lm.glyphRange(forBoundingRect: NSRect(x: 0, y: page.lowerBound, width: Self.layoutWidth, height: page.upperBound - page.lowerBound), in: tc)
        func outside(_ i: Int, _ line: inout NSRange) -> Bool {
            let y = lm.lineFragmentUsedRect(forGlyphAt: i, effectiveRange: &line).midY
            return y < page.lowerBound || y >= page.upperBound
        }
        var line = NSRange()
        while g.length > 0, outside(g.location, &line) { let e = min(NSMaxRange(line), NSMaxRange(g)); g = NSRange(location: e, length: NSMaxRange(g) - e) }
        while g.length > 0, outside(NSMaxRange(g) - 1, &line) { g.length = max(line.location, g.location) - g.location }
        return g
    }

    /// ช่วงแนวตั้งที่ไม่ควรถูกตัดกลาง: `lines` = บรรทัด/รูป (ห้ามตัด), `groups` = แถวตาราง และหัวข้อ+บรรทัดถัดไป (ตัดได้ถ้าสูงเกินหน้า)
    struct Spans { var lines: [ClosedRange<CGFloat>] = []; var groups: [ClosedRange<CGFloat>] = []; var rowTops: [NSRect] = [] }

    private func spans(_ tv: EditorTextView) -> Spans {
        guard let lm = tv.layoutManager, tv.storage.length > 0 else { return Spans() }
        var out = Spans()
        var headingTop: CGFloat?                   // หัวข้อ (หรือหัวตาราง) ที่รอติดกับบล็อกถัดไป
        var row: (index: Int, top: CGFloat, bottom: CGFloat, left: CGFloat, right: CGFloat)?
        func endRow() {
            guard let r = row else { return }
            row = nil
            if r.index > 0 { out.rowTops.append(NSRect(x: r.left, y: r.top, width: r.right - r.left, height: 0)) }
            out.groups.append((headingTop ?? r.top)...r.bottom)
            headingTop = r.index == 0 ? (headingTop ?? r.top) : nil
        }
        var p = 0
        while p < tv.storage.length {
            let pr = tv.nsString.paragraphRange(for: NSRange(location: p, length: 0))
            p = NSMaxRange(pr)
            let kind = tv.storage.blockKind(at: pr.location)
            let g = lm.glyphRange(forCharacterRange: pr, actualCharacterRange: nil)
            guard g.length > 0 else { continue }
            var lines: [ClosedRange<CGFloat>] = []
            lm.enumerateLineFragments(forGlyphRange: g) { _, used, _, _, _ in lines.append(used.minY...max(used.maxY, used.minY)) }
            guard let first = lines.first, let last = lines.last else { continue }
            if kind.isCodeLike {
                // พื้นกล่องโค้ดล้นเหนือ/ใต้ข้อความ (ดู EditorLayoutManager.drawBackground)
                let head = 8 + (kind.isCode ? Theme.codeHeaderHeight : 0)
                lines[0] = (first.lowerBound - head)...first.upperBound
                lines[lines.count - 1] = lines[lines.count - 1].lowerBound...(last.upperBound + 8)
            }
            out.lines += lines
            if case .tableCell(let r, _, _) = kind,
               let b = (tv.storage.attribute(.paragraphStyle, at: pr.location, effectiveRange: nil) as? NSParagraphStyle)?.textBlocks.first as? NSTextTableBlock {
                let rect = lm.boundsRect(for: b, glyphRange: g)
                // ตารางใหม่ที่ต่อกันเริ่มที่แถว 0 อีกครั้ง
                if row?.index != r { endRow() }
                row = (r, min(row?.top ?? rect.minY, rect.minY), max(row?.bottom ?? rect.maxY, rect.maxY),
                       min(row?.left ?? rect.minX, rect.minX), max(row?.right ?? rect.maxX, rect.maxX))
                continue
            }
            endRow()
            let blank = tv.contentRange(of: pr).length == 0
            if kind.isHeading { headingTop = headingTop ?? first.lowerBound; out.groups.append(headingTop!...last.upperBound) }
            else if let top = headingTop {
                out.groups.append(top...lines[0].upperBound)
                if !blank { headingTop = nil }
            }
        }
        endRow()
        return out
    }

    /// แบ่งเป็นหน้า: ตัดที่ขอบบนของสิ่งที่คร่อมท้ายหน้า แล้วเริ่มหน้าถัดไปที่เนื้อหาถัดไป (ไม่เหลือช่องว่างบนหัวหน้า)
    static func paginate(_ spans: Spans, pageHeight: CGFloat) -> [Range<CGFloat>] {
        let all = spans.lines + spans.groups
        guard let end = all.map(\.upperBound).max(), let begin = all.map(\.lowerBound).min() else { return [0..<pageHeight] }
        func cut(_ start: CGFloat, _ blocks: [ClosedRange<CGFloat>]) -> CGFloat? {
            var y = start + pageHeight
            // ขยับขึ้นจนไม่มีอะไรคร่อม
            while let top = blocks.lazy.filter({ $0.lowerBound < y - 0.01 && $0.upperBound > y + 0.01 }).map(\.lowerBound).min() { y = top }
            return y > start + 1 ? y : nil
        }
        var pages: [Range<CGFloat>] = []
        var start = begin
        while end - start > pageHeight {
            // กลุ่มที่สูงเกินหน้าตัดตามบรรทัด; บรรทัดเดียวสูงเกินหน้า (ไม่ควรเกิด) ตัดตรง ๆ
            let fitting = spans.groups.filter { $0.upperBound - $0.lowerBound <= pageHeight }
            let y = cut(start, spans.lines + fitting) ?? cut(start, spans.lines) ?? start + pageHeight
            // จบหน้าที่ท้ายเนื้อหาจริง ไม่ใช่ขอบบนของบล็อกถัดไป
            let bottom = y < start + pageHeight ? all.lazy.map(\.upperBound).filter { $0 <= y + 0.01 && $0 > start }.max() ?? y : y
            pages.append(start..<bottom)
            let next = all.lazy.filter { $0.upperBound > y + 0.01 }.map { max($0.lowerBound, y) }.min() ?? y
            start = next
        }
        pages.append(start..<max(end, start + 1))
        return pages
    }

    // MARK: - ลิงก์
    /// พื้นที่ของลิงก์เว็บ/อีเมล (ลิงก์ไฟล์ในเครื่องไม่ใส่ เพราะใช้ไม่ได้เมื่อส่ง PDF ให้คนอื่น)
    private func linkRects(_ tv: EditorTextView) -> [(NSRect, URL)] {
        guard let lm = tv.layoutManager, let tc = tv.textContainer else { return [] }
        var out: [(NSRect, URL)] = []
        func add(_ r: NSRange, _ raw: String) {
            guard case .web(let url) = LinkResolver.resolve(raw, base: linkBase) else { return }
            lm.enumerateEnclosingRects(forGlyphRange: lm.glyphRange(forCharacterRange: r, actualCharacterRange: nil),
                                       withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0), in: tc) { rect, _ in out.append((rect, url)) }
        }
        let full = NSRange(location: 0, length: tv.storage.length)
        tv.storage.enumerateAttribute(.jotLink, in: full, options: []) { v, r, _ in if let s = v as? String { add(r, s) } }
        tv.storage.enumerateAttribute(.attachment, in: full, options: []) { v, r, _ in if let a = v as? VideoAttachment { add(r, a.ref.url) } }
        return out
    }
}

// MARK: - File > Export as PDF…
extension JotdownDocument {
    @objc func jotExportPDF(_ sender: Any?) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        let name = displayName ?? "Untitled"
        panel.nameFieldStringValue = (["md", "markdown", "txt"].contains((name as NSString).pathExtension.lowercased()) ? (name as NSString).deletingPathExtension : name) + ".pdf"
        panel.directoryURL = fileURL?.deletingLastPathComponent()
        let done: (NSApplication.ModalResponse) -> Void = { [weak self] r in
            guard r == .OK, let url = panel.url, let self else { return }
            Task { @MainActor in
                do { try await self.exportPDF(to: url) } catch { _ = self.presentError(error) }
            }
        }
        if let w = windowForSheet { panel.beginSheetModal(for: w, completionHandler: done) } else { panel.begin(completionHandler: done) }
    }

    @MainActor
    func exportPDF(to url: URL) async throws {
        guard let data = await PDFExporter(document: self).export() else {
            throw NSError(domain: NSCocoaErrorDomain, code: NSFileWriteUnknownError, userInfo: [NSLocalizedDescriptionKey: "The PDF could not be created."])
        }
        try data.write(to: url, options: .atomic)
    }
}
