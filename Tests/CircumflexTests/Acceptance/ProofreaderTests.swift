import Testing
import UIKit
@testable import Circumflex

/// Every other suite here leaves it to the proofreader to say what's wrong with a page. So it's shown pages with something wrong.
@Suite("The proofreader")
struct ProofreaderTests {
    typealias Kind = Proofreader.Problem.Kind

    /// Two columns with a picture in the middle of the first.
    private static let page = PageLayout.filled(with: Copy.english(420, seed: 7).text, width: 540, height: 400,
                                                PageItem.TextFrame(columns: 2, gutter: 20), under: [picture(outset: 6)])

    private static func picture(outset: CGFloat, rotation: CGFloat = 0, _ path: ClippingPath? = nil) -> PageItem {
        .picture(id: "picture", image: Artwork.photograph.image,
                 frame: CGRect(x: 100, y: 95, width: 60, height: 90), rotation: .radians(rotation), scaling: .stretch,
                 clippingPath: path, runaround: Runaround(path == nil ? .box : .clippingPath, outset: Edges(outset)))
    }

    private func kinds(_ flow: PageFlow, on page: PageLayout = Self.page) -> Set<Kind> {
        Set(Proofreader().problems(in: flow, on: page).map(\.kind))
    }

    @Test("It finds nothing wrong with pages that are set properly")
    func nothingWrong() {
        #expect(kinds(PageComposer().compose(Self.page)) == [])
        var page = Self.page
        page["picture"] = Self.picture(outset: 9, rotation: 0.4, .ellipse)
        #expect(kinds(PageComposer().compose(page), on: page) == [])
    }

    @Test("It notices every kind of mistake", arguments: Kind.allCases)
    func mistakes(kind: Kind) throws {
        let flow = PageComposer().compose(Self.page), lines = flow.stories[0].lines, found: Set<Kind>
        // The first line beside the picture that's in two parts, and an ordinary one above it.
        let split = try #require(lines.indices.dropLast().first { lines[$0].rect.minY == lines[$0 + 1].rect.minY })
        let whole = split - 3
        switch kind {
        case .wrongFrames: found = kinds(flow.with { $0.removeLast() })
        case .lostText: found = kinds(flow.changing { $0.remove(at: whole) })
        case .repeatedText: found = kinds(flow.changing { $0.insert($0[whole].moved(y: 0), at: whole) })
        case .wrongText: found = kinds(flow.changing { $0[whole] = $0[whole].with(text: $0[whole + 1].text) })
        case .outsideColumn: found = kinds(flow.changing { $0[whole] = $0[whole].moved(x: 260.2 - $0[whole].rect.maxX) })
        case .overlap: found = kinds(flow.changing { $0[whole] = $0[whole].moved(y: -0.2) })
        case .unevenLine: found = kinds(flow.changing { $0[split] = $0[split].with(baseline: $0[split].baseline + 0.2) })
        case .tooSmall: found = kinds(flow.changing { $0[whole] = $0[whole].with(width: $0[whole].rect.width - 5) })
        case .tooClose:
            var page = Self.page
            page["picture"] = Self.picture(outset: 7)
            found = kinds(flow, on: page)
        case .brokenWord: found = kinds(flow.changing { $0.give(-5, from: whole) })
        case .hole: found = kinds(flow.changing { lines in
            for index in whole..<split { lines[index] = lines[index].moved(y: 0.3) }
        })
        case .shortLine:
            let line = lines[whole].text as NSString
            let space = line.range(of: " ", options: .backwards, range: NSRange(location: 0, length: line.length - 1))
            found = kinds(flow.changing { $0.give(NSMaxRange(space) - line.length, from: whole) })
        case .misplaced: found = kinds(flow.changing { $0[whole] = $0[whole].moved(x: 0.4) })
        case .stretchedWord:
            var page = Self.page
            page.stories[0].text = Sample.text(page.stories[0].text.string) { $0.alignment = .justified }
            #expect(kinds(PageComposer().compose(page), on: page) == [])
            page.stories[0].wrapping.spreadsLetters = true
            let stretched = PageComposer().compose(page)
            page.stories[0].wrapping.spreadsLetters = false
            found = kinds(stretched, on: page)
        case .overset: found = kinds(flow.with(overset: true) { $0[1] = Array($0[1].dropLast(2)) })
        case .setAgain:
            // Set around the picture as if the text had known of it from the start, which isn't the same as opening for it.
            var page = Self.page
            page["picture"]?.runaround?.side = .left
            let around = PageComposer().compose(page)
            page["picture"]?.runaround?.behavior = .makeRoom
            #expect(kinds(PageComposer().compose(page), on: page) == [])
            found = kinds(around, on: page)
        }
        #expect(found.contains(kind), "it only found \(found.map(\.rawValue).sorted())")
    }

    @Test("It can tell text that follows an outline from text that follows another", arguments: [
        (.ellipse, 0, nil, 0), (nil, 0, .ellipse, 0), (.ellipse, 0.4, .ellipse, 0.5),
        (.path(.polygon([.zero, CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1)])), 0, .path(.triangle), 0),
    ] as [(ClippingPath?, CGFloat, ClippingPath?, CGFloat)])
    func otherOutlines(path: ClippingPath?, rotation: CGFloat, other: ClippingPath?, otherRotation: CGFloat) {
        var page = Self.page
        page["picture"] = Self.picture(outset: 6, rotation: rotation, path)
        let flow = PageComposer().compose(page)
        #expect(kinds(flow, on: page) == [])
        page["picture"] = Self.picture(outset: 6, rotation: otherRotation, other)
        let found = kinds(flow, on: page)
        #expect(!found.isDisjoint(with: [.tooClose, .shortLine, .hole, .misplaced]),
                "it only found \(found.map(\.rawValue).sorted())")
    }

    @Test("It sees all of an outline in which a line goes somewhere and comes straight back, but not the line itself",
          arguments: UnitPath.doubledBack)
    func doubledBack(corners: [CGPoint], line: [CGPoint]) {
        let box = CGRect(x: 0, y: 0, width: 200, height: 100), path = UnitPath.polygon(corners).cgPath(in: box)
        let outline = KeepOut.Outline(path, hasHoles: true)
        let missed = (0..<2000).map { CGPoint(x: CGFloat($0 % 50) * 4 + 1.31, y: CGFloat($0 / 50) * 2.5 + 0.77) }
            .filter { path.contains($0, using: .winding) != outline.contains($0) }
        #expect(missed == [])
        let along = stride(from: line[0].x, to: line[1].x, by: 0.005).map { CGPoint(x: $0 * box.width, y: line[0].y * box.height) }
        #expect(along.count > 20 && along.filter(outline.contains) == [])
    }

    @Test("It notices a story that starts on the wrong side", arguments: ["Hello there", "שלום עולם"])
    func wrongSide(words: String) {
        func page(_ direction: NSWritingDirection) -> PageLayout {
            let text = Sample.text(String(repeating: words + " ", count: 150)) { $0.baseWritingDirection = direction }
            return .filled(with: text, width: 400, height: 150, PageItem.TextFrame(columns: 2))
        }
        let other = PageComposer().compose(page(words.hasPrefix("H") ? .rightToLeft : .leftToRight))
        #expect(kinds(PageComposer().compose(page(.natural)), on: page(.natural)) == [])
        #expect(kinds(other, on: page(.natural)) == [.wrongFrames])
    }

    @Test("A picture that's too wide may stick out at the end of its line, and a tab by itself has to be on the right one",
          arguments: ["Hello", "שלום"])
    func tooWide(word: String) throws {
        let picture = NSTextAttachment(), text = NSMutableAttributedString(attributedString: Sample.text(word + "\n"))
        picture.bounds = CGRect(x: 0, y: 0, width: 120, height: 30)
        text.append(NSAttributedString(attachment: picture))
        text.append(Sample.text(word + "\n\t\n" + word))
        let page = PageLayout.filled(with: text, width: 40, height: 300), flow = PageComposer().compose(page)
        try #require(flow.stories[0].lines.map(\.text) == [word + "\n", "\u{FFFC}", word + "\n", "\t\n", word])
        #expect(kinds(flow, on: page) == [])
        for x in [-0.4, 0.4] {
            #expect(kinds(flow.changing { $0[1] = $0[1].moved(x: x) }, on: page).contains(.outsideColumn))
        }
        #expect(kinds(flow.changing { for index in 3...4 { $0[index] = $0[index].moved(y: 0.4) } }, on: page) == [.hole])
    }

    @Test("It notices text that stays where it was when the picture has gone, or has gone behind it")
    func pictureGone() {
        let flow = PageComposer().compose(Self.page)
        var page = Self.page
        page.sendToBack("picture")
        #expect(!kinds(flow, on: page).isDisjoint(with: [.shortLine, .hole]))
        page.remove("picture")
        #expect(!kinds(flow, on: page).isDisjoint(with: [.shortLine, .hole]))
    }
}

// MARK: Making mistakes

private extension PageFlow {
    /// The same flow with the lines of each column of its only frame changed.
    func with(overset isRest: Bool = false, _ change: (inout [[LineFlow]]) -> Void) -> PageFlow {
        let story = stories[0], frame = story.frames[0]
        var lines = frame.columns.map(\.lines)
        change(&lines)
        let columns = zip(frame.columns, lines).map { ColumnFlow(rect: $0.rect, lines: $1) }
        var overset = story.oversetRange
        if isRest, let end = overset.map(NSMaxRange) ?? story.lines.last.map({ NSMaxRange($0.range) }) {
            let start = lines.last?.last.map { NSMaxRange($0.range) } ?? 0
            overset = NSRange(location: start, length: end - start)
        }
        let changed = StoryFlow(id: story.id, frames: [FrameFlow(id: frame.id, columns: columns)], oversetRange: overset,
                                text: story.text)
        return PageFlow(stories: [changed])
    }

    /// The same flow with the lines of its first column changed.
    func changing(_ change: (inout [LineFlow]) -> Void) -> PageFlow { with { change(&$0[0]) } }
}

private extension [LineFlow] {
    /// Moves the text at the end of a line to the start of the next: `length` characters, counted back from its end.
    mutating func give(_ length: Int, from index: Int) {
        let line = self[index], next = self[index + 1], text = line.text as NSString, kept = text.length + length
        self[index] = line.with(text: text.substring(to: kept), range: NSRange(location: line.range.location, length: kept))
        self[index + 1] = next.with(text: text.substring(from: kept) + next.text,
                                    range: NSRange(location: line.range.location + kept, length: next.range.length - length))
    }
}

private extension LineFlow {
    func moved(x: CGFloat = 0, y: CGFloat = 0) -> LineFlow {
        LineFlow(rect: rect.offsetBy(dx: x, dy: y), baseline: baseline + y, range: range, text: text,
                 endsInHyphen: endsInHyphen, words: words, fragment: fragment, layout: layout)
    }

    func with(text: String? = nil, range: NSRange? = nil, width: CGFloat? = nil, baseline: CGFloat? = nil) -> LineFlow {
        LineFlow(rect: CGRect(x: rect.minX, y: rect.minY, width: width ?? rect.width, height: rect.height),
                 baseline: baseline ?? self.baseline, range: range ?? self.range, text: text ?? self.text,
                 endsInHyphen: endsInHyphen, words: words, fragment: fragment, layout: layout)
    }
}
