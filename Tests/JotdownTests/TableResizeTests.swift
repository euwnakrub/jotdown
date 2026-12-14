import Testing
import AppKit
@testable import Jotdown

/// ป้อน event ลาก/ปล่อยให้ลูปติดตามเมาส์ของ NSTextView โดยตรง
/// (ห้ามใช้ NSApp.postEvent: มันสั่ง CFRunLoopStop ใส่ลูป main ของตัวรันเทสต์ process จะจบด้วย exit 0 กลางคัน เทสต์ที่เหลือหายเงียบ)
final class ScriptedWindow: NSWindow {
    var script: [NSEvent] = []
    override func nextEvent(matching mask: NSEvent.EventTypeMask, until expiration: Date?, inMode mode: RunLoop.Mode, dequeue deqFlag: Bool) -> NSEvent? {
        guard let i = script.firstIndex(where: { mask.contains(NSEvent.EventTypeMask(type: $0.type)) }) else {
            return super.nextEvent(matching: mask, until: Date(), inMode: mode, dequeue: deqFlag)
        }
        return deqFlag ? script.remove(at: i) : script[i]
    }
    override func nextEvent(matching mask: NSEvent.EventTypeMask) -> NSEvent? { nextEvent(matching: mask, until: .distantFuture, inMode: .eventTracking, dequeue: true) }
}

@MainActor @Suite(.serialized) struct TableResizeTests {
    static let md = "ก่อน\n\n| a | b | c |\n| --- | --- | --- |\n| 1 | 2 | 3 |\n| 4 | 5 | 6 |\n\nหลัง\n"

    func editor() -> (JotdownDocument, EditorViewController, NSWindow) {
        _ = NSApplication.shared
        Fonts.registerAll()
        let doc = JotdownDocument(); doc.load(markdown: Self.md)
        let vc = EditorViewController(document: doc)
        let w = ScriptedWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 700), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false; w.animationBehavior = .none
        w.contentViewController = vc
        w.setContentSize(NSSize(width: 900, height: 700))
        w.alphaValue = 0; w.orderFrontRegardless()
        spin(0.3, vc.view)
        return (doc, vc, w)
    }

    func cells(_ tv: EditorTextView) -> [(row: Int, col: Int, rect: NSRect, block: NSTextTableBlock)] {
        let lm = tv.layoutManager!
        lm.ensureLayout(for: tv.textContainer!)
        var out: [(row: Int, col: Int, rect: NSRect, block: NSTextTableBlock)] = []
        tv.storage.enumerateAttribute(.paragraphStyle, in: NSRange(location: 0, length: tv.storage.length), options: []) { v, r, _ in
            guard let b = (v as? NSParagraphStyle)?.textBlocks.first as? NSTextTableBlock else { return }
            out.append((b.startingRow, b.startingColumn, lm.boundsRect(for: b, glyphRange: lm.glyphRange(forCharacterRange: r, actualCharacterRange: nil)), b))
        }
        return out
    }

    /// ลากเส้นขวาของคอลัมน์ `col` ในแถว `row` ไป `dx` ผ่าน mouseDown จริง (ใส่ event ลาก/ปล่อยไว้ในคิวก่อน)
    func drag(_ tv: EditorTextView, row: Int = 1, col: Int, dx: CGFloat) {
        let r = cells(tv).first { $0.row == row && $0.col == col }!.rect
        let o = tv.textContainerOrigin
        func ev(_ t: NSEvent.EventType, _ d: CGFloat) -> NSEvent {
            NSEvent.mouseEvent(with: t, location: tv.convert(NSPoint(x: r.maxX + o.x + d, y: r.midY + o.y), to: nil), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                               windowNumber: tv.window!.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        }
        let window = tv.window as! ScriptedWindow
        window.script = (1...5).map { ev(.leftMouseDragged, dx * CGFloat($0) / 5) } + [ev(.leftMouseUp, dx)]
        tv.mouseDown(with: ev(.leftMouseDown, 0))
        #expect(window.script.isEmpty)
    }

    func widths(_ tv: EditorTextView, row: Int = 1) -> [CGFloat] { cells(tv).filter { $0.row == row }.map(\.rect.width) }

    /// บั๊กเดิม: ระบบแจ้งเปลี่ยน attribute ทั้งตาราง (replacementString = nil) แล้วถูกตีความเป็นลบทั้งตาราง
    @Test func draggingColumnBorderResizesAndKeepsTable() {
        let (doc, vc, w) = editor()
        defer { w.close() }
        let tv = vc.textView!
        let md = doc.currentMarkdown, before = widths(tv)
        drag(tv, col: 0, dx: 80)
        #expect(doc.currentMarkdown == md)
        for row in 0...2 {
            let after = widths(tv, row: row)
            #expect(abs(after[0] - before[0] - 80) < 3, "\(after)")
            #expect(abs(after[1] - before[1] + 80) < 3, "\(after)")
            #expect(abs(after.reduce(0, +) - before.reduce(0, +)) < 3, "\(after)")
        }
        // ลากซ้ำได้
        drag(tv, col: 1, dx: -40)
        #expect(doc.currentMarkdown == md)
        #expect(abs(widths(tv)[1] - before[1] + 120) < 4, "\(widths(tv))")
    }

    @Test(arguments: [(0, CGFloat(-600)), (0, 900), (1, -600), (2, 300), (2, -300)]) func extremeDragKeepsTable(col: Int, dx: CGFloat) {
        let (doc, vc, w) = editor()
        defer { w.close() }
        let tv = vc.textView!
        let md = doc.currentMarkdown
        drag(tv, col: col, dx: dx)
        #expect(doc.currentMarkdown == md)
        #expect(widths(tv).allSatisfy { $0 > 10 }, "\(widths(tv))")
        #expect(widths(tv).reduce(0, +) <= tv.textContainer!.size.width + 2)
    }

    @Test func widthsSurviveTypingRowEditsAndWindowResize() {
        let (_, vc, w) = editor()
        defer { w.close() }
        let tv = vc.textView!
        drag(tv, col: 0, dx: 80)
        let want = widths(tv)
        func same(_ s: String) { for (a, b) in zip(widths(tv), want) { #expect(abs(a - b) < 3, "\(s): \(widths(tv)) != \(want)") } }
        tv.select(tv.nsString.range(of: "1").location)
        tv.type("x"); same("type")
        tv.insertRow(below: true); same("insert row")
        tv.deleteRow(); same("delete row")
        w.setContentSize(NSSize(width: 500, height: 700)); spin(0.3, vc.view)
        let narrow = widths(tv)
        #expect(narrow.reduce(0, +) <= tv.textContainer!.size.width + 2)
        #expect(abs(narrow[0] / narrow.reduce(0, +) - want[0] / want.reduce(0, +)) < 0.02)
    }

    /// การลบทั้งตารางจริง ๆ (replacementString = "") ยังทำงานเหมือนเดิม
    @Test func deletingSelectedTableStillWorks() {
        let (doc, vc, w) = editor()
        defer { w.close() }
        let tv = vc.textView!
        tv.select(tv.nsString.range(of: "1").location)
        tv.selectTable(); tv.deleteBackward(nil)
        #expect(!doc.currentMarkdown.contains("|"))
    }
}
