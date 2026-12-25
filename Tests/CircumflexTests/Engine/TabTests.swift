import Testing
import UIKit
@testable import Circumflex

@Suite("Tabs")
struct TabTests {
    private static func stop(_ location: CGFloat, _ alignment: NSTextAlignment) -> NSTextTab {
        NSTextTab(textAlignment: alignment, location: location)
    }

    private static var stops: [(name: String, stops: [NSTextTab])] {
        [("no stops of its own", []), ("one stop", [stop(100, .left)]),
         ("stops of every kind", [stop(40, .left), stop(130, .right), stop(200, .center), stop(260, .natural)])]
    }

    /// TextKit measures tab stops from the edge of the column, but in the lines that Circumflex has it set there are no indents.
    @Test("The text after a tab is where TextKit puts it by itself, on every line",
          arguments: [(0, 0), (0, 18), (18, 0), (30, 12), (0, 120)], [NSWritingDirection.leftToRight, .rightToLeft])
    func places(indents: (first: CGFloat, rest: CGFloat), direction: NSWritingDirection) {
        let columns = direction == .leftToRight
            ? "Name\tNumber\tand a longer column\tend. " : "שם\tמספר\tועמודה ארוכה יותר\tסוף. "
        for (name, stops) in Self.stops {
            for alignment in [NSTextAlignment.natural, .center, .left, .right] {
                let text = Sample.text(String(repeating: columns, count: 5) + "\u{2028}one\ttwo\tthree") {
                    ($0.firstLineHeadIndent, $0.headIndent) = (indents.first, indents.rest)
                    ($0.tabStops, $0.baseWritingDirection, $0.alignment) = (stops, direction, alignment)
                    // Without this, TextKit by itself loses its way after the last stop.
                    $0.defaultTabInterval = 36
                }
                let plain = PlainTextKit.lines(of: text, width: 320)
                let lines = PageComposer().compose(.filled(with: text, width: 320, height: 1000)).stories[0].lines
                let comment: Comment = "\(name), aligned \(alignment.rawValue)"
                #expect(lines.count > 3 && lines.map(\.range) == plain.map(\.line.characterRange), comment)
                for (line, plain) in zip(lines, plain) {
                    let places = zip(line.fragment.places(from: line.rect.minX), plain.line.places(from: plain.rect.minX))
                    #expect(places.allSatisfy { abs($0 - $1) < 0.1 }, "\(comment): \(line.text)")
                }
            }
        }
    }

    @Test("A tab that has a line to itself is no wider than its column",
          arguments: [NSTextAlignment.natural, .justified, .left])
    func alone(alignment: NSTextAlignment) {
        let text = Sample.text("one\ttwo\t\tthree four\t\tfive") {
            ($0.tabStops, $0.defaultTabInterval, $0.alignment) = ([Self.stop(60, .left), Self.stop(130, .left)], 36, alignment)
        }
        let page = PageLayout.filled(with: text, width: 110, height: 1000, PageItem.TextFrame(columns: 2, gutter: 10))
        let lines = PageComposer().compose(page).stories[0].lines
        #expect(lines.filter { $0.text == "\t" }.count == 5)
        #expect(lines.allSatisfy { $0.rect.minX > -0.05 && $0.rect.maxX < 50.05 }, "\(lines.map(\.rect))")
    }
}

private extension NSTextLineFragment {
    /// Where each of its characters is, if it starts at `edge`.
    func places(from edge: CGFloat) -> [CGFloat] {
        (characterRange.location..<NSMaxRange(characterRange)).map { edge + locationForCharacter(at: $0).x }
    }
}
