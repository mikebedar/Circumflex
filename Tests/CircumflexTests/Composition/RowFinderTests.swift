import Testing
import UIKit
@testable import Circumflex

@Suite("Finding rows for lines")
struct RowFinderTests {
    /// A search asks about places in no particular order, and many of them are a hair's breadth from each other.
    @Test("It finds the same row for a line whatever it was asked before",
          arguments: [LinePlannerTests.Place.besidePictures, .aroundOutlines])
    func order(place: LinePlannerTests.Place) {
        var farther = 0
        for seed in 0..<60 {
            let copy = RandomCopy(seed: seed, place.kind), planner = copy.planner(.standard), metrics = planner.metrics
            let columns = planner.strip.columns
            var chance = Chance(seed), finder = RowFinder(planner, from: 0), places: [CGFloat] = []
            for _ in 0..<60 {
                // Beside the pictures, which are all near the top, or at the foot of a column, or just above where it's been.
                let column = chance.pick(columns), place = places.isEmpty ? 0 : chance.pick(places)
                let nearby = place - chance.pick([0.0005, 0.01, 5, 20])
                let y = max(0, chance.pick([column.top + chance.number(0...400), column.bottom - chance.number(0...40), nearby]))
                let line = metrics.line(fromWord: chance.count(0...(metrics.breaks.count - 1)))
                let request = Row.Request(cursor: .init(y: y), height: chance.pick([16, 24]), startsParagraph: false)
                var fresh = RowFinder(planner, from: y)
                let row = finder.row(request, for: line).map { finder.rows[$0.row] }
                let expected = fresh.row(request, for: line).map { fresh.rows[$0.row] }
                #expect(row?.column == expected?.column && abs((row?.y ?? 0) - (expected?.y ?? 0)) < 0.01, """
                    \(copy): from \(y), “\(metrics.text.string.dropFirst(line.offset).prefix(12))” goes at \(row?.y ?? -1) \
                    and not at \(expected?.y ?? -1)
                    """)
                places += [y] + (expected.map { [$0.y] } ?? [])
                if expected?.column != columns.firstIndex(where: { $0.bottom >= y }) { farther += 1 }
            }
        }
        #expect(farther > 50, "Only \(farther) lines had to go in another column")
    }
}
