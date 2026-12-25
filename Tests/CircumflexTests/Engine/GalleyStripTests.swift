import Testing
import UIKit
@testable import Circumflex

@Suite("The strip that a story runs down")
struct GalleyStripTests {
    static func frame(_ id: String, width: CGFloat = 200, height: CGFloat = 100, columns: Int = 1,
                      boxes: [CGRect] = []) -> FlowFrame {
        let item = PageItem.text(id: id, frame: CGRect(x: 0, y: 0, width: width, height: height), columns: columns, gutter: 20)
        let obstacles = boxes.compactMap {
            Obstacle(.picture(id: id + "p", image: UIImage(), frame: $0, runaround: Runaround(.box, outset: 0)), over: item,
                     contours: ContourCache(), margin: width)
        }
        return FlowFrame(id: id, size: item.frame.size, textFrame: PageItem.TextFrame(columns: columns, gutter: 20),
                         obstacles: obstacles)
    }

    @Test("A line with no room at the foot of a column goes to the head of the next, whichever frame that's in")
    func nextColumn() throws {
        let strip = GalleyStrip(frames: [Self.frame("a", columns: 2), Self.frame("b", width: 300)])
        #expect(strip.columns.map(\.frame) == [0, 0, 1])
        var y: CGFloat = 0, places: [(Int, CGFloat)] = []
        while let slots = strip.slots(atOrBelow: y, height: 30, indents: LineIndents()) {
            places.append((slots.column, strip.columns[slots.column].frameY(slots.y)))
            y = slots.y + 30
        }
        #expect(places.map(\.0) == [0, 0, 0, 1, 1, 1, 2, 2, 2])
        #expect(places.map(\.1) == [0, 30, 60, 0, 30, 60, 0, 30, 60])
    }

    @Test("Something in the middle of a column leaves room on both sides of it")
    func bothSides() throws {
        let strip = GalleyStrip(frames: [Self.frame("a", boxes: [CGRect(x: 80, y: 20, width: 40, height: 40)])])
        #expect(strip.slots(atOrBelow: 0, height: 20, indents: LineIndents())?.spans == [Span(0, 200)])
        #expect(strip.slots(atOrBelow: 1, height: 20, indents: LineIndents())?.spans == [Span(0, 80), Span(120, 200)])
        #expect(strip.slots(atOrBelow: 60, height: 20, indents: LineIndents())?.spans == [Span(0, 200)])
    }

    @Test("Text goes on exactly below something that's right across the column")
    func below() throws {
        let strip = GalleyStrip(frames: [Self.frame("a", boxes: [CGRect(x: -10, y: 13, width: 300, height: 30.5)])])
        let slots = try #require(strip.slots(atOrBelow: 10, height: 12, indents: LineIndents()))
        #expect(abs(slots.y - 43.5) <= 0.01)
    }

    @Test("A line goes between two things that are only just far enough apart", arguments: [0, 0.3, 0.7])
    func between(slack: CGFloat) throws {
        let strip = GalleyStrip(frames: [Self.frame("a", boxes: [
            CGRect(x: -10, y: 5, width: 300, height: 20.4), CGRect(x: -10, y: 25.4 + 12 + slack, width: 300, height: 30),
        ])])
        let slots = try #require(strip.slots(atOrBelow: 3, height: 12, indents: LineIndents()))
        #expect(abs(slots.y - 25.4) <= 0.01)
    }

    @Test("A line goes between two parts of one outline that are only just far enough apart", arguments: [0, 0.3, 0.7])
    func betweenParts(slack: CGFloat) throws {
        let height = 20 + 12 + slack + 20, bars = CGMutablePath()
        bars.addRect(CGRect(x: 0, y: 0, width: 1, height: 20))
        bars.addRect(CGRect(x: 0, y: height - 20, width: 1, height: 20))
        let outline = ClippingPath.path(UnitPath(bars, in: CGRect(x: 0, y: 0, width: 1, height: height)))
        let picture = PageItem.picture(id: "p", image: UIImage(), frame: CGRect(x: -10, y: 5.4, width: 300, height: height),
                                       runaround: Runaround(.contour(outline), outset: 0))
        let text = PageItem.text(id: "a", frame: CGRect(x: 0, y: 0, width: 200, height: 300))
        let obstacle = try #require(Obstacle(picture, over: text, contours: ContourCache()))
        let strip = GalleyStrip(frames: [FlowFrame(id: "a", size: text.frame.size, textFrame: PageItem.TextFrame(),
                                                   obstacles: [obstacle])])
        let slots = try #require(strip.slots(atOrBelow: 3, height: 12, indents: LineIndents()))
        #expect(abs(slots.y - 25.4) <= 0.01)
    }

    @Test("A line that needs more room than there is goes to the exact place where there's enough",
          arguments: [(120, 50), (30, 0), (201, nil)])
    func enough(needs width: CGFloat, y: CGFloat?) {
        let strip = GalleyStrip(frames: [Self.frame("a", boxes: [CGRect(x: 80, y: 0, width: 60, height: 50)])])
        let slots = strip.slots(atOrBelow: 0, height: 10, indents: LineIndents()) { $0.spans.contains { $0.width >= width } }
        #expect((slots == nil) == (y == nil))
        if let slots, let y { #expect(abs(slots.y - y) <= 0.01) }
    }

    @Test("Text finds room under a curve as soon as there's enough of it")
    func underACurve() throws {
        let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
        let circle = ClippingPath.path(UnitPath(CGPath(ellipseIn: unit, transform: nil), in: unit))
        // It's centered on the middle of the column's head, and reaches past both of its sides.
        let round = PageItem.picture(id: "p", image: UIImage(), frame: CGRect(x: -50, y: -150, width: 300, height: 300),
                                     runaround: Runaround(.contour(circle), outset: 0, minimumTextWidth: 5))
        let text = PageItem.text(id: "a", frame: CGRect(x: 0, y: 0, width: 200, height: 300))
        let obstacle = try #require(Obstacle(round, over: text, contours: ContourCache()))
        let strip = GalleyStrip(frames: [FlowFrame(id: "a", size: text.frame.size, textFrame: PageItem.TextFrame(),
                                                   obstacles: [obstacle])])
        for width in stride(from: CGFloat(10), through: 90, by: 20) {
            let slots = try #require(strip.slots(atOrBelow: 0, height: 10, indents: LineIndents()) { slots in
                slots.spans.contains { $0.width >= width }
            })
            let across = 100 - width, down = (150 * 150 - across * across).squareRoot()
            #expect(abs(slots.y - down) < 0.1, "\(width) wide")
        }
    }

    @Test("Indents narrow the line, from either side", arguments: [
        (LineIndents(head: 10, tail: -30), Span(10, 170)),
        (LineIndents(head: 10, tail: 150), Span(10, 150)),
        (LineIndents(head: 10, tail: 5000), Span(10, 200)),
        (LineIndents(head: 10, tail: -30, isRightToLeft: true), Span(30, 190)),
        (LineIndents(head: 10, tail: 150, isRightToLeft: true), Span(50, 190)),
    ])
    func indents(indents: LineIndents, span: Span) {
        let strip = GalleyStrip(frames: [Self.frame("a")])
        #expect(strip.slots(atOrBelow: 0, height: 10, indents: indents)?.spans == [span])
        #expect(strip.slots(atOrBelow: 0, height: 10, indents: indents)?.measure == span)
    }

    @Test("In a column that's too narrow for them, indents get smaller together, so that there's always some of it left", arguments: [
        (120, LineIndents(head: 60, tail: -60), Span(48, 72)),
        (120, LineIndents(head: 90, tail: -30, isRightToLeft: true), Span(24, 48)),
        (120, LineIndents(head: 130), Span(96, 120)),
        (120, LineIndents(head: 40, tail: 50), Span(26, 50)),
        (120, LineIndents(head: 40, tail: 5), Span(0, 24)),
        (20, LineIndents(head: 10, tail: -10), Span(0, 20)),
        (120, LineIndents(head: 60, tail: -36), Span(60, 84)),
    ])
    func largeIndents(width: CGFloat, indents: LineIndents, span: Span) throws {
        let slots = try #require(GalleyStrip(frames: [Self.frame("a", width: width)]).slots(atOrBelow: 0, height: 10, indents: indents))
        #expect(slots.spans == [slots.measure])
        #expect(abs(slots.measure.start - span.start) < 0.001 && abs(slots.measure.end - span.end) < 0.001)
    }

    @Test("Beside a picture, indents are counted from the picture, so it can't swallow them", arguments: [
        (0..<60, LineIndents(head: 10, tail: -30), [Span(70, 170)]),
        (0..<60, LineIndents(head: 10, tail: 150), [Span(70, 150)]),
        (140..<200, LineIndents(head: 10, tail: -30), [Span(10, 110)]),
        (140..<200, LineIndents(head: 10, isRightToLeft: true), [Span(0, 130)]),
        (80..<120, LineIndents(head: 10, tail: -30), [Span(10, 80), Span(120, 170)]),
        (30..<120, LineIndents(head: 10), [Span(130, 200)]),
    ])
    func indentsBeside(picture: Range<Int>, indents: LineIndents, spans: [Span]) {
        let box = CGRect(x: picture.lowerBound, y: 0, width: picture.count, height: 50)
        let strip = GalleyStrip(frames: [Self.frame("a", boxes: [box])])
        #expect(strip.slots(atOrBelow: 10, height: 10, indents: indents)?.spans == spans)
    }

    @Test("Punctuation can hang as far as it's clear beside a line, if it hangs at all", arguments: [
        (0, 12, 195), (10, 200, 195), (25, 200, 200), (35, 200, 5), (80, 200, 5),
    ])
    func margins(y: CGFloat, left: CGFloat, right: CGFloat) {
        let strip = GalleyStrip(frames: [Self.frame("a", boxes: [
            CGRect(x: -80, y: 0, width: 68, height: 10), CGRect(x: -500, y: 40, width: 200, height: 10),
            CGRect(x: 205, y: 40, width: 50, height: 60), CGRect(x: 395, y: 0, width: 50, height: 25),
        ])])
        let slots = strip.slots(atOrBelow: y, height: 10, indents: LineIndents(), hangs: true)
        #expect(slots?.margins == .init(left: left, right: right))
        let indented = strip.slots(atOrBelow: y, height: 10, indents: LineIndents(head: 7), hangs: true)
        #expect(indented?.margins == .init(left: left + 7, right: right))
        #expect(strip.slots(atOrBelow: y, height: 10, indents: LineIndents())?.margins == .init())
    }

    @Test("Columns and frames that can't hold a line are passed over")
    func passedOver() throws {
        let strip = GalleyStrip(frames: [Self.frame("flat", height: 5), Self.frame("thin", width: 10, columns: 3),
                                         Self.frame("none", width: 0),
                                         Self.frame("room")])
        let slots = try #require(strip.slots(atOrBelow: 0, height: 10, indents: LineIndents()))
        #expect(strip.columns[slots.column].frame == 3)
        #expect(GalleyStrip(frames: []).slots(atOrBelow: 0, height: 10, indents: LineIndents()) == nil)
    }

    @Test("Space after a paragraph isn't carried over the foot of a column")
    func spacing() {
        let strip = GalleyStrip(frames: [Self.frame("a", columns: 2)])
        #expect(strip.y(40, movedBy: 20) == 60)
        #expect(strip.y(90, movedBy: 20) == 100)
        let next = strip.slots(atOrBelow: strip.y(90, movedBy: 5000), height: 10, indents: LineIndents())
        #expect(strip.columns[1].frameY(next?.y ?? 0) == 0)
    }

    @Test("Only what's different counts as changed")
    func changes() {
        let before = GalleyStrip(frames: [Self.frame("a", boxes: [CGRect(x: 0, y: 20, width: 50, height: 10)]), Self.frame("b")])
        #expect(before.changes(from: before).isEmpty)
        let moved = GalleyStrip(frames: [Self.frame("a", boxes: [CGRect(x: 0, y: 60, width: 50, height: 10)]), Self.frame("b")])
        #expect(Set(moved.changes(from: before).map(\.span)) == [Span(20, 30), Span(60, 70)])
        #expect(!moved.changes(from: before).contains { $0.isBeside })
        let box = CGRect(x: 0, y: 20, width: 50, height: 10)
        let taller = GalleyStrip(frames: [Self.frame("a", height: 120, boxes: [box]), Self.frame("b")])
        #expect(taller.changes(from: before).map(\.span.start) == [100])
        #expect(taller.changes(from: before).allSatisfy { $0.span.end <= before.columns[1].top })
        let wider = GalleyStrip(frames: [Self.frame("a", boxes: [box]), Self.frame("b", width: 201)])
        #expect(wider.changes(from: before).map(\.span.start) == [before.columns[1].top])
    }

    @Test("What's next to a column is known from what's in it, and what's far away doesn't count")
    func changesBeside() {
        func strip(_ box: CGRect) -> GalleyStrip {
            GalleyStrip(frames: [Self.frame("a", width: 420, columns: 2, boxes: [box])])
        }
        let inFirst = strip(CGRect(x: 150, y: 20, width: 40, height: 10)), lower = strip(CGRect(x: 150, y: 60, width: 40, height: 10))
        #expect(inFirst.changes(from: strip(CGRect(x: 150, y: 500, width: 40, height: 10))) == [
            .init(span: Span(20, 30)), .init(span: Span(inFirst.columns[1].top + 20, inFirst.columns[1].top + 30), isBeside: true),
        ])
        #expect(Set(lower.changes(from: inFirst).filter(\.isBeside).map { $0.span.start - inFirst.columns[1].top }) == [20, 60])
        let farLeft = strip(CGRect(x: 0, y: 20, width: 15, height: 10)), further = strip(CGRect(x: 0, y: 20, width: 10, height: 10))
        #expect(farLeft.changes(from: further).allSatisfy { !$0.isBeside })
    }
}
