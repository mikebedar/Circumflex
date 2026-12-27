import SwiftUI
import Testing
import UIKit
@testable import Circumflex

@Suite("Type that's as large as it can be")
struct TypeFitterTests {
    private static let words = Sample.paragraphs(3, sentences: 5).split(whereSeparator: \.isWhitespace)

    private static func text(_ count: Int) -> NSAttributedString {
        Sample.text(words[..<count].joined(separator: " "), font: .systemFont(ofSize: 20))
    }

    /// A circle with a text in it.
    private static func page(_ text: NSAttributedString, _ size: CGFloat = 300,
                             _ scaling: ClosedRange<CGFloat> = 0.3...6) -> PageLayout {
        let frame = CGRect(x: 0, y: 0, width: size, height: size), circle = CGPath(ellipseIn: frame, transform: nil)
        return PageLayout(size: frame.size, items: [.text(id: "text", frame: frame, shape: UnitPath(circle, in: frame))],
                          stories: [PageStory(id: "story", text: text, frames: ["text"], scaling: scaling)])
    }

    /// The page with its text written this many times as large in the first place.
    private static func written(_ page: PageLayout, _ scale: CGFloat) -> PageLayout {
        var page = page
        for index in page.stories.indices {
            page.stories[index].text = page.stories[index].text.scaled(by: scale)
            page.stories[index].scaling = 1...1
        }
        return page
    }

    @Test("However much text there is, it fills the circle, and a little larger it would be too much",
          arguments: [1, 4, 12, 30, 80, 200])
    func fills(count: Int) throws {
        let page = Self.page(Self.text(count)), flow = PageComposer().compose(page).stories[0], scale = try #require(flow.scale)
        #expect(!flow.isOverset && (scale == 6 || PageComposer().compose(Self.written(page, scale * 1.016)).stories[0].isOverset))
    }

    @Test("It's set just as if it had been written in that size", arguments: seeds(1...16))
    func likeWritten(seed: UInt64) throws {
        var random = Seeded(seed)
        var page = PageScript(random.pick([.columns, .links, .text, .pages, .everything]), seed: seed, steps: 0).page
        for index in page.stories.indices { page.stories[index].scaling = 0.4...2.5 }
        let flow = PageComposer().compose(page)
        for (index, story) in flow.stories.enumerated() {
            guard let scale = story.scale else { continue }
            var alone = page
            alone.stories = [page.stories[index]]
            // What follows the lines of another text depends on that one as well.
            guard !page.items.contains(where: { $0.runaround?.shape == .lines }) else { continue }
            let same = PageComposer().compose(Self.written(alone, scale))
            #expect(PageFlow(stories: [story]).looksLike(same), "\(story.id) at \(scale)")
            #expect(!story.isOverset || abs(scale - 0.4) < 0.0001)
            let larger = PageComposer().compose(Self.written(alone, scale * 1.016)).stories[0]
            #expect(larger.isOverset || abs(scale - 2.5) < 0.0001)
        }
    }

    @Test("While a text is being written its size changes a few times and only gets smaller")
    func written() throws {
        let composer = PageComposer()
        func scale(_ count: Int, _ size: CGFloat = 300) -> CGFloat? {
            let flow = composer.compose(Self.page(Self.text(count), size, 0.5...2)).stories[0]
            #expect(!flow.isOverset)
            return flow.scale
        }
        let sizes = (1...120).compactMap { scale($0) }, last = try #require(sizes.last)
        #expect(sizes == sizes.sorted(by: >) && Set(sizes).count > 4 && Set(sizes).count < 14, "\(Set(sizes).sorted())")
        // A little more room makes no difference to it, but a lot does. The text can get shorter again as well.
        #expect(scale(120, 312) == last && scale(119, 312) == last)
        #expect(try #require(scale(119, 450)) > last * 1.2)
        _ = scale(120)
        #expect(try #require(scale(40)) > last * 1.3)
        // After more than a few words it's as large as it can be, and so is a text that has nothing to do with it.
        for count in [46, 60, 48] {
            let page = Self.page(Self.text(count), 300, 0.5...2)
            #expect(scale(count) == PageComposer().compose(page).stories[0].scale, "\(count)")
        }
        let other = Self.page(Sample.text("Ready when you are.", font: .systemFont(ofSize: 20)), 300, 0.5...6)
        #expect(composer.compose(other).stories[0].scale == PageComposer().compose(other).stories[0].scale)
    }

    @Test("While a text is being written in a circle that breathes, its size doesn't jump to and fro", arguments: [1.2, 1.7, 4])
    func writtenInMotion(largest: CGFloat) {
        let composer = PageComposer()
        let sizes = (30...240).compactMap { step in
            composer.compose(Self.page(Self.text(step / 4), 300 + 10 * sin(CGFloat(step) / 6), 0.5...largest)).stories[0].scale
        }
        let changes = zip(sizes, sizes.dropFirst()).filter { $0 != $1 }
        #expect(changes.count < 10 && changes.allSatisfy { $0 > $1 }, "\(changes)")
    }

    @Test("Once its frames get much larger or smaller instead of its text, type goes along with them step by step",
          arguments: [1.2, 0.8])
    func resized(growth: CGFloat) throws {
        let composer = PageComposer()
        for count in 1...61 { _ = composer.compose(Self.page(Self.text(count), 300, 0.3...4)) }
        var differences: [CGFloat] = []
        for step in 0...40 {
            // It's as in an animation that has the circle get larger or smaller by a little with every frame.
            let page = Self.page(Self.text(61), 300 * pow(growth, CGFloat(step) / 10), 0.3...4)
            let scale = try #require(composer.compose(page).stories[0].scale)
            differences.append(try #require(PageComposer().compose(page).stories[0].scale) / scale)
        }
        #expect(differences[0] > 1.01, "It has kept no room for more words")
        #expect(differences.suffix(32).allSatisfy { $0 == 1 }, "\(differences)")
    }

    @Test("Whoever asks where the text went hears of the text as it's written")
    func asWritten() throws {
        let page = Self.page(Self.text(200), 100, 0.9...3), flow = PageComposer().compose(page).stories[0]
        let rest = try #require(flow.oversetText), text = page.stories[0].text
        #expect(flow.scale == 0.9 && flow.text === text)
        #expect(rest.isEqual(to: text.attributedSubstring(from: try #require(flow.oversetRange))))
    }

    @Test("Everything that goes by the size of the type gets larger with it")
    func scaling() throws {
        let style = NSMutableParagraphStyle(), shadow = NSShadow()
        (style.lineSpacing, style.headIndent, style.paragraphSpacing, style.alignment) = (4, 10, 6, .justified)
        style.tabStops = [NSTextTab(textAlignment: .right, location: 30)]
        (shadow.shadowOffset, shadow.shadowBlurRadius) = (CGSize(width: 0, height: 2), 4)
        let text = NSAttributedString(string: "One\ttwo", attributes: [
            .font: UIFont(name: "Georgia-Bold", size: 20)!, .paragraphStyle: style, .kern: 1, .baselineOffset: 2, .shadow: shadow,
            .foregroundColor: UIColor.red,
        ])
        let scaled = text.scaled(by: 1.5), looks = scaled.attributes(at: 0, effectiveRange: nil)
        let font = try #require(looks[.font] as? UIFont), other = try #require(looks[.paragraphStyle] as? NSParagraphStyle)
        #expect(font.fontName == "Georgia-Bold" && font.pointSize == 30)
        #expect(other.lineSpacing == 6 && other.headIndent == 15 && other.paragraphSpacing == 9 && other.alignment == .justified)
        #expect(other.tabStops.map(\.location) == [45] && other.tabStops.map(\.alignment) == [.right])
        #expect(looks[.kern] as? Double == 1.5 && looks[.baselineOffset] as? Double == 3)
        #expect(looks[.foregroundColor] as? UIColor == .red)
        let larger = try #require(looks[.shadow] as? NSShadow)
        #expect(larger.shadowOffset.height == 3 && larger.shadowBlurRadius == 6 && shadow.shadowBlurRadius == 4)
        #expect(scaled.string == text.string && text.scaled(by: 1) === text)
        // What doesn't say what it looks like is as large as TextKit would make it.
        let plain = Self.page(NSAttributedString(string: "One\ttwo"), 300, 2...2), flow = PageComposer().compose(plain).stories[0]
        let usual = PageComposer().compose(Self.page(NSAttributedString(string: "One\ttwo"), 600, 1...1)).stories[0]
        #expect(abs(flow.lines[0].rect.width - 2 * usual.lines[0].rect.width) < 0.5)
    }

    @Test("Pictures in the text get larger with it", arguments: [false, true])
    @MainActor func pictures(isFitted: Bool) throws {
        let picture = isFitted ? FittingPicture(CGSize(width: 900, height: 600)) : NSTextAttachment()
        if !isFitted {
            picture.image = FittingPicture(CGSize(width: 40, height: 30)).image
            picture.bounds = CGRect(x: 0, y: -5, width: 40, height: 30)
        }
        picture.accessibilityLabel = "a pear"
        let text = NSMutableAttributedString(attributedString: Sample.text("One ", font: .systemFont(ofSize: 10)))
        text.append(NSAttributedString(attachment: picture))
        func page(_ scale: CGFloat) -> PageLayout {
            var page = PageLayout.filled(with: text, width: 200, height: 600)
            page.stories[0].scaling = scale...scale
            return page
        }
        let composer = PageComposer(), frame = composer.compose(page(2)).stories[0].frames[0], line = try #require(frame.lines.last)
        #expect(frame.spokenText.hasSuffix("a pear"))
        if isFitted {
            // It fits itself to its line, however large the type around it is.
            #expect(abs(line.rect.width - 200) < 0.1 && line.rect.height > 133)
        } else {
            #expect(abs(line.rect.width - 80 - Sample.text("One ", font: .systemFont(ofSize: 20)).size().width) < 0.5)
            #expect(abs(line.rect.height - 60) < 4)
            // The app can make it another size without there being another text.
            picture.bounds.size.width = 60
            #expect(abs(composer.compose(page(2)).stories[0].lines[0].rect.width - line.rect.width - 40) < 0.5)
        }
    }

    @Test("No range of sizes makes any trouble", arguments: [
        0...0, -3...0, 0...1, 1...1, 5...5, 0...CGFloat.infinity, 1...CGFloat.greatestFiniteMagnitude, 0.999...1,
    ])
    func senseless(scaling: ClosedRange<CGFloat>) {
        for text in [NSAttributedString(), Self.text(1), Self.text(30)] {
            for size in [300, 1, 0] as [CGFloat] {
                let flow = PageComposer().compose(Self.page(text, size, scaling)).stories[0]
                #expect(flow.oversetRange != NSRange(location: 0, length: 0))
                #expect((flow.lines.map(\.range.length).reduce(0, +)) + (flow.oversetRange?.length ?? 0) == text.length)
            }
        }
    }

    @Test("Text in a frame that has a height fills it, and a frame that's as tall as its text has it as it's written")
    @MainActor func views() throws {
        func scale(@ViewBuilder _ screen: (TextFlow<TextFlowFrame>) -> some View) throws -> CGFloat? {
            var flow: StoryFlow?
            let screen = screen(TextFlow(Self.text(12)) { TextFlowFrame() }.scalesText(0.5...8).onFlowChange { flow = $0 })
            _ = Stage { screen }
            return try #require(flow).scale
        }
        #expect(try #require(scale { $0 }) > 2)
        #expect(try scale { text in ScrollView { text } } == 1)
        #expect(try #require(scale { text in ScrollView { text.frame(height: 300) } }) > 2)
        #expect(try scale { $0.fixedSize(horizontal: false, vertical: true) } == 1)
    }
}

private extension StoryFlow {
    /// How many times as large as it's written the text is set, or `nil` if none of it is.
    var scale: CGFloat? {
        guard let line = lines.first(where: { $0.range.length > 0 }) else { return nil }
        let set = line.fragment.attributedString.attribute(.font, at: 0, effectiveRange: nil) as? UIFont
        // The line's own text begins where the paragraph does.
        let start = line.range.location - line.fragment.characterRange.location
        let written = text.attribute(.font, at: start, effectiveRange: nil) as? UIFont
        return (set?.pointSize ?? 12) / (written?.pointSize ?? 12)
    }
}
