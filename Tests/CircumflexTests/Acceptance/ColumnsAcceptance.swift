import Testing
import UIKit
@testable import Circumflex

/// A text frame can be divided into columns, which its text fills one after the other.
@Suite("Columns in one text frame")
struct ColumnsAcceptance {
    private static let line = Sample.georgia.ascender - Sample.georgia.descender + Sample.georgia.leading

    private static func page(_ frame: PageItem.TextFrame, _ text: NSAttributedString = Copy.shortWords(1500),
                             width: CGFloat = 700, height: CGFloat = 200) -> PageLayout {
        .filled(with: text, width: width, height: height, frame)
    }

    @Test("Text fills every column from edge to edge and down to its foot before it goes on at the head of the next",
          arguments: 1...8)
    func fillInTurn(count: Int) throws {
        for (gutter, insets) in [(14, 0), (0, 0), (31.5, Edges(top: 5, left: 20, bottom: 30, right: 3))] as [(CGFloat, Edges)] {
            let page = Self.page(PageItem.TextFrame(columns: count, gutter: gutter, insets: insets))
            let columns = proofread(page, "\(gutter) between them").stories[0].frames[0].columns
            let width = (700 - insets.left - insets.right - gutter * CGFloat(count - 1)) / CGFloat(count)
            let foot = 200 - insets.bottom
            #expect(columns.count == count)
            for (number, column) in columns.enumerated() {
                let left = insets.left + CGFloat(number) * (width + gutter)
                let first = try #require(column.lines.first), last = try #require(column.lines.last)
                #expect(first.rect.minY == insets.top && last.rect.maxY <= foot + 0.02 && last.rect.maxY > foot - Self.line)
                #expect(column.lines.allSatisfy { abs($0.rect.minX - left) < 0.1 && abs($0.rect.maxX - left - width) < 0.1 },
                        "column \(number + 1)")
                if number > 0 { #expect(first.range.location == NSMaxRange(columns[number - 1].lines.last!.range)) }
            }
        }
    }

    @Test("There's no ink in the gutters or the insets, and it comes right up to both", arguments: [1, 2, 3, 5])
    func gutters(count: Int) throws {
        let page = Self.page(PageItem.TextFrame(columns: count, gutter: 22,
                                                insets: Edges(top: 12, left: 25, bottom: 40, right: 9)))
        let flow = PageComposer().compose(page), ink = Ink.text(of: page, flow)
        for column in flow.stories[0].frames[0].columns {
            let inked = try #require(ink.bounds(in: column.rect.insetBy(dx: -11, dy: -12)))
            // The top of an f reaches past its own width.
            #expect(inked.minX > column.rect.minX - 1 && inked.minX < column.rect.minX + 2, "\(inked) in \(column.rect)")
            #expect(inked.maxX < column.rect.maxX + 2 && inked.maxX > column.rect.maxX - 2, "\(inked) in \(column.rect)")
            #expect(inked.minY > column.rect.minY - 1 && inked.maxY < column.rect.maxY + 1, "\(inked) in \(column.rect)")
        }
        #expect(ink.bounds(in: CGRect(x: 0, y: 160, width: 700, height: 40)) == nil, "at the foot")
    }

    @Test("Changing how many columns there are moves the text and loses none, and changing it back puts everything where it was")
    func changeNumber() {
        let composer = PageComposer(), proofreader = Proofreader()
        let text = Copy([.init(.headline, 6), .init(.english, 120), .init(.justified, 130), .init(.list, 40),
                         .init(.english, 90)]).text
        var before: [Int: PageFlow] = [:]
        for count in [1, 2, 3, 4, 5, 6, 7, 8, 5, 2, 1] {
            let page = Self.page(PageItem.TextFrame(columns: count, gutter: 10), text, height: 420)
            let problems = PageScript.complaints(about: page, composer, proofreader)
            #expect(problems.isEmpty, "\(count) columns: \(problems.first?.description ?? "")")
            let flow = composer.compose(page), story = flow.stories[0]
            let shown = (text.string as NSString).substring(to: story.oversetRange?.location ?? text.length)
            #expect(story.lines.map(\.text).joined() == shown)
            if let before = before[count] { #expect(flow.differences(from: before).isEmpty, "back to \(count) columns") }
            before[count] = flow
        }
        #expect(Set(before.values.map { $0.stories[0].lines.count }).count > 5, "the lines hardly change")
    }

    /// Digits, signs and pictures don't say which way they're read, and nor does what's been set apart from the text around it.
    /// Unicode has two marks that do and can't be seen.
    @Test("The first paragraph with anything to tell by says which side a story's columns are filled from", arguments: [
        ("Hello\nשלום", .natural, false), ("שלום\nHello", .natural, true), ("«سلام»\nHello", .natural, true),
        ("12. 34\nשלום", .natural, true), ("❤️ 1️⃣\n\nسلام", .natural, true), ("12. 34", .natural, false), ("", .natural, false),
        ("Hello\nHello", .rightToLeft, true), ("שלום\nשלום", .leftToRight, false), ("12\nHello", .rightToLeft, true),
        ("\u{200F}Hello", .natural, true), ("\u{61C}12\nHello", .natural, true), ("\u{200E}שלום", .natural, false),
        ("\u{2067}שלום\u{2069} Hello", .natural, false), ("\u{2068}Hello\u{2069} שלום", .natural, true),
        ("\u{2067}שלום\u{2069}\nHello", .natural, false),
    ] as [(String, NSWritingDirection, Bool)])
    func side(string: String, ofFirst direction: NSWritingDirection, isRight: Bool) {
        let text = NSMutableAttributedString(attributedString: Sample.text(string))
        let first = (string as NSString).paragraphRange(for: NSRange(location: 0, length: 0))
        let style = Sample.text(" ") { $0.baseWritingDirection = direction }.attributes(at: 0, effectiveRange: nil)
        text.addAttributes(style, range: first)
        let page = Self.page(PageItem.TextFrame(columns: 2), text), flow = proofread(page), frame = flow.stories[0].frames[0]
        #expect(frame.columns.map(\.rect.minX) == (isRight ? [357, 0] : [0, 357]))
        #expect(frame.columns[1].lines.isEmpty)
        // It's there to be seen as well.
        if let ink = Ink.text(of: page, flow).bounds() { #expect(isRight ? ink.minX > 357 : ink.maxX < 343) }
    }

    @Test("A story that's read from right to left fills the columns of each of its frames from the right, whatever is moved",
          arguments: [Copy.Kind.hebrew, .arabic], [2, 3])
    func fromTheRight(kind: Copy.Kind, count: Int) {
        let story = [Copy.Paragraph(kind, 130, seed: 3), .init(kind, 150, seed: 4), .init(kind, 170, seed: 5)]
        let start: [PageEdit] = [
            .add(.text(id: "first", frame: CGRect(x: 30, y: 40, width: 340, height: 230), columns: count, gutter: 18)),
            .add(.text(id: "second", frame: CGRect(x: 400, y: 60, width: 330, height: 300), columns: count, gutter: 18)),
            .add(.picture(id: "picture", image: Artwork.disc.image,
                          frame: CGRect(x: 690, y: 90, width: 110, height: 110), clippingPath: .alphaChannel(),
                          runaround: Runaround(.clippingPath, outset: 8))),
            .write("story", Copy(story)), .place("story", in: ["first", "second"]),
        ]
        // The picture goes across both frames, and they're moved, resized and divided on its way. Then a line of English turns it
        // all around, until it's taken out again.
        var steps = (1...12).map { [PageEdit.move("picture", to: CGPoint(x: 690 - 60 * $0, y: 90 + 7 * $0))] }
        steps[2].append(.resize("first", to: CGSize(width: 300, height: 260)))
        steps[5].append(.move("second", to: CGPoint(x: 360, y: 80)))
        steps[8].append(.divide("second", PageItem.TextFrame(columns: 5 - count, gutter: 18)))
        let english = Copy([.init(.english, 6)] + story)
        let whole = PageScript(start: start, steps: steps + [[.write("story", english)], [.write("story", Copy(story))]])
        follow(whole)

        let turned = PageScript(start: start, steps: steps + [[.write("story", english)]])
        for (page, isTurned) in [(PageScript(start: start).page, false), (whole.page, false), (turned.page, true)] {
            for frame in PageComposer().compose(page).stories[0].frames {
                let number = page[frame.id]!.textFrame!.columns, all = page[frame.id]!.frame.width
                let width = (all - 18 * CGFloat(number - 1)) / CGFloat(number)
                let fromTheLeft = (0..<number).map { CGFloat($0) * (width + 18) }
                let places = zip(frame.columns.map(\.rect.minX), isTurned ? fromTheLeft : fromTheLeft.reversed())
                #expect(places.allSatisfy { abs($0 - $1) < 0.01 } && frame.columns.count == number, "“\(frame.id)”")
                #expect(frame.columns.allSatisfy { $0.lines.count > 4 }, "“\(frame.id)” isn't full")
            }
        }
    }

    @Test("Columns too narrow for a single letter stay empty, and the text is all there again when they're wide enough",
          arguments: [(60, 8, 14), (40, 4, 14), (30, 8, 0), (2, 1, 0), (200, 3, 120)] as [(CGFloat, Int, CGFloat)])
    func tooNarrow(width: CGFloat, count: Int, gutter: CGFloat) {
        let composer = PageComposer(), text = Copy.english(60).text
        func page(_ width: CGFloat) -> PageLayout {
            Self.page(PageItem.TextFrame(columns: count, gutter: gutter), text, width: width, height: 900)
        }
        let wide = composer.compose(page(700)), narrow = composer.compose(page(width))
        #expect(!wide.stories[0].isOverset)
        #expect(narrow.stories[0].lines.isEmpty && narrow.stories[0].oversetRange == NSRange(location: 0, length: text.length))
        #expect(Proofreader().problems(in: narrow, on: page(width)).isEmpty)
        #expect(composer.compose(page(700)).differences(from: wide).isEmpty)
    }

    @Test("A paragraph at the head of a column starts at the very top, whatever space it should have above it")
    func spaceBefore() {
        // Paragraphs of a line each with 30 between them, in columns that have room for two.
        let text = Sample.text("One\nTwo\nThree\nFour\nFive") { $0.paragraphSpacingBefore = 30 }
        let page = Self.page(PageItem.TextFrame(columns: 3), text, height: 2 * Self.line + 31)
        let columns = proofread(page).stories[0].frames[0].columns
        #expect(columns.map { $0.lines.map { ($0.rect.minY * 100).rounded() / 100 } } == [[0, 45.91], [0, 45.91], [0]])
    }
}
