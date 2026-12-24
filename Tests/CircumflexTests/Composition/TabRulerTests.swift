import CoreText
import Testing
import UIKit
@testable import Circumflex

@Suite("Tabs")
struct TabRulerTests {
    /// A few lines with tabs on them, and any kind of stops. The same seed always makes the same ones.
    private static func table(seed: Int) -> NSAttributedString {
        var chance = Chance(seed)
        let isHebrew = seed % 3 == 0
        let words = isHebrew ? ["א", "שלום רב", "12.50", "ל.", "עמוד"] : ["a", "Ham and eggs", "12.50", "x.y", "Total"]
        let rows = (0..<4).map { _ in (0..<chance.count(1...6)).map { _ in chance.pick(words) }.joined(separator: "\t") }
        let decimals = [NSTextTab.OptionKey.columnTerminators: NSTextTab.columnTerminators(for: Locale(identifier: "en_US"))]
        return Sample.text(rows.joined(separator: "\u{2028}")) { style in
            style.baseWritingDirection = isHebrew ? .rightToLeft : .leftToRight
            style.firstLineHeadIndent = chance.pick([0, 12, 60, 150, 320])
            style.headIndent = chance.pick([0, 12, 60, 150, 320])
            style.defaultTabInterval = chance.pick([28, 36, 50, 90])
            // Now and then they're out of order, or there are none.
            let places = (0..<chance.count(0...4)).map { _ in chance.number(0...300) }
            style.tabStops = (seed % 7 == 0 ? places : places.sorted()).map {
                let alignment = chance.pick([.left, .center, .right, .natural, nil] as [NSTextAlignment?])
                return NSTextTab(textAlignment: alignment ?? .right, location: $0, options: alignment == nil ? decimals : [:])
            }
        }
    }

    @Test("They take text to where it goes in plain TextKit, on every line, whatever stops there are and however it's indented")
    func places() {
        func places(on line: NSTextLineFragment) -> [CGFloat] {
            let range = line.characterRange, start = line.locationForCharacter(at: range.location).x
            return (range.location..<NSMaxRange(range)).map { line.locationForCharacter(at: $0).x - start }
        }
        for seed in 0..<300 {
            let text = Self.table(seed: seed), plain = PlainTextKit.lines(of: text, width: 2000)
            let metrics = Paragraph(text, at: 0, wrapping: .standard).metrics
            let lines = PageComposer().compose(.filled(with: text, width: 2000, height: 1000)).stories[0].lines
            #expect(lines.count == plain.count, "seed \(seed)")
            for (line, (expected, rect)) in zip(lines, plain) {
                let row = "seed \(seed), “\(line.text)”", width = metrics.width(line.range.location..<NSMaxRange(line.range))
                #expect(abs(width - rect.width) < 0.05, "\(row) is measured wrongly")
                #expect(abs(line.rect.minX - rect.minX) < 0.05 && abs(line.rect.width - rect.width) < 0.05, "\(row)")
                #expect(zip(places(on: line.fragment), places(on: expected)).allSatisfy { abs($0 - $1) < 0.05 }, "\(row)")
            }
        }
    }

    /// Text that ends at a stop or is centered on one moves when its spaces get wider, so a line can't be filled with it. TextKit
    /// tries to all the same, and then it's the letters that end up all over the column.
    ///
    /// It also wants room for some of the space after a word before it puts that at a stop, and a short word gets a little wider
    /// for it.
    @Test("In justified text the letters after one stay as close together as in any other text, whatever kind of stop it has",
          arguments: [.left, .center, .right, .natural, nil] as [NSTextAlignment?], [false, true])
    func letters(alignment: NSTextAlignment?, isHebrew: Bool) {
        let words = isHebrew ? ["זה", "שלום", "עולם", "טקסט"] : ["one", "two", "three", "words"]
        var string = ""
        for number in 0..<24 { string += words[(number * 3) % 4] + (number % 3 == 0 ? "\t" : " ") }
        let decimals = [NSTextTab.OptionKey.columnTerminators: NSTextTab.columnTerminators(for: Locale(identifier: "en_US"))]
        let text = Sample.text(string) { style in
            style.alignment = .justified
            style.defaultTabInterval = 36
            style.tabStops = [NSTextTab(textAlignment: alignment ?? .right, location: 60,
                                        options: alignment == nil ? decimals : [:])]
        }
        let isLetter = string.utf16.map { $0 != 0x20 && $0 != 0x09 }, plain = CTLineCreateWithAttributedString(text)
        /// The letters in the middle of a word. When a space gets wider, half of that goes to the letter on either side of it.
        func inner(_ line: LineFlow) -> [Int] {
            let range = line.range
            guard range.length > 2 else { return [] }
            return (range.location + 1..<NSMaxRange(range) - 1).filter { isLetter[$0 - 1] && isLetter[$0] && isLetter[$0 + 1] }
        }
        for mode in TextWrapping.Mode.allCases {
            for width in stride(from: 80.0, through: 240, by: 10) {
                let page = PageLayout.filled(with: text, width: width, height: 2000, wrapping: TextWrapping(mode))
                let story = PageComposer().compose(page).stories[0]
                #expect(!story.isOverset, "\(mode), \(width) wide")
                for line in story.lines {
                    for offset in inner(line) {
                        let own = CTLineGetOffsetForStringIndex(plain, offset + 1, nil)
                            - CTLineGetOffsetForStringIndex(plain, offset, nil)
                        let set = line.fragment.locationForCharacter(at: offset + 1).x
                            - line.fragment.locationForCharacter(at: offset).x
                        #expect(abs(set - own) < 1.2, "\(mode), \(width) wide: “\(line.text)”")
                    }
                }
            }
        }
    }

    /// No line can start with a minus sign, a straight quote or a space, nor on some systems with anything that comes after a
    /// Hebrew word and a tab. TextKit won't end a line before the tab then either. It ends it a word early, and if the text is
    /// justified the letters are spread to fill it.
    @Test("Lines end where they're planned to, whatever comes after a tab",
          arguments: [("one two three", "-12.50"), ("one two three", "\"four\""), ("one two three", " four"),
                      ("זה שלום עולם", "12.50"), ("זה שלום עולם", "four")])
    func breaks(before: String, after: String) {
        let text = Sample.text((0..<12).map { _ in "\(before)\t\(after) " }.joined()) { style in
            style.alignment = .justified
            style.defaultTabInterval = 36
        }
        for wrapping in [TextWrapping.standard, .balanced, .optimal] {
            let paragraph = Paragraph(text, at: 0, wrapping: wrapping)
            for width in stride(from: 160.0, through: 340, by: 10) {
                let page = PageLayout.filled(with: text, width: width, height: 2000, wrapping: wrapping), item = page.items[0]
                let frame = FlowFrame(id: item.id, size: item.frame.size, textFrame: item.textFrame!, obstacles: [])
                let planner = LinePlanner(metrics: paragraph.metrics, wrapping: wrapping, strip: GalleyStrip(frames: [frame]))
                let planned = planner.plan(at: .init(y: 0)).fragments.map { NSRange($0.range) }
                let set = PageComposer().compose(page).stories[0].lines.map(\.range)
                #expect(set == planned, "\(wrapping.mode), \(width) wide")
            }
        }
    }

    @Test("They lead somewhere even if a style has nothing sensible to say about how far apart they are",
          arguments: [0, -10, .nan, .infinity, 1e-300, 1e-9, 1e-3, 1e300] as [CGFloat])
    func intervals(interval: CGFloat) {
        let text = Sample.text("one\ttwo\tthree\tfour") { style in
            style.tabStops = []
            style.defaultTabInterval = interval
        }
        for mode in TextWrapping.Mode.allCases {
            let page = PageLayout.filled(with: text, width: 90, height: 1000, wrapping: TextWrapping(mode))
            let story = PageComposer().compose(page).stories[0]
            #expect(!story.isOverset && story.lines.count > 1, "\(mode)")
            #expect(story.lines.allSatisfy { $0.rect.maxX < 90.05 }, "\(mode)")
        }
    }
}
