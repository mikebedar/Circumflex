import Testing
import UIKit
import Circumflex

@Suite("A page's items and links")
struct PageLayoutTests {
    /// Frames a to f, with a story in a and b, another in d, and a picture p.
    private let page = PageLayout(size: CGSize(width: 500, height: 500), items: ["a", "b", "c", "d", "e", "f"].map {
        .text($0, frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    } + [.picture("p", Picture(UIImage()), frame: .zero)], stories: [
        Story("one", text: NSAttributedString(string: "One"), frames: ["a", "b"]),
        Story("two", text: NSAttributedString(string: "Two"), frames: ["d"]),
    ])

    @Test("Linking puts a frame at the end of the chain")
    func linkAtEnd() throws {
        var page = page
        try page.link("b", to: "c")
        #expect(page.stories[0].frames == ["a", "b", "c"])
        #expect(page.story(in: "c")?.id == "one")
    }

    @Test("Linking from the middle of a chain puts the frame between the two")
    func linkInMiddle() throws {
        var page = page
        try page.link("a", to: "c")
        #expect(page.stories[0].frames == ["a", "c", "b"])
    }

    @Test("Two empty frames can be linked before there's any text for them")
    func linkEmpty() throws {
        var page = page
        try page.link("e", to: "f")
        let story = try #require(page.story(in: "e"))
        #expect(story.frames == ["e", "f"])
        #expect(story.text.length == 0)
    }

    @Test("A chain of empty frames comes along whole when it's linked to")
    func linkEmptyChain() throws {
        var page = page
        try page.link("e", to: "f")
        try page.link("a", to: "e")
        #expect(page.stories.map(\.id) == ["one", "two"])
        #expect(page.stories[0].frames == ["a", "e", "f", "b"])
    }

    @Test("Links that make no sense are refused, and change nothing", arguments: [
        ("a", "a", PageLayout.LinkError.alreadyLinked("a")),
        ("a", "b", .alreadyLinked("b")),
        ("b", "a", .alreadyLinked("a")),
        ("d", "b", .alreadyLinked("b")),
        ("a", "d", .holdsText("d")),
        ("a", "p", .notATextFrame("p")),
        ("p", "a", .notATextFrame("p")),
        ("a", "nowhere", .notATextFrame("nowhere")),
    ])
    func refused(source: String, target: String, error: PageLayout.LinkError) {
        var changed = page
        #expect(throws: error) { try changed.link(source, to: target) }
        #expect(changed == page)
    }

    @Test("Unlinking leaves the frames that followed empty, ready to be linked again")
    func unlink() throws {
        var page = page
        try page.link("b", to: "c")
        page.unlink(after: "a")
        #expect(page.stories[0].frames == ["a"])
        #expect(page.story(in: "b") == nil && page.story(in: "c") == nil)
        try page.link("a", to: "c")
        #expect(page.stories[0].frames == ["a", "c"])
    }

    @Test("Removing a frame joins the ones on either side of it")
    func removeFrame() throws {
        var page = page
        try page.link("b", to: "c")
        page.remove("b")
        #expect(page["b"] == nil)
        #expect(page.stories[0].frames == ["a", "c"])
    }

    @Test("Items are found, replaced, added and removed by their identifier")
    func subscripting() {
        var page = page
        page["a"]?.frame.size.width = 250
        #expect(page.items[0].frame.width == 250)
        page["new"] = .text("new", frame: .zero)
        #expect(page.items.last?.id == "new")
        page["a"] = nil
        #expect(page["a"] == nil && page.stories[0].frames == ["b"])
        page["nowhere"] = nil
        #expect(page.items.count == 7)
    }

    @Test("So are stories")
    func stories() {
        var page = PageLayout(size: CGSize(width: 100, height: 100), items: [.text("a", frame: .zero), .text("b", frame: .zero)])
        page[story: "s"] = Story("s", text: Sample.text("One"), frames: ["a"])
        #expect(page.stories.count == 1 && page[story: "t"] == nil)
        page[story: "s"]?.text = Sample.text("Two")
        page[story: "s"]?.frames.append("b")
        #expect(page.stories[0].text.string == "Two" && page.story(in: "b") == page[story: "s"])
        page[story: "s"] = nil
        #expect(page.stories == [] && page.items.count == 2)
    }

    @Test("Items move to the front and the back without disturbing the rest")
    func order() {
        var page = page
        page.bringToFront("a")
        page.sendToBack("c")
        #expect(page.items.map(\.id) == ["c", "b", "d", "e", "f", "p", "a"])
    }

    @Test("A story keeps its own copy of its text")
    func ownCopy() {
        let text = NSMutableAttributedString(string: "Before")
        let story = Story("s", text: text, frames: [])
        text.mutableString.setString("After")
        #expect(story.text.string == "Before")
    }

    /// Asked for as many as there are numbers, it would never be done making them.
    @Test("A frame has at least one column, and never more than a hundred", arguments: [
        (Int.min, 1), (-3, 1), (0, 1), (1, 1), (100, 100), (101, 100), (Int.max, 100),
    ])
    func possibleColumns(asked: Int, columns: Int) {
        var frame = TextFrame(columns: asked)
        #expect(frame.columns == columns)
        #expect(frame.columnRects(in: CGSize(width: 300, height: 100)).count == columns)
        frame.columns = 2
        frame.columns = asked
        #expect(frame.columns == columns)
    }

    @Test("Columns share the width that insets and gutters leave", arguments: 1...6)
    func columnRects(columns: Int) {
        let rects = TextFrame(columns: columns, gutter: 10, insets: Edges(top: 1, left: 2, bottom: 3, right: 4))
            .columnRects(in: CGSize(width: 306, height: 104))
        #expect(rects.count == columns)
        #expect(rects.first?.minX == 2)
        #expect(abs((rects.last?.maxX ?? 0) - 302) < 1e-9)
        #expect(rects.allSatisfy { $0.minY == 1 && $0.height == 100 && abs($0.width - rects[0].width) < 1e-9 })
        for (left, right) in zip(rects, rects.dropFirst()) { #expect(abs(right.minX - left.maxX - 10) < 1e-9) }
    }

    @Test("A frame too small for its columns has empty ones, not negative ones")
    func tooSmall() {
        let rects = TextFrame(columns: 4, gutter: 20, insets: 10).columnRects(in: CGSize(width: 30, height: 5))
        #expect(rects.count == 4)
        #expect(rects.allSatisfy { $0.width == 0 && $0.height == 0 })
    }
}

@Suite("Outlines and pictures")
struct OutlineTests {
    @Test("An outline fits whatever rectangle it's drawn in")
    func unitPath() {
        let drawn = CGPath(ellipseIn: CGRect(x: 30, y: 50, width: 40, height: 20), transform: nil)
        let outline = UnitPath(drawn, in: CGRect(x: 10, y: 40, width: 80, height: 40))
        let bounds = outline.cgPath(in: CGRect(x: 0, y: 0, width: 200, height: 200)).boundingBoxOfPath
        #expect(abs(bounds.minX - 50) < 1e-9 && abs(bounds.maxX - 150) < 1e-9)
        #expect(abs(bounds.minY - 50) < 1e-9 && abs(bounds.maxY - 150) < 1e-9)
        #expect(UnitPath(drawn, in: .zero).elements.isEmpty)
    }

    @Test("A picture is scaled into its box", arguments: [
        (Picture.Scaling.fit, CGRect(x: 0, y: 25, width: 100, height: 50)),
        (.fill, CGRect(x: -50, y: 0, width: 200, height: 100)),
        (.stretch, CGRect(x: 0, y: 0, width: 100, height: 100)),
    ])
    func imageRect(scaling: Picture.Scaling, rect: CGRect) {
        let context = CGContext(data: nil, width: 40, height: 20, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        let image = UIImage(cgImage: context!.makeImage()!)
        #expect(Picture(image, scaling: scaling).imageRect(in: CGSize(width: 100, height: 100)) == rect)
    }
}
