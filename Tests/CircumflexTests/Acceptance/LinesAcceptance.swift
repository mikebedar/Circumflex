import Testing
import UIKit
@testable import Circumflex

/// A quote lies on an article, and the article goes around it line by line.
@Suite("Text around the lines of other text")
struct LinesAcceptance {
    private static let place = CGRect(x: 120, y: 100, width: 240, height: 180)

    private static func quote(_ text: String = "Simplicity\nis the ultimate\nform of\nsophistication", size: CGFloat = 26,
                              aligned alignment: NSTextAlignment = .center) -> NSAttributedString {
        Sample.text(text, font: UIFont(name: "Georgia", size: size)!) { $0.alignment = alignment }
    }

    /// An article of small justified words, which go everywhere they're allowed to, and a quote in front of it.
    private static func page(_ quote: NSAttributedString = quote(), _ runaround: Runaround? = Runaround(.lines, outset: 10),
                             turned angle: CGFloat = 0, columns: Int = 1, _ wrapping: TextWrapping = .standard) -> PageLayout {
        var item = PageItem.text(id: "quote", frame: place, rotation: .radians(angle), columns: columns, gutter: 60)
        item.runaround = runaround
        var page = PageLayout.filled(with: Copy.shortWords(1500), width: 480, height: 420, under: [item])
        page.stories.append(PageStory(id: "words", text: quote, frames: ["quote"], wrapping: wrapping))
        return page
    }

    private static func article(_ flow: PageFlow) -> [CGRect] { flow[frame: "text"]?.lines.map(\.rect) ?? [] }

    // MARK: The lines

    @Test("It comes up to the words on each line, wherever in their frame they are",
          arguments: [NSTextAlignment.left, .center, .right])
    func everyLine(alignment: NSTextAlignment) throws {
        let quote = Self.quote("Simplicity\nis the\nultimate\nform", size: 36, aligned: alignment)
        let flow = proofread(Self.page(quote, Runaround(.lines, outset: Edges(left: 10, right: 14))))
        let lines = try #require(flow[frame: "quote"]).lines
        #expect(lines.count == 4)
        for line in lines {
            let words = try #require(line.words).offsetBy(dx: Self.place.minX, dy: Self.place.minY)
            let beside = Self.article(flow).filter { $0.minY > words.minY && $0.maxY < words.maxY }
            #expect(!beside.isEmpty && beside.count.isMultiple(of: 2))
            for rect in beside {
                let gap = rect.minX == 0 ? words.minX - rect.maxX - 10 : rect.minX - words.maxX - 14
                #expect(abs(gap) < 0.1, "“\(line.text)” is at \(words), and beside it is \(rect)")
            }
        }
    }

    @Test("It follows the rules of the page with every setting, however the quote is turned and set",
          arguments: Runaround.Behavior.allCases, Runaround.Side.allCases)
    func everySetting(behavior: Runaround.Behavior, side: Runaround.Side) {
        let wrapping = TextWrapping(.balanced, hyphenates: true, hangsPunctuation: true)
        let text = "“Time is but the stream I go a-fishing in,” he said, “and I drink at it.”"
        for (alignment, angle) in [(.left, 0), (.center, 0.3), (.right, -2), (.justified, 0.1)] as [(NSTextAlignment, CGFloat)] {
            for isInverted in [false, true] {
                // Turned inside out, a shape is the same whatever its behavior and side.
                guard !isInverted || behavior == .beside && side == .both else { continue }
                let runaround = Runaround(.lines, outset: Edges(top: 4, left: 12, bottom: 9, right: 2), side: side,
                                          behavior: behavior, isInverted: isInverted)
                proofread(Self.page(Self.quote(text, size: 21, aligned: alignment), runaround, turned: angle, wrapping),
                          "\(runaround), turned by \(angle) and aligned \(alignment.rawValue)")
            }
        }
    }

    @Test("The space that a line ends in isn't counted")
    func spaces() throws {
        let wrapped = Self.page(Self.quote("Simplicity is the ultimate form of sophistication")), flow = PageComposer().compose(wrapped)
        let lines = try #require(flow[frame: "quote"]).lines.map { $0.text.trimmingCharacters(in: .whitespaces) }
        #expect(lines.count > 2)
        let broken = Self.page(Self.quote(lines.joined(separator: "\n")))
        #expect(Self.article(flow) == Self.article(PageComposer().compose(broken)))
    }

    @Test("Nor is anything else that can't be seen at either end of it",
          arguments: ["\u{200B}", "\u{200B}\u{200B}", " \u{200B}", "\u{200B} ", "\u{200E}", "\u{2060}", "\u{FEFF} "])
    func invisible(mark: String) throws {
        let words = ["Simplicity", "is the ultimate", "form of", "sophistication"], plain = PageComposer().compose(Self.page())
        for (start, end) in [("", mark), (mark.trimmingCharacters(in: .whitespaces), "")] {
            let flow = proofread(Self.page(Self.quote(words.map { start + $0 + end }.joined(separator: "\n"))))
            #expect(try #require(flow[frame: "quote"]).lines.count == words.count)
            #expect(Self.article(flow) == Self.article(plain))
        }
    }

    @Test("A line that runs both ways is gone around from its left to its right, whatever it starts and ends in",
          arguments: [NSTextAlignment.left, .center, .right, .justified])
    func bothWays(alignment: NSTextAlignment) {
        for text in ["He wrote שלום 123\nand then עולם 4.50 \nand 12 זה טקסט", "שלום 123 words\n  עולם 45 \n 6 זה\u{200E} ",
                     "עולם English 12\nWords ארוך 345 \n 6 מספיק Several"] {
            proofread(Self.page(Self.quote(text, aligned: alignment)), "“\(text)”")
        }
    }

    @Test("Text in columns is one block, with no way through between them")
    func columns() throws {
        let quote = Self.quote("Words in two columns, and between them there's room for a lot of others", size: 22, aligned: .left)
        let flow = proofread(Self.page(quote, columns: 2))
        let columns = try #require(flow[frame: "quote"]).columns
        #expect(columns.allSatisfy { $0.lines.count > 1 })
        let gutter = CGRect(x: Self.place.minX + columns[0].rect.maxX, y: Self.place.minY, width: 60, height: 40)
        #expect(!Self.article(flow).contains { $0.intersects(gutter) })
    }

    @Test("A quote with no words in it isn't in the way", arguments: ["", " ", "\n\n", " \t\n"])
    func nothing(text: String) {
        let page = Self.page(Self.quote(text)), flow = proofread(page)
        #expect(flow.looksLike(PageComposer().compose(Self.page(Self.quote(text), nil))))
        #expect(!flow.looksLike(PageComposer().compose(Self.page(Self.quote(text), Runaround(.box, outset: 10)))))
    }

    @Test("Nor is a frame that no story is in")
    func noStory() {
        var page = Self.page()
        page.stories.removeLast()
        let flow = proofread(page)
        page["quote"]?.runaround = nil
        #expect(flow.looksLike(PageComposer().compose(page)))
    }

    @Test("A picture has no lines, so it's the box that text goes around")
    func picture() {
        func page(_ shape: Runaround.Shape) -> PageLayout {
            .filled(with: Copy.shortWords(1500), width: 480, height: 420, under: [
                .picture(id: "picture", image: Artwork.photograph.image, frame: Self.place,
                         runaround: Runaround(shape, outset: 10)),
            ])
        }
        #expect(proofread(page(.lines)).differences(from: PageComposer().compose(page(.box))) == [])
    }

    // MARK: Which comes first

    @Test("A quote's story can come before the article's or after it, and go on in another frame")
    func anyOrder() throws {
        var page = Self.page(Self.quote("Simplicity is the ultimate form of sophistication, and it takes a while to get there"))
        page["quote"]?.frame.size.height = 70
        page.items.append(.text(id: "more", frame: CGRect(x: 300, y: 260, width: 150, height: 120),
                                runaround: Runaround(.lines, outset: 6)))
        page.stories[1].frames.append("more")
        let flow = proofread(page)
        #expect(try #require(flow[frame: "more"]).lines.count > 1 && Set(flow.outlines.keys) == ["quote", "more"])
        page.stories.reverse()
        let other = proofread(page)
        #expect(other.stories.map(\.id) == ["words", "story"])
        #expect(Self.article(flow) == Self.article(other))
    }

    @Test("A quote can lie on a quote that lies on the article")
    func onAnother() throws {
        var page = Self.page()
        page.items.append(.text(id: "remark", frame: CGRect(x: 200, y: 130, width: 60, height: 60),
                                runaround: Runaround(.lines, outset: 4)))
        page.stories.append(PageStory(id: "remark", text: Self.quote("Or\nso", size: 14), frames: ["remark"]))
        let flow = proofread(page)
        #expect(Set(flow.outlines.keys) == ["quote", "remark"])
        #expect(try #require(flow[frame: "quote"]).lines.count > 4, "the remark doesn't part any of the quote's lines")
    }

    @Test("A story that goes on in front of itself goes around the box, because its lines there aren't known yet")
    func itself() {
        var page = Self.page()
        page.stories = [PageStory(id: "story", text: Copy.shortWords(1500), frames: ["text", "quote"])]
        let flow = proofread(page)
        page["quote"]?.runaround?.shape = .box
        #expect(flow.outlines.isEmpty && flow.looksLike(PageComposer().compose(page)))
    }

    /// Frames from back to front, each partly over the one before it, in stories that go by the first letter of their names.
    @Test("Where stories lie on each other in a circle, it's the frame in front that's gone around by its box",
          arguments: [(["a1", "b1", "a2"], ["b1"]), (["a1", "b1", "c1", "a2"], ["b1", "c1"]), (["a1", "a2", "b1", "a3"], ["b1"]),
                      (["a1", "b1", "a2", "b2"], ["b1"]), (["b1", "a1", "b2"], ["a1"])] as [([String], [String])])
    func circles(frames: [String], followed: [String]) {
        let items = frames.enumerated().map { index, id in
            PageItem.text(id: id,
                          frame: CGRect(x: 20 + 110 * CGFloat(index), y: 30 + 70 * CGFloat(index), width: 190, height: 180),
                          runaround: Runaround(.lines, outset: 8))
        }
        let stories = Dictionary(grouping: frames, by: \.first!).sorted { $0.key < $1.key }.map { name, frames in
            PageStory(id: "\(name)", text: Copy.english(45 * frames.count, seed: 3).text, frames: frames)
        }
        var page = PageLayout(size: CGSize(width: 560, height: 480), items: items, stories: stories)
        let flow = proofread(page)
        #expect(Set(flow.outlines.keys) == Set(followed + frames.prefix(1)))
        page.stories.reverse()
        #expect(PageComposer().compose(page).outlines == flow.outlines)
    }

    // MARK: Working on it

    private static let changes: [PageEdit] = [
        .write("words", Copy([.init(.centered, 7, seed: 9)])), .write("words", Copy([])), .wrap("words", TextWrapping(.balanced)),
        .move("quote", to: CGPoint(x: 131, y: 80)), .resize("quote", to: CGSize(width: 140, height: 260)), .turn("quote", to: 0.4),
        .divide("quote", PageItem.TextFrame(columns: 2)), .runaround("quote", Runaround(.lines, outset: 22)),
        .runaround("quote", Runaround(.box, outset: 10)), .runaround("quote", nil), .sendToBack("quote"), .remove("quote"),
        .place("words", in: []), .place("story", in: ["text", "quote"]),
    ]

    @Test("Whatever is done to the quote, the article follows, and back again", arguments: changes)
    func oneChange(change: PageEdit) {
        let start: [PageEdit] = [
            .add(.text(id: "text", frame: CGRect(x: 20, y: 20, width: 440, height: 400), columns: 2)),
            .add(.text(id: "quote", frame: Self.place, runaround: Runaround(.lines, outset: 10))),
            .write("story", Copy([.init(.justified, 160), .init(.english, 160, seed: 2)])), .place("story", in: ["text"]),
            .write("words", Copy([.init(.centered, 11, seed: 4)])), .place("words", in: ["quote"]),
        ]
        follow(PageScript(start: start, steps: [[change], [.goBack(1)]]))
        let before = PageScript(start: start).page, after = PageScript(start: start, steps: [[change]]).page
        #expect(Self.article(PageComposer().compose(after)) != Self.article(PageComposer().compose(before)),
                "it makes no difference to the article, so this shows nothing")
    }

    @Test("Only what's near the quote is typeset again when it moves, and the quote itself isn't")
    func keepsLines() throws {
        let composer = PageComposer()
        var page = Self.page()
        page.stories[0].text = Copy.english(500, paragraphs: 25).text
        page.items[0].frame.size.height = 1500
        let before = composer.compose(page)
        page["quote"]?.frame.origin.y += 23
        let after = composer.compose(page), known = Set(before.stories.flatMap(\.lines).map { ObjectIdentifier($0.fragment) })
        let isKept = { (line: LineFlow) in known.contains(ObjectIdentifier(line.fragment)) }
        #expect(try #require(after[frame: "quote"]).lines.allSatisfy(isKept))
        let article = try #require(after[frame: "text"]).lines
        #expect(article.filter { $0.rect.maxY < 60 }.allSatisfy(isKept) && article.count { !isKept($0) } < article.count / 2)
        #expect(composer.compose(page).outlines == after.outlines)

        // In another color its lines are where they were, so nothing changes for the article.
        let quote = NSMutableAttributedString(attributedString: page.stories[1].text)
        quote.addAttribute(.foregroundColor, value: UIColor.blue, range: NSRange(location: 0, length: quote.length))
        page.stories[1].text = quote
        let colored = composer.compose(page)
        #expect(try !#require(colored[frame: "quote"]).lines.contains(where: isKept))
        #expect(try zip(#require(colored[frame: "text"]).lines, article).allSatisfy { $0.fragment === $1.fragment })
    }
}
