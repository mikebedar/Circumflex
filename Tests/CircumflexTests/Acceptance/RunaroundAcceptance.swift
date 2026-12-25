import Testing
import UIKit
@testable import Circumflex

/// What's in front of text decides where the text can go, and every setting of a runaround changes how.
@Suite("Runaround")
struct RunaroundAcceptance {
    private static let place = CGRect(x: 150, y: 120, width: 180, height: 160)

    /// One picture over a block of small justified words. A word fits nearly anywhere, so the text goes everywhere it's allowed
    /// to, and each line shows where its room begins and ends.
    private static func page(_ runaround: Runaround?, _ frame: CGRect = place, turned angle: CGFloat = 0,
                             clippingPath: ClippingPath? = nil, columns: Int = 1) -> PageLayout {
        .filled(with: words, width: 480, height: 420, PageItem.TextFrame(columns: columns, gutter: 20),
                under: [picture(frame, runaround, turned: angle, clippingPath)])
    }

    private static var words: NSAttributedString { Copy.shortWords(1500) }

    private static func picture(id: PageItem.ID = "picture", _ frame: CGRect, _ runaround: Runaround?, turned angle: CGFloat = 0,
                                _ clippingPath: ClippingPath? = nil) -> PageItem {
        .picture(id: id, image: Artwork.photograph.image, frame: frame,
                 rotation: .radians(angle), scaling: .stretch, clippingPath: clippingPath, runaround: runaround)
    }

    private static func lines(_ page: PageLayout, _ comment: String = "",
                              sourceLocation: SourceLocation = #_sourceLocation) -> [CGRect] {
        proofread(page, comment, sourceLocation: sourceLocation).stories[0].lines.map(\.rect)
    }

    /// The lines that are as far down as a picture in the usual place.
    private static func linesBeside(_ page: PageLayout, _ comment: String,
                                    sourceLocation: SourceLocation = #_sourceLocation) -> [CGRect] {
        lines(page, comment, sourceLocation: sourceLocation).filter { $0.midY > place.minY + 5 && $0.midY < place.maxY - 5 }
    }

    // MARK: Every setting

    private static let shapes: [(name: String, clippingPath: ClippingPath?, shape: Runaround.Shape, hasHoles: Bool)] = [
        ("box", nil, .box, false), ("clippingPath", .path(.ring), .clippingPath, true),
        ("contour", nil, .contour(.path(.star)), false), ("traced", nil, .contour(.alphaChannel()), true),
    ]

    @Test("Text follows the rules of the page with every combination of settings", arguments: shapes.map(\.name),
          Runaround.Behavior.allCases)
    func everyCombination(shape name: String, behavior: Runaround.Behavior) {
        let shape = Self.shapes.first { $0.name == name }!, text = Copy.english(260, seed: 5).text
        let picture = PageItem.Picture(Artwork.cutOut["scatter"]!.image, scaling: .stretch, clippingPath: shape.clippingPath)
        for (outset, angle) in [(0, 0.5), (Edges(top: 4, left: 16, bottom: 9, right: 2), 0)] as [(Edges, CGFloat)] {
            for side in Runaround.Side.allCases {
                for (isInverted, ignoresHoles) in [(false, true), (false, false), (true, true), (true, false)] {
                    // Turned inside out, a shape is the same whatever its behavior and side.
                    guard !isInverted || behavior == .beside && side == .both, ignoresHoles || shape.hasHoles else { continue }
                    let runaround = Runaround(shape.shape, outset: outset, side: side, behavior: behavior, isInverted: isInverted,
                                              ignoresHoles: ignoresHoles)
                    let picture = PageItem(id: "picture", frame: CGRect(x: 90, y: 60, width: 200, height: 150),
                                           rotation: .radians(angle), runaround: runaround, content: .picture(picture))
                    proofread(.filled(with: text, width: 420, height: 300, PageItem.TextFrame(columns: 2, gutter: 16),
                                      under: [picture]),
                              "\(runaround), turned by \(angle)")
                }
            }
        }
    }

    @Test("Each edge of a box is moved out by its own part of the outset, and text comes exactly up to it")
    func outset() throws {
        let lines = Self.lines(Self.page(Runaround(.box, outset: Edges(top: 5, left: 10, bottom: 15, right: 20))))
        let (top, bottom) = (Self.place.minY - 5, Self.place.maxY + 15), height = try #require(lines.first).height
        let beside = lines.filter { $0.maxY > top + 0.1 && $0.minY < bottom - 0.1 }
        // It's 180 tall, and a line that's only partly beside it has to keep away from it too.
        #expect(CGFloat(beside.count) >= 2 * 180 / height)
        #expect(beside.allSatisfy {
            $0.minX < 100 ? $0.minX == 0 && abs($0.maxX - (Self.place.minX - 10)) < 0.1
                : abs($0.minX - (Self.place.maxX + 20)) < 0.1 && abs($0.maxX - 480) < 0.1
        })
        #expect(lines.filter { !beside.contains($0) }.allSatisfy { $0.minX == 0 && abs($0.maxX - 480) < 0.1 })
    }

    @Test("Text goes only on the side it's told to, or on whichever has more room", arguments: Runaround.Side.allCases)
    func sides(side: Runaround.Side) {
        for x in stride(from: 40, through: 260, by: 20) as StrideThrough<CGFloat> {
            let frame = CGRect(x: x, y: 120, width: 180, height: 160)
            let beside = Self.linesBeside(Self.page(Runaround(.box, outset: 0, side: side), frame), "at \(x)")
            let isLeft = beside.contains { $0.minX < x }, isRight = beside.contains { $0.minX >= x }
            switch side {
            case .both: #expect(isLeft && isRight)
            case .left: #expect(isLeft && !isRight)
            case .right: #expect(!isLeft && isRight)
            // The column is 480 wide, so there'd be as much room on both sides at 150.
            case .largest: #expect(isLeft == (x > 150) && isRight == (x < 150), "at \(x)")
            }
        }
    }

    @Test("Text that jumps over a shape leaves both sides of it empty, and goes on exactly below")
    func jumpOver() {
        let lines = Self.lines(Self.page(Runaround(.box, outset: 8, behavior: .jumpOver)))
        let (top, bottom) = (Self.place.minY - 8, Self.place.maxY + 8)
        #expect(!lines.contains { $0.maxY > top + 0.02 && $0.minY < bottom - 0.02 })
        #expect(lines.contains { abs($0.minY - bottom) < 0.02 })
        #expect(lines.allSatisfy { abs($0.width - 480) < 0.1 })
    }

    @Test("Text that jumps to the next column only leaves a column that the shape is in", arguments: [
        (60, [true, false]), (300, [false, true]), (160, [true, true]), (-190, [false, false]), (490, [false, false]),
    ] as [(CGFloat, [Bool])])
    func jumpToNextColumn(x: CGFloat, stops: [Bool]) {
        // Two columns of 230, with 20 between them.
        func page(_ frame: CGRect) -> PageLayout {
            Self.page(Runaround(.box, outset: 0, behavior: .jumpToNextColumn), frame, columns: 2)
        }
        let flow = proofread(page(CGRect(x: x, y: 120, width: 180, height: 160)))
        for (column, isStopped) in zip(flow.stories[0].frames[0].columns, stops) {
            let foot = column.lines.last?.rect.maxY ?? 0
            #expect(isStopped ? foot <= 120.02 && foot > 100 : foot > 400, "a column ends at \(foot)")
        }
        // Above a column, below it or in the gutter beside it, it isn't in the column either.
        for frame in [CGRect(x: x, y: -170, width: 180, height: 160), CGRect(x: x, y: 425, width: 180, height: 160),
                      CGRect(x: 232, y: 120, width: 16, height: 160)] {
            var page = page(frame)
            let flow = PageComposer().compose(page)
            page.remove("picture")
            #expect(flow.differences(from: PageComposer().compose(page)).isEmpty, "with the picture at \(frame)")
        }
    }

    @Test("A shape that slopes up out of one column and passes over the top of the next is only in the first",
          arguments: [.jumpOver, .jumpToNextColumn] as [Runaround.Behavior])
    func jumpAboveColumn(behavior: Runaround.Behavior) throws {
        let page = Self.page(Runaround(.box, outset: 0, behavior: behavior), CGRect(x: 90, y: -20, width: 300, height: 20),
                             turned: -0.5, columns: 2)
        let columns = proofread(page).stories[0].frames[0].columns.map { $0.lines.map(\.rect) }
        #expect(behavior == .jumpOver ? (columns[0].first?.minY ?? 0) > 60 : columns[0].isEmpty)
        let head = try #require(columns[1].first), foot = try #require(columns[1].last)
        #expect(abs(head.minY) < 0.02 && foot.maxY > 400)
    }

    @Test("A gap that's too narrow to use is left empty, and one that's just wide enough isn't",
          arguments: [24, 60, 120] as [CGFloat])
    func minimumTextWidth(least: CGFloat) {
        for (width, isUsed) in [(least + 0.6, true), (least - 0.6, false)] {
            let frame = CGRect(x: width, y: 120, width: 200, height: 160)
            let beside = Self.linesBeside(Self.page(Runaround(.box, outset: 0, minimumTextWidth: least), frame),
                                          "a gap of \(width)")
            #expect(beside.contains { $0.minX == 0 } == isUsed, "a gap of \(width)")
            #expect(beside.contains { $0.minX > 200 })
        }
    }

    // MARK: Inside out

    @Test("Text only runs inside a shape that's inverted, whatever it would have done beside it",
          arguments: ["ellipse", "star", "letters(\"B\")", "odd(3)"])
    func inverted(name: String) {
        let frame = CGRect(x: 40, y: 30, width: 400, height: 360), path = UnitPath.named[name]!.cgPath(in: frame)
        func page(_ side: Runaround.Side, _ behavior: Runaround.Behavior) -> PageLayout {
            let shape = Runaround.Shape.contour(.path(UnitPath.named[name]!))
            return Self.page(Runaround(shape, outset: 6, side: side, behavior: behavior, isInverted: true, ignoresHoles: false),
                             frame)
        }
        let flow = proofread(page(.both, .beside)), lines = flow.stories[0].lines
        #expect(lines.count > 12)
        #expect(lines.allSatisfy { path.contains(CGPoint(x: $0.rect.midX, y: $0.rect.midY), using: .winding) })
        for side in Runaround.Side.allCases {
            for other in Runaround.Behavior.allCases {
                #expect(PageComposer().compose(page(side, other)).differences(from: flow).isEmpty, "\(side), \(other)")
            }
        }
    }

    @Test("A shape that's inverted does nothing to a frame it isn't over, even one right beside it",
          arguments: [20, 0.1, 0] as [CGFloat])
    func invertedElsewhere(distance: CGFloat) {
        var page = Self.page(Runaround(.box, outset: 0, isInverted: true),
                             CGRect(x: 480 + distance, y: 0, width: 200, height: 200))
        let flow = proofread(page)
        page.remove("picture")
        #expect(PageComposer().compose(page).differences(from: flow).isEmpty)
    }

    // MARK: Dragging a picture through text

    @Test("Text makes way on both sides of a picture that's dragged into it, and goes back exactly when that's dragged away",
          arguments: [nil, .ellipse] as [ClippingPath?])
    func drag(clippingPath: ClippingPath?) {
        let composer = PageComposer(), text = Copy.english(420, seed: 3).text
        func page(_ x: CGFloat, _ y: CGFloat) -> PageLayout {
            let frame = CGRect(x: x, y: y, width: 160, height: 150), runaround = Runaround(.clippingPath, outset: 10)
            return .filled(with: text, width: 480, height: 640, under: [Self.picture(frame, runaround, clippingPath)])
        }
        let before = composer.compose(page(-400, 100))
        #expect(!before.stories[0].isOverset)
        // In from the left, to the middle, and out at the foot.
        let across = (0...12).map { (CGFloat($0) * 30 - 200, 200 as CGFloat) }
        let down = (1...16).map { (160 as CGFloat, 200 + CGFloat($0) * 30) }
        for (x, y) in across + down {
            let page = page(x, y), problems = PageScript.complaints(about: page, composer, Proofreader())
            let lines = composer.compose(page).stories[0].lines
            #expect(problems.isEmpty, "at \(x), \(y): \(problems.first?.description ?? "")")
            // It can only change what comes after it.
            let above = before.stories[0].lines.prefix { $0.rect.maxY < y - 10 }
            #expect(zip(above, lines).allSatisfy { $0.range == $1.range && $0.rect == $1.rect }, "at \(x), \(y)")
            guard x == 160, y == 200 else { continue }
            let beside = lines.filter { $0.rect.minY > y && $0.rect.maxY < y + 150 }, left = beside.count { $0.rect.midX < 240 }
            #expect(left >= 7 && beside.count == 2 * left)
        }
        #expect(composer.compose(page(300, 700)).differences(from: before).isEmpty)
    }

    // MARK: In front and behind

    @Test("Only text behind an item makes way for it")
    func order() {
        let composer = PageComposer(), text = Copy.english(300).text
        var page = PageLayout(size: CGSize(width: 500, height: 420), items: [
            .text(id: "back", frame: CGRect(x: 0, y: 0, width: 240, height: 420)),
            Self.picture(CGRect(x: 180, y: 100, width: 140, height: 120), Runaround(.box, outset: 5)),
            .text(id: "front", frame: CGRect(x: 260, y: 0, width: 240, height: 420)),
        ], stories: [PageStory(id: "one", text: text, frames: ["back"]), PageStory(id: "two", text: text, frames: ["front"])])
        var bare = page
        bare.remove("picture")
        let free = PageComposer().compose(bare)
        func makesWay(_ page: PageLayout) -> [Bool] {
            let flow = composer.compose(page)
            #expect(Proofreader().problems(in: flow, on: page).isEmpty)
            return ["one", "two"].map {
                !flow[story: $0]!.lines.elementsEqual(free[story: $0]!.lines) { $0.range == $1.range && $0.rect == $1.rect }
            }
        }
        #expect(makesWay(page) == [true, false])
        page.bringToFront("picture")
        #expect(makesWay(page) == [true, true])
        page.sendToBack("picture")
        #expect(makesWay(page) == [false, false])
        page.bringToFront("picture")
        page["picture"]?.runaround = nil
        #expect(makesWay(page) == [false, false], "it has no runaround")
    }

    @Test("It makes no difference in what order the items in front of text are, even when they overlap",
          arguments: 0..<6 as Range<UInt64>)
    func overlapping(seed: UInt64) {
        var random = Seeded(seed), pictures: [PageItem] = []
        for number in 0..<6 {
            let frame = CGRect(x: random.number(0...340), y: random.number(0...300), width: random.number(60...200),
                               height: random.number(60...160))
            let runaround = Runaround(.clippingPath, outset: Edges(CGFloat(random.number(0...12))),
                                      side: random.pick(Runaround.Side.allCases),
                                      behavior: random.chance(0.2) ? .jumpOver : .beside)
            let path = UnitPath.named[random.pick(["ellipse", "star", "comb", "rectangle"])]!
            pictures.append(Self.picture(id: "picture\(number)", frame, runaround, turned: random.pick([0, 0.4]), .path(path)))
        }
        let text = Copy.english(500, seed: seed).text
        func page(_ pictures: [PageItem]) -> PageLayout {
            .filled(with: text, width: 480, height: 420, PageItem.TextFrame(columns: 2), under: pictures)
        }
        let flow = proofread(page(pictures))
        for _ in 0..<4 {
            #expect(PageComposer().compose(page(pictures.shuffled(using: &random))).differences(from: flow).isEmpty)
        }
    }

    @Test("Text makes way for text in front of it that has a runaround, even if that's more of the same story")
    func textInFront() throws {
        let words = Copy.english(500, seed: 9).text
        var page = PageLayout(size: CGSize(width: 480, height: 420), items: [
            .text(id: "back", frame: CGRect(x: 0, y: 0, width: 480, height: 420), columns: 2),
            .text(id: "quote", frame: CGRect(x: 130, y: 120, width: 220, height: 130), rotation: .radians(0.1),
                  runaround: Runaround(.box, outset: 9)),
        ], stories: [
            PageStory(id: "words", text: words, frames: ["back"]),
            PageStory(id: "quote", text: Copy([.init(.headline, 7)]).text, frames: ["quote"]),
        ])
        let two = proofread(page, "a story of its own")
        page.stories = [PageStory(id: "words", text: words, frames: ["back", "quote"])]
        let one = proofread(page, "the same story")
        #expect(one[frame: "back"]!.lines.map(\.rect) == two[frame: "back"]!.lines.map(\.rect))
        #expect(try one.range(in: "quote").location == NSMaxRange(one.range(in: "back")))
    }

    // MARK: Turning

    @Test("It makes no difference to text when it's turned with everything in front of it",
          arguments: [0.3, 1.4, .pi / 2, 3, -2] as [CGFloat])
    func turnedTogether(angle: CGFloat) {
        let page = Self.page(Runaround(.clippingPath, outset: 7), turned: 0.2, clippingPath: .path(.star), columns: 2)
        let middle = CGPoint(x: 240, y: 210)
        let away = CGPoint(x: Self.place.midX - middle.x, y: Self.place.midY - middle.y)
        var turned = page
        turned["text"]!.radians = angle
        turned["picture"]!.radians += angle
        turned["picture"]!.frame.origin.x += away.x * cos(angle) - away.y * sin(angle) - away.x
        turned["picture"]!.frame.origin.y += away.x * sin(angle) + away.y * cos(angle) - away.y
        #expect(proofread(turned).looksLike(proofread(page)))
    }

    @Test("A picture turned a quarter of the way around is the same as one that's as wide as it was tall")
    func quarterTurn() {
        let runaround = Runaround(.box, outset: 6), wide = CGRect(x: 130, y: 150, width: 200, height: 80)
        let tall = CGRect(x: 190, y: 90, width: 80, height: 200)
        #expect(proofread(Self.page(runaround, wide, turned: .pi / 2)).looksLike(proofread(Self.page(runaround, tall))))
        #expect(!PageComposer().compose(Self.page(runaround, wide)).looksLike(PageComposer().compose(Self.page(runaround, tall))))
    }

    // MARK: Narrow places

    @Test("The words on the two sides of something as thin as a hair are as far apart as a space would keep them",
          arguments: [NSWritingDirection.leftToRight, .rightToLeft])
    func hair(direction: NSWritingDirection) {
        let words = direction == .leftToRight ? "no of in to as at " : "זה על אל לא כן אם "
        let text = Sample.text(String(repeating: words, count: 200)) {
            $0.alignment = .justified
            $0.baseWritingDirection = direction
        }
        let hair = Self.picture(CGRect(x: 200, y: -10, width: 0.5, height: 500), Runaround(.box, outset: 0))
        let lines = proofread(.filled(with: text, width: 480, height: 420, under: [hair])).stories[0].lines.map(\.rect)
        let rows = Dictionary(grouping: lines, by: \.minY).values.map { $0.sorted { $0.minX < $1.minX } }
        // A space is 3.4 wide.
        #expect(rows.count > 20 && rows.allSatisfy { $0.count == 2 && (3...4).contains($0[1].minX - $0[0].maxX) }, "\(rows)")
    }

    /// It would be easy to step over a place that's hardly taller than the line that has to go in it.
    @Test("A line goes in any gap that's as tall as it is, whether that's between two items or two parts of one",
          arguments: [0.05, 0.2, 0.5, 0.8, 1.5] as [CGFloat])
    func lineBetweenBars(spare: CGFloat) {
        let gap = Sample.georgia.ascender - Sample.georgia.descender + Sample.georgia.leading + spare
        // Two bars right across the column, 40 tall, with the gap between them.
        let whole = CGRect(x: -10, y: 70.3, width: 500, height: 80 + gap)
        let bars = [whole.minY, whole.maxY - 40].map { CGRect(x: -10, y: $0, width: 500, height: 40) }
        let both = CGMutablePath()
        both.addRects(bars)
        let one = Self.page(Runaround(.clippingPath, outset: 0), whole, clippingPath: .path(UnitPath(both, in: whole)))
        var two = Self.page(Runaround(.box, outset: 0), bars[0])
        two.items.append(Self.picture(id: "other", bars[1], Runaround(.box, outset: 0)))
        for (name, page) in [("two items", two), ("two parts of one", one)] {
            let between = Self.lines(page, name).filter { $0.minY > bars[0].minY && $0.minY < bars[1].minY }
            #expect(between.count == 1 && abs((between.first?.minY ?? 0) - bars[0].maxY) < 0.02, "between \(name): \(between)")
        }
    }
}
