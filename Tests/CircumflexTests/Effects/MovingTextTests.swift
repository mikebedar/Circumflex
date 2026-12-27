import SwiftUI
import Testing
@testable import Circumflex

/// What there is to see on the canvas of text that changes little by little.
@MainActor @Suite("Changes on the canvas") struct MovingTextTests {
    /// Two columns of text, and something in it that can be anywhere.
    private static func page(_ words: Int = 90, thing: CGFloat = 60, width: CGFloat = 320, angle: Double = 0) -> PageLayout {
        let text = Sample.paragraphs(4).split(separator: " ").prefix(words).joined(separator: " ")
        return PageLayout(size: CGSize(width: 400, height: 300), items: [
            .text(id: "text", frame: CGRect(x: 40, y: 30, width: width, height: 240), rotation: .degrees(angle), columns: 2,
                  gutter: 16),
            PageItem(id: "thing", frame: CGRect(x: thing, y: 90, width: 60, height: 60), runaround: Runaround(.box, outset: 6),
                     content: .picture(PageItem.Picture(UIImage()))),
        ], stories: [PageStory(id: "story", text: Sample.text(text, font: .systemFont(ofSize: 13)), frames: ["text"])])
    }

    /// A canvas that animates changes, at a time that only goes on when a test says so.
    private static func sample(_ page: PageLayout, _ spring: Spring = .smooth, scale: CGFloat = 1,
                               pixels: CGFloat = 2) -> CanvasSample {
        let sample = CanvasSample(page, scale: scale, pixels: pixels)
        (sample.canvas.animatesChanges, sample.canvas.textTime) = (spring, 1)
        sample.canvas.layoutIfNeeded()
        return sample
    }

    private static func change(_ sample: CanvasSample, to page: PageLayout, at time: TimeInterval) {
        (sample.canvas.page, sample.canvas.textTime) = (page, time)
        sample.canvas.layoutIfNeeded()
    }

    private static func screen(_ sample: CanvasSample, at time: TimeInterval) -> CGImage {
        sample.canvas.textTime = time
        return sample.screen()
    }

    private static func photograph(_ sample: CanvasSample, at time: TimeInterval) -> Photograph {
        Photograph(UIImage(cgImage: screen(sample, at: time)))
    }

    /// How much of the text in one image isn't in the same place in another, or the other way around.
    private static func share(of image: CGImage, unlike other: CGImage) -> Double {
        let (ink, missing, extra) = Pixels(image).compared(with: Pixels(other))
        return ink > 200 ? Double(missing + extra) / Double(ink) : 1
    }

    /// The layers that have to be drawn before there's anything to see of them.
    private static func undrawn(_ sample: CanvasSample) -> Set<ObjectIdentifier> {
        Set(sample.lines.filter { $0.needsDisplay() }.map(ObjectIdentifier.init))
    }

    @Test("Words are where they were in the first moment, and in the end it looks as if they had always been where they are",
          arguments: [0, 90, 33], [(1, 2), (1, 3), (1.37, 2)] as [(CGFloat, CGFloat)])
    func moved(angle: Double, _ look: (scale: CGFloat, pixels: CGFloat)) {
        let start = Self.page(angle: angle), end = Self.page(thing: 190, angle: angle)
        let plain = [start, end].map { CanvasSample($0, scale: look.scale, pixels: look.pixels).screen() }
        let sample = Self.sample(start, scale: look.scale, pixels: look.pixels)
        #expect(Pixels(sample.screen()).looksLike(Pixels(plain[0])) && Self.share(of: plain[0], unlike: plain[1]) > 0.3)
        Self.change(sample, to: end, at: 2)
        let first = Self.share(of: sample.screen(), unlike: plain[0])
        #expect(first < 0.02, "\(first)")
        let middle = Self.screen(sample, at: 2.12)
        #expect(Self.share(of: middle, unlike: plain[0]) > 0.2 && Self.share(of: middle, unlike: plain[1]) > 0.2)
        #expect(Pixels(Self.screen(sample, at: 4)).looksLike(Pixels(plain[1])))
        #expect(sample.lines.count == CanvasSample(end).lines.count)
    }

    @Test("Text that changes looks the same on the canvas as in a flow, at every moment")
    func sameAsFlow() async throws {
        func text(_ page: PageLayout) -> NSAttributedString { page.stories[0].text }
        let pages = [Self.page(40, thing: 390), Self.page(60, thing: 390)], sample = Self.sample(pages[0], pixels: 1)
        let scene = TextEffectTests.Scene(0)
        let stage = Stage(size: CGSize(width: 400, height: 300)) {
            TextFlow(text(pages[scene.value])) { TextFlowFrame(columns: 2, gutter: 16) }
                .animatesChanges()
                .frame(width: 320, height: 240)
                .position(x: 200, y: 150)
                .environment(\.textTime, scene.time)
        }
        Self.change(sample, to: pages[1], at: 2)
        (scene.value, scene.time) = (1, 2)
        await stage.update()
        for time in [2, 2.1, 2.2, 2.35, 4] {
            scene.time = time
            await stage.update()
            let share = Self.share(of: stage.photograph().image, unlike: Self.screen(sample, at: time))
            #expect(share < 0.03, "\(share) at \(time)")
        }
    }

    @Test("Only what has changed is drawn, and that only once")
    func fewDrawings() {
        let sample = Self.sample(Self.page(80, thing: 390)), before = sample.lines
        _ = sample.screen()
        Self.change(sample, to: Self.page(83, thing: 390), at: 2)
        let new = sample.lines.filter { layer in !before.contains { $0 === layer } }
        #expect((1...3).contains(new.count) && Self.undrawn(sample) == Set(new.map(ObjectIdentifier.init)), "\(new.count)")
        for time in [2.02, 2.05, 2.1, 2.2] {
            _ = Self.screen(sample, at: time)
            sample.canvas.textTime = time + 0.01
            #expect(Self.undrawn(sample).isEmpty)
        }
        // More words come, and the line that they're on is another one now. Nothing else is drawn again.
        Self.change(sample, to: Self.page(85, thing: 390), at: 2.21)
        #expect((1...5).contains(Self.undrawn(sample).count), "\(Self.undrawn(sample).count)")
    }

    @Test("While something is dragged through the text, words that are on their way aren't drawn again")
    func dragged() {
        let sample = Self.sample(Self.page(90, thing: 60)), count = sample.lines.count
        var drawn = 0, shown = 0, before = Set<ObjectIdentifier>()
        for step in 1...60 {
            Self.change(sample, to: Self.page(90, thing: 60 + CGFloat(step) * 3), at: 1 + Double(step) / 60)
            shown += sample.lines.count
            drawn += Self.undrawn(sample).subtracting(before).count
            _ = sample.screen()
            // There's nothing to see yet of words that have only just come.
            before = Self.undrawn(sample)
        }
        #expect(shown > count * 60 && drawn * 3 < shown, "\(drawn) of \(shown), \(count)")
    }

    @Test("Nothing is shown that's far from the screen, and nothing is on its way there")
    func farAway() {
        let sample = ScrollSample(), canvas = sample.canvas, text = canvas.page.stories[0].text
        (canvas.animatesChanges, canvas.textTime) = (.smooth, 1)
        sample.show()
        let before = canvas.lines.count
        let attributes = text.attributes(at: 0, effectiveRange: nil)
        let longer = NSMutableAttributedString(string: "And so it was that ", attributes: attributes)
        longer.append(text)
        canvas.page.stories[0].text = longer
        canvas.textTime = 2
        sample.show()
        #expect(canvas.lines.count > before && canvas.lines.count < before * 12, "\(before), \(canvas.lines.count)")
        // By the time it's scrolled to, a sheet has long been as it is.
        sample.scroll.contentOffset.y = 1600
        sample.show()
        let whole = LayoutCanvasView(page: canvas.page)
        whole.traitOverrides.displayScale = 2
        whole.updateTraitsIfNeeded()
        #expect(Pixels(sample.screen()).looksLike(Pixels(sample.whole(whole))))
    }

    @Test("Magnified and scrolled in the middle of it, it's sharp again in the end", arguments: [1, 2.5, 8])
    func magnified(zoom: CGFloat) {
        let sample = ScrollSample(Self.page()), canvas = sample.canvas
        (canvas.animatesChanges, canvas.textTime) = (.smooth, 1)
        sample.scroll.zoomScale = zoom
        sample.scroll.contentOffset = CGPoint(x: 60 * zoom, y: 40 * zoom)
        sample.show()
        (canvas.page, canvas.textTime) = (Self.page(thing: 190), 2)
        sample.show()
        canvas.textTime = 2.1
        sample.scroll.contentOffset = CGPoint(x: 90 * zoom, y: 60 * zoom)
        sample.show()
        let isMoving = canvas.lines.contains { $0.contentsScale > 0 && $0.opacity < 1 }
        canvas.textTime = 4
        sample.show()
        let whole = LayoutCanvasView(page: canvas.page)
        whole.traitOverrides.displayScale = 2 * zoom
        whole.updateTraitsIfNeeded()
        #expect(isMoving && Pixels(sample.screen()).looksLike(Pixels(sample.whole(whole))))
    }

    /// Whether it looks as if nothing had ever moved.
    private static func isStill(_ sample: CanvasSample) -> Bool {
        let plain = CanvasSample(sample.canvas.page)
        return Pixels(sample.screen()).looksLike(Pixels(plain.screen())) && sample.lines.count == plain.lines.count
    }

    @Test("A page that's opened is there at once, even if it's the one that was there")
    func opened() {
        let sample = Self.sample(Self.page()), next = Self.page()
        sample.canvas.open(Self.page(70, thing: 190))
        #expect(Self.isStill(sample))
        // From there on, it changes little by little again.
        Self.change(sample, to: next, at: 3)
        #expect(!Self.isStill(sample))
        sample.canvas.open(next)
        #expect(Self.isStill(sample))
    }

    @Test("Everything is where it belongs once changes aren't animated any more, or take no time", arguments: [
        nil, Spring(duration: 0), .smooth(duration: 0), Spring(duration: .nan), Spring(mass: 1, stiffness: 0, damping: 1),
        Spring(mass: 1, stiffness: 100, damping: .nan),
    ] as [Spring?])
    func atOnce(spring: Spring?) {
        let sample = Self.sample(Self.page())
        Self.change(sample, to: Self.page(70, thing: 190), at: 2)
        #expect(!Self.isStill(sample))
        sample.canvas.animatesChanges = spring
        #expect(Self.isStill(sample))
        Self.change(sample, to: Self.page(), at: 3)
        #expect(Self.isStill(sample))
    }

    @Test("What's far above a line or a long way from its words is all there, at rest and on its way",
          arguments: WordFlowTests.Outlier.allCases)
    func outliers(kind: WordFlowTests.Outlier) {
        func page(_ height: CGFloat) -> PageLayout {
            PageLayout(size: CGSize(width: 400, height: 300), items: [
                .text(id: "text", frame: CGRect(x: 50, y: height, width: 300, height: 300 - height)),
                PageItem(id: "thing", frame: CGRect(x: 0, y: 0, width: 400, height: height), runaround: Runaround(.box, outset: 0),
                         content: .picture(PageItem.Picture(UIImage()))),
            ], stories: [PageStory(id: "story", text: kind.text, frames: ["text"])])
        }
        var pages = [page(70), page(70)]
        pages[1]["thing"]?.frame.size.height = 130
        let plain = pages.map { CanvasSample($0).screen() }
        for (page, plain) in zip(pages, plain) {
            let share = Self.share(of: plain, unlike: Render.text(of: page, PageComposer().compose(page)))
            #expect(share < 0.02, "At rest \(share)")
        }
        let sample = Self.sample(pages[0])
        Self.change(sample, to: pages[1], at: 2)
        let share = Self.share(of: sample.screen(), unlike: plain[0])
        #expect(share < 0.02 && Self.share(of: plain[0], unlike: plain[1]) > 0.3, "On its way \(share)")
        #expect(Pixels(Self.screen(sample, at: 4)).looksLike(Pixels(plain[1])))
    }

    @Test("A column that wasn't there fades in, and one that's gone fades out", arguments: [1, 2])
    func columns(count: Int) {
        func page(_ columns: Int) -> PageLayout {
            var page = Self.page(40, thing: 390)
            page["text"]?.textFrame?.columns = columns
            return page
        }
        let sample = Self.sample(page(count)), left = CGRect(x: 40, y: 30, width: 150, height: 240)
        let right = CGRect(x: 212, y: 30, width: 150, height: 240)
        let before = Photograph(UIImage(cgImage: sample.screen()))
        Self.change(sample, to: page(3 - count), at: 2)
        #expect(Self.photograph(sample, at: 2).rows(unlike: before) < 12)
        let after = Self.photograph(sample, at: 4), pixels = CGAffineTransform(scaleX: 2, y: 2)
        #expect(after.inkedPixels(in: left.applying(pixels)) > 300)
        let isThere = [after, before].map { $0.inkedPixels(in: right.applying(pixels)) > 300 }
        #expect(isThere[0] != isThere[1] || count == 1)
        #expect(Pixels(sample.screen()).looksLike(Pixels(CanvasSample(page(3 - count)).screen())))
    }

    @Test("With Reduce Motion turned on, words are only ever where they were or where they belong")
    func onlyFades() {
        let composer = PageComposer(), moving = MovingText(), layer = CALayer(), style = WordMotion.Style(onlyFades: true)!
        let fit = PageFit(transform: .identity, point: 1, hairline: 1, near: [.infinite], seen: .infinite, density: 1,
                          isChanging: false)
        func follow(_ page: PageLayout, at time: TimeInterval) -> Int {
            let story = composer.compose(page).stories[0]
            let still = moving.follow(story.frames[0].columns.map(\.lines), of: story.text, at: time, style)
            moving.show(near: [.infinite], fit: fit, traits: .current, in: layer, isWaiting: true)
            return still.count
        }
        #expect(follow(Self.page(), at: 1) > 10 && layer.sublayers == nil)
        #expect(follow(Self.page(thing: 190), at: 2) < 20 && layer.sublayers!.count > 10)
        _ = follow(Self.page(thing: 190), at: 2.1)
        #expect(layer.sublayers!.allSatisfy { $0.affineTransform().isIdentity } && layer.sublayers!.contains { $0.opacity < 1 })
        let places = Set(layer.sublayers!.map(\.position.x))
        _ = follow(Self.page(thing: 190), at: 2.2)
        #expect(Set(layer.sublayers!.map(\.position.x)) == places)
        #expect(follow(Self.page(thing: 190), at: 4) > 10 && layer.sublayers?.isEmpty != false)
    }

    @Test("When it gets dark in the middle of it, words on their way change their color too")
    func dark() {
        var pages = [Self.page(), Self.page(thing: 190)]
        for index in pages.indices {
            let text = NSMutableAttributedString(attributedString: pages[index].stories[0].text)
            text.addAttribute(.foregroundColor, value: UIColor.label, range: NSRange(location: 0, length: text.length))
            pages[index].stories[0].text = text
        }
        let sample = Self.sample(pages[0])
        sample.canvas.overrideUserInterfaceStyle = .light
        sample.canvas.updateTraitsIfNeeded()
        Self.change(sample, to: pages[1], at: 2)
        #expect(Self.photograph(sample, at: 2.2).inkedPixels() > 1000)
        sample.canvas.overrideUserInterfaceStyle = .dark
        sample.canvas.updateTraitsIfNeeded()
        #expect(Self.photograph(sample, at: 2.2).inkedPixels() == 0)
    }

    @Test("It goes on by itself until everything is where it belongs, and nothing is kept that's gone")
    func live() async throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 300)), end = Self.page(thing: 190)
        window.isHidden = false
        weak var gone: LayoutCanvasView?
        do {
            let canvas = LayoutCanvasView(page: Self.page()), plain = CanvasSample(end).lines.count
            gone = canvas
            window.addSubview(canvas)
            window.layoutIfNeeded()
            var steps = Set<[CGPoint]>()
            // Other tests can keep this thread busy for longer than the words take, and then there's nothing to see of them. So
            // the words get twice as long with each try.
            for duration in [0.5, 1, 2, 4, 8, 16] where steps.count <= 3 {
                canvas.animatesChanges = .smooth(duration: duration)
                canvas.open(Self.page())
                canvas.layoutIfNeeded()
                canvas.page = end
                canvas.layoutIfNeeded()
                #expect(canvas.lines.count > plain)
                steps = []
                for _ in 0..<2000 where canvas.lines.count != plain {
                    try await Task.sleep(for: .seconds(0.02))
                    steps.insert(canvas.lines.map(\.position))
                }
            }
            #expect(steps.count > 3 && canvas.lines.count == plain && canvas.lines.allSatisfy { $0.opacity == 1 })
            // It's taken away in the middle of the next one.
            canvas.page = Self.page()
            canvas.layoutIfNeeded()
            canvas.removeFromSuperview()
        }
        for _ in 0..<200 where gone != nil { try await Task.sleep(for: .seconds(0.02)) }
        #expect(gone == nil)
        window.isHidden = true
    }

    @Test("SwiftUI's canvas passes the spring on")
    func representable() async throws {
        let scene = TextEffectTests.Scene(nil as Spring?), stage = Stage(size: CGSize(width: 400, height: 300)) {
            LayoutCanvas(page: .constant(Self.page())).animatesChanges(scene.value)
        }
        #expect(try #require(stage.find(LayoutCanvasView.self)).animatesChanges == nil)
        scene.value = .bouncy
        await stage.update()
        #expect(try #require(stage.find(LayoutCanvasView.self)).animatesChanges == .bouncy)
    }

    @Test("Whatever happens to a page, in the end it looks as if nothing had ever moved",
          arguments: PageScript.Theme.allCases, 1...2)
    func anything(theme: PageScript.Theme, seed: Int) {
        let script = PageScript(theme, seed: UInt64(seed), steps: 12)
        var desk = PageScript.Desk(), random = Seeded(UInt64(seed)), time = 1.0
        desk.take(script.start)
        let sample = Self.sample(desk.page, scale: 0.5)
        for step in script.steps {
            desk.take(step)
            time += random.chance(0.5) ? 0.016 : 0.3
            Self.change(sample, to: desk.page, at: time)
            sample.canvas.textTime = time + 0.01
            sample.canvas.layoutIfNeeded()
            #expect(sample.canvas.lines.allSatisfy { $0.frame.canBeShown && (0...1).contains($0.opacity) })
        }
        sample.canvas.textTime = time + 10
        #expect(Pixels(sample.screen()).looksLike(Pixels(CanvasSample(desk.page, scale: 0.5).screen())))
    }
}
