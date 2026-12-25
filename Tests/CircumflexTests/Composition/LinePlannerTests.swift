import Testing
import UIKit
@testable import Circumflex

@Suite("Planning where lines go")
struct LinePlannerTests {
    /// Every mode, with and without each of its options.
    static let ways = TextWrapping.Mode.allCases.flatMap { mode in
        [(false, false), (true, false), (false, true), (true, true)].map {
            TextWrapping(mode, hyphenates: $0.0, hangsPunctuation: $0.1)
        }
    }

    /// Outlines that leave lines in several pieces, with gaps that come and go from one line to the next.
    static let outlines: [UnitPath] = [.letters("&"), .letters("g"), .spiral, .comb, .rake, .scatter, .coast, .solidRing]
        + (0..<40).map(UnitPath.odd)

    enum Place: String, CaseIterable {
        case besidePictures, aroundOutlines, inHebrew, inNarrowColumns

        var kind: RandomCopy.Kind {
            switch self {
            case .besidePictures: .init()
            case .aroundOutlines: .init(outlines: outlines)
            case .inHebrew: .init(isHebrew: true)
            case .inNarrowColumns: .init(words: 3...30, width: 20...90, height: 200...900)
            }
        }
    }

    @Test("TextKit sets every line as it was planned, and they hold all of the text, once and in order",
          arguments: ways, Place.allCases)
    func asPlanned(wrapping: TextWrapping, place: Place) throws {
        for seed in 0..<40 {
            let copy = RandomCopy(seed: seed, place.kind), strip = copy.strip
            let paragraph = Paragraph(copy.text, at: 0, wrapping: wrapping)
            paragraph.plan(from: 0, on: strip, changes: [])
            let plan = try #require(paragraph.plan)
            Typesetter.set(paragraph, on: strip)
            #expect(paragraph.plan?.fragments == plan.fragments, "\(copy)")
            var end = 0
            for fragment in plan.fragments where fragment.range.lowerBound == end && !fragment.range.isEmpty {
                end = fragment.range.upperBound
            }
            #expect(end == plan.fragments.last?.range.upperBound ?? 0, "\(copy)")
            #expect(plan.isComplete == (end == copy.text.length), "\(copy)")
        }
    }

    @Test("The proofreader finds nothing wrong with a page of it", arguments: ways, Place.allCases)
    func proofreading(wrapping: TextWrapping, place: Place) {
        for seed in 100..<125 { proofread(RandomCopy(seed: seed, place.kind).page(wrapping), "seed \(seed)") }
    }

    @Test("If text doesn't fit, as much of it shows as can", arguments: [TextWrapping.Mode.balanced, .optimal])
    func overset(mode: TextWrapping.Mode) {
        var count = 0
        for seed in 0..<80 {
            let copy = RandomCopy(seed: seed, .init(words: 20...60, width: 100...300, height: 30...90))
            let plan = copy.planner(TextWrapping(mode, hyphenates: seed % 2 == 0)).plan(at: .init(y: 0))
            guard !plan.isComplete else { continue }
            count += 1
            let filled = copy.planner(TextWrapping(hyphenates: seed % 2 == 0)).plan(at: .init(y: 0))
            #expect(plan.fragments == filled.fragments, "\(copy)")
        }
        #expect(count > 20)
    }

    /// Where an outline is turned, there's something different in the way at every height, down to a thousandth of a point.
    @Test("If text doesn't fit on a turned page, it still goes in every column",
          arguments: [TextWrapping.Mode.balanced, .optimal])
    func oversetOnTurnedPage(mode: TextWrapping.Mode) {
        let frame = PageItem.text(id: "a", frame: CGRect(x: 10, y: 498, width: 349, height: 401), rotation: .radians(0.2),
                                  columns: 3)
        let pear = PageItem.Picture(Artwork.pearOnWhite.image, scaling: .fill, clippingPath: .nonWhiteAreas())
        let picture = PageItem(id: "p", frame: CGRect(x: 182.5, y: 566.75, width: 105.25, height: 216), rotation: .radians(-2.52),
                               runaround: Runaround(.clippingPath, outset: 0, ignoresHoles: false, minimumTextWidth: 60),
                               content: .picture(pear))
        let composer = PageComposer()
        for seed in 1...12 as ClosedRange<UInt64> {
            let text = Copy([.init(.english, 180, seed: seed)]).text
            func story(_ mode: TextWrapping.Mode) -> StoryFlow {
                composer.compose(PageLayout(size: CGSize(width: 400, height: 1000), items: [frame, picture], stories: [
                    PageStory(id: "a", text: text, frames: ["a"], wrapping: TextWrapping(mode, hangsPunctuation: true)),
                ])).stories[0]
            }
            let filled = story(.standard)
            #expect(filled.isOverset, "seed \(seed)")
            #expect(story(mode).lines.map(\.range) == filled.lines.map(\.range), "seed \(seed)")
        }
    }

    // MARK: Planning part of a paragraph

    @Test("A plan can start anywhere in the text and part of the way along a line",
          arguments: ways, [Place.besidePictures, .aroundOutlines])
    func fromTheMiddle(wrapping: TextWrapping, place: Place) {
        for seed in 0..<40 {
            var kind = place.kind
            kind.hasMixedSizes = false
            let copy = RandomCopy(seed: seed, kind), planner = copy.planner(wrapping)
            let whole = planner.plan(at: .init(y: 0))
            guard whole.fragments.count > 1 else { continue }
            let first = 1 + seed % (whole.fragments.count - 1), from = whole.fragments[first]
            let rest = planner.plan(from: from.range.lowerBound, at: .init(y: from.y, slot: from.slot))
            #expect(rest.isComplete == whole.isComplete, "\(copy)")
            // If all lines do is take what fits, it's just the rest of the same lines. How many hyphens came before matters too.
            if wrapping.mode == .standard || wrapping.mode == .character, !wrapping.hyphenates {
                #expect(rest.fragments.map(\.range) == whole.fragments[first...].map(\.range), "\(copy)")
                #expect(rest.fragments.map(\.span) == whole.fragments[first...].map(\.span), "\(copy)")
            }
            var end = from.range.lowerBound
            for fragment in rest.fragments {
                #expect(fragment.range.lowerBound == end, "\(copy)")
                #expect(fragment.y > from.y || fragment.y == from.y && fragment.slot >= from.slot, "\(copy)")
                end = fragment.range.upperBound
            }
            #expect(end == copy.text.length || !rest.isComplete, "\(copy)")
        }
    }

    @Test("Nothing that changes below a plan's reach makes a difference to it",
          arguments: ways, [Place.besidePictures, .aroundOutlines])
    func reach(wrapping: TextWrapping, place: Place) {
        var added = 0, removed = 0
        for seed in 0..<40 {
            let copy = RandomCopy(seed: seed, place.kind), planner = copy.planner(wrapping)
            let plan = planner.plan(at: .init(y: 0)), columns = planner.strip.columns
            let column = columns.last { $0.top <= plan.reach } ?? columns[0]
            let foot = column.frameY(plan.reach) + 0.02, height = copy.frame.frame.height
            func replan(with pictures: [PageItem]) -> ParagraphPlan {
                LinePlanner(metrics: planner.metrics, wrapping: planner.wrapping, strip: copy.strip(with: pictures))
                    .plan(at: .init(y: 0))
            }
            // In a frame with several columns, what's below the reach in one may be beside another that's all above it.
            if foot < height, columns.count == 1 {
                let box = CGRect(x: -5, y: foot, width: copy.frame.frame.width + 10, height: height)
                let new = PageItem.picture(id: "new", image: UIImage(), frame: box, runaround: Runaround(.box, outset: 0))
                #expect(replan(with: copy.pictures + [new]) == plan, "\(copy)")
                added += 1
            }
            let near = copy.pictures.filter { picture in
                columns.contains { column in
                    let obstacle = Obstacle(picture, over: copy.frame, contours: ContourCache())
                    return obstacle.map { column.top + $0.top - column.rect.minY < plan.reach } ?? false
                }
            }
            if near.count < copy.pictures.count {
                #expect(replan(with: near) == plan, "\(copy)")
                removed += 1
            }
        }
        #expect(added > 5 && removed > 1, "\(added) added, \(removed) removed")
    }

    // MARK: Beside pictures

    /// Things in the way of a line that hardly take up any of it.
    enum Sliver: String, CaseIterable {
        case post, point, slope

        func picture(at x: CGFloat, number: Int) -> PageItem {
            let width = 0.2 + CGFloat(number % 20) * 0.3, box = Runaround(.box, outset: 0)
            let outline = CGMutablePath()
            switch self {
            case .post:
                return .picture(id: "p", image: UIImage(), frame: CGRect(x: x, y: 0, width: width, height: 200), runaround: box)
            case .point:
                // The end of it only just reaches into the second line.
                outline.addLines(between: [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 0.5, y: 1)])
            case .slope:
                outline.addLines(between: [CGPoint(x: 0, y: 0), CGPoint(x: 0.02, y: 0), CGPoint(x: 1, y: 1),
                                           CGPoint(x: 0.98, y: 1)])
            }
            outline.closeSubpath()
            let path = ClippingPath.path(UnitPath(outline, in: CGRect(x: 0, y: 0, width: 1, height: 1)))
            let height = self == .point ? 12.4 + CGFloat(number) * 0.02 : 200
            return .picture(id: "p", image: UIImage(), frame: CGRect(x: x - 5, y: 0, width: 10, height: height),
                            runaround: Runaround(.contour(path), outset: 0))
        }
    }

    @Test("The two halves of a line are never closer than its words", arguments: [NSTextAlignment.left, .justified, .right],
          Sliver.allCases)
    func halves(alignment: NSTextAlignment, sliver: Sliver) {
        let english = Sample.text("of a certain size is taken for dust, and the rest of them for stars by those who look at it",
                                  font: UIFont(name: "Baskerville", size: 10.8)!) { $0.alignment = alignment }
        let hebrew = Sample.text("שלום עולם זה ספר על אותיות ומילים שנכתב בידי אדם אחד לפני שנים רבות בעיר קטנה על שפת הים",
                                 font: UIFont(name: "ArialHebrew", size: 10.8)!) { $0.alignment = alignment }
        let frame = PageItem.text(id: "a", frame: CGRect(x: 0, y: 0, width: 169, height: 200))
        for (text, isHebrew) in [(english, false), (hebrew, true)] {
            var divided = 0
            for number in 0..<60 {
                let picture = sliver.picture(at: 20 + CGFloat(number) * 2.3, number: number)
                let page = PageLayout(size: frame.frame.size, items: [frame, picture],
                                      stories: [PageStory(id: "a", text: text, frames: ["a"])])
                let lines = PageComposer().compose(page).stories[0].lines
                for (line, next) in zip(lines, lines.dropFirst()) where line.rect.minY == next.rect.minY {
                    divided += 1
                    let gap = isHebrew ? line.rect.minX - next.rect.maxX : next.rect.minX - line.rect.maxX
                    #expect(gap > 10.8 / 4 - 0.05, "\(number), \(line.text)|\(next.text)")
                }
            }
            #expect(divided > 30, "Only \(divided) lines had anything in the middle")
        }
    }
}
