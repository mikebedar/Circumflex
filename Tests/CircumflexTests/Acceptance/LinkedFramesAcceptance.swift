import Testing
import UIKit
@testable import Circumflex

/// Text that one frame has no room for carries on in the frame it's linked to.
@Suite("Linked text frames")
struct LinkedFramesAcceptance {
    private static var words: NSAttributedString {
        Copy([.init(.headline, 5), .init(.english, 120), .init(.justified, 90), .init(.english, 100, seed: 4)]).text
    }

    /// Frames a to e and a picture, and one story that's in `chain`. The frames read from right to left and up the page, so that
    /// nothing is in the right order by accident.
    private static func page(_ chain: [PageItem.ID], _ text: NSAttributedString = words) -> PageLayout {
        var items = ["a", "b", "c", "d", "e"].enumerated().map { index, id in
            let step = CGFloat(index)
            return PageItem.text(id: id,
                                 frame: CGRect(x: 560 - 140 * step, y: 200 - 40 * step, width: 130, height: 180 + 10 * step))
        }
        items.append(.picture(id: "picture", image: Artwork.photograph.image, frame: CGRect(x: 0, y: 450, width: 40, height: 40)))
        return PageLayout(size: CGSize(width: 700, height: 500), items: items,
                          stories: [PageStory(id: "story", text: text, frames: chain)])
    }

    /// Sets a page with a composer that's been used, and checks it against every rule and against one that hasn't been.
    private static func compose(_ page: PageLayout, _ composer: PageComposer, _ comment: String = "",
                                sourceLocation: SourceLocation = #_sourceLocation) -> PageFlow {
        let problems = PageScript.complaints(about: page, composer, Proofreader())
        #expect(problems.isEmpty, "\(comment): \(problems.first?.description ?? "")", sourceLocation: sourceLocation)
        return composer.compose(page)
    }

    /// The text in each of some frames.
    private static func texts(_ flow: PageFlow, _ frames: [PageItem.ID]) -> [String] {
        frames.map { flow[frame: $0]?.text ?? "" }
    }

    @Test("Making the first frame smaller pushes text on to the next, and making it larger pulls it back")
    func pushAndPull() throws {
        let composer = PageComposer(), heights = Array(stride(from: CGFloat(330), through: 0, by: -15))
        func page(_ height: CGFloat) -> PageLayout {
            var page = Self.page(["a", "b", "c", "d"])
            page["a"]?.frame.size.height = height
            return page
        }
        var shrinking: [CGFloat: PageFlow] = [:], held = Int.max
        for height in heights {
            let flow = Self.compose(page(height), composer, "\(height) tall"), count = Self.texts(flow, ["a"])[0].utf16.count
            #expect(try count <= held && flow.range(in: "b").location == count, "\(height) tall")
            let rest = flow.stories[0].oversetRange.map { (Self.words.string as NSString).substring(with: $0) } ?? ""
            #expect((Self.texts(flow, ["a", "b", "c", "d"]) + [rest]).joined() == Self.words.string)
            held = count
            shrinking[height] = flow
        }
        #expect(held == 0)
        for height in heights.reversed() {
            #expect(composer.compose(page(height)).differences(from: shrinking[height]!).isEmpty, "back to \(height)")
        }
    }

    @Test("Overset text appears when another frame is linked on, and nothing before it moves")
    func linkOn() throws {
        let composer = PageComposer()
        var page = Self.page(["a"])
        let before = Self.compose(page, composer), left = try #require(before.stories[0].oversetRange)
        try page.link("a", to: "c")
        let after = Self.compose(page, composer)
        #expect(after[frame: "a"]?.lines.map(\.rect) == before[frame: "a"]?.lines.map(\.rect))
        #expect(try after.range(in: "a") == before.range(in: "a") && after.range(in: "c").location == left.location)
        #expect(after[frame: "b"] == nil, "nothing is linked to it")
    }

    @Test("A frame that's linked into the middle of a chain gets the text that comes next, and the rest moves on")
    func insert() throws {
        let composer = PageComposer()
        var page = Self.page(["a", "c"])
        let before = Self.compose(page, composer)
        try page.link("a", to: "b")
        let after = Self.compose(page, composer)
        #expect(after.stories[0].frames.map(\.id) == ["a", "b", "c"])
        #expect(try after.range(in: "a") == before.range(in: "a"))
        #expect(try after.range(in: "b").location == before.range(in: "c").location)
        #expect(try after.range(in: "c").location == NSMaxRange(after.range(in: "b")))
        // A chain of empty frames comes along whole.
        try page.link("d", to: "e")
        try page.link("b", to: "d")
        #expect(Self.compose(page, composer).stories[0].frames.map(\.id) == ["a", "b", "d", "e", "c"])
    }

    @Test("Unlinking leaves the text that followed overset, and linking again puts it back exactly")
    func unlink() throws {
        let composer = PageComposer()
        var page = Self.page(["a", "b", "c", "d"])
        let before = Self.compose(page, composer)
        page.unlink(after: "b")
        let after = Self.compose(page, composer)
        #expect(try after.stories[0].oversetRange?.location == before.range(in: "c").location && after.stories[0].isOverset)
        #expect(after[frame: "c"] == nil && after[frame: "d"] == nil)
        try page.link("b", to: "c")
        try page.link("c", to: "d")
        #expect(Self.compose(page, composer).differences(from: before).isEmpty)
    }

    @Test("Taking a frame out of the middle of a chain loses none of its text")
    func remove() throws {
        let composer = PageComposer()
        var page = Self.page(["a", "b", "c", "d"], Copy.english(80).text)
        let before = Self.compose(page, composer)
        #expect(!before.stories[0].isOverset && before[frame: "b"]?.lines.count ?? 0 > 5)
        page.remove("b")
        let after = Self.compose(page, composer)
        #expect(try !after.stories[0].isOverset && after.range(in: "c").location == before.range(in: "b").location)
        #expect(Self.texts(after, ["a", "c", "d"]).joined() == Self.texts(before, ["a", "b", "c", "d"]).joined())
    }

    @Test("A link that's refused says why, and can be made once that's put right")
    func refused() throws {
        let composer = PageComposer()
        var page = Self.page(["a", "b"])
        page.stories.append(PageStory(id: "other", text: Sample.text("In the way."), frames: ["c"]))
        let before = Self.compose(page, composer), left = try #require(before.stories[0].oversetRange)
        #expect(throws: PageLayout.LinkError.notATextFrame("picture")) { try page.link("b", to: "picture") }
        #expect(throws: PageLayout.LinkError.alreadyLinked("b")) { try page.link("c", to: "b") }
        #expect(throws: PageLayout.LinkError.holdsText("c")) { try page.link("b", to: "c") }
        #expect(composer.compose(page).differences(from: before).isEmpty)

        page.stories[1].text = NSAttributedString()
        try page.link("b", to: "c")
        #expect(try Self.compose(page, composer).range(in: "c").location == left.location)
        page.unlink(after: "a")
        try page.link("c", to: "b")
        #expect(Self.compose(page, composer).stories.map { $0.frames.map(\.id) } == [["a"], ["c", "b"]])
    }

    @Test("Stories on the same page don't disturb each other")
    func threeStories() {
        let composer = PageComposer()
        var page = Self.page([])
        page.stories = [["a"], ["b", "e"], ["d", "c"]].enumerated().map {
            PageStory(id: "story\($0)", text: Copy.english(90 + 30 * $0, seed: UInt64($0)).text, frames: $1)
        }
        let before = Self.compose(page, composer)
        page.stories[1].text = Copy.english(200, seed: 9).text
        page["e"]?.frame.size.width = 90
        page["b"]?.textFrame?.columns = 2
        let after = Self.compose(page, composer)
        for story in ["story0", "story2"] {
            #expect(after[story: story]?.lines.map(\.rect) == before[story: story]?.lines.map(\.rect))
        }
        #expect(after[story: "story1"]?.lines.map(\.rect) != before[story: "story1"]?.lines.map(\.rect))
    }

    @Test("Text flows through frames of every width, turned any way, with any number of columns and pictures in front")
    func allSorts() {
        let composer = PageComposer()
        var page = Self.page(["c", "a", "e", "b", "d"])
        let shapes: [(PageItem.ID, Int, CGFloat, CGFloat)] = [
            ("a", 2, 0.4, 170), ("b", 1, -1.2, 60), ("c", 3, 0, 210), ("d", 1, .pi, 100), ("e", 2, 2, 150),
        ]
        for (id, columns, angle, width) in shapes {
            page[id]?.textFrame = PageItem.TextFrame(columns: columns, gutter: 9, insets: columns == 2 ? 6 : 0)
            page[id]?.radians = angle
            page[id]?.frame.size.width = width
        }
        for (index, corner) in [CGPoint(x: 285, y: 175), CGPoint(x: 425, y: 215), CGPoint(x: 45, y: 115)].enumerated() {
            page.items.append(.picture(id: "picture\(index)", image: Artwork.photograph.image,
                                       frame: CGRect(origin: corner, size: CGSize(width: 90, height: 90)),
                                       clippingPath: .path(.star), runaround: Runaround(.clippingPath, outset: 5)))
        }
        let flow = Self.compose(page, composer)
        #expect(flow.stories[0].frames.allSatisfy { $0.lines.count > 3 })
    }

    @Test("A frame with no room for any text is passed over", arguments: ["too small", "no size", "covered"])
    func passedOver(why: String) throws {
        var page = Self.page(["a", "b", "c"])
        switch why {
        case "too small": page["b"]?.frame.size = CGSize(width: 5, height: 5)
        case "no size": page["b"]?.frame.size = .zero
        default:
            page.items.append(.picture(id: "cover", image: Artwork.photograph.image,
                                       frame: page["b"]!.frame.insetBy(dx: -5, dy: -5), runaround: Runaround(.box, outset: 0)))
        }
        let flow = Self.compose(page, PageComposer())
        #expect(try flow[frame: "b"]?.lines.isEmpty == true && flow.range(in: "c").location == NSMaxRange(flow.range(in: "a")))
    }

    @Test("Text goes through a chain in its own order, wherever the frames are and whichever is in front")
    func chainOrder() throws {
        var page = Self.page(["d", "b", "e"])
        let flow = Self.compose(page, PageComposer()), starts = flow.stories[0].lines.map(\.range.location)
        #expect(try flow.range(in: "d").location == 0 && starts == starts.sorted())
        page.items.reverse()
        for (index, id) in ["b", "d", "e"].enumerated() { page[id]?.frame.origin = CGPoint(x: CGFloat(index) * 180, y: 20) }
        #expect(PageComposer().compose(page).differences(from: flow).isEmpty)
    }
}
