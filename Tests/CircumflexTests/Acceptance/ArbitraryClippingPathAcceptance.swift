import Testing
import UIKit
@testable import Circumflex

/// People clip pictures to anything, so nothing here is a shape that anybody would call normal.
///
/// There are a great many of them, and each is a lot of work. `CIRCUMFLEX_LONG=1 Scripts/test.sh ArbitraryClippingPathAcceptance`
/// goes through them all, and without it a few are left to stand for the rest.
@Suite("Arbitrary clipping paths around images")
struct ArbitraryClippingPathAcceptance {
    static let drawn = ["spiral", "comb", "rake", "scatter", "coast", "ring", "solidRing", "star"]
        + ["B", "g", "&", "@", "%", "é", "W8", "Fjord"].map { "letters(\"\($0)\")" }
    static let odd = (isLong ? Array(0..<64) : [1, 2, 3, 4, 5, 8, 13, 17, 24, 29, 33, 35]).map { "odd(\($0))" }
    /// The hardest of them: with holes, in pieces, winding around themselves, and with strokes that overlap.
    static let hardest = isLong ? drawn + odd : ["spiral", "comb", "scatter", "ring"]
        + ["&", "é", "W8"].map { "letters(\"\($0)\")" } + ["odd(1)", "odd(5)", "odd(29)", "odd(33)"]

    /// Three columns of small type with more words than they can hold, so that any room left empty was passed over.
    static func page(_ clippingPath: ClippingPath?, _ runaround: Runaround? = Runaround(.clippingPath, outset: 7),
                     columns: Int = 3, turned angle: CGFloat = 0, picture frame: CGRect = place,
                     _ text: NSAttributedString? = nil) -> PageLayout {
        let picture = PageItem.Picture(Artwork.photograph.image, scaling: .stretch, clippingPath: clippingPath)
        return PageLayout(size: PageScript.pageSize, items: [
            .text(id: "text", frame: CGRect(x: 30, y: 30, width: 700, height: 920), rotation: .radians(angle), columns: columns,
                  gutter: 16),
            PageItem(id: "picture", frame: frame, runaround: runaround, content: .picture(picture)),
        ], stories: [PageStory(id: "story", text: text ?? small, frames: ["text"])])
    }

    private static let place = CGRect(x: 170, y: 220, width: 420, height: 440)

    private static var small: NSAttributedString {
        let text = NSMutableAttributedString(attributedString: Copy.english(1700, seed: 40, paragraphs: 11).text)
        text.addAttribute(.font, value: type, range: NSRange(location: 0, length: text.length))
        return text
    }

    private static var type: UIFont { UIFont(name: "Georgia", size: 10)! }

    private static func outline(_ name: String) -> ClippingPath { .path(UnitPath.named[name]!) }

    // MARK: Any outline at all

    @Test("Text keeps its distance from an outline of any shape, and uses all the room beside it, in it and between its pieces",
          arguments: drawn + odd)
    func still(name: String) {
        for ignoresHoles in [true, false] {
            proofread(Self.page(Self.outline(name), Runaround(.clippingPath, outset: 7, ignoresHoles: ignoresHoles)),
                      ignoresHoles ? "over its holes" : "into its holes")
        }
    }

    @Test("It does when the picture is turned, and when the text is too", arguments: hardest)
    func turned(name: String) {
        var page = Self.page(Self.outline(name))
        page["picture"]?.radians = 0.6
        proofread(page, "a turned picture")
        page["text"]?.radians = -0.25
        proofread(page, "a turned picture over turned text")
    }

    @Test("It does at every step while the picture is moved, resized and turned", arguments: hardest)
    func pushedAbout(name: String) {
        func place(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> [PageEdit] {
            [.move("picture", to: CGPoint(x: x, y: y)), .resize("picture", to: CGSize(width: width, height: height))]
        }
        let start: [PageEdit] = [
            .add(.text(id: "text", frame: CGRect(x: 30, y: 30, width: 700, height: 700), columns: 3)),
            .write("story", Copy([.init(.headline, 5), .init(.english, 200), .init(.justified, 150),
                                  .init(.english, 200, seed: 2), .init(.english, 200, seed: 3)])),
            .place("story", in: ["text"]),
            .add(.picture(id: "picture", image: Artwork.photograph.image,
                          frame: CGRect(x: 200, y: 180, width: 330, height: 330), scaling: .fill,
                          clippingPath: Self.outline(name))),
        ]
        let few: [[PageEdit]] = [
            [.move("picture", to: CGPoint(x: 208.25, y: 171.5))], place(230, 60, 170, 560),
            [.turn("picture", to: 1.1), .turn("text", to: 0.2)], [.goBack(2)],
        ]
        let many: [[PageEdit]] = [
            [.move("picture", to: CGPoint(x: 208.25, y: 171.5))], [.move("picture", to: CGPoint(x: 221.75, y: 150))],
            [.move("picture", to: CGPoint(x: 260, y: 121.25))], place(120, 100, 480, 480), place(230, 60, 170, 560),
            place(250, 250, 90, 70), place(200, 180, 330, 330), [.turn("picture", to: 0.15)], [.turn("picture", to: 1.1)],
            [.turn("text", to: 0.2)], [.turn("picture", to: -2.4)], [.move("picture", to: CGPoint(x: 520, y: -60))],
            [.goBack(11)],
        ]
        follow(PageScript(start: start, steps: isLong ? many : few))
    }

    @Test("The same goes for an outline that's traced from a picture",
          arguments: ["scatter", "spiral", "letters(\"&\")"] + (isLong ? ["comb", "letters(\"Fjord\")"] : []))
    func traced(name: String) {
        for (artwork, path) in [(Artwork.cutOut[name]!, .alphaChannel()), (Artwork.onPaper[name]!, .nonWhiteAreas())]
            as [(Artwork, ClippingPath)] {
            var page = Self.page(path)
            page["picture"]?.picture?.image = artwork.image
            for ignoresHoles in [true, false] {
                page["picture"]?.runaround?.ignoresHoles = ignoresHoles
                proofread(page, "\(path), \(ignoresHoles ? "over" : "into") its holes")
            }
        }
    }

    // MARK: Room that has to be used

    /// Parts of the unit square with none of the outline in them, where there must be text.
    static let openings: [(String, [CGRect])] = [
        ("comb", (0..<4).map { CGRect(x: (CGFloat($0) * 3 + 1) / 13, y: 0.15, width: 2 / 13, height: 0.85) }),
        ("rake", (0..<4).map { CGRect(x: 0.15, y: (CGFloat($0) * 3 + 1) / 13, width: 0.85, height: 2 / 13) }),
        ("spiral", [CGRect(x: 0.76, y: 0.45, width: 0.115, height: 0.1), CGRect(x: 0.21, y: 0.45, width: 0.115, height: 0.1)]),
        ("scatter", (0..<2).map { CGRect(x: 0, y: 0.18 + 0.36 * CGFloat($0), width: 1, height: 0.24) }),
        ("ring", [CGRect(x: 0.32, y: 0.32, width: 0.36, height: 0.36)]),
    ]

    @Test("Text runs between the teeth of a comb, the turns of a spiral and pieces with nothing to join them, and into a hole",
          arguments: openings)
    func intoOpenings(name: String, openings: [CGRect]) {
        let page = Self.page(Self.outline(name), Runaround(.clippingPath, outset: 5, ignoresHoles: false),
                             Copy.shortWords(5000, size: 10))
        let lines = proofread(page).stories[0].lines.map { $0.rect.offsetBy(dx: 30, dy: 30) }
        for opening in openings {
            let size = CGAffineTransform(scaleX: Self.place.width, y: Self.place.height)
            let room = opening.applying(size).offsetBy(dx: Self.place.minX, dy: Self.place.minY)
            let inside = Set(lines.filter { $0.intersects(room) }.map(\.minY))
            #expect(CGFloat(inside.count) > (room.height - 10) / 11.4 - 2,
                    "the opening at \(opening) has only \(inside.count) lines in it")
        }
    }

    @Test("There's no ink from the text where the picture shows, nor nearer to it than the outset",
          arguments: ["comb", "spiral", "ring", "coast", "letters(\"&\")", "odd(5)", "odd(17)"]
            + (isLong ? ["scatter", "letters(\"é\")", "odd(33)"] : []))
    func ink(name: String) {
        for (turn, textTurn) in [(CGFloat(0), CGFloat(0)), (0.7, -0.2)] {
            var page = Self.page(Self.outline(name), Runaround(.clippingPath, outset: 7, ignoresHoles: false), turned: textTurn)
            page["picture"]!.radians = turn
            let text = Ink.text(of: page, PageComposer().compose(page)), picture = Ink.pictures(of: page), item = page["picture"]!
            #expect(text.most > 0.9 && picture.most > 0.9)
            let touching = text.overlap(with: picture)
            #expect(touching.amount < 0.02, "at \(touching.place)")
            // The same outline with a line around it that's nearly as thick as the outset. A letter may stick out of its line by
            // a point or two.
            let surroundings = Ink(page.size) { context in
                let box = CGRect(origin: .zero, size: item.frame.size)
                context.concatenate(item.toPage)
                context.addPath(UnitPath.named[name]!.cgPath(in: box))
                context.clip(to: box.insetBy(dx: -4.5, dy: -4.5))
                context.setLineWidth(9)
                context.setLineJoin(.round)
                context.drawPath(using: .fillStroke)
            }
            let close = text.overlap(with: surroundings)
            #expect(close.amount < 0.1, "at \(close.place)")
        }
    }

    // MARK: What's inside an outline

    @Test("A loop inside another is a hole if it runs the other way around, and makes no difference if it runs the same way")
    func windingOfLoops() {
        let intoHoles = Runaround(.clippingPath, outset: 7, ignoresHoles: false), compose = PageComposer().compose
        let disc = compose(Self.page(.ellipse, intoHoles))
        #expect(compose(Self.page(Self.outline("solidRing"), intoHoles)).looksLike(disc))
        #expect(!compose(Self.page(Self.outline("ring"), intoHoles)).looksLike(disc))
        #expect(compose(Self.page(Self.outline("ring"))).looksLike(disc), "nothing goes in a hole unless it's asked for")
    }

    @Test("It makes no difference which way around an outline runs, or whether it was closed",
          arguments: ["spiral", "ring", "solidRing", "letters(\"B\")", "letters(\"&\")", "odd(4)", "odd(24)", "odd(35)"])
    func windingOfOutlines(name: String) {
        let outline = UnitPath.named[name]!, open = UnitPath(elements: outline.elements.filter { $0 != .close })
        let intoHoles = Runaround(.clippingPath, outset: 7, ignoresHoles: false)
        let page = Self.page(.path(outline), intoHoles), proofreader = Proofreader()
        #expect(!PageComposer().compose(page).looksLike(PageComposer().compose(Self.page(nil))), "the same as with a plain box")
        for (changed, how) in [(outline.backwards, "backwards"), (open, "never closed")] {
            // What's set around the one has to be right for the other.
            let problems = proofreader.problems(in: PageComposer().compose(Self.page(.path(changed), intoHoles)), on: page)
            #expect(problems.isEmpty, "\(how): \(problems.prefix(4).map(\.description))")
        }
    }

    @Test("Text keeps clear of all of an outline in which a line goes somewhere and comes straight back",
          arguments: UnitPath.doubledBack.map(\.corners))
    func doubledBack(corners: [CGPoint]) {
        proofread(Self.page(.path(.polygon(corners))))
    }

    @Test("An outline made for the even-odd rule looks the same once it's normalized")
    func evenOdd() {
        // A star drawn without lifting the pen. By the even-odd rule the middle of it is a hole.
        let star = UnitPath.polygon((0..<5).map { point in
            let angle = CGFloat(point) * 0.8 * .pi - .pi / 2
            return CGPoint(x: 0.5 + cos(angle) / 2, y: 0.5 + sin(angle) / 2)
        })
        let hollow = UnitPath(star.cgPath(in: .unit).normalized(using: .evenOdd), in: .unit)
        func linesInTheMiddle(_ outline: UnitPath) -> Int {
            let page = Self.page(.path(outline), Runaround(.clippingPath, outset: 4, ignoresHoles: false),
                                 Copy.shortWords(5000, size: 10))
            return proofread(page).stories[0].lines.count { CGRect(x: 310, y: 370, width: 80, height: 70).intersects($0.rect) }
        }
        #expect(linesInTheMiddle(star) == 0)
        #expect(linesInTheMiddle(hollow) > 3)
    }

    /// `CGPoint(x: 2, y: 2)` and beyond is outside the picture, so all of the last one is cut off.
    static let nothings: [(String, UnitPath)] = [
        ("no path", UnitPath()),
        ("a line", .polygon([CGPoint(x: 0.1, y: 0.2), CGPoint(x: 0.9, y: 0.7)])),
        ("there and back", .polygon([(0.1, 0.2), (0.5, 0.9), (0.9, 0.7), (0.5, 0.9)].map { CGPoint(x: $0, y: $1) })),
        ("a point", UnitPath(elements: [.move(CGPoint(x: 0.5, y: 0.5)), .close])),
        ("loops that cancel out", UnitPath(elements: UnitPath.star.elements + UnitPath.star.backwards.elements)),
        ("nowhere near the picture", .polygon([CGPoint(x: 2, y: 2), CGPoint(x: 3, y: 2), CGPoint(x: 3, y: 3)])),
    ]

    @Test("An outline with nothing inside it doesn't disturb the text", arguments: nothings.map(\.0))
    func nothingInside(name: String) {
        let outline = Self.nothings.first { $0.0 == name }!.1, bare = PageComposer().compose(Self.page(nil, nil))
        for isInverted in [false, true] {
            let runaround = Runaround(.clippingPath, outset: 7, isInverted: isInverted)
            let flow = PageComposer().compose(Self.page(.path(outline), runaround))
            #expect(flow.differences(from: bare).isEmpty, "\(isInverted ? "inside out" : "the right way out")")
        }
    }

    // MARK: Outlines that go past the picture

    /// An ellipse twice as wide as the picture, whose left half is all that shows.
    private static let halfOutside = UnitPath(
        CGPath(ellipseIn: CGRect(x: 0.4, y: 0.1, width: 1.2, height: 0.8), transform: nil), in: .unit)

    @Test("A clipping path that goes past the edge of its picture stops there, but an outline of its own doesn't")
    func pastTheEdge() throws {
        /// Where the text on the right of the shape starts, half way down it.
        func start(_ page: PageLayout) throws -> CGFloat {
            let middle = page["picture"]!.frame.midY - 30
            let beside = proofread(page).stories[0].lines.map(\.rect).filter { $0.minY < middle && $0.maxY > middle }
            return try #require(beside.map(\.minX).filter { $0 > 320 }.min()) + 30
        }
        let frame = CGRect(x: 160, y: 220, width: 250, height: 300)
        let clipped = Self.page(.path(Self.halfOutside), Runaround(.clippingPath, outset: 7), columns: 1, picture: frame)
        #expect(abs(try start(clipped) - (frame.maxX + 7)) < 1)
        let contour = Self.page(nil, Runaround(.contour(.path(Self.halfOutside)), outset: 7), columns: 1, picture: frame)
        #expect(abs(try start(contour) - (frame.minX + 1.6 * frame.width + 7)) < 1)
    }

    @Test("Text follows what shows of a picture that's cut off by its box, or doesn't fill it",
          arguments: PageItem.Picture.Scaling.allCases)
    func scaled(scaling: PageItem.Picture.Scaling) {
        for (width, height) in [(CGFloat(420), CGFloat(200)), (150, 460)] {
            for name in ["pear", "letters(\"@\")"] + (isLong ? ["scatter", "odd(13)"] : []) {
                var page = Self.page(Self.outline(name), picture: CGRect(x: 200, y: 200, width: width, height: height))
                page["picture"]?.picture?.scaling = scaling
                proofread(page, "\(name), \(width) by \(height)")
            }
        }
    }

    @Test("An outline of its own may reach a very long way past the page")
    func farAway() {
        let needle = UnitPath.polygon([(0.4, 0), (0.6, 0), (60, 400), (-100, 180)].map { CGPoint(x: $0, y: $1) })
        for ignoresHoles in [true, false] {
            proofread(Self.page(nil, Runaround(.contour(.path(needle)), outset: 7, ignoresHoles: ignoresHoles)))
        }
    }
}

private extension UnitPath {
    /// The same outline drawn the other way around.
    var backwards: UnitPath { UnitPath(UIBezierPath(cgPath: cgPath(in: .unit)).reversing().cgPath, in: .unit) }
}

private extension CGRect {
    static let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
}
