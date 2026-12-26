import Testing
import UIKit
@testable import Circumflex

/// What's right for any page with something that lines slide aside for, the proofreader knows. This is about what it's for: that
/// something can move through text, and it looks as if the text had seen it coming.
@Suite("Lines that slide aside")
struct LineSliderTests {
    private static let story = """
        A balloon has no brakes and no manners. So it’s the lines that step aside while it goes by, each of them whole, and when \
        it has gone they go back to where they were.
        """

    private static func balloon(_ frame: CGRect, _ side: Runaround.Side, id: PageItem.ID = "balloon") -> PageItem {
        .picture(id: id, image: Artwork.photograph.image, frame: frame,
                 runaround: Runaround(.contour(.ellipse), outset: 15, side: side, behavior: .slideAside))
    }

    /// Text that leaves some room at the end of its lines, and whatever goes through it.
    private static func page(_ things: [PageItem], _ text: String = story, room: CGFloat = 130, size: CGFloat = 24,
                             in frame: PageItem.TextFrame = .init(), wrapping: TextWrapping = .standard,
                             _ change: (NSMutableParagraphStyle) -> Void = { _ in }) -> PageLayout {
        let style = NSMutableParagraphStyle()
        (style.lineSpacing, style.tailIndent) = (3.5, -room)
        change(style)
        let text = NSAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: size, weight: .semibold), .paragraphStyle: style,
        ])
        return .filled(with: text, width: 354, height: 480, frame, wrapping: wrapping, under: things)
    }

    // MARK: Moving

    /// The furthest that either end of any line goes in one step, and the most that this differs from the step before.
    private func follow(_ steps: some Sequence<CGFloat>, _ page: (CGFloat) -> PageLayout) -> (step: CGFloat, change: CGFloat) {
        let composer = PageComposer()
        var ends: [CGFloat] = [], speeds: [CGFloat] = [], most: (step: CGFloat, change: CGFloat) = (0, 0)
        for step in steps {
            let words = composer.compose(page(step))[story: "story"]!.lines.map { $0.words! }
            let now = words.flatMap { [$0.minX, $0.maxX] }
            let speed = zip(now, ends).map { $0 - $1 }
            most.step = max(most.step, speed.map(abs).max() ?? 0)
            most.change = max(most.change, zip(speed, speeds).map { abs($0 - $1) }.max() ?? 0)
            (ends, speeds) = (now, speed)
        }
        return most
    }

    @Test("No line jumps, or breaks anywhere else, while something goes down through the text", arguments: [
        (.right, -4, 130, .left), (.right, 60, 130, .left), (.right, 60, 0, .left), (.right, 60, 0, .justified),
        (.left, 190, 130, .left), (.left, 150, 60, .center), (.left, 200, 0, .right), (.left, 200, 0, .justified),
    ] as [(Runaround.Side, CGFloat, CGFloat, NSTextAlignment)])
    func goingBy(side: Runaround.Side, x: CGFloat, room: CGFloat, alignment: NSTextAlignment) {
        func page(_ things: [PageItem]) -> PageLayout { Self.page(things, room: room) { $0.alignment = alignment } }
        func page(_ y: CGFloat) -> PageLayout { page([Self.balloon(CGRect(x: x, y: y, width: 124, height: 124), side)]) }
        let rest = PageComposer().compose(page([])).stories[0].lines
        // They go further than it does where it's round, and most of all where there's hardly any room left.
        let most = follow(stride(from: -300, through: 780, by: 1), page)
        #expect(most.step > 0.5 && most.step < 3.2 && most.change < 2, "\(most)")
        for y in stride(from: -120, through: 600, by: 60) as StrideThrough<CGFloat> {
            #expect(proofread(page(y), "at \(y)").stories[0].lines.map(\.range) == rest.map(\.range))
        }
    }

    @Test("Nor when the text is turned, and it comes from any side of that", arguments: [0.4, .pi / 2, .pi, -2] as [CGFloat])
    func turned(angle: CGFloat) {
        let most = follow(stride(from: -300, through: 780, by: 1)) { y in
            var page = Self.page([])
            page["text"]?.radians = angle
            // Straight down through the lines, wherever on the page that is.
            let way = CGPoint(x: 60, y: y).applying(page["text"]!.toPage)
            page.items.append(Self.balloon(CGRect(x: way.x - 62, y: way.y - 62, width: 124, height: 124), .right))
            return page
        }
        #expect(most.step > 0.5 && most.step < 2.2 && most.change < 0.4, "\(most)")
    }

    @Test("Nor when there's something on either side of it", arguments: [.left, .center, .right, .justified] as [NSTextAlignment])
    func between(alignment: NSTextAlignment) {
        let most = follow(stride(from: -200, through: 680, by: 1)) { y in
            Self.page([Self.balloon(CGRect(x: -20, y: y, width: 110, height: 110), .right),
                       Self.balloon(CGRect(x: 250, y: 480 - y, width: 110, height: 110), .left, id: "other")],
                      room: alignment == .justified ? 0 : 60) { $0.alignment = alignment }
        }
        #expect(most.step > 0.5 && most.step < 1.9 && most.change < 1.1, "\(most)")
    }

    @Test("Nor when it comes in from one side, and a line that it touches goes just as fast as it does")
    func fromTheSide() {
        let most = follow(stride(from: -200, through: 60, by: 1)) { x in
            Self.page([Self.balloon(CGRect(x: x, y: 130, width: 124, height: 124), .right)])
        }
        #expect(most.step > 0.99 && most.step < 1.01, "\(most)")
    }

    @Test("Nor when it's other text that goes by, and lines slide aside for the lines of that")
    func quote() {
        let quote = PageStory(id: "quote", text: Copy.english(12, seed: 3).text, frames: ["quote"], wrapping: .balanced)
        func page(_ y: CGFloat) -> PageLayout {
            let runaround = Runaround(.lines, outset: 12, side: .right, behavior: .slideAside)
            var page = Self.page([.text(id: "quote", frame: CGRect(x: 0, y: y, width: 110, height: 120), runaround: runaround)])
            page.stories.append(quote)
            return page
        }
        let most = follow(stride(from: -240, through: 600, by: 1), page)
        #expect(most.step > 0.5 && most.step < 2.2 && most.change < 1, "\(most)")
        for y in stride(from: -60, through: 420, by: 60) as StrideThrough<CGFloat> { proofread(page(y), "at \(y)") }
    }

    // MARK: Where they go

    @Test("Lines go to the side they're told to, or to the one that has more room", arguments: Runaround.Side.allCases)
    func sides(side: Runaround.Side) {
        let rest = PageComposer().compose(Self.page([])).stories[0].lines
        for x in [30, 224] as [CGFloat] {
            let page = Self.page([Self.balloon(CGRect(x: x, y: 60, width: 100, height: 100), side)])
            let isRight = side == .right || side != .left && x < 100, isRoomy = isRight == (x < 100)
            let lines = zip(proofread(page, "\(side), at \(x)").stories[0].lines, rest).map { ($0.words!, $1.words!) }
            // The one that's beside the middle of it.
            for (words, before) in lines where abs(words.midY - 110) < 12 {
                if isRoomy {
                    #expect(isRight ? words.minX > x + 100 : words.maxX < x)
                } else {
                    // There's no room for it there, so it's as small as it gets, right at the edge of the column.
                    #expect(abs(words.width - before.width / 2) < 0.01)
                    #expect(abs(isRight ? words.maxX - 354 : words.minX) < 0.01)
                }
            }
        }
    }

    @Test("Text that's flush with an edge of its column stays flush with it, unless that's where it's pushed from",
          arguments: [.left, .right, .justified] as [NSTextAlignment], [Runaround.Side.left, .right])
    func flush(alignment: NSTextAlignment, side: Runaround.Side) {
        func page(_ things: [PageItem]) -> PageLayout {
            Self.page(things, Self.story + " " + Self.story, room: 0, size: 17) { $0.alignment = alignment }
        }
        let rest = PageComposer().compose(page([])).stories[0].lines
        for y in stride(from: -100, through: 300, by: 7) as StrideThrough<CGFloat> {
            let balloon = CGRect(x: side == .right ? -20 : 254, y: y, width: 120, height: 120)
            for (line, before) in zip(proofread(page([Self.balloon(balloon, side)]), "at \(y)").stories[0].lines, rest) {
                let (words, old) = (line.words!, before.words!)
                // The last line of justified text is flush with the left edge only.
                if side == .left, old.minX < 0.01 { #expect(abs(words.minX - old.minX) < 0.01, "“\(line.text)” at \(y)") }
                if side == .right, old.maxX > 353.99 { #expect(abs(words.maxX - old.maxX) < 0.01, "“\(line.text)” at \(y)") }
                // And on the side that it's pushed from, none goes further than it has to.
                if side == .right, alignment != .right { #expect(words.minX < balloon.maxX + 15.01, "“\(line.text)” at \(y)") }
            }
        }
    }

    /// Near the top of an ellipse its edge is as good as level, so a little further up there's a lot less room.
    @Test("Lines stay inside the shape of their frame, and clear of what they were set around")
    func shaped() {
        let text = String(repeating: Self.story + " ", count: 4), ellipse = PageItem.TextFrame(shape: .ellipse)
        let picture = PageItem.picture(
            id: "picture", image: Artwork.photograph.image, frame: CGRect(x: 200, y: 180, width: 90, height: 90),
            runaround: Runaround(.contour(.ellipse), outset: 8))
        for (side, x) in [(.right, 60), (.left, 200)] as [(Runaround.Side, CGFloat)] {
            for y in stride(from: -90, through: 450, by: 15) as StrideThrough<CGFloat> {
                let balloon = Self.balloon(CGRect(x: x, y: y, width: 80, height: 80), side)
                proofread(Self.page([picture, balloon], text, room: 0, size: 13, in: ellipse), "\(side), at \(y)")
            }
        }
    }

    @Test("What's far away, in another column or behind the text changes nothing")
    func elsewhere() {
        let columns = PageItem.TextFrame(columns: 2, gutter: 20), text = String(repeating: Self.story + " ", count: 6)
        func page(_ things: [PageItem]) -> PageLayout { Self.page(things, text, room: 0, size: 15, in: columns) }
        let rest = PageComposer().compose(page([])), before = rest.stories[0].frames[0].columns.map { $0.lines.map(\.rect) }
        let second = page([Self.balloon(CGRect(x: 230, y: 60, width: 60, height: 60), .right)])
        let after = proofread(second).stories[0].frames[0].columns.map { $0.lines.map(\.rect) }
        #expect(after[0] == before[0] && after[1] != before[1])
        var behind = second
        behind.sendToBack("balloon")
        #expect(proofread(behind).differences(from: rest).isEmpty)
        let below = page([Self.balloon(CGRect(x: 0, y: 900, width: 60, height: 60), .right)])
        #expect(proofread(below).differences(from: rest).isEmpty)
    }

    @Test("In large type a line far from it stays where it is, as it does in small type")
    func largeType() {
        func page(_ things: [PageItem]) -> PageLayout {
            Self.page(things, "A balloon has no brakes and no manners.", room: 60, size: 48)
        }
        let rest = PageComposer().compose(page([])).stories[0].lines
        // It reaches down to 65, with the room around it.
        let lines = proofread(page([Self.balloon(CGRect(x: -20, y: 0, width: 60, height: 50), .right)])).stories[0].lines
        let far = zip(lines, rest).filter { $1.rect.minY > 65 + 3 * 34 }
        #expect(lines[0].rect.minX > rest[0].rect.minX + 20 && lines[1].rect.minX > rest[1].rect.minX)
        #expect(!far.isEmpty && far.allSatisfy { $0.rect == $1.rect })
    }

    @Test("Lines slide aside however they're aligned, broken and read",
          arguments: [.left, .center, .right, .justified] as [NSTextAlignment], [false, true])
    func alignments(alignment: NSTextAlignment, isHebrew: Bool) {
        let text = isHebrew ? String(repeating: "לכדור פורח אין בלמים ואין לו נימוסים. ", count: 5) : Self.story
        for mode in TextWrapping.Mode.allCases {
            for (side, x) in [(.right, 0), (.left, 240), (.largest, 40), (.both, 200)] as [(Runaround.Side, CGFloat)] {
                let balloon = Self.balloon(CGRect(x: x, y: 90, width: 100, height: 120), side)
                proofread(Self.page([balloon], text, room: 60, wrapping: TextWrapping(mode)) {
                    $0.alignment = alignment
                    if isHebrew { $0.baseWritingDirection = .rightToLeft }
                }, "\(mode), \(side)")
            }
        }
    }

    @Test("Text that runs around a quote follows its lines to where they've gone")
    func followed() throws {
        let article = Copy.shortWords(1500, size: 9)
        func page(_ x: CGFloat) -> PageLayout {
            var page = Self.page([])
            page["text"]?.runaround = Runaround(.lines, outset: 6)
            page.items.insert(.text(id: "article", frame: CGRect(x: -60, y: 0, width: 474, height: 480)), at: 0)
            page.items.append(Self.balloon(CGRect(x: x, y: 60, width: 100, height: 100), .right))
            page.stories.append(PageStory(id: "article", text: article, frames: ["article"]))
            return page
        }
        /// How far to the left of a line of the quote the article goes on before it.
        func edge(_ x: CGFloat) throws -> (quote: CGFloat, article: CGFloat) {
            let flow = proofread(page(x), "at \(x)")
            let line = try #require(flow[story: "story"]?.lines.min { abs($0.rect.midY - 110) < abs($1.rect.midY - 110) }).rect
            let beside = try #require(flow[story: "article"]?.lines.map { $0.rect.offsetBy(dx: -60, dy: 0) }).filter {
                $0.minY < line.maxY && $0.maxY > line.minY && $0.midX < line.minX
            }
            return (line.minX, try #require(beside.map(\.maxX).max()))
        }
        let (before, after) = (try edge(-400), try edge(0))
        // The article's own lines slide aside for the balloon as well, so they end further on than they were set to.
        #expect(after.quote > before.quote + 90 && after.article > before.article + 40 && after.article < after.quote)
    }

    // MARK: How they look

    @Test("A line that has got smaller is drawn just where it says it is, and any other as it always was")
    func drawing() throws {
        let page = Self.page([Self.balloon(CGRect(x: 90, y: 60, width: 160, height: 160), .right)])
        let lines = PageComposer().compose(page).stories[0].lines, small = lines.filter { $0.squeeze.width < 0.8 }
        #expect(!small.isEmpty)
        for line in small {
            let words = try #require(line.words), ink = try #require(Ink(page.size) { line.draw(in: $0) }.bounds())
            #expect(abs(ink.minX - words.minX) < 3 && abs(ink.maxX - words.maxX) < 3, "\(line.text): \(ink), \(words)")
            #expect(ink.minY > words.minY && ink.maxY < words.maxY, "\(line.text): \(ink), \(words)")
            // Letters lose less of their height than of their width.
            #expect(line.squeeze.height > line.squeeze.width && line.squeeze.height < 1)
        }
        let rest = PageComposer().compose(Self.page([])).stories[0].lines
        for (line, before) in zip(lines, rest) where line.rect.width == before.rect.width {
            #expect(line.squeeze == before.squeeze && line.baseline == before.baseline)
        }
    }

    /// An app that writes its text a word at a time can have something in it meanwhile.
    @Test("In standard wrapping, adding to the text leaves what's there where it is", arguments: [0, 40] as [CGFloat])
    func adding(indent: CGFloat) {
        let composer = PageComposer(), words = Self.story.split(separator: " ")
        let balloon = Self.balloon(CGRect(x: 0, y: 40, width: 80, height: 80), .right)
        var before: [LineFlow] = []
        for count in 1...words.count {
            let page = Self.page([balloon], words[..<count].joined(separator: " ")) { $0.headIndent = indent }
            let lines = composer.compose(page).stories[0].lines
            // Every line but the last is finished, and that one may only go on.
            for (old, new) in zip(before, lines) {
                #expect(old.range.location == new.range.location && old.range.length <= new.range.length)
                #expect(old.rect.minY == new.rect.minY && abs(old.words!.minX - new.words!.minX) < 0.01)
            }
            before = lines
        }
    }
}
