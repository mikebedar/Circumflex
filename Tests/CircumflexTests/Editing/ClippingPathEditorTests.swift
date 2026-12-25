import Testing
import UIKit
import simd
@testable import Circumflex

/// These drive the view as its gesture recognizer does, and look at what it reports and what it draws.
@MainActor
@Suite("Drawing and changing an outline by touch")
struct ClippingPathEditorTests {
    private static let square = Sketch.polygon((60, 60), (240, 60), (240, 240), (60, 240))
    private static let hole = Sketch.polygon((110, 110), (110, 190), (190, 190), (190, 110))

    // MARK: Reports

    @Test("A drawn loop is one finished change")
    func draw() throws {
        let desk = Desk()
        desk.draw(Sketch.mug)
        #expect(desk.reports.map(\.isFinished) == [true])
        #expect(try #require(desk.editor.path) == desk.reports[0].path)
        #expect(desk.isInside(SIMD2(110, 150)))
        #expect(desk.isInside(SIMD2(215, 150)))
        desk.draw(Sketch.insideHandle)
        #expect(desk.reports.map(\.isFinished) == [true, true])
        #expect(desk.isInside(SIMD2(110, 150)))
        #expect(!desk.isInside(SIMD2(215, 150)))
    }

    @Test("A drag is reported all the way, even when what's reported is handed straight back")
    func drag() throws {
        let desk = Desk(Self.square)
        desk.drag(SIMD2(60, 60), SIMD2(60, 50), SIMD2(40, 30), SIMD2(20, 16)) { desk.editor.path = $0 }
        #expect(desk.reports.dropLast().allSatisfy { !$0.isFinished })
        #expect(desk.reports.count == 4)
        #expect(try #require(desk.reports.last).isFinished)
        #expect(desk.reports.last?.path == desk.editor.path)
        let corner = try #require(desk.editor.path.map(EditableOutline.init)).loops[0][0].position * 300
        #expect(simd_distance(corner, SIMD2(20, 22)) < 1e-6)
    }

    @Test("When the outline is changed from outside, a finger that was moving the old one lets go")
    func replaced() {
        let desk = Desk(Self.square)
        #expect(desk.editor.touchDown(at: desk.place(SIMD2(60, 60)), time: 0, with: .finger))
        desk.editor.touchMoved(through: [desk.place(SIMD2(30, 30))])
        #expect(desk.reports.count == 1)
        desk.editor.path = .ellipse
        desk.editor.touchMoved(through: [desk.place(SIMD2(10, 10))])
        desk.editor.touchUp(at: 1)
        #expect(desk.reports.count == 1)
        #expect(desk.editor.path == .ellipse)
    }

    @Test("Removing the outline hands back an empty path, once, and then there's nothing to remove")
    func remove() throws {
        let desk = Desk(Self.square), button = try #require(desk.editor.subviews.compactMap { $0 as? UIButton }.first)
        #expect(!button.isHidden)
        button.sendActions(for: .touchUpInside)
        #expect(desk.reports.map(\.isFinished) == [true])
        #expect(desk.reports[0].path == UnitPath())
        #expect(desk.editor.path == nil)
        #expect(button.isHidden)
        #expect(desk.hint == "Draw around the part to keep")
        // The canvas may hand back either. They mean the same.
        desk.editor.path = UnitPath()
        desk.editor.path = nil
        #expect(desk.reports.count == 1)
    }

    @Test("It says what a line will do while it's being drawn, and why one did nothing")
    func hints() {
        let desk = Desk()
        #expect(desk.hint == "Draw around the part to keep")
        desk.draw(Self.square)
        #expect(desk.hint == nil)
        desk.draw(Sketch.circle(150, 150, 40), share: 0.5)
        #expect(desk.hint == "Cutting out of the outline")
        desk.editor.touchCancelled()
        desk.draw(Sketch.circle(280, 150, 60), share: 0.5)
        #expect(desk.hint == "Adding to the outline")
        desk.editor.touchUp(at: 1)
        #expect(desk.hint == "Go all the way around, back to where you started")
        // Someone who comes to an outline that's there already is told what they can do with it.
        #expect(Desk(Self.square).hint == "Drag a point to adjust. Draw outside to add, or inside to cut out.")
    }

    @Test("Whatever is done to it, in whatever order, there's an outline that can be filled", arguments: 0..<24)
    func anything(seed: Int) throws {
        var random = Sketch.Random(seed), found: [(point: UIAccessibilityElement, actions: [UIAccessibilityCustomAction])] = []
        let desk = Desk(Self.square), editor = desk.editor, paths = [nil, .ellipse, Sketch.letter("&"), Sketch.letter("i")]
        for step in 0..<150 {
            // Mostly on a point, because that's where most can happen.
            let points = editor.pen.outline.loops.joined().map { $0.position * 300 }
            let point = random.chance(0.6) ? points.randomElement(using: &random) : nil
            let place = desk.place(point ?? random.place(-40...340))
            switch Int.random(in: 0..<14, using: &random) {
            case 0...1: _ = editor.touchDown(at: place, time: Double(step), with: .finger)
            case 2...3: editor.touchMoved(through: [place, desk.place(random.place(-40...340))])
            case 4: editor.touchUp(at: Double(step) + 0.1)
            case 5: editor.touchCancelled()
            case 6...8: editor.hover(at: place)
            case 9...10: editor.path = try #require(paths.randomElement(using: &random))
            case 11...12:
                // VoiceOver may hold on to a point, and to what it offered, when the point has gone.
                if let one = desk.points.randomElement(using: &random) { found.append((one, one.accessibilityCustomActions ?? [])) }
                let action = found.randomElement(using: &random)?.actions.randomElement(using: &random)
                if let action { _ = action.actionHandler?(action) }
            default:
                if let key = editor.keyCommands?.randomElement(using: &random) { editor.perform(key.action, with: key) }
            }
            if random.chance(0.5) { editor.layoutIfNeeded() }
            #expect(editor.pen.outline.isSound, "seed \(seed), step \(step)")
        }
    }

    @Test("Nothing keeps an editor that's been put away")
    func leaks() {
        weak var editor: ClippingPathEditor?
        autoreleasepool {
            let desk = Desk(Self.square)
            desk.drag(SIMD2(60, 60), SIMD2(20, 20))
            _ = desk.points
            editor = desk.editor
        }
        #expect(editor == nil)
    }

    // MARK: Keys, menus and VoiceOver

    @Test("The arrow keys move a point, or all of it if none is selected, and Delete removes a point")
    func keys() throws {
        let desk = Desk(Self.square)
        func press(_ key: String, _ modifiers: UIKeyModifierFlags = []) -> Bool {
            guard let command = desk.editor.keyCommands?.first(where: { $0.input == key && $0.modifierFlags == modifiers }),
                  let action = command.action else { return false }
            desk.editor.perform(action, with: command)
            return true
        }
        func corners() throws -> [SIMD2<Double>] {
            let outline = try #require(desk.editor.path.map(EditableOutline.init))
            return outline.loops[0].map { ($0.position * 300_000).rounded(.toNearestOrEven) / 1000 }
        }
        #expect(!press(UIKeyCommand.inputDelete))
        #expect(press(UIKeyCommand.inputRightArrow, .shift))
        #expect(try corners() == [SIMD2(70, 60), SIMD2(250, 60), SIMD2(250, 240), SIMD2(70, 240)])
        desk.tap(SIMD2(70, 60))
        #expect(press(UIKeyCommand.inputUpArrow))
        #expect(try corners() == [SIMD2(70, 59), SIMD2(250, 60), SIMD2(250, 240), SIMD2(70, 240)])
        #expect(press(UIKeyCommand.inputDelete))
        #expect(try corners() == [SIMD2(250, 60), SIMD2(250, 240), SIMD2(70, 240)])
        #expect(!press(UIKeyCommand.inputDelete))
        #expect(desk.reports.map(\.isFinished) == [true, true, true])
        desk.editor.removeOutline()
        #expect(!press(UIKeyCommand.inputLeftArrow))
    }

    @Test("There's a menu for a point, and none for anywhere else")
    func menu() {
        let desk = Desk(Self.square), interaction = UIContextMenuInteraction(delegate: desk.editor)
        #expect(desk.editor.contextMenuInteraction(interaction, configurationForMenuAtLocation: desk.place(SIMD2(66, 54))) != nil)
        #expect(desk.editor.contextMenuInteraction(interaction, configurationForMenuAtLocation: desk.place(SIMD2(150, 150))) == nil)
    }

    @Test("VoiceOver finds every point, says what and where it is, and can move it, change it and delete it")
    func voiceOver() throws {
        let desk = Desk(Self.square)
        #expect(desk.points.map(\.accessibilityLabel) == ["Corner 1", "Corner 2", "Corner 3", "Corner 4"])
        #expect(desk.points[1].accessibilityValue == "80% across, 20% down")
        let target = CGRect(origin: desk.place(SIMD2(240, 60)), size: .zero).insetBy(dx: -22, dy: -22)
        #expect(desk.points[1].accessibilityFrameInContainerSpace == target)
        #expect(desk.points[1].accessibilityActivate())
        #expect(desk.points[1].accessibilityTraits.contains(.selected))
        #expect(!desk.points[0].accessibilityTraits.contains(.selected))

        func act(_ name: String, on point: Int) throws {
            let action = try #require(desk.points[point].accessibilityCustomActions?.first { $0.name == name })
            #expect(action.actionHandler?(action) == true)
        }
        try act("Move Left", on: 1)
        #expect(desk.points[1].accessibilityValue == "77% across, 20% down")
        try act("Make Smooth", on: 1)
        #expect(desk.points[1].accessibilityLabel == "Smooth point 2")
        try act("Make Corner", on: 1)
        let gone = desk.points[3], offered = try #require(gone.accessibilityCustomActions)
        try act("Delete Point", on: 1)
        #expect(desk.points.count == 3)
        #expect(gone.accessibilityLabel == nil)
        // It may still offer what could be done to a point that has gone since, and that does nothing.
        for action in offered { #expect(action.actionHandler?(action) == false) }
        #expect(desk.reports.map(\.isFinished) == [true, true, true, true])

        // With more than one loop, it says which.
        let ring = Desk(Self.square, Self.hole)
        #expect(ring.points.map(\.accessibilityLabel).contains("Corner 2.1"))
    }

    // MARK: Fingers

    @Test("Two fingers are left to zoom the page, unless the first is already moving something")
    func twoFingers() throws {
        let desk = Desk(Self.square), hand = Fingers(desk)
        let first = hand.finger(at: SIMD2(60, 60)), second = hand.finger(at: SIMD2(240, 200))
        hand.begin(first)
        hand.begin(second)
        hand.move(first, to: SIMD2(20, 20))
        #expect(desk.reports.isEmpty)

        let other = Desk(Self.square), others = Fingers(other), moving = others.finger(at: SIMD2(60, 60))
        others.begin(moving)
        others.move(moving, to: SIMD2(40, 40))
        others.begin(others.finger(at: SIMD2(240, 200)))
        others.move(moving, to: SIMD2(20, 20))
        others.end(moving)
        #expect(other.reports.map(\.isFinished) == [false, false, false, true])
    }

    @Test("A Pencil takes over from the hand that rests beside it")
    func pencil() {
        let desk = Desk(Self.square), hand = Fingers(desk)
        let palm = hand.finger(at: SIMD2(240, 240)), pencil = hand.finger(at: SIMD2(60, 60), .pencil)
        hand.begin(palm)
        hand.begin(pencil)
        hand.move(palm, to: SIMD2(280, 280))
        #expect(desk.reports.isEmpty)
        hand.move(pencil, to: SIMD2(40, 40))
        hand.begin(hand.finger(at: SIMD2(200, 280)))
        hand.end(pencil)
        #expect(desk.reports.last?.isFinished == true)
        let corners = desk.editor.pen.outline.loops[0].map { $0.position * 300 }
        #expect(simd_distance(corners[0], SIMD2(42, 42)) < 1)
        #expect(simd_distance(corners[2], SIMD2(240, 240)) < 1e-6)
    }

    @Test("A finger that shifts as it's lifted has still only tapped")
    func shift() {
        let desk = Desk(Self.square), hand = Fingers(desk), finger = hand.finger(at: SIMD2(60, 60))
        hand.begin(finger)
        hand.move(finger, to: SIMD2(62, 63))
        hand.end(finger, at: SIMD2(70, 70))
        #expect(desk.reports.isEmpty)
        #expect(desk.editor.pen.selection == OutlinePen.Index(loop: 0, point: 0))
    }

    // MARK: What it looks like

    @Test("What's under the pointer is marked, unless it's too far from the picture for a click to do anything")
    func pointer() {
        let desk = Desk(Self.square)
        desk.tap(SIMD2(240, 60))
        let without = Shades(desk.render())
        // A point, a handle that can be pulled out, a side, inside and outside.
        for place in [SIMD2(60.0, 240), SIMD2(180, 60), SIMD2(60, 150), SIMD2(150, 150), SIMD2(30, 30), SIMD2(150, -40)] {
            desk.editor.hover(at: desk.place(place))
            #expect(Shades(desk.render()) != without, "\(place)")
            desk.editor.hover(at: nil)
            #expect(Shades(desk.render()) == without, "\(place)")
        }
        desk.editor.hover(at: desk.place(SIMD2(150, -50)))
        #expect(Shades(desk.render()) == without)
        // It makes no difference to a line that's being drawn.
        desk.draw(Sketch.circle(150, 150, 60), share: 0.5)
        let drawing = Shades(desk.render())
        desk.editor.hover(at: desk.place(SIMD2(60, 60)))
        #expect(Shades(desk.render()) == drawing)
    }

    @Test("When the outline changes under the pointer, what's marked is what's there now")
    func changedUnderPointer() {
        let triangle = Desk(Sketch.polygon((60, 60), (240, 60), (240, 240))), desk = Desk(Self.square)
        for place in [SIMD2(60.0, 240), SIMD2(60, 150)] {
            for one in [triangle, desk] { one.editor.hover(at: one.place(place)) }
            desk.editor.path = triangle.editor.path
            desk.editor.layoutIfNeeded()
            #expect(Shades(desk.render()) == Shades(triangle.render()))
            desk.editor.path = EditableOutline(polygons: Self.square.map { $0 / 300 }).path
            desk.editor.layoutIfNeeded()
        }
    }

    @Test("What's outside is dimmed and what's inside isn't, by the rule that pictures are clipped by",
          arguments: ["", "A", "B", "8", "&", "X"])
    func dimming(letter: String) {
        // It's drawn once with another outline somewhere else, so this is also about what's drawn keeping up.
        let desk = Desk(.ellipse, picture: CGAffineTransform(scaleX: 100, y: 200))
        let ring = EditableOutline(polygons: Self.square.map { $0 / 300 }, Self.hole.map { $0 / 300 })
        _ = desk.render()
        desk.editor.path = letter.first.map(Sketch.letter) ?? ring.path
        desk.editor.layoutIfNeeded()
        _ = desk.render()
        desk.editor.pictureTransform = Desk.picture
        desk.editor.layoutIfNeeded()
        let picture = Shades(desk.render()), path = desk.editor.pen.outline.cgPath
        let labels = desk.editor.subviews.filter { !$0.isHidden }.map { $0.frame.insetBy(dx: -2, dy: -2) }
        for place in Sketch.grid(over: CGRect(x: 0, y: 0, width: 300, height: 300), step: 9) {
            let here = desk.place(place), shade = picture[here]
            // The line and the points are drawn over the edge.
            guard path.distance(to: place / 300) * 300 > 8, !labels.contains(where: { $0.contains(here) }) else { continue }
            let isInside = path.contains((place / 300).cgPoint, using: .winding)
            #expect(isInside ? shade == [255, 255, 255] : shade.allSatisfy { (145...165).contains($0) }, "\(shade) at \(place)")
        }
        #expect(picture[desk.place(SIMD2(-15, 150))] == [255, 255, 255])
    }

    @Test("Lines and points are the same size on the screen however far the page is zoomed", arguments: [0.5, 1, 4])
    func zoom(scale: Double) {
        let desk = Desk(Self.square, zoom: scale), picture = Shades(desk.render())
        // Across the middle of the left side: white, green, white.
        let row = stride(from: 50.0, to: 70, by: 0.5).map { picture[desk.onScreen(SIMD2(60 + ($0 - 60) / scale, 150))] }
        let green = row.filter { $0[1] > $0[0] + 60 }.count
        #expect((1...3).contains(green), "\(green) half points")
        // It's as easy to hit, too.
        let pen = desk.editor.pen, corner = pen.outline.loops[0][0].position.applying(pen.screen)
        #expect(pen.grip(at: corner - SIMD2(15, 15), with: .finger) == .point(OutlinePen.Index(loop: 0, point: 0)))
        #expect(pen.grip(at: corner - SIMD2(17, 17), with: .finger) == .paper(.add))
        #expect(simd_distance(corner, SIMD2(desk.onScreen(SIMD2(60, 60)))) < 1e-6)
    }

    @Test("A picture that isn't anywhere, or is far too large or small, can still be looked at and touched", arguments: [
        CGAffineTransform(scaleX: 0, y: 0), CGAffineTransform(scaleX: 300, y: 0), CGAffineTransform(scaleX: .nan, y: 300),
        CGAffineTransform(a: 300, b: 0, c: 0, d: 300, tx: .infinity, ty: 0), CGAffineTransform(scaleX: 1e-9, y: 1e-9),
        CGAffineTransform(scaleX: 1e9, y: 1e9), CGAffineTransform(scaleX: 1e200, y: 1e200),
    ])
    func nowhere(transform: CGAffineTransform) {
        let enormous = UnitPath(CGPath(ellipseIn: CGRect(x: -1e30, y: -1e30, width: 2e30, height: 2e30), transform: nil), in: .unit)
        let traced = EditableOutline(polygons: Sketch.circle(0, 0, 90).map { $0 * 1e304 }).path
        for path in [nil, Sketch.letter("&"), enormous, traced] {
            let desk = Desk(path, picture: transform), editor = desk.editor
            // The second time there isn't any of the view to see either.
            for size in [Desk.size, .zero] {
                editor.frame.size = size
                editor.layoutIfNeeded()
                for start in [CGPoint.zero, CGPoint(x: 150, y: 200)] where editor.touchDown(at: start, time: 0, with: .finger) {
                    editor.touchMoved(through: Sketch.circle(150, 200, 90).map(\.cgPoint))
                    editor.touchUp(at: 1)
                }
                editor.hover(at: CGPoint(x: 150, y: 200))
                _ = desk.points.map(\.accessibilityFrameInContainerSpace)
                _ = desk.render()
                #expect(editor.pen.outline.isSound)
            }
        }
    }

    // MARK: On the page

    @Test("What's drawn cuts the picture on the page, and the text makes way. Each change is one step to undo")
    func onPage() throws {
        let page = try MugPage()
        var states = [page.state]
        page.draw(Sketch.mug)
        states.append(page.state)
        page.draw(Sketch.insideHandle)
        states.append(page.state)
        #expect(page.isClear)
        let point = page.editor.pen.outline.loops[0][0].position * 300
        page.draw([point, point + SIMD2(-15, 10), point + SIMD2(-30, 20)])
        states.append(page.state)
        #expect(page.isClear)
        page.editor.removeOutline()
        states.append(page.state)
        #expect(states.map { $0.path == nil } == [true, false, false, false, true])
        for (before, after) in zip(states, states.dropFirst()) { #expect(before.lines != after.lines) }

        for state in states.dropLast().reversed() {
            page.canvas.undoManager?.undo()
            #expect(page.state == state)
        }
        #expect(page.canvas.undoManager?.canUndo == false)
    }

    @Test("A traced picture can be opened and changed, and the text on the page follows it")
    func traced() throws {
        let page = try MugPage(clippedBy: .alphaChannel()), start = page.canvas.page, before = page.editor.pen.outline
        // It's few enough points to work with, and there's a hole where the handle is.
        #expect((8...30).contains(before.indices.count))
        #expect(before.areas.map { $0 > 0 } == [true, false])
        #expect(page.isClear)
        let traced = page.state, sheet = Sheet(cell: page.canvas.bounds.size, columns: 2)
        sheet.add("Traced", page.show)

        let corner = try #require(before.indices.min { a, b in
            let corner = SIMD2(0.0, 1)
            return simd_distance(before[a].position, corner) < simd_distance(before[b].position, corner)
        })
        let place = before[corner].position * 300
        page.draw([place, place])
        #expect(page.editor.pen.selection == corner && page.canvas.page == start, "Looking at a point changes nothing")

        // The bottom left corner of the mug is pulled out to the edge of the page.
        page.draw((0...10).map { place + SIMD2(-3, 2) * Double($0) })
        sheet.add("Its corner pulled out", page.show)
        Render.save(sheet.image, as: "editor-traced")
        #expect(page.state.lines != traced.lines)
        #expect(page.isClear)
        let after = page.editor.pen.outline
        for index in before.indices where index != corner { #expect(after[index].position == before[index].position) }

        page.canvas.undoManager?.undo()
        #expect(page.state == traced && page.canvas.page == start)
    }

    // MARK: Proofs

    @Test("Proofs: a mug is drawn around, and then the space inside its handle is cut out")
    func proofOfMug() {
        let sheet = Sheet(cell: Desk.size, columns: 4)
        for background in Desk.Background.allCases where background != .nothing {
            let desk = Desk(background: background)
            desk.draw(Sketch.mug, share: 0.6)
            sheet.add("\(background): drawing", desk.show)
            desk.editor.touchCancelled()
            desk.draw(Sketch.mug)
            sheet.add("lifted", desk.show)
            desk.draw(Sketch.insideHandle, share: 0.7)
            sheet.add("inside the handle", desk.show)
            desk.editor.touchCancelled()
            desk.draw(Sketch.insideHandle)
            sheet.add("lifted", desk.show)
        }
        Render.save(sheet.image, as: "editor-mug")
    }

    @Test("Proofs: points, handles, crowds, and pictures that are turned and squashed")
    func proofOfPoints() {
        let sheet = Sheet(cell: Desk.size, columns: 4)
        for background in [Desk.Background.light, .dark, .busy] {
            let desk = Desk(background: background)
            desk.draw(Sketch.mug)
            desk.tap(desk.editor.pen.outline.loops[0].first { $0.isSmooth }.map { $0.position * 300 } ?? .zero)
            sheet.add("a smooth point", desk.show)
        }
        let corner = Desk(Self.square, Self.hole)
        corner.tap(SIMD2(240, 60))
        sheet.add("a corner", corner.show)
        let adding = Desk(Self.square, background: .busy)
        adding.draw(Sketch.circle(240, 150, 45), share: 0.7)
        sheet.add("adding", adding.show)
        let nothing = Desk()
        sheet.add("nothing yet", nothing.show)
        let refused = Desk(Self.square)
        refused.draw(Sketch.circle(150, 150, 60, turns: 0.5))
        sheet.add("not all the way around", refused.show)
        sheet.add("a letter", Desk(Sketch.letter("&")).show)
        let small = Desk(Sketch.letter("&"), picture: CGAffineTransform(a: 90, b: 0, c: 0, d: 90, tx: 135, ty: 150))
        sheet.add("a small one", small.show)
        let turned = Desk(nil, picture: CGAffineTransform(translationX: 80, y: 90).rotated(by: 0.5).scaledBy(x: 300, y: 130))
        turned.draw(Sketch.mug)
        turned.draw(Sketch.insideHandle)
        sheet.add("turned and squashed", turned.show)
        let whole = Desk(.rectangle)
        sheet.add("all of the picture", whole.show)
        let enlarged = CGAffineTransform(a: 900, b: 0, c: 0, d: 900, tx: -120, ty: -200)
        let large = Desk(Sketch.letter("R"), picture: enlarged, background: .light)
        sheet.add("larger than the view", large.show)
        for (name, place) in [("a point", SIMD2(60.0, 240)), ("a side", SIMD2(60, 150)), ("inside", SIMD2(150, 150)),
                              ("outside", SIMD2(270, 270))] {
            let pointed = Desk(Self.square, background: .light)
            pointed.editor.hover(at: pointed.place(place))
            sheet.add("pointer over \(name)", pointed.show)
        }
        Render.save(sheet.image, as: "editor-points")
    }

    @Test("Proofs: lines drawn by hand, under the outlines that come of them")
    func proofOfStrokes() {
        let sheet = Sheet(cell: CGSize(width: 300, height: 310), columns: 5)
        let shapes = [Sketch.circle(150, 155, 110), Sketch.polygon((50, 55), (250, 55), (250, 255), (50, 255)),
                      Sketch.star(150, 165, 125), Sketch.blob(150, 155, 110, seed: 4), Sketch.mug]
        for hand in [Sketch.Hand.careful, .normal, .fast] {
            for (index, shape) in shapes.enumerated() {
                let samples = hand.draw(shape, seed: index + 1)
                let outline = EditableOutline(loops: Stroke(samples, tolerance: 2.5)?.outline() ?? [])
                sheet.add("\(Int(hand.speed)) pt/s, \(samples.count) places, \(outline.indices.count) points") { context in
                    context.setStrokeColor(UIColor.systemRed.cgColor)
                    context.setLineJoin(.round)
                    context.setLineWidth(4)
                    context.setAlpha(0.35)
                    context.addLines(between: samples.map(\.cgPoint))
                    context.strokePath()
                    context.setAlpha(1)
                    context.setStrokeColor(UIColor.black.cgColor)
                    context.setFillColor(UIColor.black.cgColor)
                    context.setLineWidth(1)
                    context.addPath(outline.path.cgPath(in: .unit))
                    context.strokePath()
                    for point in outline.loops.joined() {
                        let mark = CGRect(origin: point.position.cgPoint, size: .zero).insetBy(dx: -3.5, dy: -3.5)
                        if point.isSmooth { context.strokeEllipse(in: mark) } else { context.fill(mark) }
                    }
                }
            }
        }
        Render.save(sheet.image, as: "editor-strokes")
    }
}

/// An editor over a picture, and everything it has reported. Places are in points on a picture that's 300 across and down.
@MainActor
private final class Desk {
    enum Background: CaseIterable { case light, dark, busy, nothing }

    static let size = CGSize(width: 360, height: 400)
    /// Where the picture is, unless it says otherwise.
    static let picture = CGAffineTransform(a: 300, b: 0, c: 0, d: 300, tx: 30, ty: 60)

    let editor = ClippingPathEditor(frame: CGRect(origin: .zero, size: size))
    private(set) var reports: [(path: UnitPath, isFinished: Bool)] = []
    /// What the editor is in, which is how it finds out that it's zoomed.
    private let screen: UIView, page = UIView()
    private let picture: CGImage?

    convenience init(_ lines: [SIMD2<Double>]..., zoom: Double = 1, background: Background? = nil) {
        let loops = lines.flatMap { EditableOutline(polygons: $0.map { $0 / 300 }).loops }
        self.init(loops.isEmpty ? nil : EditableOutline(loops: loops).path, zoom: zoom, background: background)
    }

    init(_ path: UnitPath?, picture transform: CGAffineTransform = picture, zoom: Double = 1, background: Background? = nil) {
        screen = UIView(frame: CGRect(x: 0, y: 0, width: Self.size.width * zoom, height: Self.size.height * zoom))
        picture = background.map(Self.mug)
        page.frame = editor.frame
        page.layer.anchorPoint = .zero
        page.layer.position = .zero
        page.transform = CGAffineTransform(scaleX: zoom, y: zoom)
        page.addSubview(editor)
        screen.addSubview(page)
        editor.pictureTransform = transform
        editor.path = path
        editor.onChange = { [unowned self] in reports.append(($0, $1)) }
        editor.layoutIfNeeded()
    }

    /// Where a place on the picture is in the view.
    func place(_ place: SIMD2<Double>) -> CGPoint { (place / 300).applying(editor.pictureTransform).cgPoint }

    func onScreen(_ place: SIMD2<Double>) -> CGPoint { self.place(place).applying(page.transform) }

    func isInside(_ place: SIMD2<Double>) -> Bool {
        editor.path?.cgPath(in: .unit).contains((place / 300).cgPoint, using: .winding) ?? false
    }

    var hint: String? { editor.subviews.compactMap { $0 as? UILabel }.first { !$0.isHidden }?.text }
    var points: [UIAccessibilityElement] { (editor.accessibilityElements ?? []).compactMap { $0 as? UIAccessibilityElement } }

    /// Draws a line by hand. If it's only a share of it, the finger isn't lifted.
    func draw(_ way: [SIMD2<Double>], share: Double = 1) {
        let samples = Sketch.Hand.normal.draw(way, seed: 2).map(place), count = Int(Double(samples.count) * share)
        #expect(editor.touchDown(at: samples[0], time: 0, with: .finger))
        for index in stride(from: 1, to: count, by: 2) {
            let next = min(index + 2, count)
            editor.touchMoved(through: Array(samples[index..<next]), predicted: Array(samples[next..<min(next + 2, samples.count)]))
        }
        if share == 1 { editor.touchUp(at: 1) }
    }

    func drag(_ places: SIMD2<Double>..., then: (UnitPath?) -> Void = { _ in }) {
        #expect(editor.touchDown(at: place(places[0]), time: 0, with: .finger))
        for next in places.dropFirst() {
            editor.touchMoved(through: [place(next)])
            then(reports.last?.path)
        }
        editor.touchUp(at: 1)
    }

    func tap(_ place: SIMD2<Double>) { drag(place) }

    /// The picture with the editor over it, on white.
    func show(in context: CGContext) {
        if let picture {
            context.saveGState()
            context.concatenate(editor.pictureTransform.concatenating(page.transform))
            UIImage(cgImage: picture).draw(in: .unit)
            context.restoreGState()
        }
        screen.layer.render(in: context)
    }

    func render() -> CGImage {
        let sheet = Sheet(cell: screen.bounds.size, columns: 1)
        sheet.add(nil, show)
        return sheet.image
    }

    /// A photograph of a mug, near enough.
    static func mug(on background: Background) -> CGImage {
        let format = UIGraphicsImageRendererFormat()
        (format.scale, format.opaque) = (2, false)
        let size = CGSize(width: 300, height: 300)
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let context = renderer.cgContext
            switch background {
            case .light: UIColor(white: 0.97, alpha: 1).setFill()
            case .dark: UIColor(white: 0.08, alpha: 1).setFill()
            case .busy: UIColor.systemTeal.setFill()
            case .nothing: UIColor.clear.setFill()
            }
            context.fill(CGRect(origin: .zero, size: size))
            if background == .busy {
                let colors: [UIColor] = [.systemGreen, .systemRed, .white, .black, .systemYellow, .systemBlue, .systemPink]
                var random = Sketch.Random(12)
                for index in 0..<260 {
                    colors[index % colors.count].setFill()
                    let place = random.place(0...300), width = random.number(6...30), height = width * random.number(0.3...2)
                    context.fill(CGRect(x: place.x - width / 2, y: place.y - width / 2, width: width, height: height))
                }
            }
            let mug = CGMutablePath()
            for line in [Sketch.mug, Sketch.insideHandle.reversed()] {
                mug.addLines(between: line.map(\.cgPoint))
                mug.closeSubpath()
            }
            context.addPath(mug)
            context.clip()
            let isDark = background == .dark, start = CGPoint(x: 40, y: 60), end = CGPoint(x: 265, y: 255)
            let shades = isDark ? [UIColor(white: 0.16, alpha: 1), UIColor(white: 0.3, alpha: 1)] : [.systemIndigo, .systemCyan]
            let gradient = CGGradient(colorsSpace: nil, colors: shades.map(\.cgColor) as CFArray, locations: nil)
            if let gradient { context.drawLinearGradient(gradient, start: start, end: end, options: []) }
        }.cgImage!
    }
}

/// A page of text with a mug on it, and the clipping path tool in use on the mug.
@MainActor
private struct MugPage {
    /// What a change changes.
    struct State: Equatable {
        let path: ClippingPath?
        let lines: [String]
    }

    let editor: ClippingPathEditor
    private let sample: CanvasSample
    var canvas: LayoutCanvasView { sample.canvas }

    init(clippedBy clippingPath: ClippingPath? = nil) throws {
        let mug = PageItem.Picture(UIImage(cgImage: Desk.mug(on: .nothing)), clippingPath: clippingPath)
        sample = CanvasSample(PageLayout(size: CGSize(width: 400, height: 440), items: [
            .text(id: "text", frame: CGRect(x: 20, y: 20, width: 360, height: 400)),
            PageItem(id: "mug", frame: CGRect(x: 70, y: 70, width: 270, height: 270), rotation: .radians(-0.1),
                     runaround: Runaround(.clippingPath, outset: 7, ignoresHoles: false), content: .picture(mug)),
        ], stories: [PageStory(text: Sample.text(Sample.paragraphs(6), font: Sample.georgia.withSize(11)), frames: ["text"])]))
        sample.canvas.tool = .clippingPath
        sample.canvas.selection = "mug"
        sample.canvas.layoutIfNeeded()
        editor = try #require(sample.canvas.editor)
    }

    var state: State {
        canvas.layoutIfNeeded()
        return State(path: canvas.page["mug"]?.picture?.clippingPath, lines: canvas.flow[frame: "text"]?.lines.map(\.text) ?? [])
    }

    /// Goes from place to place and lets go. The page is laid out all the while, as it would be on a screen.
    func draw(_ way: [SIMD2<Double>]) {
        let places = way.map { ($0 / 300).applying(editor.pictureTransform).cgPoint }
        #expect(editor.touchDown(at: places[0], time: 0, with: .fine))
        for place in places.dropFirst() {
            editor.touchMoved(through: [place])
            canvas.layoutIfNeeded()
        }
        editor.touchUp(at: 1)
    }

    /// Whether there's no text over what's inside the outline.
    var isClear: Bool {
        let text = Shades(Render.text(of: canvas.page, canvas.flow, scale: 1), scale: 1)
        let path = editor.pen.outline.path.cgPath(in: .unit), toPicture = editor.pictureTransform.inverted()
        return Sketch.grid(over: canvas.bounds, step: 1).allSatisfy {
            text.alpha(at: $0.cgPoint) < 128 || !path.contains($0.cgPoint.applying(toPicture), using: .winding)
        }
    }

    func show(in context: CGContext) { UIImage(cgImage: sample.screen()).draw(in: canvas.bounds) }
}

/// Fingers and a Pencil, for the recognizer to follow.
@MainActor
private final class Fingers {
    private let recognizer: UIGestureRecognizer
    private let desk: Desk
    private let event = Event()

    init(_ desk: Desk) {
        self.desk = desk
        recognizer = desk.editor.gestureRecognizers![0]
    }

    func finger(at place: SIMD2<Double>, _ type: UITouch.TouchType = .direct) -> Touch {
        Touch(desk.place(place), type, in: desk.editor)
    }

    func begin(_ touch: Touch) { recognizer.touchesBegan([touch], with: event) }

    func move(_ touch: Touch, to place: SIMD2<Double>) {
        touch.place = desk.place(place)
        recognizer.touchesMoved([touch], with: event)
    }

    func end(_ touch: Touch, at place: SIMD2<Double>? = nil) {
        if let place { touch.place = desk.place(place) }
        recognizer.touchesEnded([touch], with: event)
    }

    final class Touch: UITouch {
        var place: CGPoint
        private let kind: UITouch.TouchType
        private let over: UIView

        init(_ place: CGPoint, _ kind: UITouch.TouchType, in view: UIView) {
            (self.place, self.kind, over) = (place, kind, view)
            super.init()
        }

        override var type: UITouch.TouchType { kind }
        override var view: UIView? { over }
        override var timestamp: TimeInterval { 0 }
        override func location(in view: UIView?) -> CGPoint { place }
        override func preciseLocation(in view: UIView?) -> CGPoint { place }
    }

    private final class Event: UIEvent {
        override func coalescedTouches(for touch: UITouch) -> [UITouch]? { [touch] }
        override func predictedTouches(for touch: UITouch) -> [UITouch]? { [] }
    }
}

/// Drawings side by side, with captions.
@MainActor
private final class Sheet {
    private let cell: CGSize
    private let columns: Int
    private var drawings: [CGImage] = [], captions: [String?] = []

    init(cell: CGSize, columns: Int) { (self.cell, self.columns) = (cell, columns) }

    func add(_ caption: String?, _ draw: (CGContext) -> Void) {
        captions.append(caption)
        drawings.append(Self.image(cell) { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: cell))
            draw(context)
        })
    }

    var image: CGImage {
        guard columns > 1 else { return drawings[0] }
        let rows = (drawings.count + columns - 1) / columns, width = cell.width + 10, height = cell.height + 26
        return Self.image(CGSize(width: width * Double(columns), height: height * Double(rows))) { _ in
            UIColor(white: 0.85, alpha: 1).setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: width * Double(columns), height: height * Double(rows)))
            for (index, drawing) in drawings.enumerated() {
                let origin = CGPoint(x: Double(index % columns) * width + 5, y: Double(index / columns) * height + 21)
                let caption = NSAttributedString(string: captions[index] ?? "", attributes: [.font: UIFont.systemFont(ofSize: 12)])
                caption.draw(at: CGPoint(x: origin.x, y: origin.y - 17))
                UIImage(cgImage: drawing).draw(in: CGRect(origin: origin, size: cell))
            }
        }
    }

    private static func image(_ size: CGSize, _ draw: (CGContext) -> Void) -> CGImage {
        let format = UIGraphicsImageRendererFormat()
        (format.scale, format.preferredRange) = (2, .standard)
        return UIGraphicsImageRenderer(size: size, format: format).image { draw($0.cgContext) }.cgImage!
    }
}

/// The colors in an image, by place in points.
private struct Shades: Equatable {
    private let pixels: [UInt8]
    private let width: Int, height: Int, scale: Double

    init(_ image: CGImage, scale: Double = 2) {
        (width, height, self.scale) = (image.width, image.height, scale)
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        pixels.withUnsafeMutableBytes { bytes in
            let context = CGContext(data: bytes.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                                    bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        self.pixels = pixels
    }

    private func first(at place: CGPoint) -> Int? {
        let x = Int((place.x * scale).rounded(.down)), y = Int((place.y * scale).rounded(.down))
        return x >= 0 && y >= 0 && x < width && y < height ? (y * width + x) * 4 : nil
    }

    subscript(place: CGPoint) -> [Int] { first(at: place).map { pixels[$0..<($0 + 3)].map(Int.init) } ?? [] }
    func alpha(at place: CGPoint) -> Int { first(at: place).map { Int(pixels[$0 + 3]) } ?? 0 }
}
