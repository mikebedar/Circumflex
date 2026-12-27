import Testing
import UIKit
@testable import Circumflex

@Suite("Finding the best way to break a paragraph")
struct LineSearchTests {
    /// Paragraphs so short that every way of breaking them can be tried.
    enum Place: String, CaseIterable {
        case plainColumns, besidePictures, aroundOutlines, acrossColumns, fromTheMiddle

        var kind: RandomCopy.Kind {
            switch self {
            case .plainColumns: .init(words: 3...13, width: 90...260, hasPictures: false, hasMixedSizes: false)
            case .besidePictures, .fromTheMiddle: .init(words: 3...10, width: 120...300)
            case .aroundOutlines: .init(words: 3...10, width: 120...300, outlines: LinePlannerTests.outlines)
            case .acrossColumns: .init(words: 3...11, width: 160...400, height: 40...110)
            }
        }
    }

    @Test("There's no better way than the one it finds", arguments: [TextWrapping.Mode.balanced, .optimal], Place.allCases)
    func best(mode: TextWrapping.Mode, place: Place) {
        var compared = 0, ways = 0
        for seed in 0..<50 {
            let copy = RandomCopy(seed: seed, place.kind)
            for options in 0..<4 {
                let hyphenates = options & 1 != 0, hangs = options & 2 != 0
                let planner = copy.planner(TextWrapping(mode, hyphenates: hyphenates, hangsPunctuation: hangs))
                let standard = copy.planner(TextWrapping(.standard, hyphenates: hyphenates, hangsPunctuation: hangs))
                var start = 0, cursor = LinePlanner.Cursor(y: 0)
                if place == .fromTheMiddle {
                    guard let second = standard.plan(at: cursor).fragments.dropFirst().first else { continue }
                    (start, cursor) = (second.range.lowerBound, .init(y: second.y, slot: second.slot))
                }
                let plan = planner.plan(from: start, at: cursor)
                guard plan.isComplete, plan.fragments.count > 1 else { continue }
                let every = EveryWay(planner, from: start, at: cursor)
                compared += 1
                ways += every.count
                guard every.count > 0 else {
                    // It takes a hyphen that nobody would choose to get it into so few lines, so it stays as standard has it.
                    #expect(plan.fragments == standard.plan(from: start, at: cursor).fragments, "\(copy), options \(options)")
                    continue
                }
                let isBest = every.best.contains { Self.isSame($0, plan.fragments) }
                #expect(isBest, "\(copy), options \(options): it costs \(every.cost) the best way")
            }
        }
        #expect(compared > 60 && ways > 2 * compared, "\(ways) ways to break \(compared) paragraphs aren't enough to go by")
    }

    @Test("In justified text it never costs less to leave a line empty than to put a single word on it")
    func emptyRows() {
        var compared = 0
        for seed in 0..<100 {
            let planner = RandomCopy(seed: seed, .init(hasMixedSizes: false, alignments: [.justified])).planner(.init(.optimal))
            let metrics = planner.metrics, costs = LineCosts(planner), start = metrics.line(from: 0)
            var finder = RowFinder(planner, from: 0), filling = LineFilling(planner, from: start, at: .init(y: 0))
            _ = filling.fill(on: &finder)
            for (row, lower) in zip(filling.rows, filling.rows.dropFirst()) where row.gaps.count == 1 {
                let hole = costs.hole(from: row, to: lower, on: planner.strip)
                for offset in [0] + metrics.breaks.dropLast() {
                    let line = metrics.line(from: offset), word = LineEnd.word(line.next)
                    guard metrics.room(for: line, to: word) < row.gaps[0].span.width else { continue }
                    compared += 1
                    #expect(costs.line(line, to: word, in: row.gaps[0]).cost <= hole, "seed \(seed), from \(offset) at \(row.y)")
                }
            }
        }
        #expect(compared > 1000)
    }

    /// Every word is in a size of its own, so no two ways through the text are ever at the same height. By an outline that has
    /// different room at every height, there's no end of places to look at.
    @Test("When a search has looked at the page as often as it may, its lines are still legal and reach the end of the text",
          arguments: [TextWrapping.Mode.balanced, .optimal])
    func limit(mode: TextWrapping.Mode) throws {
        let frame = PageItem.text(id: "a", frame: CGRect(x: 0, y: 0, width: 360, height: 3000)), contours = ContourCache()
        var reached = 0, found = 0
        let outlines = [UnitPath.coast, .scatter, .rake, .spiral, .odd(3), .letters("&"), .odd(1), .odd(5)]
        for (seed, outline) in outlines.enumerated() {
            var chance = Chance(seed)
            let text = NSMutableAttributedString()
            for _ in 0..<300 {
                let font = UIFont(name: "Georgia", size: chance.number(9...16))!
                text.append(Sample.text(chance.pick(RandomCopy.vocabulary) + " ", font: font))
            }
            let picture = PageItem.picture(id: "p", image: UIImage(), frame: CGRect(x: 60, y: 0, width: 240, height: 700),
                                           runaround: Runaround(.contour(.path(outline)), outset: 0))
            let obstacle = try #require(Obstacle(picture, over: frame, contours: contours))
            let strip = GalleyStrip(frames: [FlowFrame(id: "a", size: frame.frame.size, textFrame: frame.textFrame!,
                                                       obstacles: [obstacle])])
            let paragraph = Paragraph(text, at: 0, wrapping: TextWrapping(mode)), start = paragraph.metrics.line(from: 0)
            let planner = LinePlanner(metrics: paragraph.metrics, wrapping: paragraph.wrapping, strip: strip)
            var finder = RowFinder(planner, from: 0), filling = LineFilling(planner, from: start, at: .init(y: 0))
            _ = filling.fill(on: &finder)
            let before = finder.looks
            var search = LineSearch(planner, from: start, at: .init(y: 0), filling: filling.rows, looks: before)
            let isFound = search.plan(on: &finder) != nil
            // It can go a little over it, because it always finishes going down to a place that it has begun to look for.
            #expect(finder.looks - before < search.looks + 200, "outline \(seed)")
            guard finder.looks - before >= search.looks else { continue }
            reached += 1
            found += isFound ? 1 : 0

            paragraph.plan(from: 0, on: strip, changes: [])
            let plan = try #require(paragraph.plan)
            Typesetter.set(paragraph, on: strip)
            #expect(paragraph.plan?.fragments == plan.fragments, "outline \(seed)")
            let ends = [0] + plan.fragments.map(\.range.upperBound)
            #expect(plan.fragments.map(\.range.lowerBound) == ends.dropLast() && ends.last == text.length, "outline \(seed)")
        }
        #expect(reached >= 3 && found >= 2, "\(reached) reached it, and \(found) of those found a way")
    }

    /// Where a line goes is only exact to a hundredth of a point, and depends that much on where the search for it began.
    private static func isSame(_ lines: [PlannedFragment], _ others: [PlannedFragment]) -> Bool {
        lines.count == others.count && zip(lines, others).allSatisfy { line, other in
            line.range == other.range && line.endsInHyphen == other.endsInHyphen && line.slot == other.slot
                && abs(line.y - other.y) < 0.011
        }
    }
}
