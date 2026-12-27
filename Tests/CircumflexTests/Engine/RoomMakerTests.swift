import Testing
import UIKit
@testable import Circumflex

/// What's right for any page with something that text opens for, the proofreader knows. This is about what it's for: that something
/// can come up in the middle of a text, and all the rest of it stays as it was.
@Suite("Text that makes room")
struct RoomMakerTests {
    private static func ball(_ frame: CGRect, _ side: Runaround.Side = .right, _ behavior: Runaround.Behavior = .makeRoom,
                             id: PageItem.ID = "ball") -> PageItem {
        .picture(id: id, image: Artwork.photograph.image, frame: frame,
                 runaround: Runaround(.contour(.ellipse), outset: 10, side: side, behavior: behavior))
    }

    /// Something as wide as the text.
    private static func card(y: CGFloat, height: CGFloat = 90, width: CGFloat = 340) -> PageItem {
        .picture(id: "card", image: Artwork.photograph.image, frame: CGRect(x: 0, y: y, width: width, height: height),
                 runaround: Runaround(.box, outset: Edges(top: 10, bottom: 10), behavior: .makeRoom))
    }

    private static func page(_ things: [PageItem], _ text: String = Sample.paragraphs(3), height: CGFloat = 1400,
                             in frame: PageItem.TextFrame = .init(), wrapping: TextWrapping = .standard,
                             _ style: (NSMutableParagraphStyle) -> Void = { _ in }) -> PageLayout {
        .filled(with: Sample.text(text, font: .systemFont(ofSize: 17), style), width: 340, height: height, frame,
                wrapping: wrapping, under: things)
    }

    private static func product<A, B>(_ these: [A], _ those: [B]) -> [(A, B)] { these.flatMap { one in those.map { (one, $0) } } }

    // MARK: What stays as it was

    @Test("Only the words beside it are set again", arguments: [40, 137, 300, 415] as [CGFloat], [
        (.right, 0), (.left, 210), (.largest, 20), (.both, 180), (.right, 60),
    ] as [(Runaround.Side, CGFloat)])
    func opening(y: CGFloat, at place: (side: Runaround.Side, x: CGFloat)) throws {
        let rest = PageComposer().compose(Self.page([])).stories[0].lines
        for size in stride(from: 10, through: 130, by: 20) as StrideThrough<CGFloat> {
            let ball = Self.ball(CGRect(x: place.x, y: y, width: size, height: size), place.side)
            let lines = proofread(Self.page([ball]), "\(size)").stories[0].lines
            let above = lines.prefix { $0.rect.maxY <= y - 9.98 }, below = lines.filter { $0.rect.minY >= y + size + 9.98 }
            #expect(zip(above, rest).allSatisfy { $0.rect == $1.rect && $0.range == $1.range })
            // Those below only go down, all of them as far. If not even a line's words fit beside it, the rest of the paragraph is
            // set again.
            let same = below.reversed().prefix { line in rest.contains { $0.range == line.range } }.reversed()
            let other = below.dropLast(same.count)
            #expect(other.count < 12 && other.allSatisfy { $0.text.hasSuffix("\n") || $0.words!.width > 200 })
            let ways = zip(same, rest.suffix(same.count)).map { ($0.rect.minX - $1.rect.minX, $0.rect.minY - $1.rect.minY) }
            let first = try #require(ways.first)
            #expect(first.1 >= -0.01 && ways.allSatisfy { $0.0 == 0 && abs($0.1 - first.1) < 0.01 }, "\(first)")
            // What's beside it goes all the way down, and leaves no gap below.
            let beside = lines.dropFirst(above.count).dropLast(below.count), end = try #require(beside.last).rect.maxY
            #expect(end > y + size - 14 && below[0].rect.minY - max(end, y + size + 10) < 21, "\(size): \(end), \(below[0].rect)")
        }
    }

    @Test("What the lines beside it leave empty is at their ragged end, and next to it if the text is justified",
          arguments: [.natural, .right, .center, .justified] as [NSTextAlignment], [Runaround.Side.right, .left])
    func slack(alignment: NSTextAlignment, side: Runaround.Side) throws {
        /// The room beside it, across the column.
        let room: ClosedRange<CGFloat> = side == .right ? 140...340 : 0...200
        var shortest = CGFloat.infinity
        for y in stride(from: 30, through: 330, by: 12) as StrideThrough<CGFloat> {
            var card = Self.card(y: y, width: 130)
            card.frame.origin.x = side == .right ? 0 : 210
            card.runaround?.outset = 10
            let lines = proofread(Self.page([card]) { $0.alignment = alignment }, "\(y)").stories[0].lines
            let beside = lines.filter { $0.rect.maxY > y - 9.98 && $0.rect.minY < y + 99.98 }
            #expect(beside.count > 3)
            for words in beside.compactMap(\.words) where words.width > 0 {
                shortest = min(shortest, words.width)
                let isRight = switch alignment {
                case .natural: abs(words.minX - room.lowerBound) < 2
                case .right: abs(words.maxX - room.upperBound) < 2
                case .center: abs(words.midX - (room.lowerBound + room.upperBound) / 2) < 2
                // The last line of a paragraph starts on the left.
                default: abs(side == .right ? words.maxX - 340 : words.minX) < 2 || words.width < 180
                }
                #expect(isRight, "at \(y), from \(words.minX) to \(words.maxX)")
            }
        }
        // In some places the words would leave a gap, so the lines get shorter.
        #expect(shortest < 150)
    }

    @Test("A paragraph can end beside it like anywhere else")
    func endsOfParagraphs() {
        let text = Sample.paragraphs(1).split(separator: " ").prefix(34).joined(separator: " ") + ".\n" + Sample.paragraphs(2)
        let end = text.distance(from: text.startIndex, to: text.firstIndex(of: "\n")!) + 1
        var count = 0
        for y in stride(from: 30, through: 160, by: 5) as StrideThrough<CGFloat> {
            var page = Self.page([Self.ball(CGRect(x: 0, y: y, width: 130, height: 80))], text)
            let lines = proofread(page, "\(y)").stories[0].lines
            guard let last = lines.last(where: { $0.rect.minX > 1 }), NSMaxRange(last.range) == end else { continue }
            // What comes after it doesn't fit there any more. Until then it's as it would be if it went on.
            count += 1
            page.items[1].runaround?.behavior = .beside
            let others = PageComposer().compose(page).stories[0].lines
            let boxes = [lines, others].map { $0.prefix { $0.range.location < end }.map(\.rect) }
            #expect(boxes[0] == boxes[1], "\(y)")
        }
        #expect(count > 2)
    }

    @Test("The words beside it start right after those above it, however little room there is")
    func startsAtOnce() {
        let heights = Array(stride(from: 30, through: 330, by: 9)) as [CGFloat]
        for (alignment, y) in Self.product([.natural, .justified] as [NSTextAlignment], heights) {
            func lines(_ behavior: Runaround.Behavior) -> [LineFlow] {
                var ball = Self.ball(CGRect(x: 0, y: y, width: 130, height: 130), .right, behavior)
                ball.runaround?.minimumTextWidth = 170
                return proofread(Self.page([ball]) { $0.alignment = alignment }, "\(alignment), \(y)").stories[0].lines
            }
            let first = lines(.makeRoom).first { $0.rect.minX > 1 }, other = lines(.beside).first { $0.rect.minX > 1 }
            #expect(first.map(\.rect.minY) == other.map(\.rect.minY), "\(alignment.rawValue), \(y)")
        }
    }

    @Test("Lines that end in the middle of a word stay as they were too", arguments: [Runaround.Side.right, .left], [
        TextWrapping(hyphenates: true), TextWrapping(.optimal, hyphenates: true), TextWrapping(.character),
    ])
    func hyphenated(side: Runaround.Side, wrapping: TextWrapping) {
        let text = String(repeating: """
            Extraordinary typographers occasionally recommended hyphenation, particularly in newspapers, because their columns \
            were uncomfortably narrow. Compositors nevertheless considered hyphens a temporary accommodation, and proofreaders \
            systematically criticized every unfortunate interruption.\u{20}
            """, count: 4)
        let rest = PageComposer().compose(Self.page([], text, wrapping: wrapping)).stories[0].lines
        // Lines that are broken as well as they can be hardly ever need a hyphen.
        #expect(rest.count { $0.endsInHyphen || !$0.text.hasSuffix(" ") } > (wrapping.mode == .optimal ? 2 : 5))
        for y in stride(from: 20, through: 480, by: 9) as StrideThrough<CGFloat> {
            for size in [30, 60, 100] as [CGFloat] {
                let ball = Self.ball(CGRect(x: side == .right ? 0 : 340 - size, y: y, width: size, height: size), side)
                let lines = proofread(Self.page([ball], text, wrapping: wrapping), "\(y), \(size)").stories[0].lines
                let below = lines.filter { $0.rect.minY >= y + size + 9.98 }
                #expect(below.map(\.range) == rest.suffix(below.count).map(\.range), "\(y), \(size)")
            }
        }
    }

    @Test("A line that doesn't fit beside the end of something tall goes below that in one piece")
    func endOfSomethingTall() throws {
        let line = "This one goes below the picture."
        let text = Sample.text(Sample.paragraphs(1) + "\n" + line, font: .systemFont(ofSize: 17))
        // The first picture pushes some lines on to a frame that's wider. So the paragraph is new from there on, and the rest of it
        // is set around the second picture.
        func page(_ foot: CGFloat) -> PageLayout {
            func picture(_ id: PageItem.ID, _ frame: CGRect) -> PageItem {
                .picture(id: id, image: Artwork.photograph.image, frame: frame,
                         runaround: Runaround(.box, outset: Edges(right: 10), side: .right, behavior: .makeRoom))
            }
            return PageLayout(size: CGSize(width: 800, height: 800), items: [
                .text(id: "narrow", frame: CGRect(x: 0, y: 0, width: 300, height: 100)),
                .text(id: "wide", frame: CGRect(x: 400, y: 0, width: 340, height: 800)),
                picture("first", CGRect(x: 0, y: 0, width: 300, height: 60)),
                picture("second", CGRect(x: 400, y: 60, width: 140, height: foot - 60)),
            ], stories: [PageStory(id: "story", text: text, frames: ["narrow", "wide"])])
        }
        let end = try #require(PageComposer().compose(page(700)).stories[0].lines.last { $0.text.hasSuffix("\n") }).rect.maxY
        for foot in stride(from: end + 1, to: end + 20, by: 1.5) {
            let last = try #require(proofread(page(foot), "\(foot)").stories[0].lines.last)
            #expect(last.text == line && last.rect.minX == 0 && abs(last.rect.minY - foot) < 0.1, "\(foot): \(last.rect)")
        }
    }

    @Test("It opens for something as wide as the text, and every line goes below that as it was",
          arguments: [0, 100, 333] as [CGFloat])
    func acrossTheColumn(y: CGFloat) {
        let rest = PageComposer().compose(Self.page([])).stories[0].lines
        for height in stride(from: 0, through: 200, by: 25) as StrideThrough<CGFloat> {
            let lines = proofread(Self.page([Self.card(y: y, height: height)]), "\(height)").stories[0].lines
            #expect(lines.map(\.range) == rest.map(\.range) && lines.map(\.rect.size) == rest.map(\.rect.size))
            for (line, before) in zip(lines, rest) where height > 0 {
                let isAbove = line.rect.maxY <= y - 9.98
                #expect(isAbove ? line.rect == before.rect : line.rect.minY >= y + height + 9.98)
            }
        }
    }

    @Test("Wherever it is, all that the text does is open for it")
    func dragging() {
        let composer = PageComposer(), proofreader = Proofreader()
        for step in 0..<60 {
            let along = CGFloat(step), side: Runaround.Side = step % 20 < 10 ? .right : .largest
            let frame = CGRect(x: 100 + 130 * sin(along / 7), y: along * 13 - 80, width: 110, height: 90)
            let problems = PageScript.complaints(about: Self.page([Self.ball(frame, side)]), composer, proofreader)
            #expect(problems.isEmpty, "at \(frame): \(problems.first?.description ?? "")")
        }
    }

    @Test("Where there isn't room beside it for as much as a line, nothing goes there")
    func narrow() {
        let rest = PageComposer().compose(Self.page([])).stories[0].lines
        var widest: CGFloat = 0, narrowest = CGFloat.infinity
        for width in stride(from: 150, through: 340, by: 10) as StrideThrough<CGFloat> {
            let lines = proofread(Self.page([Self.card(y: 100, height: 60, width: width)]), "\(width)").stories[0].lines
            let beside = lines.filter { $0.rect.maxY > 90.02 && $0.rect.minY < 169.98 }
            if beside.isEmpty {
                narrowest = min(narrowest, width)
                #expect(lines.map(\.range) == rest.map(\.range), "\(width)")
            } else {
                widest = width
                #expect(beside.map(\.range.length).reduce(0, +) >= 40, "\(width): \(beside.map(\.text))")
            }
        }
        // Four lines go beside it as long as they hold as much as one.
        #expect(widest > 220 && widest < narrowest && narrowest < 300, "\(widest), \(narrowest)")
        // Beside something round there's room for a word or two at the top and the foot, and none in between.
        let ball = Self.ball(CGRect(x: 20, y: 100, width: 300, height: 300), .left)
        #expect(proofread(Self.page([ball])).stories[0].lines.map(\.range) == rest.map(\.range))
    }

    @Test("A paragraph is set around something that's no taller than a line")
    func low() {
        let rest = PageComposer().compose(Self.page([])).stories[0].lines
        for (width, isAround) in [(100, true), (150, true), (200, false), (340, false)] as [(CGFloat, Bool)] {
            var card = Self.card(y: 64, height: 12, width: width)
            card.runaround?.outset = 2
            let lines = proofread(Self.page([card]), "\(width)").stories[0].lines
            #expect((lines.map(\.range) != rest.map(\.range)) == isAround, "\(width)")
            #expect(lines.contains { $0.rect.minX > width } == isAround, "\(width)")
        }
    }

    // MARK: More than one thing

    @Test("It opens once for each thing, and for things that are close together at once")
    func several() {
        for y in stride(from: 60, through: 420, by: 20) as StrideThrough<CGFloat> {
            let ball = Self.ball(CGRect(x: -20, y: 90, width: 120, height: 120))
            for (x, side) in [(240, .left), (0, .right)] as [(CGFloat, Runaround.Side)] {
                let other = Self.ball(CGRect(x: x, y: y, width: 120, height: 120), side, id: "other")
                proofread(Self.page([ball, other]), "\(side), \(y)")
            }
            proofread(Self.page([ball, Self.card(y: y)]), "a card at \(y)")
        }
    }

    @Test("Text that goes beside something else still does", arguments: [Runaround.Behavior.beside, .slideAside, .jumpOver])
    func besideOthers(behavior: Runaround.Behavior) {
        for y in stride(from: 40, through: 400, by: 24) as StrideThrough<CGFloat> {
            let ball = Self.ball(CGRect(x: -20, y: 90, width: 120, height: 120))
            let other = Self.ball(CGRect(x: 230, y: y, width: 120, height: 120), .left, behavior, id: "other")
            proofread(Self.page([ball, other]), "\(y)")
        }
    }

    @Test("Centered text beside it stays in the middle of each part of a line")
    func centered() {
        // There's a bar all the way down that parts every line.
        let bar = PageItem.picture(id: "bar", image: Artwork.photograph.image, frame: CGRect(x: 160, y: 0, width: 10, height: 1400),
                                   runaround: Runaround(.box, outset: 8))
        for y in stride(from: 40, through: 400, by: 12) as StrideThrough<CGFloat> {
            let ball = Self.ball(CGRect(x: -40, y: y, width: 100, height: 100))
            proofread(Self.page([bar, ball]) { $0.alignment = .center }, "\(y)")
        }
    }

    @Test("In a frame with an odd shape, the words beside it start on the row that they were measured from")
    func oddShape() {
        // There's room for a word in several places on the way down, which come and go.
        for y in stride(from: 0, through: 120, by: 5) as StrideThrough<CGFloat> {
            let ball = Self.ball(CGRect(x: 30, y: y, width: 100, height: 100))
            proofread(Self.page([ball], Sample.paragraphs(2), height: 600, in: .init(shape: .odd(69))), "\(y)")
        }
    }

    // MARK: Columns

    @Test("It opens in any column and any frame of a story, and what goes down too far goes on in the next one")
    func columns() throws {
        let columns = PageItem.TextFrame(columns: 2, gutter: 20)
        func page(_ things: [PageItem]) -> PageLayout {
            var page = Self.page(things, height: 420, in: columns)
            page.items.insert(.text(id: "next", frame: CGRect(x: 0, y: 500, width: 160, height: 900)), at: 1)
            page.stories[0].frames.append("next")
            return page
        }
        let rest = PageComposer().compose(page([])).stories[0].lines
        for (x, y) in [(0, 100), (180, 100), (0, 360), (180, 370), (0, 600), (0, -40), (100, 200)] as [(CGFloat, CGFloat)] {
            for size in [40, 90] as [CGFloat] {
                let ball = Self.ball(CGRect(x: x, y: y, width: size, height: size), .largest)
                let flow = proofread(page([ball]), "\(x), \(y), \(size)")
                // All columns are as wide as each other, so the lines after it are the ones there were.
                let lines = flow.stories[0].lines, last = try #require(lines.last)
                #expect(last.range == rest.last?.range && last.rect.minY >= rest.last!.rect.minY - 0.01)
            }
        }
    }

    @Test("What's next to a column changes nothing in it, even if punctuation hangs out there")
    func besideTheColumn() throws {
        func page(_ things: [PageItem]) -> PageLayout {
            Self.page(things, height: 600, in: PageItem.TextFrame(columns: 2, gutter: 12),
                      wrapping: TextWrapping(hangsPunctuation: true)) { $0.alignment = .justified }
        }
        let rest = PageComposer().compose(page([])).stories[0].lines
        let edge = CGFloat(164), hanging = rest.filter { $0.rect.minX < edge && $0.rect.maxX > edge + 1 }
        #expect(hanging.count > 2, "too little hangs out of the first column to see anything")
        for y in stride(from: 0, through: 560, by: 40) as StrideThrough<CGFloat> {
            // It comes as near to the first column as it can.
            var card = Self.card(y: y, height: 100)
            card.frame = CGRect(x: edge, y: y, width: 340 - edge, height: 100)
            let lines = proofread(page([card]), "\(y)").stories[0].lines
            let first = lines.prefix { $0.rect.minX < edge }
            #expect(first.map(\.rect) == rest.prefix { $0.rect.minX < edge }.map(\.rect), "\(y)")
        }
    }

    @Test("In a frame with a shape, the lines above it stay exactly where they were")
    func shapes() {
        for shape in [UnitPath.ellipse, .triangle, .odd(14)] {
            let frame = PageItem.TextFrame(shape: shape), rest = PageComposer().compose(Self.page([], in: frame)).stories[0].lines
            for y in stride(from: 100, through: 700, by: 37) as StrideThrough<CGFloat> {
                let ball = Self.ball(CGRect(x: 120, y: y, width: 120, height: 120), .largest)
                let lines = proofread(Self.page([ball], in: frame), "\(y)").stories[0].lines
                let above = rest.filter { $0.rect.maxY <= y - 10.02 }
                #expect(lines.prefix(above.count).map(\.rect) == above.map(\.rect), "\(y)")
            }
        }
    }

    @Test("What goes down too far is left over")
    func overset() throws {
        let height = try #require(PageComposer().compose(Self.page([])).stories[0].lines.last).rect.maxY
        #expect(!proofread(Self.page([], height: height)).stories[0].isOverset)
        for thing in [Self.ball(CGRect(x: 0, y: 100, width: 150, height: 150)), Self.card(y: height - 50), Self.card(y: 10)] {
            let flow = proofread(Self.page([thing], height: height)).stories[0]
            #expect(flow.isOverset && flow.lines.allSatisfy { $0.rect.maxY <= height + 0.01 })
        }
    }

    @Test("Text that ends beside it, or that's all beside it, takes no more room than it has to")
    func ending() throws {
        for words in 1..<40 {
            let text = Sample.paragraphs(1).split(separator: " ").prefix(words).joined(separator: " ")
            let flow = proofread(Self.page([Self.ball(CGRect(x: 0, y: 10, width: 120, height: 120))], text), "\(words) words")
            let last = try #require(flow.stories[0].lines.last)
            #expect(words > 25 || last.rect.maxY < 140, "\(words) words end at \(last.rect.maxY)")
        }
    }

    @Test("Turned inside out, it's a shape for text to go into like any other")
    func insideOut() {
        func page(_ behavior: Runaround.Behavior) -> PageLayout {
            var shape = Self.ball(CGRect(x: 0, y: 0, width: 340, height: 700), .both, behavior)
            shape.runaround?.isInverted = true
            return Self.page([shape])
        }
        #expect(proofread(page(.makeRoom)).differences(from: proofread(page(.beside))).isEmpty)
    }

    // MARK: Any text

    @Test("Text opens however it's wrapped and aligned", arguments: TextWrapping.Mode.allCases,
          [.left, .center, .right, .justified] as [NSTextAlignment])
    func alignments(mode: TextWrapping.Mode, alignment: NSTextAlignment) {
        let plain = TextWrapping(mode), fancy = TextWrapping(mode, hyphenates: true, hangsPunctuation: true, spreadsLetters: true)
        for (side, x) in [(.right, 10), (.left, 200), (.both, 60)] as [(Runaround.Side, CGFloat)] {
            for (number, wrapping) in [plain, fancy].enumerated() {
                let ball = Self.ball(CGRect(x: x, y: 150, width: 130, height: 130), side)
                proofread(Self.page([ball], wrapping: wrapping) { $0.alignment = alignment }, "\(side), \(number)")
            }
        }
    }

    @Test("Text of every kind opens", arguments: Copy.Kind.allCases)
    func kinds(kind: Copy.Kind) {
        let text = Copy([.init(kind, 60, seed: 3), .init(.english, 30), .init(kind, 60, seed: 4)]).text
        for (side, x) in [(.right, 0), (.left, 220)] as [(Runaround.Side, CGFloat)] {
            for y in [30, 118, 260] as [CGFloat] {
                let ball = Self.ball(CGRect(x: x, y: y, width: 120, height: 110), side)
                proofread(.filled(with: text, width: 340, height: 1200, under: [ball]), "\(side), \(y)")
            }
        }
    }

    @Test("The last words beside it are spread over their line like the rest of justified text")
    func justified() throws {
        let page = Self.page([Self.ball(CGRect(x: 0, y: 120, width: 130, height: 130))]) { $0.alignment = .justified }
        let lines = proofread(page).stories[0].lines, beside = lines.filter { $0.rect.minX > 1 }
        #expect(beside.count > 4)
        for line in beside where !line.text.hasSuffix("\n") { #expect(abs(line.words!.maxX - 340) < 0.5, "“\(line.text)”") }
    }

    @Test("Lines slide aside from where they are once the text has opened")
    func sliding() {
        for y in stride(from: 0, through: 400, by: 40) as StrideThrough<CGFloat> {
            let slider = Self.ball(CGRect(x: 0, y: y, width: 70, height: 70), .right, .slideAside, id: "slider")
            proofread(Self.page([Self.card(y: 160), slider]) { $0.tailIndent = -90 }, "\(y)")
            let ball = Self.ball(CGRect(x: 230, y: 120, width: 120, height: 120), .left)
            proofread(Self.page([ball, slider]) { $0.tailIndent = -90 }, "\(y)")
        }
    }

    @Test("Type that's sized to fill its frame still fits when the text has opened")
    func scaling() throws {
        func page(_ things: [PageItem]) -> PageLayout {
            var page = Self.page(things, Sample.paragraphs(1), height: 400)
            page.stories[0].scaling = 0.3...3
            return page
        }
        let whole = PageComposer().compose(page([])).stories[0]
        let opened = PageComposer().compose(page([Self.card(y: 120)])).stories[0]
        #expect(!whole.isOverset && !opened.isOverset)
        let (large, small) = (try #require(whole.lines.first).rect.height, try #require(opened.lines.first).rect.height)
        #expect(small < large * 0.95 && small > large * 0.6, "\(large), \(small)")
        #expect(opened.lines.allSatisfy { $0.rect.maxY < 110.02 || $0.rect.minY > 219.98 })
    }
}
