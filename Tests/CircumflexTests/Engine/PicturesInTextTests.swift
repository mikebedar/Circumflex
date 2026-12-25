import ImageIO
import Testing
import UIKit
import UniformTypeIdentifiers
@testable import Circumflex

/// A picture in the text that's never wider than its line, which is what people make their own kind of attachment for.
final class FittingPicture: NSTextAttachment {
    convenience init(_ size: CGSize) {
        self.init(data: nil, ofType: nil)
        image = UIGraphicsImageRenderer(size: size).image {
            UIColor.gray.setFill()
            $0.fill(CGRect(origin: .zero, size: size))
        }
    }

    override func attachmentBounds(
        for attributes: [NSAttributedString.Key: Any], location: any NSTextLocation, textContainer: NSTextContainer?,
        proposedLineFragment line: CGRect, position: CGPoint
    ) -> CGRect {
        guard let size = image?.size, size.width > 0 else { return .zero }
        let width = min(size.width, line.width)
        return CGRect(x: 0, y: 0, width: width, height: width * size.height / size.width)
    }
}

@Suite("Pictures in the text")
struct PicturesInTextTests {
    private static func story(_ picture: NSTextAttachment,
                              _ change: (NSMutableParagraphStyle) -> Void = { _ in }) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: Sample.text("Before the picture.\n"))
        let style = NSMutableParagraphStyle(), line = NSMutableAttributedString(attachment: picture)
        change(style)
        line.append(NSAttributedString(string: "\n"))
        line.addAttributes([.font: Sample.georgia, .paragraphStyle: style], range: NSRange(location: 0, length: line.length))
        text.append(line)
        text.append(Sample.text("After the picture."))
        return text
    }

    @Test("A picture that fits itself to its line gets as much room as TextKit gives it", arguments: [
        CGSize(width: 900, height: 600), CGSize(width: 400, height: 300), CGSize(width: 200, height: 100),
    ])
    func fitting(size: CGSize) {
        let text = Self.story(FittingPicture(size))
        let story = PageComposer().compose(.filled(with: text, width: 300, height: 500)).stories[0]
        #expect(!story.isOverset)
        let plain = PlainTextKit.lines(of: text, width: 300), lines = story.lines
        #expect(lines.count == plain.count && zip(lines, plain).allSatisfy { abs($0.rect.height - $1.rect.height) < 0.1 })
    }

    @Test("It's fitted to the column that it turns out to go in, and to the indents it has there")
    func anotherColumn() throws {
        var page = PageLayout(size: CGSize(width: 600, height: 400), items: [
            .text(id: "wide", frame: CGRect(x: 0, y: 0, width: 300, height: 100)),
            .text(id: "narrow", frame: CGRect(x: 320, y: 0, width: 150, height: 300)),
        ])
        // As wide as the first frame it's 200 points tall, so it doesn't fit in there.
        let text = Self.story(FittingPicture(CGSize(width: 900, height: 600))) { $0.firstLineHeadIndent = 20; $0.tailIndent = -10 }
        page.stories = [PageStory(id: "s", text: text, frames: ["wide", "narrow"])]
        let composer = PageComposer(), lines = composer.compose(page).stories[0].lines
        #expect(lines.count == 3 && lines[0].rect.width < 150)
        #expect(abs(lines[1].rect.minX - 20) < 0.1 && abs(lines[1].rect.width - 120) < 0.1)
        #expect(lines[1].rect.height >= 80 && lines[1].rect.height < 90)

        page["wide"]?.frame.size.height = 300
        let moved = composer.compose(page)
        let first = try #require(moved[frame: "wide"]).lines
        #expect(first.count == 3 && abs(first[1].rect.width - 270) < 0.1 && first[1].rect.height >= 180)
        #expect(moved.differences(from: PageComposer().compose(page)) == [])
    }

    @Test("Text with a picture in it can lose its frame and get it back")
    func withoutFrame() {
        let text = NSMutableAttributedString(attachment: Self.picture(0)), composer = PageComposer()
        text.append(Sample.text(" is what it starts with."))
        let page = PageLayout.filled(with: text, width: 300, height: 500), before = composer.compose(page)
        var empty = page
        empty.items = []
        let without = composer.compose(empty).stories[0]
        #expect(without.lines.isEmpty && without.oversetRange == NSRange(location: 0, length: text.length))
        #expect(composer.compose(page).looksLike(before))
    }

    @Test("A picture that's wider than its column takes none of the text away")
    func tooWide() throws {
        let image = try #require(FittingPicture(CGSize(width: 320, height: 200)).image)
        let text = Self.story(NSTextAttachment(image: image))
        let story = PageComposer().compose(.filled(with: text, width: 300, height: 500)).stories[0]
        #expect(!story.isOverset && story.lines.count == 3)
        #expect(story.lines[1].rect.height >= 200 && story.lines[2].rect.minY >= story.lines[1].rect.maxY - 0.1)
    }

    /// A picture in the text that would be 900 points wide if its line were, one that's made smaller than its image, and a small
    /// one.
    private static func picture(_ kind: Int) -> NSTextAttachment {
        guard kind > 0 else { return FittingPicture(CGSize(width: 900, height: 600)) }
        let picture = NSTextAttachment()
        picture.image = FittingPicture(kind == 1 ? CGSize(width: 900, height: 600) : CGSize(width: 140, height: 90)).image
        if kind == 1 { picture.bounds = CGRect(x: 0, y: -5, width: 150, height: 100) }
        return picture
    }

    @Test("A picture is drawn just where TextKit draws it, and just as large", arguments: 0...2, [
        NSTextAlignment.natural, .center, .right,
    ])
    @MainActor func drawing(kind: Int, alignment: NSTextAlignment) throws {
        let text = Self.story(Self.picture(kind)) { $0.alignment = alignment }
        let page = PageLayout.filled(with: text, width: 200, height: 300)
        let wanted = Ink(page.size) { context in
            let storage = NSTextContentStorage(), manager = NSTextLayoutManager()
            let container = NSTextContainer(size: CGSize(width: 200, height: 0))
            container.lineFragmentPadding = 0
            storage.addTextLayoutManager(manager)
            manager.textContainer = container
            storage.attributedString = text
            UIGraphicsPushContext(context)
            manager.enumerateTextLayoutFragments(from: nil, options: .ensuresLayout) { layout in
                layout.draw(at: layout.layoutFragmentFrame.origin, in: context)
                return true
            }
            UIGraphicsPopContext()
        }
        #expect(Ink.text(of: page, PageComposer().compose(page)).difference(from: wanted).amount < 0.1)

        // No other line comes this far. On a canvas a line's baseline is on a whole pixel, so everything can be up to one off.
        let right = CGRect(x: 120, y: 0, width: 80, height: 300), canvas = CanvasSample(page)
        let picture = try #require(wanted.bounds(in: right))
        let shown = try #require(Ink(page.size) { canvas.canvas.layer.render(in: $0) }.bounds(in: right))
        #expect(picture.height >= 80 && abs(shown.maxX - picture.maxX) <= 0.5)
        #expect(abs(shown.minY - picture.minY) <= 0.5 && abs(shown.maxY - picture.maxY) <= 0.5)
    }

    @Test("Read aloud, a picture is what it's called, if it's called anything, and hyphens that nobody sees aren't there")
    @MainActor func spoken() throws {
        let named = FittingPicture(CGSize(width: 900, height: 20)), alsoNamed = Self.picture(2), unnamed = Self.picture(2)
        named.accessibilityLabel = "A long rule"
        alsoNamed.image?.accessibilityLabel = "a pear"
        let text = NSMutableAttributedString(attributedString: Sample.text("Take a por\u{AD}trait of , not of .\n"))
        text.insert(NSAttributedString(attachment: unnamed), at: 29)
        text.insert(NSAttributedString(attachment: alsoNamed), at: 20)
        text.append(NSAttributedString(attachment: named))
        let story = PageComposer().compose(.filled(with: text, width: 300, height: 500)).stories[0], frame = story.frames[0]
        #expect(!story.isOverset && frame.text == text.string)
        #expect(frame.spokenText == "Take a portrait of a pear, not of .\nA long rule")
    }

    /// A red dot with a name, as large as it's wanted.
    private static func genmoji(_ name: String) throws -> NSAdaptiveImageGlyph {
        let data = NSMutableData(), sizes: [CGFloat] = [40, 64, 96, 160, 320]
        let type = UTType.heic.identifier as CFString
        let destination = try #require(CGImageDestinationCreateWithData(data, type, sizes.count, nil))
        let about = [kCGImagePropertyTIFFDictionary: [
            kCGImagePropertyTIFFDocumentName: UUID().uuidString, kCGImagePropertyTIFFImageDescription: name,
        ]]
        for size in sizes {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.preferredRange = .standard
            let image = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format).image {
                UIColor.red.setFill()
                $0.cgContext.fillEllipse(in: CGRect(x: 0, y: 0, width: size, height: size))
            }
            try CGImageDestinationAddImage(destination, #require(image.cgImage), about as CFDictionary)
        }
        #expect(CGImageDestinationFinalize(destination))
        return NSAdaptiveImageGlyph(imageContent: data as Data)
    }

    @Test("Genmoji have a place in the text, are drawn in it, and are read aloud by their name")
    @MainActor func genmoji() throws {
        let attributes: [NSAttributedString.Key: Any] = [.font: Sample.georgia]
        let text = NSMutableAttributedString(string: "One  and  another.", attributes: attributes)
        for (offset, name) in [(9, "a pear"), (4, "a red dot")] {
            text.insert(try NSAttributedString(adaptiveImageGlyph: Self.genmoji(name), attributes: attributes), at: offset)
        }
        let page = PageLayout.filled(with: text, width: 300, height: 100), flow = PageComposer().compose(page)
        let without = PageComposer().compose(.filled(with: Sample.text("One  and  another."), width: 300, height: 100))
        #expect(flow.stories[0].lines.count == 1 && flow.stories[0].frames[0].spokenText == "One a red dot and a pear another.")
        #expect(flow.stories[0].lines[0].rect.width > without.stories[0].lines[0].rect.width + 20)
        let pixels = try #require(Render.text(of: page, flow).dataProvider?.data as Data?)
        let red = stride(from: 0, to: pixels.count, by: 4).count { pixels[$0] > 200 && max(pixels[$0 + 1], pixels[$0 + 2]) < 60 }
        #expect(red > 300)
    }

    @Test("Text and the pictures in it stay clear of a picture on the page")
    func besideAnother() {
        let text = Self.story(FittingPicture(CGSize(width: 900, height: 300)))
        let page = PageLayout.filled(with: text, width: 300, height: 500, under: [
            .picture(id: "p", image: UIImage(), frame: CGRect(x: 200, y: 0, width: 100, height: 60),
                     runaround: Runaround(.box, outset: 0)),
        ])
        let story = PageComposer().compose(page).stories[0]
        #expect(!story.isOverset && story.lines.count == 3)
        #expect(story.lines[1].rect.minY >= 60 - 0.1 && abs(story.lines[1].rect.width - 300) < 0.1)
    }
}
