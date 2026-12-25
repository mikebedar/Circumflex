import Testing
import UIKit
@testable import Circumflex

@Suite("Finding what's under a finger")
struct PageTouchTests {
    @Test("It's the item in front, where Core Graphics says its box is")
    func front() {
        for seed in 0..<100 {
            var random = TouchSample(seed)
            let page = PageLayout(size: TouchSample.pageSize, items: (0..<8).map { random.box("\($0)") })
            for _ in 0..<50 {
                let finger = random.point(in: CGRect(x: 0, y: 0, width: 600, height: 800))
                let expected = page.items.last { item in
                    let path = CGMutablePath()
                    path.addLines(between: [item.place(-1, -1), item.place(1, -1), item.place(1, 1), item.place(-1, 1)])
                    path.closeSubpath()
                    return path.contains(finger)
                }
                #expect(page.item(at: finger, fingertip: 44) == expected?.id, "seed \(seed)")
            }
        }
    }

    @Test("Something narrower than a fingertip can be hit close by, but not in place of what the finger is on")
    func narrow() {
        let page = PageLayout(size: TouchSample.pageSize, items: [
            .text(id: "text", frame: CGRect(x: 50, y: 50, width: 500, height: 600)),
            .picture(id: "rule", image: UIImage(), frame: CGRect(x: 100, y: 300, width: 300, height: 1)),
            .picture(id: "dot", image: UIImage(), frame: CGRect(x: 100, y: 310, width: 10, height: 10)),
        ])
        #expect(page.item(at: CGPoint(x: 300, y: 300.5), fingertip: 44) == "rule")
        #expect(page.item(at: CGPoint(x: 300, y: 318), fingertip: 44) == "rule")
        #expect(page.item(at: CGPoint(x: 300, y: 330), fingertip: 44) == "text")
        #expect(page.item(at: CGPoint(x: 420, y: 300.5), fingertip: 44) == "text")
        #expect(page.item(at: CGPoint(x: 105, y: 315), fingertip: 44) == "dot")
        #expect(page.item(at: CGPoint(x: 102, y: 300.5), fingertip: 44) == "rule")
        #expect(page.item(at: CGPoint(x: 300, y: 318), fingertip: 0) == "text")
        #expect(page.item(at: CGPoint(x: 20, y: 20), fingertip: 44) == nil)
    }

    @Test("Every handle can be hit anywhere in a square of 44 points", arguments: Handle.allCases, [0.5, 1, 3])
    func handles(_ handle: Handle, point: CGFloat) {
        for place in HandleLayout.TurnPlace.allCases where place != .inside {
            let layout = HandleLayout(size: CGSize(width: 1000, height: 900), point: point, turnPlace: place)
            let center = layout.position(of: handle)
            for dx in [-21.9, 0, 21.9] {
                for dy in [-21.9, 0, 21.9] {
                    #expect(layout.handle(at: CGPoint(x: center.x + dx * point, y: center.y + dy * point)) == handle)
                }
            }
            #expect(layout.handle(at: CGPoint(x: center.x + 22.1 * point, y: center.y)) != handle)
        }
    }

    @Test("A small item still has a middle to move it by, and handles that can be told apart", arguments: [12, 20, 44, 80])
    func small(_ side: CGFloat) {
        let layout = HandleLayout(size: CGSize(width: side, height: side), point: 1)
        for x in [0.3, 0.5, 0.7] {
            for y in [0.3, 0.5, 0.7] { #expect(layout.handle(at: CGPoint(x: x * side, y: y * side)) == nil) }
        }
        for handle in Handle.allCases {
            // Just outside the item, where a finger that isn't meant for its middle would go.
            let place = layout.position(of: handle), out = handle == .turn ? CGVector(dx: 0, dy: -1) : handle.edges
            #expect(layout.handle(at: CGPoint(x: place.x + 6 * out.dx, y: place.y + 6 * out.dy)) == handle)
        }
    }
}

@Suite("Taking back a change to the page")
struct TakeBackTests {
    typealias Change = @Sendable (inout PageLayout) -> Void

    /// What people can do to a page.
    private static let changes: [(name: String, change: Change)] = [
        ("move", { $0["b"]?.frame.origin.x += 40 }),
        ("resize", { $0["b"]?.frame.size.width = 33 }),
        ("turn", { $0["c"]?.radians = 1 }),
        ("clip", { $0["c"]?.picture?.clippingPath = .ellipse }),
        ("bring to front", { $0.bringToFront("a") }),
        ("send to back", { $0.sendToBack("d") }),
        ("remove the first of a chain", { $0.remove("a") }),
        ("remove from the middle", { $0.remove("b") }),
        ("link", { try? $0.link("d", to: "e") }),
        ("link two empty frames", { try? $0.link("e", to: "f") }),
        ("link a frame without a story", { try? $0.link("f", to: "e") }),
        ("unlink", { $0.unlink(after: "a") }),
    ]

    /// What an app may do to it meanwhile, which has nothing to do with any of those.
    private static let others: [(name: String, change: Change)] = [
        ("write", { page in page.stories.firstIndex { $0.id == "one" }.map { page.stories[$0].text = Sample.text("Since") } }),
        ("wrap", { page in page.stories.firstIndex { $0.id == "one" }.map { page.stories[$0].wrapping = .balanced } }),
        ("keep text clear", { $0["c"]?.runaround = Runaround(.box, outset: 40) }),
        ("move", { $0["g"]?.frame.origin.y += 40 }),
        ("remove", { $0.remove("g") }),
        ("put something in front", { $0.items.append(.text(id: "new", frame: .zero)) }),
        ("put something behind", { $0.items.insert(.text(id: "new", frame: .zero), at: 0) }),
        ("lengthen a chain", { page in
            page.items.append(.text(id: "new", frame: .zero))
            page.stories.firstIndex { $0.id == "one" }.map { page.stories[$0].frames.append("new") }
        }),
        ("write something else", { $0.stories.append(PageStory(id: "new", text: Sample.text("New"), frames: [])) }),
        ("resize the page", { $0.size.height = 1000 }),
    ]

    private let page = PageLayout(size: TouchSample.pageSize, items: [
        .text(id: "a", frame: CGRect(x: 0, y: 0, width: 100, height: 100)),
        .text(id: "b", frame: CGRect(x: 100, y: 0, width: 100, height: 100)),
        .picture(id: "c", image: UIImage(), frame: CGRect(x: 200, y: 0, width: 100, height: 100)),
        .text(id: "g", frame: CGRect(x: 200, y: 200, width: 100, height: 100)),
        .text(id: "d", frame: CGRect(x: 300, y: 0, width: 100, height: 100)),
        .text(id: "e", frame: CGRect(x: 400, y: 0, width: 100, height: 100)),
        .text(id: "f", frame: CGRect(x: 400, y: 200, width: 100, height: 100)),
    ], stories: [
        PageStory(id: "nothing", text: Sample.text(""), frames: ["e"]),
        PageStory(id: "one", text: Sample.text("One"), frames: ["a", "b", "g", "d"]),
    ])

    @Test("Every change can be taken back, and then made again", arguments: changes.indices)
    func thereAndBack(_ index: Int) {
        var after = page
        Self.changes[index].change(&after)
        #expect(after != page)
        var now = after
        now.takeBack(after, to: page)
        #expect(now == page, "\(Self.changes[index].name)")
        now.takeBack(page, to: after)
        #expect(now == after, "\(Self.changes[index].name)")
    }

    @Test("What an app has done since is still there, and nothing else is any different", arguments: changes.indices)
    func since(_ index: Int) {
        var after = page
        Self.changes[index].change(&after)
        for (name, happen) in Self.others {
            // Without the change it's as if the app had done that to the page as it was, and with it as if to the page after it.
            var without = page, with = after
            happen(&without)
            happen(&with)
            #expect(without != page && with != after)
            var now = with
            now.takeBack(after, to: page)
            #expect(now == without, "\(Self.changes[index].name), \(name)")
            now.takeBack(page, to: after)
            #expect(now == with, "\(Self.changes[index].name) again, \(name)")
        }
    }

    @Test("An item the app has removed since doesn't come back", arguments: ["a", "b", "c", "d", "e", "f"])
    func removed(_ id: PageItem.ID) {
        for (name, change) in Self.changes {
            var after = page, without = page
            change(&after)
            guard after[id] != nil else { continue }
            without.remove(id)
            var now = after
            now.remove(id)
            now.takeBack(after, to: page)
            #expect(now == without, "\(name)")
        }
    }

    @Test("A page with two items of one name goes back to how it was")
    func sameName() {
        var before = page
        before.items.insert(.text(id: "a", frame: CGRect(x: 0, y: 500, width: 10, height: 10)), at: 3)
        for (name, change) in Self.changes {
            var after = before
            change(&after)
            var now = after
            now.takeBack(after, to: before)
            #expect(now == before, "\(name)")
            // With something else changed since, it's enough that there's something of that name.
            now = after
            now.size.height += 1
            now.takeBack(after, to: before)
            #expect(Set(now.items.map(\.id)) == Set(before.items.map(\.id)), "\(name)")
        }
    }

    // MARK: Text that has been given since

    @Test("Text given to two frames since they were linked stays in the first, and the link can be made again")
    func textSince() throws {
        for (source, target) in [("e", "f"), ("f", "e")] {
            var linked = page
            try linked.link(source, to: target)
            var now = linked
            let index = try #require(now.stories.firstIndex { $0.frames == [source, target] })
            now.stories[index].text = Sample.text("Since")
            let written = now
            now.takeBack(linked, to: page)
            #expect(now.story(in: source)?.text.string == "Since" && now.story(in: source)?.frames == [source])
            #expect(now.story(in: target)?.text.length ?? 0 == 0)
            let undone = now
            now.takeBack(undone, to: written)
            #expect(now == written)
            // Even if there's more of it by then.
            now = undone
            let story = try #require(now.stories.firstIndex { $0.frames == [source] })
            now.stories[story].text = Sample.text("Since then")
            now.takeBack(undone, to: written)
            #expect(now.story(in: source)?.text.string == "Since then" && now.story(in: source)?.frames == [source, target])
        }
    }

    @Test("A chain made by a link stays if the app has made it longer since, without the frame that was linked")
    func longerSince() throws {
        var linked = page
        try linked.link("f", to: "e")
        var now = linked
        now.items.append(.text(id: "new", frame: .zero))
        let index = try #require(now.stories.firstIndex { $0.frames == ["f", "e"] })
        now.stories[index].frames.append("new")
        now.takeBack(linked, to: page)
        #expect(now.story(in: "f")?.frames == ["f", "new"] && now.story(in: "e")?.id == "nothing")
    }

    @Test("A frame that's in another story by now stays there, with the text that's in it")
    func elsewhereSince() throws {
        var linked = page
        try linked.link("d", to: "e")
        var now = linked
        now.unlink(after: "d")
        now.stories.append(PageStory(id: "other", text: Sample.text("Other"), frames: ["e"]))
        now.takeBack(linked, to: page)
        #expect(now.stories.filter { $0.frames.contains("e") }.map(\.id) == ["other"])

        var unlinked = page
        unlinked.unlink(after: "a")
        now = unlinked
        now.stories.append(PageStory(id: "other", text: Sample.text("Other"), frames: ["b"]))
        now.takeBack(unlinked, to: page)
        #expect(now.story(in: "b")?.id == "other" && now.story(in: "a")?.frames == ["a", "g", "d"])
    }

    @Test("Whatever happens, no text is lost, and no frame ends up in two stories")
    func anything() {
        for seed in 0..<300 {
            var random = TouchSample(seed), before = page
            /// Something people do, to any item.
            func touch(_ page: inout PageLayout) {
                let id = page.items.randomElement(using: &random)?.id ?? ""
                let other = page.items.randomElement(using: &random)?.id ?? ""
                switch Int.random(in: 0..<6, using: &random) {
                case 0: page.remove(id)
                case 1: page.bringToFront(id)
                case 2: page.unlink(after: id)
                default: try? page.link(id, to: other)
                }
            }
            /// Something an app does, which may be the same.
            func happen(to page: inout PageLayout) {
                guard Bool.random(using: &random) else { return touch(&page) }
                if let id = page.items.randomElement(using: &random)?.id, page.story(in: id) == nil {
                    page.stories.append(PageStory(id: "\(random.next())", text: Sample.text(id), frames: [id]))
                } else if let index = page.stories.indices.randomElement(using: &random) {
                    page.stories[index].text = Sample.text("\(page.stories[index].text.string) and \(random.next())")
                }
            }
            for _ in 0..<6 { happen(to: &before) }
            var after = before
            touch(&after)
            var now = after
            for round in 0..<8 {
                happen(to: &now)
                let page = now
                now.takeBack(after, to: before)
                let words = Set(now.stories.map(\.text.string)), frames = now.stories.flatMap(\.frames)
                #expect(page.stories.allSatisfy { $0.text.length == 0 || words.contains($0.text.string) }, "seed \(seed), \(round)")
                #expect(Set(frames).count == frames.count, "seed \(seed), \(round)")
                #expect(Set(now.items.map(\.id)).count == now.items.count, "seed \(seed), \(round)")
                // The next step takes that back in turn.
                (after, before) = (now, page)
            }
        }
    }
}
