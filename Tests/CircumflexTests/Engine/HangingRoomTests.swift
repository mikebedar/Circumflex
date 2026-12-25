import Testing
import UIKit
@testable import Circumflex

@Suite("Room for punctuation to hang in")
struct HangingRoomTests {
    /// A column whose left edge is at 100 and right edge at 300, with something next to it from 60 down to 120.
    private func page(_ text: NSAttributedString, beside box: CGRect, width: CGFloat = 200, outset: CGFloat = 0) -> PageLayout {
        PageLayout(size: CGSize(width: 400, height: 300), items: [
            .text(id: "text", frame: CGRect(x: 100, y: 0, width: width, height: 260)),
            .picture(id: "box", image: UIImage(), frame: box, runaround: Runaround(.box, outset: Edges(outset))),
        ], stories: [PageStory(id: "story", text: text, frames: ["text"], wrapping: TextWrapping(hangsPunctuation: true))])
    }

    /// Lines that all start and end with a quotation mark.
    private func quotations(_ alignment: NSTextAlignment) -> NSAttributedString {
        Sample.text(Array(repeating: "“Of all the words”", count: 12).joined(separator: "\u{2028}")) { $0.alignment = alignment }
    }

    private static let mark = ("“" as NSString).size(withAttributes: [.font: Sample.georgia]).width

    @Test("It hangs only on the lines that have room for all of it outside the column",
          arguments: [0, 3, mark - 0.1, mark + 0.1, 20], [NSTextAlignment.left, .right])
    func distance(clear: CGFloat, alignment: NSTextAlignment) throws {
        let box = CGRect(x: alignment == .left ? 100 - clear - 50 : 300 + clear, y: 60, width: 50, height: 60)
        for outset in [0, clear] {
            let page = page(quotations(alignment), beside: box.insetBy(dx: outset, dy: 0), outset: outset)
            let flow = PageComposer().compose(page)
            let lines = try #require(flow[story: "story"]).lines
            #expect(lines.count == 12)
            for line in lines {
                let hang = alignment == .left ? -line.rect.minX : line.rect.maxX - 200
                let isBeside = line.rect.maxY > 60 - outset + 0.02 && line.rect.minY < 120 + outset - 0.02
                #expect(abs(hang - (isBeside && clear < Self.mark ? 0 : Self.mark)) < 0.1, "The line at \(line.rect.minY)")
            }
        }
    }

    @Test("A first line's indent is room to hang in")
    func indent() throws {
        let text = Sample.text("“Of all the words”") { $0.firstLineHeadIndent = 12 }
        let flow = PageComposer().compose(page(text, beside: CGRect(x: 50, y: 0, width: 50, height: 60)))
        let line = try #require(flow[story: "story"]?.lines.first)
        #expect(abs(line.rect.minX - (12 - Self.mark)) < 0.1)
    }

    @Test("A word that only fits if its comma hangs goes on below what keeps it from hanging")
    func below() throws {
        let word = "typographical,", width = (word as NSString).size(withAttributes: [.font: Sample.georgia]).width - 2
        let text = Sample.text(word + " one two")
        for (x, y) in [(CGFloat(100), CGFloat(60)), (130, 0)] {
            let page = page(text, beside: CGRect(x: x + width, y: 0, width: 50, height: 60), width: width)
            let line = try #require(PageComposer().compose(page)[story: "story"]?.lines.first)
            #expect(line.text.hasPrefix(word) && abs(line.rect.minY - y) < 0.02, "\(line.text) at \(line.rect.minY)")
        }
    }

    @Test("Moving something along beside a column gives what setting the page anew does", arguments: [NSTextAlignment.left, .right])
    func moving(alignment: NSTextAlignment) throws {
        let composer = PageComposer()
        for step in 0..<40 {
            let y = CGFloat(step * 37 % 260), x: CGFloat = step % 3 == 0 ? 48 : step % 3 == 1 ? 302 : 340
            let page = page(quotations(alignment), beside: CGRect(x: x, y: y, width: 50, height: 60))
            let moved = try #require(composer.compose(page)[story: "story"]).lines
            let anew = try #require(PageComposer().compose(page)[story: "story"]).lines
            #expect(moved.map(\.rect) == anew.map(\.rect), "Step \(step)")
        }
    }
}
