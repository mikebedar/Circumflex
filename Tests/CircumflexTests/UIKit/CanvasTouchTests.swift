import Testing
import UIKit
@testable import Circumflex

@MainActor @Suite("Rearranging a page by touch")
struct CanvasTouchTests {
    private let sample = CanvasSample(.newspaper())
    private var canvas: LayoutCanvasView { sample.canvas }

    /// What a page's text would be if it were set from scratch.
    private func lines(_ flow: PageFlow) -> [CGRect] { flow.stories.flatMap { $0.lines.map(\.rect) } }

    // MARK: Dragging

    @Test("Text flows around a picture as it's dragged, exactly as if it had been there all along", arguments: [0.5, 1, 1.4])
    func drag(scale: CGFloat) throws {
        let sample = CanvasSample(.newspaper(), scale: scale), canvas = sample.canvas
        let start = lines(canvas.flow), page = canvas.page
        canvas.takeHold(at: [CGPoint(x: 300, y: 280).applying(canvas.pageTransform)])
        for step in 1...12 {
            canvas.move(to: [CGPoint(x: 300 + CGFloat(step) * 9.3, y: 280 + CGFloat(step) * 14.1).applying(canvas.pageTransform)])
            #expect(lines(canvas.flow) == lines(PageComposer().compose(canvas.page)))
            #expect(sample.pages.last == canvas.page)
        }
        canvas.letGo()
        let frame = try #require(canvas.page["picture"]).frame
        #expect(abs(frame.minX - (220 + 111.6)) < 4.1 && abs(frame.minY - (220 + 169.2)) < 4.1)
        #expect(frame.size == page["picture"]?.frame.size)
        #expect(lines(canvas.flow) != start)
        #expect(sample.pages.count == 12 && sample.selections == ["picture"])
        #expect(canvas.selection == "picture")

        // Nothing else moved.
        var restored = canvas.page
        restored["picture"] = page["picture"]
        #expect(restored == page)
    }

    @Test("Everything that's been done is undone a gesture at a time, and done again")
    func undo() throws {
        let start = canvas.page
        var pages = [start]
        sample.drag(CGPoint(x: 300, y: 280), to: CGPoint(x: 320, y: 300), CGPoint(x: 350, y: 400), CGPoint(x: 377, y: 431))
        pages.append(canvas.page)
        let corner = try #require(canvas.position(of: .bottomRight))
        canvas.takeHold(at: [corner])
        canvas.move(to: [CGPoint(x: corner.x + 31, y: corner.y + 17)])
        canvas.letGo()
        pages.append(canvas.page)
        sample.drag(CGPoint(x: 100, y: 50), to: CGPoint(x: 117, y: 61))
        pages.append(canvas.page)
        sample.press("\u{8}")
        pages.append(canvas.page)
        #expect(Set(pages.map { "\($0.items.map(\.frame))" }).count == 5)

        let undoManager = try #require(canvas.undoManager)
        for page in pages.dropLast().reversed() {
            undoManager.undo()
            #expect(canvas.page == page && sample.pages.last == page)
            #expect(lines(canvas.flow) == lines(PageComposer().compose(page)))
        }
        #expect(!undoManager.canUndo)
        for page in pages.dropFirst() {
            undoManager.redo()
            #expect(canvas.page == page && sample.pages.last == page)
        }
        #expect(!undoManager.canRedo)
        #expect(sample.undoEverything() == 4 && canvas.page == start)
    }

    @Test("Touching something without moving it is nothing to undo")
    func nothingToUndo() {
        sample.drag(CGPoint(x: 300, y: 280), to: CGPoint(x: 300, y: 280))
        #expect(sample.pages.isEmpty && sample.undoEverything() == 0)
        #expect(canvas.selection == "picture")
    }

    @Test("A finger takes hold of a picture on the text, even while the text is selected")
    func onTopOfSelection() {
        canvas.selection = "story"
        sample.drag(CGPoint(x: 300, y: 280), to: CGPoint(x: 313, y: 293))
        #expect(canvas.selection == "picture" && canvas.page["picture"]?.frame.origin != CGPoint(x: 220, y: 220))
        #expect(canvas.page["story"]?.frame.origin == CGPoint(x: 40, y: 90))
        // Anywhere else on the text it's the text.
        canvas.selection = "story"
        sample.drag(CGPoint(x: 100, y: 480), to: CGPoint(x: 113, y: 493))
        #expect(canvas.selection == "story" && canvas.page["story"]?.frame.origin != CGPoint(x: 40, y: 90))
    }

    @Test("Something that's covered up can be moved once it's selected")
    func behind() throws {
        canvas.page.items.insert(canvas.page.items.removeLast(), at: 0)
        let start = canvas.page
        try #require(start.items[0].id == "picture")
        sample.drag(CGPoint(x: 300, y: 280), to: CGPoint(x: 313, y: 293))
        #expect(canvas.selection == "story" && canvas.page["picture"] == start["picture"])
        canvas.page = start
        canvas.selection = "picture"
        sample.drag(CGPoint(x: 300, y: 280), to: CGPoint(x: 313, y: 293))
        #expect(canvas.page["picture"] != start["picture"] && canvas.page["story"] == start["story"])
    }

    @Test("Each handle does its own thing, and only on what's selected", arguments: Handle.allCases, [0, 0.4])
    func handles(_ handle: Handle, rotation: CGFloat) throws {
        canvas.page["picture"]?.radians = rotation
        let before = try #require(canvas.page["picture"])
        canvas.selection = "picture"
        canvas.layoutIfNeeded()
        let place = try #require(canvas.position(of: handle))
        let outwards = CGVector(dx: place.x - before.frame.midX, dy: place.y - before.frame.midY)
        canvas.takeHold(at: [place])
        let aside: CGFloat = handle == .turn ? 40 : 3
        canvas.move(to: [CGPoint(x: place.x + outwards.dx * 0.31 + aside, y: place.y + outwards.dy * 0.31 - 2)])
        canvas.letGo()
        let after = try #require(canvas.page["picture"])
        #expect((after.radians != before.radians) == (handle == .turn))
        #expect((after.frame.width > before.frame.width + 5) == (handle.edges.dx != 0))
        #expect((after.frame.height > before.frame.height + 5) == (handle.edges.dy != 0))
        #expect(sample.undoEverything() == 1 && canvas.page["picture"] == before)
    }

    @Test("Two fingers turn and stretch the selected item, and nothing else")
    func twoFingers() throws {
        let fingers = [CGPoint(x: 260, y: 280), CGPoint(x: 340, y: 280)]
        let turned = [CGPoint(x: 230, y: 230), CGPoint(x: 370, y: 330)]
        #expect(canvas.grip(at: fingers) == nil)
        canvas.takeHold(at: fingers)
        canvas.move(to: turned)
        #expect(sample.pages.isEmpty)

        canvas.selection = "story"
        #expect(canvas.grip(at: fingers) == nil, "They're on the picture, and it isn't selected")
        #expect(canvas.grip(at: [fingers[0], CGPoint(x: 100, y: 280)])?.item.id == "story")
        canvas.selection = "picture"
        #expect(canvas.grip(at: [CGPoint(x: 60, y: 600), CGPoint(x: 140, y: 600)]) == nil, "They're left to a scroll view")
        canvas.takeHold(at: fingers)
        canvas.move(to: turned)
        canvas.letGo()
        let item = try #require(canvas.page["picture"])
        #expect(abs(item.radians - atan2(100, 140)) < 0.001)
        #expect(abs(item.frame.width - 160 * hypot(140, 100) / 80) < 0.001)
        #expect(sample.undoEverything() == 1)
    }

    @Test("The handle that turns something is always in sight")
    func turnHandle() throws {
        canvas.selection = "picture"
        for (frame, rotation) in [
            (CGRect(x: 200, y: 200, width: 100, height: 100), 0.0), (CGRect(x: 200, y: 10, width: 100, height: 100), 0),
            (CGRect(x: 0, y: 0, width: 600, height: 800), 0), (CGRect(x: 0, y: 0, width: 100, height: 100), 1.5),
            (CGRect(x: 200, y: 690, width: 100, height: 100), .pi),
        ] {
            canvas.page["picture"]?.frame = frame
            canvas.page["picture"]?.radians = rotation
            let place = try #require(canvas.position(of: .turn))
            #expect(canvas.bounds.contains(place), "\(frame)")
            #expect(canvas.handle(at: place) == .turn, "\(frame)")
        }
    }

    @Test("A pointer over a handle shows the ways it goes", arguments: Handle.allCases)
    func pointer(_ handle: Handle) throws {
        canvas.page["picture"]?.frame = CGRect(x: 200, y: 200, width: 120, height: 120)
        canvas.page["picture"]?.radians = 0.4
        canvas.selection = "picture"
        let place = try #require(canvas.position(of: handle)), angle = try #require(canvas.direction(of: handle))
        // Straight out from the middle, except for the one that goes around it.
        let out = ((place.x - 260) * sin(angle) - (place.y - 260) * cos(angle)) / distance(place, CGPoint(x: 260, y: 260))
        #expect(abs(out - (handle == .turn ? 0 : 1)) < 0.001)
    }

    @Test("Fingers and handles are the same size on the screen, however the canvas comes to be larger or smaller there",
          arguments: [0.3, 0.5, 1, 2.5, 8], [true, false])
    func onScreen(zoom: CGFloat, isTold: Bool) throws {
        let sample = CanvasSample(.newspaper(words: 50), scale: 0.8), canvas = sample.canvas
        if isTold { canvas.contentScaleFactor = 2 * zoom } else { sample.transform = CGAffineTransform(scaleX: -zoom, y: zoom) }
        canvas.page["picture"]?.frame = CGRect(x: 20, y: 20, width: 560, height: 760)
        canvas.selection = "picture"
        canvas.setNeedsLayout()
        canvas.layoutIfNeeded()
        let corner = try #require(canvas.position(of: .topLeft))
        func isHit(_ distance: CGFloat) -> Bool {
            canvas.handle(at: CGPoint(x: corner.x - distance / zoom, y: corner.y)) == .topLeft
        }
        #expect(isHit(21.9) && !isHit(22.1))
        // The dots that are drawn are 10 across.
        let marks = canvas.overlay.layer.sublayers?.compactMap { ($0 as? CAShapeLayer)?.path?.boundingBoxOfPath } ?? []
        let across = 10 / (0.8 * zoom)
        #expect(marks.contains { abs($0.width - 560 - across) < 0.001 && abs($0.height - 760 - across) < 0.001 })
        // And a finger has to go as far before anything moves.
        #expect(abs(canvas.fingers.zoom() - zoom) < 0.001)
    }

    @Test("Handles that stick out of the view can still be touched")
    func outside() throws {
        canvas.page["picture"]?.frame.origin = CGPoint(x: 0, y: 300)
        #expect(!canvas.point(inside: CGPoint(x: -15, y: 360), with: nil))
        canvas.selection = "picture"
        #expect(canvas.point(inside: CGPoint(x: -15, y: 360), with: nil))
        #expect(canvas.handle(at: CGPoint(x: -15, y: 360)) == .left)
        #expect(!canvas.point(inside: CGPoint(x: -15, y: 100), with: nil))
    }

    @Test("What an app changes while someone's dragging is kept, then and when the drag is undone")
    func appChanges() {
        canvas.takeHold(at: [CGPoint(x: 300, y: 280)])
        canvas.move(to: [CGPoint(x: 330, y: 330)])
        canvas.page["headline"]?.frame.origin.x = 77
        canvas.page.stories[0].text = Sample.text("News")
        canvas.move(to: [CGPoint(x: 350, y: 357)])
        canvas.letGo()
        #expect(canvas.page["headline"]?.frame.minX == 77 && canvas.page["picture"]?.frame.minX != 220)
        #expect(sample.undoEverything() == 1)
        #expect(canvas.page["headline"]?.frame.minX == 77 && canvas.page.stories[0].text.string == "News")
        #expect(canvas.page["picture"]?.frame.origin == CGPoint(x: 220, y: 220))
    }

    @Test("If what someone's dragging is taken off the page, nothing more happens")
    func vanished() {
        canvas.takeHold(at: [CGPoint(x: 300, y: 280)])
        canvas.move(to: [CGPoint(x: 330, y: 330)])
        canvas.page.remove("picture")
        let page = canvas.page
        canvas.move(to: [CGPoint(x: 350, y: 357)])
        canvas.letGo()
        #expect(canvas.page == page && sample.undoEverything() == 0)
    }

    @Test("A hairline shows what's settled on, while it's settled")
    func settling() {
        // The page's middle, near the foot of it where there's nothing else.
        func isDrawn() -> Bool { Pixels(sample.screen())[600, 1580] < 230 }
        canvas.page["picture"]?.frame = CGRect(x: 230, y: 220, width: 80, height: 60)
        canvas.takeHold(at: [CGPoint(x: 270, y: 250)])
        canvas.move(to: [CGPoint(x: 280, y: 263)])
        #expect(!isDrawn())
        canvas.move(to: [CGPoint(x: 302, y: 263)])
        #expect(isDrawn() && canvas.page["picture"]?.frame.midX == 300)
        canvas.move(to: [CGPoint(x: 322, y: 263)])
        #expect(!isDrawn())
        canvas.move(to: [CGPoint(x: 298, y: 263)])
        #expect(isDrawn())
        canvas.letGo()
        #expect(!isDrawn() && canvas.page["picture"]?.frame.midX == 300)
    }

    // MARK: Leaving off

    @Test("Escape puts a dragged item back, and there's nothing to undo")
    func escape() {
        let start = canvas.page
        canvas.takeHold(at: [CGPoint(x: 300, y: 280)])
        canvas.move(to: [CGPoint(x: 350, y: 357)])
        #expect(canvas.page != start)
        #expect(sample.press(UIKeyCommand.inputEscape))
        #expect(canvas.page == start && sample.pages.last == start)
        // The finger is still down.
        canvas.move(to: [CGPoint(x: 390, y: 397)])
        canvas.letGo()
        #expect(canvas.page == start && sample.undoEverything() == 0)
        #expect(canvas.selection == "picture")
        sample.press(UIKeyCommand.inputEscape)
        #expect(canvas.selection == nil && sample.selections == ["picture", nil])
        #expect(!sample.press(UIKeyCommand.inputEscape), "With nothing to leave off, the key is left to the app")
    }

    @Test("Changing tools, or turning touch off, leaves off a drag")
    func interrupted() {
        let start = canvas.page
        for interrupt in [{ $0.tool = .link }, { $0.isEditable = false }] as [(LayoutCanvasView) -> Void] {
            canvas.takeHold(at: [CGPoint(x: 300, y: 280)])
            canvas.move(to: [CGPoint(x: 350, y: 357)])
            #expect(canvas.page != start)
            interrupt(canvas)
            #expect(canvas.page == start && sample.pages.last == start && canvas.hold == nil)
            canvas.tool = .items
            canvas.isEditable = true
        }
        #expect(sample.undoEverything() == 0)
    }

    @Test("Undoing in the middle of a drag leaves it off first")
    func undoWhileDragging() {
        let start = canvas.page
        sample.drag(CGPoint(x: 300, y: 280), to: CGPoint(x: 333, y: 333))
        canvas.takeHold(at: [CGPoint(x: 333, y: 333)])
        canvas.move(to: [CGPoint(x: 370, y: 377)])
        canvas.undoManager?.undo()
        #expect(canvas.page == start && canvas.hold == nil)
    }

    // MARK: Selecting

    @Test("A tap selects what's under it, and one on a bare part of the page selects nothing")
    func tap() {
        sample.tap(CGPoint(x: 300, y: 280))
        sample.tap(CGPoint(x: 60, y: 300))
        sample.tap(CGPoint(x: 60, y: 300))
        sample.tap(CGPoint(x: 10, y: 10))
        #expect(sample.selections == ["picture", "story", nil])
        #expect(sample.pages.isEmpty)
        // One that lands on a handle, just outside the item, wasn't meant for what's there.
        canvas.selection = "picture"
        canvas.layoutIfNeeded()
        sample.tap(CGPoint(x: 220 - 10, y: 220 - 10))
        #expect(canvas.selection == "picture")
    }

    @Test("Setting the selection or the page isn't reported as if someone had touched them")
    func quiet() {
        canvas.selection = "story"
        canvas.page["story"]?.frame.origin.x += 1
        #expect(sample.selections.isEmpty && sample.pages.isEmpty)
    }

    @Test("When it isn't editable no touch or key does anything, and scrolling passes through")
    func notEditable() {
        canvas.selection = "picture"
        canvas.isEditable = false
        let page = canvas.page
        for tool in LayoutCanvasView.Tool.allCases {
            canvas.tool = tool
            sample.drag(CGPoint(x: 300, y: 280), to: CGPoint(x: 350, y: 350))
            sample.tap(CGPoint(x: 60, y: 300))
            #expect(!canvas.fingers.isEnabled && !canvas.taps.isEnabled)
            #expect(canvas.editor == nil && canvas.handles == nil)
        }
        #expect(canvas.keyCommands?.isEmpty ?? true)
        #expect(!canvas.canBecomeFirstResponder)
        #expect(canvas.page == page && canvas.selection == "picture" && sample.pages.isEmpty && sample.selections.isEmpty)
        // With handles or an outline still showing, it would look as if it could be moved.
        canvas.tool = .items
        let withSelection = sample.screen()
        canvas.selection = nil
        #expect(sample.screen().dataProvider?.data == withSelection.dataProvider?.data)
    }

    // MARK: Keys

    @Test("Arrows move the selection by a point, or by ten with shift, each a step of undo", arguments: [
        (UIKeyCommand.inputUpArrow, CGPoint(x: 0, y: -1)), (UIKeyCommand.inputDownArrow, CGPoint(x: 0, y: 1)),
        (UIKeyCommand.inputLeftArrow, CGPoint(x: -1, y: 0)), (UIKeyCommand.inputRightArrow, CGPoint(x: 1, y: 0)),
    ])
    func arrows(key: String, way: CGPoint) {
        #expect(!sample.press(key), "Nothing's selected, so the key is left to a scroll view")
        canvas.selection = "picture"
        sample.press(key)
        #expect(canvas.page["picture"]?.frame.origin == CGPoint(x: 220 + way.x, y: 220 + way.y))
        sample.press(key, .shift)
        #expect(canvas.page["picture"]?.frame.origin == CGPoint(x: 220 + way.x * 11, y: 220 + way.y * 11))
        #expect(sample.pages.count == 2 && sample.undoEverything() == 2)
    }

    @Test("Delete takes the selected item off the page, and undo puts it back where it was",
          arguments: ["\u{8}", UIKeyCommand.inputDelete])
    func delete(key: String) {
        let start = canvas.page
        canvas.selection = "story"
        sample.press(key)
        #expect(canvas.page["story"] == nil && canvas.selection == nil && sample.selections == [nil])
        // The text carries on in the frame that's left.
        #expect(canvas.flow[frame: "rest"]?.range?.location == 0)
        #expect(sample.undoEverything() == 1)
        #expect(canvas.page == start && sample.pages.last == start)
    }

    // MARK: Linking

    /// A page with a story that doesn't fit its frame, two empty frames, a frame with other text, and a picture.
    private var linkable: PageLayout {
        PageLayout(size: TouchSample.pageSize, items: [
            .text(id: "full", frame: CGRect(x: 20, y: 20, width: 200, height: 100), insets: 12),
            .text(id: "empty", frame: CGRect(x: 320, y: 20, width: 200, height: 300)),
            .text(id: "spare", frame: CGRect(x: 320, y: 420, width: 200, height: 300)),
            .text(id: "other", frame: CGRect(x: 20, y: 420, width: 200, height: 100)),
            .picture(id: "picture", image: .scene, frame: CGRect(x: 20, y: 600, width: 100, height: 100)),
        ], stories: [
            PageStory(id: "long", text: Sample.text(Sample.paragraphs(3)), frames: ["full"]),
            PageStory(id: "short", text: Sample.text("Another story."), frames: ["other"]),
        ])
    }

    @Test("Tapping one frame and then another links them, and the text runs on")
    func link() {
        let sample = CanvasSample(linkable), canvas = sample.canvas
        canvas.tool = .link
        #expect(canvas.flow[frame: "empty"] == nil)
        sample.tap(CGPoint(x: 100, y: 60))
        #expect(canvas.source == "full" && canvas.isChosen("full") && sample.pages.isEmpty)
        sample.tap(CGPoint(x: 400, y: 100))
        #expect(canvas.page.stories[0].frames == ["full", "empty"])
        #expect(canvas.flow[frame: "empty"]?.lines.isEmpty == false)
        #expect(canvas.source == nil && canvas.tool == .link && canvas.selection == nil && sample.pages.count == 1)
        // And on again from there.
        sample.tap(CGPoint(x: 400, y: 100))
        sample.tap(CGPoint(x: 400, y: 500))
        #expect(canvas.page.stories[0].frames == ["full", "empty", "spare"])

        canvas.tool = .unlink
        sample.tap(CGPoint(x: 100, y: 60))
        #expect(canvas.page.stories[0].frames == ["full"])
        #expect(canvas.tool == .unlink)
        #expect(sample.undoEverything() == 3 && canvas.page == linkable)
    }

    @Test("A link that isn't allowed changes nothing, says so, and lets you try another", arguments: ["other", "full"])
    func refused(target: String) throws {
        var page = linkable
        try page.link("full", to: "empty")
        let sample = CanvasSample(page), canvas = sample.canvas
        canvas.tool = .link
        sample.tap(CGPoint(x: 400, y: 100))
        let frame = try #require(page[target]).frame
        sample.tap(CGPoint(x: frame.midX, y: frame.midY))
        #expect(canvas.page == page && sample.pages.isEmpty && sample.undoEverything() == 0)
        #expect(canvas.source == "empty" && canvas.tool == .link)
        #expect(canvas.pageView[target]?.layer.animationKeys() == (UIAccessibility.isReduceMotionEnabled ? nil : ["shake"]))
        #expect(canvas.overlay.layer.sublayers?.contains { $0.animationKeys() == ["refusal"] } == true)
        sample.tap(CGPoint(x: 400, y: 500))
        #expect(canvas.page.stories[0].frames == ["full", "empty", "spare"])
    }

    @Test("The first frame can be let go of again: by tapping it, a bare part of the page, or with Escape")
    func unchoose() {
        let sample = CanvasSample(linkable), canvas = sample.canvas
        canvas.tool = .link
        for leave in [{ sample.tap(CGPoint(x: 100, y: 60)) }, { sample.tap(CGPoint(x: 270, y: 400)) },
                      { sample.press(UIKeyCommand.inputEscape) }, { canvas.tool = .items; canvas.tool = .link }] as [() -> Void] {
            sample.tap(CGPoint(x: 100, y: 60))
            #expect(canvas.source == "full")
            leave()
            #expect(canvas.source == nil)
        }
        #expect(canvas.page == linkable)
    }

    @Test("While linking, the chosen frame, where it could go and the links there are can be seen")
    func linkMarks() {
        let sample = CanvasSample(linkable), canvas = sample.canvas
        func tint(_ x: Int, _ y: Int) -> UInt8 { Pixels(sample.screen())[x * 2, y * 2] }
        canvas.tool = .link
        #expect(tint(214, 60) == 255 && tint(510, 310) == 255)
        sample.tap(CGPoint(x: 100, y: 60))
        Render.save(sample.screen(), as: "canvas-linking")
        let chosen = tint(214, 60), possible = tint(510, 310), taken = tint(210, 510)
        #expect(chosen < possible && possible < 255 && taken == 255)
        sample.tap(CGPoint(x: 400, y: 100))
        // The arrow comes into the head of the next frame.
        #expect(tint(330, 15) < 150)
    }

    @Test("Linking takes no notice of pictures that are in the way")
    func throughPictures() {
        var page = linkable
        page["picture"]?.frame = CGRect(x: 40, y: 30, width: 150, height: 80)
        let sample = CanvasSample(page)
        sample.canvas.tool = .link
        sample.tap(CGPoint(x: 100, y: 60))
        #expect(sample.canvas.source == "full")
    }

    // MARK: Clipping paths

    /// Corners of the picture's unit square, in the canvas.
    private func corners(_ transform: CGAffineTransform) -> [CGPoint] {
        [(0, 0), (1, 0), (1, 1), (0, 1)].map { CGPoint(x: $0, y: $1).applying(transform) }
    }

    @Test("The clipping path editor lies over the selected picture, and stays there",
          arguments: [PageItem.Picture.Scaling.fit, .fill, .stretch])
    func editor(scaling: PageItem.Picture.Scaling) throws {
        var page = PageLayout.newspaper(picture: PageItem.Picture(.scene, scaling: scaling, clippingPath: .ellipse))
        page["picture"]?.frame.size.height = 90
        page["picture"]?.radians = 0.5
        let sample = CanvasSample(page, scale: 0.7), canvas = sample.canvas
        canvas.tool = .clippingPath
        canvas.layoutIfNeeded()
        #expect(canvas.editor == nil)
        sample.tap(CGPoint(x: 60, y: 300))
        #expect(canvas.selection == nil, "Only pictures have clipping paths")
        sample.tap(CGPoint(x: 300, y: 260))
        canvas.layoutIfNeeded()
        let editor = try #require(canvas.editor)
        #expect(canvas.selection == "picture" && editor.path == .ellipse && editor.superview === canvas)

        func check() throws {
            canvas.layoutIfNeeded()
            let item = try #require(canvas.page["picture"])
            let image = PageItem.Picture(.scene, scaling: scaling).imageRect(in: item.frame.size)
            let expected = [(image.minX, image.minY), (image.maxX, image.minY), (image.maxX, image.maxY),
                            (image.minX, image.maxY)].map { x, y in
                item.place(x / item.frame.width * 2 - 1, y / item.frame.height * 2 - 1).applying(canvas.pageTransform)
            }
            for (corner, wanted) in zip(corners(editor.pictureTransform), expected) { #expect(distance(corner, wanted) < 0.01) }
            #expect(editor.frame == canvas.bounds)
        }
        try check()
        canvas.page["picture"]?.frame.origin.x += 30
        try check()
        canvas.page["picture"]?.picture?.clippingPath = .path(.rectangle)
        sample.frame.size.width = 700
        canvas.frame = CGRect(x: 0, y: 0, width: 700, height: 900)
        try check()
        #expect(canvas.editor === editor && editor.path == .rectangle)

        canvas.selection = "story"
        canvas.layoutIfNeeded()
        #expect(canvas.editor == nil && editor.superview == nil)
    }

    @Test("With one picture's outline open, a tap on another picture opens that one's, and a tap anywhere else changes nothing")
    func nextPicture() throws {
        canvas.page.items.append(.picture(id: "other", image: .scene,
                                          frame: CGRect(x: 40, y: 480, width: 120, height: 90), clippingPath: .path(.rectangle)))
        canvas.selection = "picture"
        canvas.tool = .clippingPath
        canvas.layoutIfNeeded()
        let first = try #require(canvas.editor)
        for place in [CGPoint(x: 10, y: 10), CGPoint(x: 60, y: 300), CGPoint(x: 300, y: 280)] {
            sample.tap(place)
            canvas.layoutIfNeeded()
            #expect(canvas.editor === first && canvas.selection == "picture" && sample.selections.isEmpty)
        }
        sample.tap(CGPoint(x: 100, y: 520))
        canvas.layoutIfNeeded()
        #expect(canvas.selection == "other" && sample.selections == ["other"])
        #expect(canvas.editor !== first && canvas.editor?.path == .rectangle && first.superview == nil)
        #expect(sample.pages.isEmpty && canvas.undoManager?.canUndo == false)
    }

    @Test("Zooming in lays the editor out again, because that's when it sees to the size of its points")
    func editorZoom() throws {
        canvas.selection = "picture"
        canvas.tool = .clippingPath
        canvas.layoutIfNeeded()
        let editor = try #require(canvas.editor)
        #expect(!editor.layer.needsLayout())
        canvas.contentScaleFactor = 6
        canvas.layoutSubviews()
        #expect(editor.layer.needsLayout())
    }

    @Test("A traced outline is given to the editor as a path, and drawing on it makes it the picture's own")
    func traced() throws {
        canvas.page["picture"]?.picture?.clippingPath = .alphaChannel()
        canvas.selection = "picture"
        canvas.tool = .clippingPath
        canvas.layoutIfNeeded()
        let editor = try #require(canvas.editor), path = try #require(editor.path)
        #expect(!path.elements.isEmpty)
        canvas.page["picture"]?.picture?.clippingPath = nil
        canvas.layoutIfNeeded()
        #expect(editor.path == nil)
    }

    @Test("Drawing an outline cuts the picture as it's drawn, and is undone in one step")
    func drawing() throws {
        canvas.selection = "picture"
        canvas.tool = .clippingPath
        canvas.layoutIfNeeded()
        let start = canvas.page, editor = try #require(canvas.editor)
        editor.onChange?(.rectangle, false)
        #expect(sample.pages.last?["picture"]?.picture?.clippingPath == .path(.rectangle))
        editor.onChange?(.ellipse, false)
        editor.onChange?(.ellipse, true)
        #expect(canvas.page["picture"]?.picture?.clippingPath == .ellipse && canvas.undoManager?.canUndo == true)
        canvas.layoutIfNeeded()
        #expect(editor.path == .ellipse || editor.path == nil)
        #expect(sample.undoEverything() == 1 && canvas.page == start)
        canvas.layoutIfNeeded()
        #expect(editor.path == nil)
    }

    @Test("Removing the whole outline shows all of the picture again, in one step that can be undone")
    func emptied() throws {
        canvas.page["picture"]?.picture?.clippingPath = .ellipse
        canvas.selection = "picture"
        canvas.tool = .clippingPath
        canvas.layoutIfNeeded()
        try #require(canvas.editor).onChange?(UnitPath(), true)
        #expect(canvas.page["picture"]?.picture != nil && canvas.page["picture"]?.picture?.clippingPath == nil)
        #expect(sample.pages.count == 1)
        #expect(sample.undoEverything() == 1)
        #expect(canvas.page["picture"]?.picture?.clippingPath == .ellipse)
    }

    @Test("An outline that's still being drawn when the tool is put away is kept, and can be undone")
    func putAway() throws {
        canvas.selection = "picture"
        canvas.tool = .clippingPath
        canvas.layoutIfNeeded()
        try #require(canvas.editor).onChange?(.ellipse, false)
        canvas.tool = .items
        canvas.layoutIfNeeded()
        #expect(canvas.editor == nil && canvas.page["picture"]?.picture?.clippingPath == .ellipse)
        #expect(sample.undoEverything() == 1)
        #expect(canvas.page["picture"]?.picture?.clippingPath == nil)
    }

    // MARK: Accessibility

    @Test("Every item is an element that says what's in it")
    func elements() throws {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20)).image { _ in }
        image.accessibilityLabel = "The sun over a hill"
        canvas.page["described"] = .picture(id: "described", image: image, frame: CGRect(x: 0, y: 0, width: 20, height: 20))
        canvas.page["bare"] = .text(id: "bare", frame: CGRect(x: 0, y: 0, width: 20, height: 20))
        let caption = NSMutableAttributedString(attributedString: Sample.text("As drawn: "))
        caption.append(NSAttributedString(attachment: NSTextAttachment(image: image)))
        canvas.page["caption"] = .text(id: "caption", frame: CGRect(x: 0, y: 0, width: 200, height: 60))
        canvas.page.stories.append(PageStory(id: "caption", text: caption, frames: ["caption"]))
        canvas.selection = "picture"
        canvas.layoutIfNeeded()
        let items = canvas.pageView.items
        #expect(!canvas.isAccessibilityElement && items.allSatisfy(\.isAccessibilityElement))
        #expect(items.map(\.accessibilityIdentifier) == ["headline", "story", "rest", "picture", "described", "bare", "caption"])
        #expect(items[0].accessibilityLabel == "Pictures Came Later" && items[0].accessibilityTraits == .staticText)
        #expect(items[1].accessibilityLabel?.hasPrefix("The quick brown fox jumps over the lazy dog") == true)
        #expect(items[3].accessibilityLabel == "Picture" && items[3].accessibilityTraits == [.image, .selected])
        #expect(items[4].accessibilityLabel == "The sun over a hill")
        #expect(items[5].accessibilityLabel == "Empty text frame")
        #expect(items[6].accessibilityLabel == "As drawn: The sun over a hill")
        // Voice Control only gives names to what can be tapped.
        #expect(items.count { $0.accessibilityRespondsToUserInteraction } == 7)
        canvas.isEditable = false
        #expect(items.count { $0.accessibilityRespondsToUserInteraction } == 0)
    }

    @Test("The last frame of a story that doesn't fit says so")
    func oversetAloud() {
        #expect(canvas.pageView["rest"]?.accessibilityValue == nil)
        canvas.page["rest"]?.frame.size.height = 30
        canvas.layoutIfNeeded()
        #expect(canvas.pageView["rest"]?.accessibilityValue == "Some of the text doesn't fit")
        #expect(canvas.pageView["story"]?.accessibilityValue == nil)
    }

    @Test("Everything a gesture does can be done without one, a step of undo at a time", arguments: [
        ("Move left", CGRect(x: 210, y: 220, width: 160, height: 120)),
        ("Move right", CGRect(x: 230, y: 220, width: 160, height: 120)),
        ("Move up", CGRect(x: 220, y: 210, width: 160, height: 120)),
        ("Move down", CGRect(x: 220, y: 230, width: 160, height: 120)),
        ("Make wider", CGRect(x: 220, y: 220, width: 170, height: 120)),
        ("Make narrower", CGRect(x: 220, y: 220, width: 150, height: 120)),
        ("Make taller", CGRect(x: 220, y: 220, width: 160, height: 130)),
        ("Make shorter", CGRect(x: 220, y: 220, width: 160, height: 110)),
    ])
    func actions(name: String, frame: CGRect) throws {
        let view = try #require(canvas.pageView["picture"])
        let action = try #require(view.accessibilityCustomActions?.first { $0.name == name })
        #expect(action.actionHandler?(action) == true)
        #expect(canvas.page["picture"]?.frame == frame)
        #expect(sample.pages.count == 1 && sample.undoEverything() == 1)
        canvas.isEditable = false
        #expect(view.accessibilityCustomActions == nil && !view.accessibilityActivate())
    }

    @Test("Items can be brought to the front, sent to the back, selected and linked without touching the screen")
    func activation() throws {
        func perform(_ name: String, on id: String) {
            let action = canvas.pageView[id]?.accessibilityCustomActions?.first { $0.name == name }
            _ = action.map { $0.actionHandler?($0) }
        }
        perform("Bring to front", on: "headline")
        #expect(canvas.page.items.last?.id == "headline")
        perform("Send to back", on: "picture")
        #expect(canvas.page.items.first?.id == "picture")
        #expect(sample.undoEverything() == 2)

        #expect(canvas.pageView["story"]?.accessibilityActivate() == true)
        #expect(canvas.selection == "story" && sample.selections == ["story"])
        canvas.tool = .unlink
        _ = canvas.pageView["story"]?.accessibilityActivate()
        #expect(canvas.page.stories[1].frames == ["story"])
        canvas.tool = .link
        _ = canvas.pageView["story"]?.accessibilityActivate()
        #expect(canvas.pageView["story"]?.accessibilityTraits.contains(.selected) == true)
        _ = canvas.pageView["picture"]?.accessibilityActivate()
        _ = canvas.pageView["rest"]?.accessibilityActivate()
        #expect(canvas.page.stories[1].frames == ["story", "rest"])
    }
}
