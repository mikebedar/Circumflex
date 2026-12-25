import Testing
import UIKit
@testable import Circumflex

@MainActor @Suite("A page larger than the screen")
struct CanvasScrollingTests {
    /// Lines by where in the story they start. None of these are magnified enough to be drawn in pieces.
    private func byStart(_ lines: [LineLayer]) -> [Int: LineLayer] {
        Dictionary(lines.map { ($0.line?.range.location ?? -1, $0) }) { first, _ in first }
    }

    /// How many pixels of a line's layer there are to a point of the screen.
    private func sharpness(_ line: LineLayer, in sample: ScrollSample) -> CGFloat {
        let start = line.convert(CGPoint.zero, to: sample.window.layer)
        return line.contentsScale / distance(start, line.convert(CGPoint(x: 1, y: 0), to: sample.window.layer))
    }

    private func isVisible(_ line: LineLayer, in sample: ScrollSample) -> Bool {
        line.convert(line.bounds, to: sample.window.layer).intersects(sample.window.bounds)
    }

    // MARK: All there is to see

    @Test("Wherever it's scrolled to and however far it's zoomed, all there is to see is there, as sharp as the screen",
          arguments: 0..<3)
    func everywhere(_ seed: Int) {
        var random = TouchSample(seed), ink = 0
        let sample = ScrollSample(), scroll = sample.scroll
        for step in 0..<6 {
            scroll.setZoomScale([0.4, 1, 1.3, 2.9, 8, 1][step], animated: false)
            let size = scroll.contentSize, sheet = Int.random(in: 0..<6, using: &random)
            let room = CGRect(x: 0, y: 0, width: max(0, size.width - 300), height: size.height - 400)
            let place = random.point(in: CGRect(x: 0, y: sheet * 400, width: 210, height: 310))
            scroll.contentOffset = random.point(in: room)
            sample.canvas.page["disc \(sheet)"]?.frame.origin = place
            sample.show()
            let found = Pixels(sample.screen()).compared(with: Pixels(sample.printed()))
            #expect(found.missing * 200 <= found.ink && found.extra * 200 <= found.ink, "seed \(seed), step \(step): \(found)")
            ink += found.ink
            let visible = sample.canvas.lines.filter { isVisible($0, in: sample) }
            #expect(visible.count { abs(sharpness($0, in: sample) - 2) > 0.0001 } == 0, "seed \(seed), step \(step)")
        }
        #expect(ink > 20_000)
    }

    @Test("What's around the screen is drawn before it's scrolled to", arguments: [0.5, 1, 3])
    func ahead(zoom: CGFloat) {
        let sample = ScrollSample(), canvas = sample.canvas
        sample.scroll.setZoomScale(zoom, animated: false)
        for offset in stride(from: CGFloat(0), through: 1900 * zoom, by: 131) {
            sample.scroll.contentOffset.y = offset
            sample.show()
            let drawn = byStart(canvas.lines.filter { $0.contents != nil })
            let missing = canvas.flow.stories[0].frames.flatMap { frame in
                frame.lines.filter { line in
                    let middle = CGPoint(x: line.rect.midX, y: line.rect.midY).applying(canvas.page[frame.id]!.placement.toPage)
                    return sample.window.bounds.insetBy(dx: -100, dy: -100).contains(sample.onScreen(middle))
                        && drawn[line.range.location] == nil
                }
            }
            #expect(missing.isEmpty, "at \(offset)")
        }
    }

    /// The letter l, 680 tall, on a line that's only 20.
    private let giant = Sample.text("l", font: UIFont(name: "Georgia", size: 900)!) { $0.maximumLineHeight = 20 }

    @Test("What reaches far out of its frame is there for as long as any of it can be seen",
          arguments: ["a letter", "columns", "a picture while it's cut out"])
    func reaching(_ what: String) {
        var page = PageLayout(size: CGSize(width: 300, height: 2600)), seen: ClosedRange<CGFloat>
        page.stories = [PageStory(id: "s", text: Sample.text(Sample.paragraphs(9)), frames: ["a"])]
        switch what {
        case "columns":
            page.items = [.text(id: "a", frame: CGRect(x: 10, y: 1400, width: 280, height: 50),
                                insets: Edges(top: -850, left: 0, bottom: 0, right: 0))]
            seen = 200...1400
        case "a letter":
            page.items = [.text(id: "a", frame: CGRect(x: 10, y: 1400, width: 280, height: 1000))]
            seen = 200...1200
        default:
            let tall = PageItem.Picture(.black(CGSize(width: 100, height: 1000)), scaling: .fill)
            page.items = [PageItem(id: "a", frame: CGRect(x: 100, y: 1000, width: 100, height: 50),
                                   runaround: Runaround(.clippingPath, outset: 12), content: .picture(tall))]
            seen = 200...1500
        }
        let sample = ScrollSample(page), whole = LayoutCanvasView(page: page)
        whole.traitOverrides.displayScale = 2
        whole.updateTraitsIfNeeded()
        for canvas in [sample.canvas, whole] {
            // The letter only gets there once the page is on the screen.
            if what == "a letter" { canvas.page.stories[0].text = giant }
            guard page["a"]?.picture != nil else { continue }
            canvas.selection = "a"
            canvas.tool = .clippingPath
            canvas.layoutIfNeeded()
            canvas.editor?.alpha = 0
        }
        for offset in stride(from: CGFloat(0), through: 1600, by: 100) {
            sample.scroll.contentOffset.y = offset
            sample.show()
            let shown = Pixels(sample.screen()), expected = Pixels(sample.whole(whole))
            #expect(shown.looksLike(expected), "at \(offset)")
            #expect((expected.compared(with: expected).ink > 300) == seen.contains(offset), "at \(offset)")
        }
    }

    @Test("Guides and handles look just as they would if all of the page were drawn",
          arguments: [1, 2.5], [LayoutCanvasView.Tool.items, .link])
    func guides(zoom: CGFloat, tool: LayoutCanvasView.Tool) {
        var page = PageLayout.document(sheets: 6)
        // An arrow that goes past sheets that neither of its ends is on, and frames that text could go on to.
        page.stories[0].frames.swapAt(1, 5)
        page.items += (0..<6).map { .text(id: "\($0)", frame: CGRect(x: 40, y: 400 * $0 + 340, width: 90, height: 50)) }
        let sample = ScrollSample(page), whole = LayoutCanvasView(page: page)
        whole.traitOverrides.displayScale = 2
        whole.updateTraitsIfNeeded()
        whole.contentScaleFactor = 2 * zoom
        for canvas in [sample.canvas, whole] {
            canvas.guides = .all
            canvas.tool = tool
            canvas.choose("text 2")
            // How soft a shadow is in a bitmap depends on how that's scaled.
            canvas.overlay.layer.sublayers?.forEach { $0.shadowOpacity = 0 }
        }
        sample.scroll.setZoomScale(zoom, animated: false)
        for offset in [0, 760, 1210] {
            sample.scroll.contentOffset.y = CGFloat(offset) * zoom
            sample.show()
            #expect(Pixels(sample.screen()).looksLike(Pixels(sample.whole(whole))), "at \(offset)")
        }
    }

    // MARK: No more than that

    @Test("What a page takes up goes by the size of the screen, and not by how long the page is or how far it's zoomed",
          arguments: [1, 6, 40], [0.5, 1, 7])
    func memory(sheets: Int, zoom: CGFloat) {
        var page = PageLayout.document(sheets: sheets)
        // A letter that reaches so far makes no difference to all the others.
        page.items.append(.text(id: "giant", frame: CGRect(x: 10, y: 100, width: 280, height: 300)))
        page.stories.append(PageStory(id: "giant", text: giant, frames: ["giant"]))
        let sample = ScrollSample(page)
        sample.scroll.setZoomScale(zoom, animated: false)
        for part in [0, 0.5, 1] {
            sample.scroll.contentOffset.y = max(0, sample.scroll.contentSize.height - 400) * part
            sample.show()
            let layers = sample.canvas.lines, lines = layers.filter { $0.line?.text != "l" }
            let pixels = lines.reduce(0) { $0 + $1.bounds.width * $1.bounds.height * $1.contentsScale * $1.contentsScale }
            // The screen and at most 300 points around it, with two lines on top of one another everywhere.
            #expect(pixels > 0 && pixels < 900 * 1000 * 4 * 2, "\(pixels) at \(part)")
            // Nothing is drawn in larger pieces than these, and the letter is in no more of them than it takes to cover that.
            #expect(layers.allSatisfy { max($0.bounds.width, $0.bounds.height) * $0.contentsScale < 1024.5 })
            #expect(layers.count - lines.count <= 9)
        }
    }

    @Test("Scrolling lays the canvas out once in a while and not at every step, and draws nothing again that's still there")
    func scrolling() {
        let sample = ScrollSample(), layer = sample.canvas.layer
        var layouts = 0, before = byStart(sample.canvas.lines)
        for offset in stride(from: CGFloat(3), through: 1500, by: 3) {
            sample.scroll.contentOffset.y = offset
            guard layer.needsLayout() else { continue }
            layouts += 1
            sample.window.layoutIfNeeded()
            let after = byStart(sample.canvas.lines)
            for (start, line) in after { if let was = before[start] { #expect(was === line && !line.needsDisplay()) } }
            #expect(after.count < 300)
            sample.show()
            before = after
        }
        #expect((5...22).contains(layouts), "\(layouts)")
    }

    @Test("Only pictures near the screen hold on to their images, and they get them back when they're scrolled to")
    func pictures() {
        let sample = ScrollSample(.document(sheets: 8))
        func shown() -> [Int] { (0..<8).filter { sample.canvas.image(of: "disc \($0)") != nil } }
        #expect(shown().contains(0) && Set(shown()).isSubset(of: 0...2))
        sample.scroll.contentOffset.y = 1600
        sample.show()
        #expect(shown().contains(4) && Set(shown()).isSubset(of: 2...6))
        sample.scroll.contentOffset.y = 0
        sample.show()
        #expect(shown().contains(0) && Set(shown()).isSubset(of: 0...2))
    }

    @Test("VoiceOver can get to everything on the page, wherever it's scrolled to")
    func accessible() {
        let sample = ScrollSample(), canvas = sample.canvas
        sample.scroll.contentOffset.y = 800
        sample.show()
        for (index, item) in canvas.page.items.enumerated() {
            let view = canvas.pageView.items[index]
            #expect(view.accessibilityIdentifier == item.id && view.isAccessibilityElement && !view.isHidden)
            #expect(view.accessibilityLabel == canvas.flow[frame: item.id]?.text ?? "Picture")
            // VoiceOver outlines the view, and scrolls to where that is.
            let center = view.convert(CGPoint(x: view.bounds.midX, y: view.bounds.midY), to: sample.window)
            #expect(distance(center, sample.onScreen(CGPoint(x: item.frame.midX, y: item.frame.midY))) < 0.01)
            #expect(view.bounds.size == item.frame.size)
        }
    }

    @Test("Nothing around the window is watched, because VoiceOver finds nothing in the app while it is")
    func roundTheWindow() {
        let sample = ScrollSample(), window = sample.window.layer, above = window.superlayer, round = CALayer()
        defer { above?.addSublayer(window) ?? window.removeFromSuperlayer() }
        round.addSublayer(window)
        sample.canvas.removeFromSuperview()
        sample.scroll.addSubview(sample.canvas)
        sample.show()
        #expect(window.observationInfo != nil && round.observationInfo == nil)
    }

    // MARK: Zooming

    @Test("While fingers are zooming, what's drawn stays as it is until they're done")
    func pinching() async {
        let scroll = Pinched(), sample = ScrollSample(in: scroll)
        func areSharp() -> Bool { sample.canvas.lines.allSatisfy { abs($0.contentsScale - 2 * scroll.zoomScale) < 0.0001 } }
        for zooms in [[1.2, 1.8, 2.6], [2.3, 1.6]] {
            let before = byStart(sample.canvas.lines).mapValues { ($0, $0.contentsScale) }
            scroll.isPinched = true
            for zoom in zooms {
                scroll.setZoomScale(zoom, animated: false)
                sample.window.layoutIfNeeded()
                let still = byStart(sample.canvas.lines).filter { before[$0.key] != nil }
                #expect(still.count > 40)
                for (start, line) in still {
                    #expect(before[start]! == (line, line.contentsScale) && !line.needsDisplay())
                }
            }
            #expect(!areSharp())
            scroll.isPinched = false
            await sample.wait(until: areSharp)
            #expect(areSharp())
        }
    }

    @Test("Text is as sharp as it was until an animation that zooms out is over")
    func zoomingOut() async {
        let sample = ScrollSample()
        sample.scroll.setZoomScale(4, animated: false)
        sample.show()
        let before = byStart(sample.canvas.lines)
        UIView.animate(withDuration: 100) { sample.scroll.setZoomScale(1, animated: false) }
        sample.show()
        let now = byStart(sample.canvas.lines)
        #expect(before.count > 20 && before.allSatisfy { now[$0.key] === $0.value && $0.value.contentsScale == 8 })
        #expect(now.count > before.count)
        sample.canvas.layer.removeAllAnimations()
        sample.scroll.layer.removeAllAnimations()
        await sample.wait { sample.canvas.lines.allSatisfy { $0.contentsScale == 2 } }
        #expect(sample.canvas.lines.allSatisfy { $0.contentsScale == 2 })
    }

    @Test("Guides and handles don't grow when the canvas shrinks out of sight, but keep their size on the screen until it's gone")
    func shrinking() async {
        let sample = ScrollSample(), canvas = sample.canvas
        canvas.guides = .all
        canvas.selection = "disc 0"
        sample.show()
        /// How large a point of the screen is for the marks.
        func point() -> CGFloat? { canvas.fit?.point }
        #expect(point() == 1)
        let shrink = UIViewPropertyAnimator(duration: 1, curve: .linear) {
            sample.container.transform = CGAffineTransform(scaleX: 0.01, y: 0.01)
        }
        shrink.fractionComplete = 0
        sample.show()
        await sample.wait { point().map { abs($0 - 1) < 0.01 } == true }
        #expect(point().map { abs($0 - 1) < 0.01 } == true)
        // Half as large as it was.
        shrink.fractionComplete = 0.5 / 0.99
        await sample.wait { point().map { abs($0 - 2) < 0.02 } == true }
        #expect(point().map { abs($0 - 2) < 0.02 } == true)
        shrink.stopAnimation(true)
    }

    @Test("No text is drawn for what only makes the canvas smaller for a while, as a sheet in front of it does")
    func shrunk() {
        let scrolled = ScrollSample(), plain = CanvasSample(.newspaper()), window = UIWindow(frame: plain.bounds)
        window.addSubview(plain)
        for (canvas, above) in [(scrolled.canvas, scrolled.container), (plain.canvas, plain)] {
            canvas.layoutIfNeeded()
            CATransaction.flush()
            let before = byStart(canvas.lines)
            for scale in [0.9, 0.001, 1] {
                above.transform = CGAffineTransform(scaleX: scale, y: scale)
                // Something else changes meanwhile, so it's laid out for sure.
                canvas.guides.formSymmetricDifference(.frames)
                canvas.layoutIfNeeded()
                let now = byStart(canvas.lines)
                #expect(before.count > 50 && before.count == now.count && before.allSatisfy { now[$0.key] === $0.value })
                #expect(before.values.count { $0.contentsScale != 2 || $0.needsDisplay() } == 0, "at \(scale)")
            }
        }
    }

    // MARK: What's around it

    @Test("A canvas on its way off the screen shows what can still be seen of it, and lets go of that afterwards")
    func leaving() async {
        let sample = ScrollSample(), canvas = sample.canvas, all = byStart(canvas.lines)
        let slide = UIViewPropertyAnimator(duration: 1, curve: .linear) { sample.container.frame.origin.x = -1000 }
        // It's a tenth of the way, so two thirds of it are still on the screen.
        slide.fractionComplete = 0.1
        for _ in 0..<2 {
            canvas.setNeedsLayout()
            sample.show()
            let now = byStart(canvas.lines)
            #expect(all.count > 50 && all.allSatisfy { now[$0.key] === $0.value })
        }
        // An animation that's over goes, and nothing else changes.
        sample.container.layer.removeAllAnimations()
        await sample.wait { canvas.lines.isEmpty }
        #expect(canvas.lines.isEmpty)
        slide.stopAnimation(true)
    }

    @Test("A canvas that slides on to the screen has all of itself drawn before it gets there")
    func arriving() {
        let sample = ScrollSample(), canvas = sample.canvas, all = byStart(canvas.lines).keys.sorted()
        sample.container.frame.origin.x = 1000
        sample.show()
        #expect(canvas.lines.isEmpty)
        UIView.animate(withDuration: 1) { sample.container.frame.origin.x = 0 }
        sample.show()
        #expect(all.count > 50 && byStart(canvas.lines).keys.sorted() == all)
    }

    /// Ways for a canvas to go out of sight and to come back, none of which it's told of.
    nonisolated private static let ways: [(name: String, away: @MainActor @Sendable (ScrollSample) -> Void,
                                           back: @MainActor @Sendable (ScrollSample) -> Void)] = [
        ("moved", { $0.container.center.x = 2000 }, { $0.container.center.x = 150 }),
        ("transformed", { $0.container.transform = CGAffineTransform(translationX: 2000, y: 0) },
         { $0.container.transform = .identity }),
        ("scrolled", { $0.container.bounds.origin.x = 2000 }, { $0.container.bounds.origin.x = 0 }),
        ("clipped", {
            // Where it was on the screen, but outside what it's in.
            $0.container.frame.origin.x = -2000
            $0.scroll.frame.origin.x = 2000
            $0.container.clipsToBounds = true
        }, { $0.container.clipsToBounds = false }),
        ("put in something else, which is then moved", {
            _ = $0.aside
            $0.show()
            $0.aside.position.x = 2000
        }, { $0.aside.position.x = 0 }),
    ]

    @Test("The canvas notices whatever brings it into sight", arguments: ways.indices)
    func noticing(_ way: Int) {
        let sample = ScrollSample(), canvas = sample.canvas, all = byStart(canvas.lines).keys.sorted()
        let (name, away, back) = Self.ways[way]
        away(sample)
        sample.show()
        #expect(canvas.lines.isEmpty, "\(name)")
        back(sample)
        sample.show()
        #expect(all.count > 50 && byStart(canvas.lines).keys.sorted() == all, "\(name)")
    }

    @Test("It also notices what's moved on another thread, as SwiftUI moves some of its layers")
    func elsewhere() async {
        let sample = ScrollSample(), canvas = sample.canvas
        sample.aside.position.x = 2000
        sample.show()
        #expect(canvas.lines.isEmpty)
        nonisolated(unsafe) let layer = sample.aside
        await withCheckedContinuation { moved in
            DispatchQueue.global().async {
                layer.position.x = 0
                CATransaction.flush()
                moved.resume()
            }
        }
        await sample.wait { !canvas.lines.isEmpty }
        #expect(canvas.lines.count > 50)
    }

    @Test("A canvas that's taken somewhere else lets go of everything it was in",
          arguments: ["moved", "removed", "gone", "along", "along with nobody telling it"])
    func lettingGo(_ what: String) {
        let sample = ScrollSample(), other = UIWindow(frame: sample.window.frame), isTold = what != "along with nobody telling it"
        defer { if !isTold { sample.container.layer.addSublayer(sample.scroll.layer) } }
        var canvas: LayoutCanvasView? = LayoutCanvasView(page: .document(sheets: 1))
        var left = [sample.scroll, sample.container, sample.window]
        weak let weakCanvas = canvas
        sample.canvas.removeFromSuperview()
        autoreleasepool {
            sample.scroll.addSubview(canvas!)
            sample.show()
        }
        #expect(left.allSatisfy { $0.layer.observationInfo != nil })
        switch what {
        case "moved": other.addSubview(canvas!)
        case "removed": canvas?.removeFromSuperview()
        case "gone": autoreleasepool { canvas?.removeFromSuperview(); canvas = nil }
        case "along":
            // The scroll view goes along with it.
            other.addSubview(sample.scroll)
            left.removeFirst()
        default:
            sample.window.layer.addSublayer(sample.scroll.layer)
            left = [sample.container]
        }
        other.layoutIfNeeded()
        sample.show()
        #expect(left.allSatisfy { $0.layer.observationInfo == nil })
        #expect((weakCanvas == nil) == (what == "gone"))
    }

    @Test("Squashed or blown up beyond all sense, a canvas is right again as soon as that's over", arguments: [
        CATransform3DMakeScale(1, 0, 1), CATransform3DMakeScale(0, 1, 1), CATransform3DMakeScale(0, 0, 0),
        CATransform3DMakeScale(1e-12, 1e-12, 1), CATransform3DMakeScale(1e12, 1e12, 1), CATransform3DMakeScale(-1, 1, 1),
        CATransform3DMakeRotation(.pi / 2, 0, 1, 0), CATransform3DMakeRotation(1, 1, 1, 1),
        CATransform3DMakeTranslation(1e15, 0, 0),
    ])
    func squashed(_ transform: CATransform3D) {
        let sample = ScrollSample(), canvas = sample.canvas, before = Pixels(sample.screen())
        canvas.guides = .all
        canvas.selection = "disc 0"
        for tool in [.items, .clippingPath] as [LayoutCanvasView.Tool] {
            canvas.tool = tool
            for layer in [sample.container.layer, canvas.layer] {
                layer.transform = transform
                let time = ContinuousClock().measure(sample.show)
                #expect(time < .seconds(5), "It isn't stuck")
                #expect(canvas.lines.count < 200, "and it doesn't draw all of its page for it")
                layer.transform = CATransform3DIdentity
            }
        }
        (canvas.tool, canvas.selection, canvas.guides) = (.items, nil, .overset)
        sample.show()
        #expect(Pixels(sample.screen()).looksLike(before))
    }

    // MARK: Changing it

    @Test("What changes out of sight isn't drawn until it's scrolled to")
    func farChanges() {
        let sample = ScrollSample(), canvas = sample.canvas
        canvas.page["disc 5"]?.frame.origin = CGPoint(x: 30, y: 2100)
        canvas.page["text 4"]?.frame.size.width = 200
        sample.window.layoutIfNeeded()
        #expect(canvas.lines.count { $0.needsDisplay() } == 0)
        sample.scroll.contentOffset.y = 1900
        sample.show()
        let found = Pixels(sample.screen()).compared(with: Pixels(sample.printed()))
        #expect(found.ink > 1000 && found.missing * 200 <= found.ink && found.extra * 200 <= found.ink)
    }

    @Test("A picture whose outline is being drawn still shows all of itself after it's been out of sight")
    func outlineOutOfSight() {
        let sample = ScrollSample(), canvas = sample.canvas
        /// Near the corner of the disc's image, where its outline cuts it off but there's no text yet, under whatever the editor
        /// draws over it.
        func corner() -> UInt8 {
            sample.show()
            canvas.editor?.isHidden = true
            return Pixels(sample.screen())[2 * 115, 2 * 160]
        }
        #expect(corner() > 200)
        canvas.selection = "disc 0"
        canvas.tool = .clippingPath
        #expect(corner() < 60)
        sample.scroll.contentOffset.y = 1600
        sample.show()
        #expect(canvas.image(of: "disc 0") == nil)
        sample.scroll.contentOffset.y = 0
        #expect(corner() < 60)
        canvas.tool = .items
        #expect(corner() > 200)
    }
}
