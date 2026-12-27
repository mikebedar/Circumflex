import Testing
import UIKit
@testable import Circumflex

@Suite("Setting a story, and setting it again")
struct StoryComposerTests {
    /// A page with something of everything: sizes, alignments, lists, scripts, a word that's too long, turned and linked frames.
    static var awkward: PageLayout {
        let story = NSMutableAttributedString()
        let bold = UIFont(name: "Georgia-Bold", size: 26)!
        story.append(Sample.text("A headline that is set larger than the rest\n", font: bold) { $0.paragraphSpacing = 6 })
        story.append(Sample.text(Sample.paragraphs(1) + "\n") { $0.alignment = .justified; $0.firstLineHeadIndent = 16 })
        story.append(Sample.text("Small text then some "))
        story.append(Sample.text("BIG", font: UIFont(name: "Georgia", size: 40)!))
        story.append(Sample.text(" text and then small again for a while so that it wraps to the next line"))
        story.append(Sample.text(" and see 😀 emoji and 漢字 in it.\n"))
        for item in ["First of a list, and long enough to wrap on to another line of its own.", "Second, short.",
                     "Third, which also goes on for a bit longer than a line."] {
            story.append(Sample.text("•\t\(item)\n") {
                $0.headIndent = 18
                $0.tabStops = [NSTextTab(textAlignment: .left, location: 18)]
                $0.paragraphSpacingBefore = 4
            })
        }
        story.append(Sample.text("\nCentered text, which should be centered in its column whatever is beside it.\n") {
            $0.alignment = .center
            $0.paragraphSpacingBefore = 8
            $0.paragraphSpacing = 8
        })
        story.append(Sample.text("مرحبا بالعالم الجميل، هذا نص عربي طويل بما يكفي ليمتد على أكثر من سطر واحد في هذا العمود الضيق من الصفحة.\n"))
        story.append(Sample.text("Supercalifragilisticexpialidociousandthensomemorelettersafterthat ends.\n"))
        story.append(Sample.text(Sample.paragraphs(3)) { $0.alignment = .justified; $0.lineSpacing = 3; $0.paragraphSpacing = 6 })
        return PageLayout(size: CGSize(width: 780, height: 620), items: [
            .text(id: "body", frame: CGRect(x: 30, y: 30, width: 720, height: 360), columns: 3, insets: 8),
            .text(id: "more", frame: CGRect(x: 30, y: 410, width: 340, height: 180), columns: 2),
            .text(id: "last", frame: CGRect(x: 420, y: 420, width: 300, height: 150), rotation: .radians(-0.06)),
            .picture(id: "box", image: UIImage(), frame: CGRect(x: 330, y: 150, width: 120, height: 90),
                     runaround: Runaround(.box, outset: 12)),
            .picture(id: "jump", image: UIImage(), frame: CGRect(x: 60, y: 470, width: 60, height: 40),
                     runaround: Runaround(.box, outset: 4, behavior: .jumpOver)),
        ], stories: [PageStory(id: "story", text: story, frames: ["body", "more", "last"])])
    }

    private func expectSame(_ a: PageFlow, _ b: PageFlow, _ comment: Comment, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(a.stories.map(\.oversetRange) == b.stories.map(\.oversetRange), comment, sourceLocation: sourceLocation)
        let linesOfA = a.stories.flatMap(\.lines), linesOfB = b.stories.flatMap(\.lines)
        #expect(linesOfA.map(\.range) == linesOfB.map(\.range), comment, sourceLocation: sourceLocation)
        #expect(linesOfA.map(\.rect) == linesOfB.map(\.rect), comment, sourceLocation: sourceLocation)
        #expect(linesOfA.map(\.baseline) == linesOfB.map(\.baseline), comment, sourceLocation: sourceLocation)
    }

    @Test("All the text is there, in order")
    func contiguous() throws {
        let page = Self.awkward, flow = PageComposer().compose(page), story = try #require(flow[story: "story"])
        Render.save(Render.proof(of: page, flow), as: "awkward")
        var next = 0
        for line in story.lines {
            #expect(line.range.location == next)
            next = NSMaxRange(line.range)
        }
        #expect(story.oversetRange == NSRange(location: next, length: page.stories[0].text.length - next))
    }

    @Test("Setting what changed gives exactly what setting everything does")
    func incremental() {
        let composer = PageComposer()
        var page = Self.awkward
        _ = composer.compose(page)
        for step in 0..<60 {
            page["box"]?.frame.origin = CGPoint(x: 100 + Double(step * 37 % 500), y: 40 + Double(step * 53 % 480))
            if step % 5 == 4 { page["body"]?.frame.size.width = 500 + Double(step * 11 % 220) }
            if step % 7 == 6 { page["body"]?.textFrame?.columns = 1 + step % 4 }
            if step % 9 == 8 { page["more"]?.frame.size.height = 60 + Double(step * 29 % 200) }
            expectSame(composer.compose(page), PageComposer().compose(page), "step \(step)")
        }
    }

    @Test("Text that doesn't have to break differently isn't typeset again, even when it moves")
    func keepsLines() throws {
        let composer = PageComposer()
        var page = PageLayout(size: CGSize(width: 700, height: 900), items: [
            .text(id: "a", frame: CGRect(x: 0, y: 0, width: 300, height: 500)),
            .text(id: "b", frame: CGRect(x: 350, y: 0, width: 300, height: 900)),
        ], stories: [PageStory(id: "s", text: Sample.text(Sample.paragraphs(6)), frames: ["a", "b"])])
        let before = try #require(composer.compose(page)[story: "s"])
        #expect(!before.isOverset)
        page["a"]?.frame.size.height = 330
        let after = try #require(composer.compose(page)[story: "s"])
        #expect(before.frames[0].lines.count > after.frames[0].lines.count)
        #expect(before.lines.count == after.lines.count)
        #expect(zip(before.lines, after.lines).allSatisfy { $0.fragment === $1.fragment })
    }

    @Test("Changing one paragraph typesets only that one")
    func edits() throws {
        let composer = PageComposer()
        var page = Self.awkward
        page.items.removeLast(2)
        page["last"]?.frame.size.height = 2000
        let before = try #require(composer.compose(page)[story: "story"])
        let text = NSMutableAttributedString(attributedString: page.stories[0].text)
        let place = (text.string as NSString).range(of: "Second")
        text.replaceCharacters(in: NSRange(location: place.location, length: 0), with: "The ")
        page.stories[0].text = text
        let flow = composer.compose(page), after = try #require(flow[story: "story"])
        expectSame(flow, PageComposer().compose(page), "after typing")
        #expect(before.lines.count == after.lines.count)
        #expect(zip(before.lines, after.lines).filter { $0.fragment !== $1.fragment }.count == 1)
        #expect(!after.isOverset)
    }

    @Test("Any change to the text gives what setting the new text does", arguments: [
        "", "\n", "\n\n", "A", "One\nTwo\nThree", "One\nTwo\nThree\n", "One\nThree", "Two\nOne\nTwo\nThree", "One\nTwo\nThree\nFour",
        "One\r\nTwo\u{2029}Three", "One\nTwo\nTwo\nTwo\nThree", "Another thing altogether",
    ])
    func replacedText(string: String) {
        for first in ["One\nTwo\nThree", "", "\n", "One\nTwo\nTwo\nThree\n"] {
            let composer = PageComposer()
            var page = PageLayout(size: CGSize(width: 100, height: 300),
                                  items: [.text(id: "a", frame: CGRect(x: 0, y: 0, width: 100, height: 300))],
                                  stories: [PageStory(id: "s", text: Sample.text(first), frames: ["a"])])
            _ = composer.compose(page)
            page.stories[0].text = Sample.text(string)
            let flow = composer.compose(page)
            expectSame(flow, PageComposer().compose(page), "\(first.debugDescription) to \(string.debugDescription)")
            #expect(flow.stories[0].lines.map(\.text).joined() == string)
        }
    }

    @Test("Changing only how text looks sets it again")
    func restyled() throws {
        let composer = PageComposer()
        var page = PageLayout(size: CGSize(width: 300, height: 300),
                              items: [.text(id: "a", frame: CGRect(x: 0, y: 0, width: 300, height: 300))],
                              stories: [PageStory(id: "s", text: Sample.text("Some words"), frames: ["a"])])
        let black = Render.text(of: page, composer.compose(page))
        let red = NSMutableAttributedString(attributedString: page.stories[0].text)
        red.addAttribute(.foregroundColor, value: UIColor.red, range: NSRange(location: 0, length: 4))
        page.stories[0].text = red
        let changed = Render.text(of: page, composer.compose(page))
        #expect(try #require(black.dataProvider?.data) as Data != (try #require(changed.dataProvider?.data) as Data))
    }

    @Test("An attachment that has changed is set as it is now once the text is set again")
    func changedAttachment() throws {
        func image(_ color: UIColor) -> UIImage {
            UIGraphicsImageRenderer(size: CGSize(width: 20, height: 10)).image { color.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 20, height: 10)) }
        }
        let attachment = NSTextAttachment(), text = NSMutableAttributedString(attributedString: Sample.text("First\nA picture: "))
        attachment.image = image(.gray)
        text.append(NSAttributedString(attachment: attachment))
        text.append(Sample.text(" and more\nLast"))
        var page = PageLayout(size: CGSize(width: 200, height: 200),
                              items: [.text(id: "a", frame: CGRect(x: 0, y: 0, width: 200, height: 200))],
                              stories: [PageStory(id: "s", text: text, frames: ["a"])])
        let composer = PageComposer(), first = composer.compose(page).stories[0].lines
        page.stories[0].text = text
        #expect(zip(first, composer.compose(page).stories[0].lines).allSatisfy { $0.fragment === $1.fragment }, "nothing has changed")

        // One of the same size, which only has to be drawn again.
        attachment.image = image(.red)
        page.stories[0].text = text
        let recolored = composer.compose(page).stories[0].lines
        #expect(recolored.map(\.rect) == first.map(\.rect))
        #expect(zip(first, recolored).map { $0.fragment === $1.fragment } == [true, false, true])

        attachment.bounds = CGRect(x: 0, y: -4, width: 60, height: 80)
        page.stories[0].text = text
        let flow = composer.compose(page)
        expectSame(flow, PageComposer().compose(page), "larger")
        #expect(flow.stories[0].lines[1].rect.height >= 80)
    }

    @Test("A flow goes on drawing the same after the page has moved on, and after the composer has gone")
    func oldFlows() throws {
        var composer: PageComposer? = PageComposer()
        var page = Self.awkward
        let old = page, flow = try #require(composer).compose(page)
        let before = try #require(Render.text(of: old, flow).dataProvider?.data) as Data
        page["body"]?.textFrame?.columns = 2
        page.stories[0].text = Sample.text("Something else")
        _ = composer?.compose(page)
        #expect(try #require(Render.text(of: old, flow).dataProvider?.data) as Data == before)
        composer = nil
        #expect(try #require(Render.text(of: old, flow).dataProvider?.data) as Data == before)
    }

    @Test("A paragraph that doesn't say which way it runs goes by its first letter", arguments: [
        ("שלום שורות, טקסט", true), ("مرحبا بالعالم", true), ("12. שלום and more", true), ("“مرحبا” means hello", true),
        ("Words, then שלום", false), ("(Words) مرحبا", false), ("12, 34", false),
    ])
    func direction(string: String, isRightToLeft: Bool) throws {
        for alignment in [NSTextAlignment.natural, .justified] {
            let text = Sample.text(string) { $0.alignment = alignment; $0.firstLineHeadIndent = 10 }
            let page = PageLayout(size: CGSize(width: 200, height: 100),
                                  items: [.text(id: "a", frame: CGRect(x: 0, y: 0, width: 200, height: 100))],
                                  stories: [PageStory(id: "s", text: text, frames: ["a"])])
            let line = try #require(PageComposer().compose(page).stories[0].lines.first)
            #expect(line.rect.width < 180)
            #expect(abs(isRightToLeft ? 190 - line.rect.maxX : line.rect.minX - 10) < 0.1, "\(line.rect)")
        }
    }

    @Test("A story that's read from right to left fills its columns from the right, in every frame")
    func columnOrder() throws {
        let hebrew = String(repeating: "שלום שורות, זהו טקסט ארוך מספיק כדי למלא יותר מטור אחד בעמוד. ", count: 9)
        let english = Sample.paragraphs(1), page = { (text: NSAttributedString) in
            PageLayout(size: CGSize(width: 700, height: 100), items: [
                .text(id: "a", frame: CGRect(x: 0, y: 0, width: 320, height: 100), columns: 3, gutter: 10),
                .text(id: "b", frame: CGRect(x: 380, y: 0, width: 300, height: 100), columns: 2, gutter: 10),
            ], stories: [PageStory(id: "s", text: text, frames: ["a", "b"])])
        }
        let explicit = Sample.text(english) { $0.baseWritingDirection = .rightToLeft }
        let composer = PageComposer()
        for (text, isRightToLeft) in [(Sample.text(hebrew), true), (Sample.text(english), false), (explicit, true),
                                      (Sample.text("\n12.\n" + hebrew), true), (Sample.text(english + "\n" + hebrew), false),
                                      // Nothing in these says which way it runs: not signs, and not what's set apart from the
                                      // rest.
                                      (Sample.text("❤️ 1️⃣\n" + hebrew), true), (Sample.text("\u{2067}\u{2068}12, שלום\n" + english), false),
                                      (Sample.text("\u{2068}Hello\n" + hebrew), true)] {
            let flow = composer.compose(page(text)), story = flow.stories[0]
            for frame in story.frames {
                let edges = frame.columns.map(\.rect.minX)
                #expect(edges == (isRightToLeft ? edges.sorted(by: >) : edges.sorted()))
                #expect(frame.columns.allSatisfy { column in column.lines.allSatisfy { column.rect.insetBy(dx: -0.1, dy: 0).contains($0.rect) } })
            }
            #expect(story.frames.flatMap(\.columns).allSatisfy { !$0.lines.isEmpty })
            #expect(zip(story.lines, story.lines.dropFirst()).allSatisfy { NSMaxRange($0.range) == $1.range.location })
            expectSame(flow, PageComposer().compose(page(text)), "\(text.string.prefix(20))")
        }
    }

    @Test("Frames of impossible sizes hold all the text or none, and never hang or crash", arguments: [
        (CGSize(width: 0, height: 0), false), (CGSize(width: 0.5, height: 400), false), (CGSize(width: 100, height: 0.5), false),
        (CGSize(width: CGFloat.nan, height: 100), false), (CGSize(width: 100, height: CGFloat.nan), false),
        (CGSize(width: 100, height: CGFloat.infinity), true), (CGSize(width: 1e9, height: 1e9), true),
    ])
    func impossible(size: CGSize, fits: Bool) {
        for columns in [1, 3] {
            let page = PageLayout(size: CGSize(width: 300, height: 300), items: [
                .text(id: "a", frame: CGRect(origin: .zero, size: size), columns: columns, gutter: 0),
                .picture(id: "p", image: UIImage(), frame: CGRect(x: 20, y: 20, width: 50, height: 0),
                         runaround: Runaround(.box, outset: 0)),
            ], stories: [PageStory(id: "s", text: Sample.text(Sample.paragraphs(1)), frames: ["a"])])
            let story = PageComposer().compose(page).stories[0]
            #expect(story.isOverset != fits)
            #expect(story.lines.isEmpty != fits)
        }
    }

    @Test("A page whose boxes are all inside out is set just as it is the right way around", arguments: [(-1, 1), (1, -1), (-1, -1)])
    func insideOut(across: CGFloat, down: CGFloat) {
        var page = Self.awkward
        for index in page.items.indices {
            let box = page.items[index].frame
            page.items[index].frame = CGRect(x: across < 0 ? box.maxX : box.minX, y: down < 0 ? box.maxY : box.minY,
                                             width: box.width * across, height: box.height * down)
        }
        expectSame(PageComposer().compose(page), PageComposer().compose(Self.awkward), "turned inside out")
    }

    @Test("However narrow a column gets, no text is lost to its indents")
    func indentsInNarrowColumns() {
        let text = NSMutableAttributedString(attributedString: Sample.text(Sample.paragraphs(1) + "\n") {
            ($0.headIndent, $0.firstLineHeadIndent, $0.tailIndent) = (40, 60, -40)
        })
        text.append(Sample.text(Sample.paragraphs(1)))
        for width in stride(from: CGFloat(140), through: 20, by: -10) {
            let story = PageComposer().compose(.filled(with: text, width: width, height: 100_000)).stories[0]
            #expect(!story.isOverset && story.lines.map(\.text).joined() == text.string, "\(width) wide")
        }
    }

    @Test("A line with nothing on it is where its words would start", arguments: [
        (.leftToRight, .natural, 12), (.leftToRight, .left, 12), (.leftToRight, .justified, 12), (.leftToRight, .center, 97),
        (.leftToRight, .right, 182), (.rightToLeft, .natural, 188), (.rightToLeft, .left, 18), (.rightToLeft, .justified, 188),
        (.rightToLeft, .center, 103), (.rightToLeft, .right, 188),
    ] as [(NSWritingDirection, NSTextAlignment, CGFloat)])
    func emptyLines(direction: NSWritingDirection, alignment: NSTextAlignment, start: CGFloat) throws {
        let text = Sample.text("One\n\nother") {
            ($0.baseWritingDirection, $0.alignment) = (direction, alignment)
            ($0.firstLineHeadIndent, $0.headIndent, $0.tailIndent) = (12, 12, -18)
        }
        let flow = PageComposer().compose(.filled(with: text, width: 200, height: 300))
        let line = try #require(flow.stories[0].lines.first { $0.text == "\n" })
        #expect(abs(line.rect.minX - start) < 0.05 && line.rect.size.width == 0, "It's at \(line.rect)")
    }

    @Test("Spaces and indents that aren't numbers count as none", arguments: [CGFloat.nan, .infinity, -.infinity])
    func impossibleDistances(distance: CGFloat) {
        func flow(_ change: (NSMutableParagraphStyle) -> Void) -> PageFlow {
            PageComposer().compose(.filled(with: Sample.text(Sample.paragraphs(3), change), width: 300, height: 2000))
        }
        let properties: [ReferenceWritableKeyPath<NSMutableParagraphStyle, CGFloat>] = [
            \.lineSpacing, \.paragraphSpacing, \.paragraphSpacingBefore, \.firstLineHeadIndent, \.headIndent, \.tailIndent,
        ]
        let plain = flow { _ in }
        for property in properties {
            let odd = flow { $0[keyPath: property] = distance }
            #expect(!odd.stories[0].isOverset && odd.differences(from: plain) == [], "\(property)")
        }
        for key in [NSAttributedString.Key.kern, .tracking, .baselineOffset] {
            let text = NSMutableAttributedString(attributedString: Sample.text(Sample.paragraphs(3)))
            text.addAttribute(key, value: distance, range: NSRange(location: 60, length: 9))
            let odd = PageComposer().compose(.filled(with: text, width: 300, height: 2000))
            #expect(!odd.stories[0].isOverset && odd.differences(from: plain) == [], "\(key.rawValue)")
        }
    }

    @Test("Text that doesn't fit can go on elsewhere, whatever has become of the story since")
    func leftOver() throws {
        let text = NSMutableAttributedString(attributedString: Sample.text(Sample.paragraphs(3)))
        text.addAttribute(.foregroundColor, value: UIColor.red, range: NSRange(location: 700, length: 300))
        var page = PageLayout.filled(with: text, width: 200, height: 300)
        let composer = PageComposer(), first = composer.compose(page).stories[0], left = try #require(first.oversetText)
        #expect(try left.isEqual(to: text.attributedSubstring(from: #require(first.oversetRange))))

        page.stories[0].text = Sample.text("Something short")
        #expect(composer.compose(page).stories[0].oversetText == nil)
        #expect(first.oversetText == left)

        let rest = PageComposer().compose(.filled(with: left, width: 200, height: 5000)).stories[0]
        #expect(!rest.isOverset && (first.lines + rest.lines).map(\.text).joined() == text.string)
    }

    @Test("A paragraph that goes on elsewhere isn't indented there again, but those after it are", arguments: [0, 8] as [CGFloat])
    func leftOverIndents(headIndent: CGFloat) throws {
        let text = Sample.text(Sample.paragraphs(3)) { ($0.firstLineHeadIndent, $0.headIndent) = (24, headIndent) }
        let page = PageLayout.filled(with: text, width: 200, height: 300), first = PageComposer().compose(page).stories[0]
        let left = try #require(first.oversetText), rest = PageComposer().compose(.filled(with: left, width: 200, height: 5000))
        let whole = PageComposer().compose(.filled(with: text, width: 200, height: 5000)).stories[0]
        let lines = rest.stories[0].lines, others = whole.lines.dropFirst(first.lines.count)
        let paragraphs = left.string.split(separator: "\n").count
        #expect(paragraphs > 1 && lines.count(where: { $0.rect.minX == 24 }) == paragraphs - 1)
        #expect(lines[0].rect.minX == headIndent)
        #expect(lines.map(\.text) == others.map(\.text) && lines.map(\.rect.minX) == others.map(\.rect.minX))
    }

    @Test("A paragraph runs the same way where it goes on elsewhere, whatever it goes on with", arguments: [
        "זה טקסט ארוך מספיק כדי לגלוש English words, and quite a few of them, in Hebrew that runs from the right וגם זה",
        "This runs from the left, whatever comes next: זה טקסט ארוך מספיק כדי לגלוש על פני כמה שורות and the end",
        "זה טקסט ארוך מספיק 123 456 789 012 345 678 901 234 567 890 123 456 789 012 345 678 901 234 567 890",
    ], [false, true])
    func leftOverDirection(string: String, hasStyle: Bool) throws {
        let text = NSMutableAttributedString(attributedString: Sample.text(string + "\nOne more. " + string))
        if !hasStyle { text.removeAttribute(.paragraphStyle, range: NSRange(location: 0, length: text.length)) }
        let whole = PageComposer().compose(.filled(with: text, width: 200, height: 5000)).stories[0].lines
        for count in 1..<whole.count {
            let height = whole[count - 1].rect.maxY + 0.5
            let first = PageComposer().compose(.filled(with: text, width: 200, height: height)).stories[0]
            let left = try #require(first.oversetText)
            let rest = PageComposer().compose(.filled(with: left, width: 200, height: 5000)).stories[0].lines
            try #require(first.lines.count == count && rest.map(\.text) == whole.dropFirst(count).map(\.text), "after \(count)")
            for (line, other) in zip(rest, whole.dropFirst(count)) {
                #expect(abs(line.rect.minX - other.rect.minX) < 0.05, "“\(line.text)” after \(count)")
            }
        }
    }

    @Test("Only the first of two stories gets a frame they both claim, and frames that aren't on the page are passed over")
    func claims() throws {
        let frame = CGRect(x: 0, y: 0, width: 300, height: 300)
        let page = PageLayout(size: frame.size, items: [.text(id: "a", frame: frame)], stories: [
            PageStory(id: "one", text: Sample.text("One"), frames: ["gone", "a", "a"]),
            PageStory(id: "two", text: Sample.text("Two"), frames: ["a"]),
        ])
        let flow = PageComposer().compose(page)
        #expect(flow[frame: "a"]?.text == "One")
        #expect(flow[story: "one"]?.frames.count == 1)
        #expect(flow[story: "two"]?.oversetRange == NSRange(location: 0, length: 3))
    }
}
