import Testing
import UIKit
@testable import Circumflex

@MainActor @Suite("A page on screen")
struct CanvasShowingTests {
    nonisolated private static let unit = CGRect(x: 0, y: 0, width: 1, height: 1)

    /// A leaf with a hole in it, and a piece on its own.
    nonisolated private static let leaf: UnitPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0.05, y: 0.5))
        path.addCurve(to: CGPoint(x: 0.7, y: 0.5), control1: CGPoint(x: 0.2, y: -0.1), control2: CGPoint(x: 0.55, y: 0.05))
        path.addCurve(to: CGPoint(x: 0.05, y: 0.5), control1: CGPoint(x: 0.6, y: 1.05), control2: CGPoint(x: 0.2, y: 1))
        path.closeSubpath()
        let hole = UIBezierPath(ovalIn: CGRect(x: 0.25, y: 0.35, width: 0.22, height: 0.3))
        path.addPath(hole.reversing().cgPath)
        path.addEllipse(in: CGRect(x: 0.76, y: 0.55, width: 0.2, height: 0.35))
        return UnitPath(path, in: unit)
    }()

    /// A star drawn in one stroke, which crosses itself, so that its middle is inside twice over.
    nonisolated private static let star: UnitPath = {
        let path = CGMutablePath()
        path.addLines(between: (0..<5).map { point in
            let angle = CGFloat(point) * 4 * .pi / 5 - .pi / 2
            return CGPoint(x: 0.5 + 0.5 * cos(angle), y: 0.5 + 0.5 * sin(angle))
        })
        path.closeSubpath()
        return UnitPath(path, in: unit)
    }()

    // MARK: Text

    @Test("Text is where the flow says it is, at any scale of the page and on any screen", arguments: [0.6, 1, 1.37], [2, 3])
    func text(scale: CGFloat, pixels: CGFloat) {
        var page = PageLayout.newspaper()
        page["rest"]?.radians = -0.2
        page["headline"]?.frame.origin = CGPoint(x: 41.3, y: 31.7)
        let sample = CanvasSample(page, scale: scale, pixels: pixels)
        page.remove("picture")
        let shown = Pixels(CanvasSample.textOnly(sample))
        let expected = Pixels(Render.text(of: sample.canvas.page, sample.canvas.flow, scale: scale * pixels))
        #expect(abs(shown.width - expected.width) <= 1 && abs(shown.height - expected.height) <= 1)
        let (ink, missing, extra) = shown.compared(with: expected)
        #expect(ink > 1000)
        // Where a frame is turned the edges of letters are softer.
        #expect(missing * 200 < ink && extra * 200 < ink)
    }

    @Test("Text can be drawn long after it was set, as it is in an app")
    func later() {
        // TextKit's objects often live until the end of a turn of the run loop, and tests are over before that.
        let page = PageLayout.newspaper(), other = PageLayout.newspaper(words: 300)
        let sample = autoreleasepool { CanvasSample(other) }
        autoreleasepool { sample.canvas.page = page }
        #expect(sample.screen().dataProvider?.data == CanvasSample(page).screen().dataProvider?.data)
        #expect(sample.screen().dataProvider?.data != CanvasSample(other).screen().dataProvider?.data)
    }

    @Test("Lines that slide aside are shown as small as they are, wherever they were before",
          arguments: [Runaround.Side.left, .right])
    func slidingAside(side: Runaround.Side) {
        var page = PageLayout.newspaper()
        page["picture"]?.runaround = Runaround(.clippingPath, outset: 12, side: side, behavior: .slideAside)
        let sample = CanvasSample(page)
        for x in [150, 170, 130, 900] as [CGFloat] {
            page["picture"]?.frame.origin.x = x
            sample.canvas.page = page
            #expect(sample.canvas.flow.stories.flatMap(\.lines).contains { $0.squeeze.width < 0.9 } == (x < 600))
            let fresh = CanvasSample(page)
            #expect(sample.screen().dataProvider?.data == fresh.screen().dataProvider?.data, "with the picture at \(x)")
        }
    }

    /// On the screen a letter can only start at certain parts of a pixel. When a line is nearly back, one of its letters may
    /// still be at the next of them, and mustn't stay there.
    @Test("A line that was pushed aside looks as it did before once it's back, however small its last step was")
    func backInPlace() throws {
        var page = PageLayout(size: CGSize(width: 640, height: 200), items: [
            .text(id: "text", frame: CGRect(x: 20, y: 20, width: 600, height: 60)),
            .picture(id: "picture", image: .scene, frame: CGRect(x: 20, y: 150, width: 40, height: 30),
                     runaround: Runaround(.box, outset: 0, side: .right, behavior: .slideAside)),
        ])
        let text = Sample.text(Sample.paragraphs(1, sentences: 1), font: UIFont(name: "Baskerville-Italic", size: 12)!)
        page.stories = [PageStory(id: "story", text: text, frames: ["text"])]
        let sample = CanvasSample(page), before = sample.screen().dataProvider?.data
        /// How far the line is from its place with the picture at some height.
        func push(_ y: CGFloat) -> CGFloat {
            page["picture"]?.frame.origin.y = y
            sample.canvas.page = page
            sample.canvas.layoutIfNeeded()
            return sample.canvas.flow[frame: "text"]?.lines.first?.words?.minX ?? -1
        }
        let words = try #require(sample.canvas.flow[frame: "text"]?.lines.first?.words)
        // From any further away the picture wouldn't push it at all.
        let edge = 20 + words.maxY + 3 * words.height
        for missing in stride(from: 0.03, through: 0.3, by: 0.03) as StrideThrough<CGFloat> {
            #expect(push(edge - 10) > 1)
            let last = push(edge - missing)
            #expect(last > 0 && last < 0.01)
            #expect(push(150) == 0)
            #expect(sample.screen().dataProvider?.data == before, "after it was \(last) from its place")
        }
    }

    @Test("Justified text fills a column that gets wider, however slowly it does")
    func slowlyWider() {
        func page(_ width: CGFloat) -> PageLayout {
            var page = PageLayout(size: CGSize(width: 400, height: 120), items: [
                .text(id: "text", frame: CGRect(x: 20, y: 20, width: width, height: 80)),
            ])
            let text = Sample.text(Sample.paragraphs(1)) { $0.alignment = .justified }
            page.stories = [PageStory(id: "story", text: text, frames: ["text"])]
            return page
        }
        let sample = CanvasSample(page(300))
        _ = sample.screen()
        for step in 1...50 {
            sample.canvas.page = page(300 + CGFloat(step) / 200)
            sample.canvas.layoutIfNeeded()
        }
        #expect(sample.screen().dataProvider?.data == CanvasSample(page(300.25)).screen().dataProvider?.data)
    }

    @Test("Every line lies on whole pixels of the screen, so it's as sharp as text can be",
          arguments: [0.37, 0.5, 0.83, 1, 1.6], [2, 3])
    func crisp(scale: CGFloat, pixels: CGFloat) {
        var page = PageLayout.newspaper()
        page["headline"]?.frame.origin = CGPoint(x: 41.3, y: 31.7)
        page["rest"]?.radians = .pi / 2
        let sample = CanvasSample(page, scale: scale, pixels: pixels), lines = sample.lines
        #expect(lines.count > 100)
        for line in lines {
            #expect(abs(line.contentsScale - scale * pixels) < 0.0001)
            let box = line.convert(line.bounds, to: sample.canvas.layer)
            for edge in [box.minX, box.minY, box.maxX, box.maxY] { #expect(abs((edge * pixels).rounded() - edge * pixels) < 0.01) }
        }
    }

    @Test("Zooming in keeps the text sharp, and the handles the size they were")
    func zoom() throws {
        let sample = CanvasSample(.newspaper())
        sample.canvas.selection = "picture"
        let before = try #require(sample.canvas.handles).handles.point
        #expect(sample.lines.allSatisfy { abs($0.contentsScale - 2) < 0.0001 })
        for scale in [2.01, 2.02, 2.03, 6] {
            sample.canvas.contentScaleFactor = scale
            #expect(sample.lines.allSatisfy { abs($0.contentsScale - scale) < 0.0001 }, "at \(scale)")
        }
        #expect(try #require(sample.canvas.handles).handles.point == before / 3)
        // There's a limit to how much memory sharpness is worth, which nothing on a screen comes near.
        sample.canvas.contentScaleFactor = 200
        #expect(sample.lines.allSatisfy { $0.contentsScale > 15 && $0.contentsScale < 25 })
        // Not even for a letter the size of a house, on a page that has room for it and isn't in a window.
        let house = CGSize(width: 40_000, height: 40_000), letter = Sample.text("E", font: .systemFont(ofSize: 30_000))
        let large = CanvasSample(PageLayout(size: house, items: [.text(id: "a", frame: CGRect(origin: .zero, size: house))],
                                            stories: [PageStory(id: "s", text: letter, frames: ["a"])]))
        let pixels = large.lines.reduce(0) { $0 + $1.bounds.width * $1.bounds.height * $1.contentsScale * $1.contentsScale }
        #expect(pixels > 10_000_000 && pixels < 50_000_000)
    }

    @Test("When a canvas changes its size in an animation, the page on it does so too", arguments: ["frame", "bounds"])
    func animatedSize(_ property: String) {
        let paper = CGRect(x: 0, y: 0, width: 400, height: 200), format = UIGraphicsImageRendererFormat()
        format.preferredRange = .standard
        let red = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1), format: format).image {
            UIColor.red.setFill()
            $0.fill($0.format.bounds)
        }
        let page = PageLayout(size: paper.size, items: [.picture(id: "red", image: red, frame: paper, scaling: .stretch)])
        let sample = CanvasSample(page)
        // The red page covers all of it, whatever its size is.
        sample.canvas.backgroundColor = .green
        func isRed(_ part: CGFloat, after seconds: TimeInterval) -> Bool {
            let pixels = sample.pixels(after: seconds), all = stride(from: 0, to: pixels.count, by: 4)
            let red = all.count { pixels[$0 + 2] > 200 && pixels[$0 + 1] < 50 }, green = all.count { pixels[$0 + 1] > 150 }
            return green == 0 && abs(CGFloat(red) - part * paper.width * paper.height) < 900
        }
        #expect(isRed(1, after: 0))
        UIView.animate(withDuration: 1000, delay: 0, options: .curveLinear) {
            // Layout constraints set the bounds, and most other things the frame.
            let size = CGSize(width: 200, height: 100)
            if property == "frame" { sample.canvas.frame.size = size } else { sample.canvas.bounds.size = size }
        }
        // It's slow enough for the time that a test takes to make no difference.
        for (seconds, scale) in [(1, 1), (500, 0.75), (999, 0.5)] as [(TimeInterval, CGFloat)] {
            #expect(isRed(scale * scale, after: seconds), "after \(seconds) seconds")
        }
    }

    @Test("A page that first appears while things are being animated is in its place at once", arguments: [false, true])
    func firstSeen(isLaidOut: Bool) {
        let canvas = LayoutCanvasView(page: .newspaper())
        if isLaidOut {
            // There's no room for the page yet.
            canvas.frame = .zero
            canvas.layoutIfNeeded()
        }
        UIView.animate(withDuration: 1000) { canvas.frame = CGRect(x: 0, y: 0, width: 300, height: 400) }
        #expect(canvas.layer.animationKeys() != nil)
        canvas.layoutIfNeeded()
        #expect(canvas.pageView.layer.animationKeys() == nil)
    }

    @Test("What sticks out of its line isn't cut off", arguments: ["letters", "raised", "lowered", "picture"])
    func overhang(_ what: String) {
        let georgia = UIFont(name: "Georgia", size: 20)!, low = NSMutableParagraphStyle(), text: NSAttributedString
        low.maximumLineHeight = 14
        func piece(_ string: String, _ more: [NSAttributedString.Key: Any] = [:]) -> NSAttributedString {
            NSAttributedString(string: string, attributes: [.font: georgia, .paragraphStyle: low].merging(more) { $1 })
        }
        switch what {
        case "letters": text = Sample.text("ÅfÉ", font: UIFont(name: "Georgia-Italic", size: 80)!) { $0.lineHeightMultiple = 0.4 }
        case "raised": text = piece("e").appending(piece("2πi", [.baselineOffset: 45]))
        case "lowered": text = piece("H").appending(piece("2O", [.baselineOffset: -45]))
        default:
            let square = NSTextAttachment(image: .black(CGSize(width: 40, height: 70)))
            let own = NSMutableAttributedString(attachment: square)
            own.addAttributes([.font: georgia, .paragraphStyle: low], range: NSRange(location: 0, length: 1))
            text = piece("A square").appending(own)
        }
        let page = PageLayout(size: CGSize(width: 400, height: 300), items: [
            .text(id: "a", frame: CGRect(x: 100, y: 120, width: 250, height: 60)),
        ], stories: [PageStory(id: "s", text: text, frames: ["a"])])
        let sample = CanvasSample(page)
        let shown = Pixels(sample.screen()), expected = Pixels(Render.text(of: page, sample.canvas.flow))
        var outside = 0, missing = 0
        for y in stride(from: 0, to: expected.height, by: 2) {
            for x in stride(from: 0, to: expected.width, by: 2) where expected[x, y] < 60 {
                outside += (240..<360).contains(y) ? 0 : 1
                if shown.darkest(near: x, y) > 140 { missing += 1 }
            }
        }
        #expect(outside > 0, "Something should reach outside the frame, or this shows nothing")
        #expect(missing == 0)
    }

    @Test("The end of a paragraph can be in any font, because there's nothing of it to see",
          arguments: [1, 72, 3000, 1e30, CGFloat.infinity])
    func paragraphEnds(_ size: CGFloat) throws {
        let low = NSMutableParagraphStyle(), georgia = UIFont(name: "Georgia", size: 11)!
        low.maximumLineHeight = 13
        func lines(_ end: UIFont) -> [LineLayer] {
            let look: [NSAttributedString.Key: Any] = [.font: georgia, .paragraphStyle: low]
            let text = NSMutableAttributedString(string: "Small letters\nand more", attributes: look)
            text.addAttribute(.font, value: end, range: NSRange(location: 13, length: 1))
            return CanvasSample(PageLayout(size: CGSize(width: 300, height: 100), items: [
                .text(id: "a", frame: CGRect(x: 0, y: 0, width: 300, height: 100)),
            ], stories: [PageStory(id: "s", text: text, frames: ["a"])])).lines
        }
        let plain = lines(georgia), odd = lines(georgia.withSize(size))
        #expect(plain.count == 2 && odd.count == 2)
        for (line, other) in zip(plain, odd) { #expect(line.bounds == other.bounds && line.contentsScale == other.contentsScale) }
    }

    @Test("Text whose color depends on light and dark follows the view")
    func darkMode() {
        let text = NSAttributedString(string: "Night and day", attributes: [.font: Sample.georgia, .foregroundColor: UIColor.label])
        let page = PageLayout(size: CGSize(width: 200, height: 50), items: [
            .text(id: "a", frame: CGRect(x: 0, y: 0, width: 200, height: 50)),
        ], stories: [PageStory(id: "s", text: text, frames: ["a"])])
        let sample = CanvasSample(page)
        func ink() -> Int {
            let pixels = Pixels(sample.screen())
            return (0..<pixels.height).reduce(0) { ink, y in ink + (0..<pixels.width).count { pixels[$0, y] < 60 } }
        }
        for style in [UIUserInterfaceStyle.dark, .light, .dark] {
            sample.canvas.overrideUserInterfaceStyle = style
            sample.canvas.updateTraitsIfNeeded()
            #expect(style == .light ? ink() > 50 : ink() == 0)
        }
    }

    @Test("Text in the tint color follows the view's")
    func tint() {
        let text = NSAttributedString(string: "MMMM", attributes: [.font: Sample.georgia, .foregroundColor: UIColor.tintColor])
        let sample = CanvasSample(PageLayout(size: CGSize(width: 100, height: 50), items: [
            .text(id: "a", frame: CGRect(x: 0, y: 0, width: 100, height: 50)),
        ], stories: [PageStory(id: "s", text: text, frames: ["a"])]))
        for (tint, isTint) in [
            (UIColor.red, { $0.0 > 200 && $0.1 < 60 && $0.2 < 60 }), (.blue, { $0.0 < 60 && $0.1 < 60 && $0.2 > 200 }),
        ] as [(UIColor, ((UInt8, UInt8, UInt8)) -> Bool)] {
            sample.canvas.tintColor = tint
            sample.canvas.updateTraitsIfNeeded()
            let colors = Colors(sample.screen())
            #expect((0..<100).contains { y in (0..<200).contains { isTint(colors[$0, y]) } })
        }
    }

    // MARK: Pictures

    @Test("A picture shows where its outline, its image and its box all overlap", arguments: [
        (nil, PageItem.Picture.Scaling.fit, 0.0), (nil, .fill, 0.4), (leaf, .fit, 0.35), (leaf, .fill, -0.8), (leaf, .stretch, 0),
        (star, .fill, 2), (star, .fit, 0),
    ] as [(UnitPath?, PageItem.Picture.Scaling, CGFloat)], [1, 4])
    func clipped(_ look: (outline: UnitPath?, scaling: PageItem.Picture.Scaling, rotation: CGFloat), size: CGFloat) {
        let (outline, scaling, rotation) = look, image = UIImage.black(CGSize(width: 300 * size, height: 200 * size))
        let picture = PageItem.Picture(image, scaling: scaling, clippingPath: outline.map { .path($0) })
        let item = PageItem(id: "p", frame: CGRect(x: 70, y: 60, width: 160, height: 180), rotation: .radians(rotation),
                            runaround: Runaround(.clippingPath, outset: 12), content: .picture(picture))
        let shown = Pixels(CanvasSample(PageLayout(size: CGSize(width: 300, height: 300), items: [item])).screen())

        // Worked out from the outline, the image and the box, each in its own coordinates.
        let rect = picture.imageRect(in: item.frame.size), path = outline?.cgPath(in: rect)
        let box = CGRect(origin: .zero, size: item.frame.size)
        var wrong = 0, visible = 0
        for y in stride(from: 0, to: 600, by: 6) {
            for x in stride(from: 0, to: 600, by: 6) {
                let place = CGPoint(x: (CGFloat(x) + 0.5) / 2, y: (CGFloat(y) + 0.5) / 2)
                let dx = place.x - item.frame.midX, dy = place.y - item.frame.midY
                let own = CGPoint(x: dx * cos(rotation) + dy * sin(rotation) + 80, y: dy * cos(rotation) - dx * sin(rotation) + 90)
                func isInside(_ p: CGPoint) -> Bool {
                    box.contains(p) && rect.contains(p) && (path?.contains(p, using: .winding) ?? true)
                }
                // Edges are soft, so only judge places that are clear of them.
                let around = (0..<8).map { CGFloat($0) * .pi / 4 }.map { isInside(CGPoint(x: own.x + cos($0), y: own.y + sin($0))) }
                guard around.allSatisfy({ $0 == around[0] }) else { continue }
                if around[0] { visible += 1 }
                if (shown[x, y] < 128) != around[0] { wrong += 1 }
            }
        }
        #expect(visible > 100)
        #expect(wrong == 0, "of \(visible)")
    }

    @Test("With nothing inside its outline, nothing of a picture shows",
          arguments: [.path(UnitPath()), .nonWhiteAreas()] as [ClippingPath])
    func emptyOutline(_ path: ClippingPath) {
        let white = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40)).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 40, height: 40))
        }
        /// How bright the middle of the picture is, on black paper.
        func middle(_ path: ClippingPath?) -> UInt8 {
            let page = PageLayout(size: CGSize(width: 100, height: 100), items: [
                .picture(id: "p", image: white, frame: CGRect(x: 10, y: 10, width: 80, height: 80), clippingPath: path),
            ])
            return Pixels(CanvasSample(page).screen(over: .black))[100, 100]
        }
        #expect(middle(nil) == 255 && middle(path) == 0)
    }

    @Test("All of a picture shows while its outline is being drawn, and only then",
          arguments: [PageItem.Picture.Scaling.fit, .fill])
    func drawingOutline(_ scaling: PageItem.Picture.Scaling) {
        // The picture takes up 160 by 120, and one that fills its box sticks out of it by 30 on either side.
        let box = CGRect(x: scaling == .fill ? 250 : 220, y: 220, width: scaling == .fill ? 100 : 160, height: 120)
        let page = PageLayout(size: CGSize(width: 600, height: 400), items: [
            .picture(id: "picture", image: .scene, frame: box, scaling: scaling, clippingPath: .ellipse),
        ])
        let sample = CanvasSample(page), canvas = sample.canvas
        /// The corner of the picture, under whatever the editor draws over it.
        func corner() -> UInt8 {
            canvas.layoutIfNeeded()
            canvas.editor?.isHidden = true
            return Pixels(sample.screen())[452, 452]
        }
        #expect(corner() == 255)
        canvas.selection = "picture"
        canvas.tool = .clippingPath
        let sky = corner()
        #expect(sky < 220)
        canvas.page["picture"]?.picture?.clippingPath = .path(.rectangle)
        #expect(corner() == sky)
        canvas.page["picture"]?.picture?.clippingPath = .ellipse
        #expect(corner() == sky)
        canvas.selection = nil
        #expect(corner() == 255)
    }

    // MARK: Guides

    @Test("Guides are drawn over the page in their own colors, and change nothing about it")
    func guides() throws {
        var page = PageLayout.newspaper(words: 1200, picture: PageItem.Picture(.scene, clippingPath: .path(Self.leaf)))
        page["picture"]?.radians = 0.35
        let sample = CanvasSample(page), plain = sample.canvas.flow, bare = sample.screen()
        sample.canvas.guides = .all
        let guided = sample.screen()
        #expect(sample.canvas.flow.stories.flatMap(\.lines).map(\.rect) == plain.stories.flatMap(\.lines).map(\.rect))
        #expect(sample.lines.allSatisfy { !$0.needsDisplay() })
        Render.save(guided, as: "canvas-guides")

        let picture = try #require(page["picture"]), contours = ContourCache()
        let outline = contours.outline(.path(Self.leaf), of: .scene)
        let rect = PageItem.Picture(.scene).imageRect(in: picture.frame.size)
        var onOutline = CGAffineTransform(a: rect.width, b: 0, c: 0, d: rect.height, tx: rect.minX, ty: rect.minY)
            .concatenating(picture.placement.toPage)
        let runaround = try #require(contours.runaroundPath(of: picture)).transformed(picture.placement.toPage)
        let wanted: [(String, CGPath, (UInt8, UInt8, UInt8) -> Bool)] = [
            ("frame", CGPath(rect: CGRect(x: 40, y: 90, width: 520, height: 440), transform: nil), { $2 > 200 && $0 < 190 }),
            ("runaround", runaround, { $0 > 200 && $1 < 190 && $2 > 200 }),
            ("clipping path", try #require(outline.copy(using: &onOutline)), { $1 > $0 && $1 > $2 }),
        ]
        let colors = Colors(guided), colorless = Colors(bare)
        for (name, path, isRight) in wanted {
            let places = path.points(every: 7)
            let found = places.count { place in
                (-1...1).contains { dx in (-1...1).contains { dy in
                    let x = Int(place.x * 2) + dx, y = Int(place.y * 2) + dy, color = colors[x, y]
                    return isRight(color.0, color.1, color.2) && color != colorless[x, y]
                } }
            }
            // Other guides, handles and arrows cross them here and there.
            #expect(places.count > 20 && Double(found) > 0.9 * Double(places.count), "\(name): \(found) of \(places.count)")
        }
    }

    @Test("The guide around a quote goes along its lines, and along other ones once it says something else")
    func guideAlongLines() {
        let font = UIFont(name: "Georgia", size: 30)!, frame = CGRect(x: 60, y: 50, width: 480, height: 300)
        func page(_ lines: [String]) -> PageLayout {
            let quote = Sample.text(lines.joined(separator: "\n"), font: font) { $0.alignment = .center }
            return PageLayout(size: CGSize(width: 600, height: 400),
                              items: [.text(id: "quote", frame: frame, runaround: Runaround(.lines, outset: 10))],
                              stories: [PageStory(id: "words", text: quote, frames: ["quote"])])
        }
        let sample = CanvasSample(page([]))
        sample.canvas.guides = .runarounds
        for lines in [["Time", "is but the stream", "I go", "a-fishing in"], ["I drink at it, but while I", "drink"]] {
            sample.canvas.page = page(lines)
            let colors = Colors(sample.screen())
            for (index, line) in lines.enumerated() {
                let reach = (line as NSString).size(withAttributes: [.font: font]).width / 2 + 10
                let row = Int((frame.minY + (CGFloat(index) + 0.5) * font.lineHeight) * 2)
                let found = (0..<1200).filter { x in
                    let color = colors[x, row]
                    return color.0 > 200 && color.1 < 190 && color.2 > 200
                }
                #expect(found.allSatisfy { abs(abs(CGFloat($0) / 2 - frame.midX) - reach) < 2 }, "“\(line)”: \(found)")
                #expect(found.contains { $0 < 600 } && found.contains { $0 > 600 }, "“\(line)”: \(found)")
            }
        }
    }

    @Test("The guide around a frame with a shape goes along that as well")
    func guideAlongShape() {
        let box = CGRect(x: 60, y: 50, width: 400, height: 300), turned = CGAffineTransform(rotationAngle: 0.5)
        let sample = CanvasSample(PageLayout(size: CGSize(width: 600, height: 400), items: [
            .text(id: "ellipse", frame: box, rotation: .radians(0.5), insets: 20, shape: .ellipse),
        ]))
        sample.canvas.guides = .frames
        let colors = Colors(sample.screen())
        for angle in stride(from: 0, to: 2 * CGFloat.pi, by: 0.1) {
            let place = CGPoint(x: 200 * cos(angle), y: 150 * sin(angle)).applying(turned)
            let (x, y) = (Int((box.midX + place.x) * 2), Int((box.midY + place.y) * 2))
            let isBlue = (-2...2).contains { dx in (-2...2).contains { dy in
                let color = colors[x + dx, y + dy]
                return color.2 > 200 && color.0 < 190
            } }
            #expect(isBlue, "There's no guide at \(angle).")
        }
    }

    @Test("A link is an arrow from the foot of a frame to the head of the next, however they lie", arguments: [
        (CGRect(x: 50, y: 50, width: 200, height: 200), CGRect(x: 350, y: 50, width: 200, height: 200), 0.0),
        (CGRect(x: 350, y: 550, width: 200, height: 200), CGRect(x: 50, y: 50, width: 200, height: 200), 0),
        (CGRect(x: 50, y: 100, width: 300, height: 300), CGRect(x: 100, y: 150, width: 300, height: 300), 0),
        (CGRect(x: 50, y: 100, width: 300, height: 300), CGRect(x: 200, y: 450, width: 300, height: 300), 0.7),
        (CGRect(x: 50, y: 100, width: 300, height: 100), CGRect(x: 50, y: 200, width: 300, height: 100), 0),
    ] as [(CGRect, CGRect, CGFloat)])
    func links(from: CGRect, to: CGRect, rotation: CGFloat) throws {
        let page = PageLayout(size: TouchSample.pageSize, items: [
            .text(id: "a", frame: from), .text(id: "b", frame: to, rotation: .radians(rotation)),
        ], stories: [PageStory(id: "s", text: Sample.text("Text"), frames: ["a", "b"])])
        let sample = CanvasSample(page)
        sample.canvas.guides = .links
        let screen = sample.screen(), colors = Colors(screen)
        Render.save(screen, as: "link-\(Int(from.minX))-\(Int(to.minX))-\(Int(to.minY))")
        func isBlue(_ place: CGPoint) -> Bool {
            let color = colors[Int(place.x * 2), Int(place.y * 2)]
            return color.0 < 60 && color.2 > 200
        }
        // All the way up the middle of the arrowhead, and where the line starts.
        let next = try #require(page["b"])
        for up in stride(from: 2.0, through: 9, by: 1) {
            #expect(isBlue(CGPoint(x: 10, y: -up).applying(next.placement.toPage)), "\(up) above the point of the arrow")
        }
        #expect(isBlue(CGPoint(x: from.maxX - 10, y: from.maxY)))
        // It sets out downwards, so that there's something of it to see even when the frames touch.
        #expect(stride(from: -11.5, through: -8.5, by: 0.5).contains { isBlue(CGPoint(x: from.maxX + $0, y: from.maxY + 5)) })
    }

    @Test("Marks go away without a trace when there's no more need of them")
    func traces() {
        let page = PageLayout.newspaper(words: 200, picture: PageItem.Picture(.scene, clippingPath: .ellipse))
        let sample = CanvasSample(page), canvas = sample.canvas
        let clean = sample.pixels(), isBlank = !clean.contains { $0 != 0 }
        func isClean() -> Bool { sample.pixels() == clean }
        #expect(!isBlank && isClean())
        for (put, take) in [
            ({ $0.selection = "picture" }, { $0.selection = nil }),
            ({ $0.guides = .all }, { $0.guides = [] }),
            ({ $0.tool = .link; $0.choose("rest") }, { $0.tool = .items }),
            ({ $0.selection = "picture"; $0.tool = .clippingPath }, { $0.selection = nil; $0.tool = .items }),
        ] as [((LayoutCanvasView) -> Void, (LayoutCanvasView) -> Void)] {
            put(canvas)
            #expect(!isClean())
            take(canvas)
            #expect(isClean())
        }
    }

    @Test("A story that doesn't fit is marked on the last of its frames that's on the page, if anybody asked for that")
    func overset() {
        var page = PageLayout.newspaper(words: 1200)
        page.stories[1].frames.append("nowhere")
        page.stories.append(PageStory(id: "lost", text: Sample.text("There's no frame for this."), frames: ["nowhere"]))
        let sample = CanvasSample(page)
        #expect(sample.canvas.flow[story: "body"]?.isOverset == true && sample.canvas.flow[story: "lost"]?.isOverset == true)
        func isRed() -> Bool {
            let color = Colors(sample.screen())[1104, 1504]
            return color.0 > 180 && color.1 < 150
        }
        #expect(sample.canvas.guides == [] && !isRed())
        sample.canvas.guides = .overset
        #expect(isRed())
        sample.canvas.page.stories[1].text = Sample.text("Short.")
        #expect(!isRed())
    }

    @Test("Guides are as thin as the screen can show, however large the page is on it", arguments: [
        (0.5, 1), (2.7, 1), (1, 3), (0.6, 5),
    ] as [(CGFloat, CGFloat)])
    func hairlines(scale: CGFloat, zoom: CGFloat) {
        let page = PageLayout(size: CGSize(width: 200, height: 100), items: [
            .text(id: "a", frame: CGRect(x: 50, y: 20, width: 100, height: 60)),
        ])
        /// How much ink there is across one side of the frame, with the view zoomed in.
        func ink(scale: CGFloat, zoom: CGFloat) -> Double {
            let sample = CanvasSample(page, scale: scale)
            sample.canvas.guides = .frames
            sample.canvas.contentScaleFactor = 2 * zoom
            let screen = Pixels(sample.screen()), side = Int(100 * scale)
            return (side - 10...side + 10).reduce(0) { $0 + Double(255 - screen[$1, Int(100 * scale)]) }
        }
        let thin = ink(scale: 1, zoom: 1)
        #expect(thin > 100)
        // What's shown here is a zoomed view before it's magnified.
        #expect(abs(ink(scale: scale, zoom: zoom) * Double(zoom) / thin - 1) < 0.1)
    }

    // MARK: Doing the least

    @Test("However a page came to be, it looks as it would if it had just been opened", arguments: 0..<2)
    func bitByBit(_ seed: Int) {
        var random = TouchSample(seed)
        // A larger image would still be on its way when it's looked at.
        let image = UIImage.scene.preparingThumbnail(of: CGSize(width: 160, height: 120))!
        let page = PageLayout.newspaper(words: 200, picture: PageItem.Picture(image, clippingPath: .ellipse))
        let sample = CanvasSample(page, pixels: 1), canvas = sample.canvas
        // Words, and others that take up exactly as much room.
        let words = ["picture": ("dog", "god"), "story": ("was", "saw"), "rest": ("the", "eht"), "headline": ("fox", "xof")]
        // Everything that can happen, to every item, in any order.
        for (id, change) in words.keys.sorted().flatMap({ id in (0..<6).map { (id, $0) } }).shuffled(using: &random) {
            switch change {
            case 0: canvas.page[id]?.radians = random.number(-1...1)
            case 1: canvas.page[id]?.frame.origin = random.point(in: CGRect(x: 0, y: 60, width: 300, height: 400))
            case 2: canvas.page[id]?.frame.origin.x += random.number(-1...1)
            case 3: canvas.page[id]?.frame.size = CGSize(width: random.number(80...500), height: random.number(60...400))
            case 4: canvas.page.bringToFront(id)
            default:
                let text = NSMutableAttributedString(attributedString: canvas.page.stories[1].text), all = NSRange(0..<text.length)
                text.mutableString.replaceOccurrences(of: words[id]!.0, with: words[id]!.1, range: all)
                canvas.page.stories[1].text = text
            }
            let opened = CanvasSample(canvas.page, pixels: 1)
            #expect(Pixels(sample.screen()).looksLike(Pixels(opened.screen())), "seed \(seed): change \(change) to \(id)")
        }
    }

    @Test("Views stay with their items, whatever order they're in")
    func reuse() {
        let sample = CanvasSample(.newspaper()), canvas = sample.canvas
        let before = Dictionary(uniqueKeysWithValues: canvas.pageView.items.map { ($0.item.id, $0) })
        canvas.page.bringToFront("story")
        canvas.page["rest"]?.frame.origin.y += 20
        canvas.page["new"] = .text(id: "new", frame: CGRect(x: 0, y: 0, width: 50, height: 50))
        canvas.layoutIfNeeded()
        #expect(canvas.pageView.subviews.map(\.accessibilityIdentifier) == ["headline", "rest", "picture", "story", "new"])
        for (id, view) in before { #expect(canvas.pageView[id] === view) }

        // Text can't be shown by a picture's view, so that one's replaced.
        canvas.page["headline"] = .picture(id: "headline", image: .scene, frame: CGRect(x: 40, y: 30, width: 100, height: 50))
        canvas.page.remove("rest")
        canvas.layoutIfNeeded()
        #expect(canvas.pageView["headline"] is PictureView)
        #expect(canvas.pageView.subviews.map(\.accessibilityIdentifier) == ["headline", "picture", "story", "new"])
    }

    @Test("Dragging a picture only draws lines again that are beside it and look different")
    func redrawing() throws {
        // Every column is as wide as the next and starts at a whole pixel, so a line that moves to another looks the same there.
        var page = PageLayout.newspaper()
        page["story"]?.textFrame = PageItem.TextFrame(columns: 3, gutter: 20)
        page.remove("rest")
        let sample = CanvasSample(page), canvas = sample.canvas
        sample.draw()
        let paragraphs = try #require(page.stories.last).text.string as NSString, origin = try #require(page["story"]).frame.origin
        func paragraph(_ line: LineFlow) -> Int { paragraphs.paragraphRange(for: line.range).location }
        var drawn = 0, shown = 0
        canvas.takeHold(at: [CGPoint(x: 300, y: 280)])
        for step in 1...30 {
            let before = try #require(canvas.flow[frame: "story"]).lines, old = try #require(canvas.page["picture"]).bounds
            canvas.move(to: [CGPoint(x: 300 - CGFloat(step) * 3.1, y: 280 + CGFloat(step) * 5.3)])
            let after = try #require(canvas.flow[frame: "story"]).lines, new = try #require(canvas.page["picture"]).bounds
            // A paragraph can only be set differently if the picture and the space around it are, or were, beside part of it.
            let beside = Set((before + after).filter { line in
                let box = line.rect.offsetBy(dx: origin.x, dy: origin.y).insetBy(dx: 0, dy: -line.rect.height - 13)
                return [old, new].contains { $0.minY < box.maxY && $0.maxY > box.minY }
            }.map(paragraph))
            let again = sample.lines.filter { $0.needsDisplay() }.compactMap(\.line)
            // It also looks different if it has slid along by part of a pixel, of which there are two to a point.
            let needless = again.filter { line in
                before.contains { was in
                    let slid = abs(((was.rect.minX - line.rect.minX) * 2).remainder(dividingBy: 1)) > 0.01
                    let isSame = was.rect.width == line.rect.width && !slid
                    return was.range == line.range && (isSame || !beside.contains(paragraph(line)))
                }
            }
            #expect(needless.isEmpty, "step \(step)")
            drawn += again.count
            shown += after.count
            sample.draw()
        }
        #expect(drawn > 0 && drawn * 5 < shown, "\(drawn) of \(shown)")
    }

    @Test("Moving, selecting and pointing things out draws no text again")
    func nothingRedrawn() {
        let sample = CanvasSample(.newspaper(), scale: 0.83, pixels: 3), canvas = sample.canvas
        sample.draw()
        func isQuiet() -> Bool { sample.lines.allSatisfy { !$0.needsDisplay() } }
        canvas.page["rest"]?.frame.origin = CGPoint(x: 51.37, y: 571.91)
        #expect(isQuiet())
        canvas.page["rest"]?.radians = 0.3
        #expect(isQuiet())
        canvas.selection = "story"
        canvas.guides = .all
        canvas.page.bringToFront("headline")
        #expect(isQuiet())
        // Nor does text written above, which only moves what's below it.
        let added = Sample.text("New.\n", font: UIFont(name: "Georgia", size: 11)!)
        canvas.page.stories[1].text = added.appending(canvas.page.stories[1].text)
        #expect(sample.lines.count { $0.needsDisplay() } < 60)
    }

    @Test("Several changes at once are shown together, by the next time the screen is drawn")
    func together() {
        let sample = CanvasSample(.newspaper()), canvas = sample.canvas, view = canvas.pageView["picture"]
        var flows = 0
        canvas.onFlowChange = { _ in flows += 1 }
        canvas.page["picture"]?.frame.origin.x = 10
        canvas.page["picture"]?.frame.origin.x = 20
        #expect(flows == 2 && view?.frame.minX == 220)
        #expect(canvas.flow.stories.last?.lines.map(\.rect) == PageComposer().compose(canvas.page).stories.last?.lines.map(\.rect))
        canvas.layoutIfNeeded()
        #expect(view?.frame.minX == 20)
        #expect(sample.pages.isEmpty, "Only what people do by hand is reported")
    }

    // MARK: Anything goes

    @Test("Sizes and places that make no sense do no harm", arguments: [
        CGFloat.nan, .infinity, -.infinity, 0, -50, 1e-9, 1e30, .greatestFiniteMagnitude,
    ])
    func nonsense(_ value: CGFloat) {
        for change in 0..<7 {
            var page = PageLayout.newspaper(words: 60, picture: PageItem.Picture(.scene, scaling: .fill, clippingPath: .ellipse))
            for id in ["headline", "rest", "picture"] {
                switch change {
                case 0: page.size.width = value
                case 1: page.size = CGSize(width: value, height: value)
                case 2: page[id]?.frame.origin.x = value
                case 3: page[id]?.frame.size.width = value
                case 4: page[id]?.frame = CGRect(x: value, y: value, width: value, height: value)
                case 5: page[id]?.radians = value
                default: page["story"]?.textFrame?.insets = Edges(top: value, left: 0, bottom: 0, right: 0)
                }
            }
            let canvas = LayoutCanvasView(page: page)
            canvas.guides = .all
            for tool in LayoutCanvasView.Tool.allCases {
                canvas.tool = tool
                for (id, size) in [("picture", CGSize(width: 600, height: 800)), ("rest", .zero), ("gone", TouchSample.pageSize)] {
                    canvas.frame.size = size
                    canvas.selection = id
                    canvas.source = id
                    canvas.layoutIfNeeded()
                    canvas.takeHold(at: [CGPoint(x: 300, y: 280)])
                    canvas.move(to: [CGPoint(x: 310, y: 290)])
                    canvas.letGo()
                    canvas.tap(at: CGPoint(x: 300, y: 280))
                }
            }
            #expect(canvas.intrinsicContentSize.width.isFinite && canvas.intrinsicContentSize.height.isFinite)
        }
    }

    @Test("Text set in sizes that make no sense does no harm", arguments: [
        CGFloat.nan, .infinity, -.infinity, 0, -50, 1e-9, 3000, 1e30, .greatestFiniteMagnitude,
    ])
    func nonsenseText(_ value: CGFloat) {
        let georgia = UIFont(name: "Georgia", size: 11)!, short = NSMutableParagraphStyle(), odd = NSMutableParagraphStyle()
        short.maximumLineHeight = 12
        (odd.lineSpacing, odd.minimumLineHeight, odd.firstLineHeadIndent) = (value, value, value)
        let looks: [[NSAttributedString.Key: Any]] = [
            [.font: georgia.withSize(value)], [.font: georgia.withSize(value), .paragraphStyle: short],
            [.font: UIFont.systemFont(ofSize: value)], [.font: georgia, .kern: value], [.font: georgia, .baselineOffset: value],
            [.font: georgia, .paragraphStyle: odd], [.font: georgia, .baselineOffset: value, .paragraphStyle: short],
        ]
        for look in looks {
            var page = PageLayout.newspaper(words: 40)
            page.stories[0].text = NSAttributedString(string: "Nonsense", attributes: look)
            // Characters that take up no room are on a line whatever size they are.
            for (story, invisible) in ["\n", "\u{200B}", "\u{301}", "\u{FFFC}"].enumerated() {
                let text = NSMutableAttributedString(string: "Sense", attributes: [.font: georgia, .paragraphStyle: short])
                text.append(NSAttributedString(string: invisible, attributes: look))
                text.append(NSAttributedString(string: "again", attributes: [.font: georgia, .paragraphStyle: short]))
                page.items.append(.text(id: "\(story)", frame: CGRect(x: 0, y: story * 50, width: 200, height: 50)))
                page.stories.append(PageStory(id: "\(story)", text: text, frames: ["\(story)"]))
            }
            let sample = CanvasSample(page)
            for line in sample.lines {
                #expect(line.frame.minX.isFinite && line.frame.minY.isFinite && line.contentsScale > 0)
                #expect(max(line.bounds.width, line.bounds.height) * line.contentsScale < 1025)
            }
            sample.draw()
        }
    }

    @Test("Two items with one identifier are both shown")
    func duplicates() {
        var page = PageLayout.newspaper()
        page.items.append(.picture(id: "picture", image: .scene, frame: CGRect(x: 0, y: 0, width: 30, height: 30)))
        let sample = CanvasSample(page)
        sample.canvas.page["picture"]?.frame.origin.x += 5
        sample.canvas.layoutIfNeeded()
        #expect(sample.canvas.pageView.subviews.count == 5)
    }
}

private extension CanvasSample {
    /// The page's text on screen, without its pictures.
    static func textOnly(_ sample: CanvasSample) -> CGImage {
        sample.canvas.layoutIfNeeded()
        for view in sample.canvas.pageView.items where view is PictureView { view.isHidden = true }
        sample.canvas.guides = []
        return sample.screen()
    }

    /// Draws whatever needs drawing, as the screen would.
    func draw() { lines.forEach { $0.displayIfNeeded() } }
}

private extension NSAttributedString {
    func appending(_ other: NSAttributedString) -> NSAttributedString {
        let both = NSMutableAttributedString(attributedString: self)
        both.append(other)
        return both
    }
}

private extension CGPath {
    func transformed(_ transform: CGAffineTransform) -> CGPath {
        var transform = transform
        return copy(using: &transform) ?? self
    }

    /// Places along the outline, a certain distance apart.
    func points(every step: CGFloat) -> [CGPoint] {
        var points: [CGPoint] = []
        let dashes = copy(dashingWithPhase: 0, lengths: [0.01, step])
        dashes.applyWithBlock { if $0.pointee.type == .moveToPoint { points.append($0.pointee.points[0]) } }
        return points
    }
}
