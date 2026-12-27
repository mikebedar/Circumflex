import XCTest

/// Does to the pages what someone with an iPad would do, and checks where the text went.
@MainActor
final class CircumflexDemoUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "These tests need the room there is on an iPad")
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    // MARK: Going from page to page

    /// The list comes in when its button is touched, and when a finger pulls it in from the edge of the screen.
    func testOpeningTheListOfPages() {
        open("pictures")
        choose("magazine")
        _ = item("jar")
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
        drag(from: edge, to: edge.withOffset(CGVector(dx: 300, dy: 0)))
        let row = app.buttons["page-pictures"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), "The list of pages didn't come along with the finger")
        row.tap()
        _ = item("pear")
    }

    // MARK: Moving and resizing

    /// The jar stands on the columns of text, and the text is selected. A finger on the jar takes the jar all the same.
    func testDraggingAPictureAcrossTextThatIsSelected() {
        open("magazine")
        let body = item("body"), jar = item("jar"), all = words(in: "body", "continued")
        body.tap()
        let frame = body.frame, place = jar.frame, column = frame.width / 3
        drag(from: middle(of: jar), to: middle(of: jar).withOffset(CGVector(dx: column, dy: 0)))

        XCTAssertEqual(body.frame, frame, "The text was dragged away from under the jar")
        XCTAssertGreaterThan(jar.frame.midX, place.midX + column / 2, "The jar didn't come along")
        XCTAssertEqual(words(in: "body", "continued"), all, "Words went missing")
    }

    /// The pear waits under a block of text. In the middle of it the text goes around, and once it's gone the text closes up.
    func testPuttingAPictureInTheMiddleOfTextAndTakingItOut() {
        open("pictures")
        let block = item("block"), pear = item("pear"), words = block.label, shelf = middle(of: pear), empty = photograph()
        drag(from: shelf, to: middle(of: block))

        let full = photograph(), around = pear.frame.insetBy(dx: -20, dy: -20)
        XCTAssertEqual(block.label, words, "The words changed")
        XCTAssertFalse(block.isOverset, "Some of the text has no room")
        XCTAssertNotNil(full.change(since: empty, in: block.frame), "The text took no notice of the pear")
        XCTAssertEqual(full.amount(of: .ink, in: block.frame) / empty.amount(of: .ink, in: block.frame), 1, accuracy: 0.03,
                       "Some of the text can't be seen")
        XCTAssertGreaterThan(full.distanceFromInkToColor(in: around) ?? 0, 9, "There's text under the pear, or too close to it")
        XCTAssertGreaterThan(full.amount(of: .ink, in: around), 100, "The text jumped over the pear and didn't go around it")

        undo()
        XCTAssertNil(photograph().change(since: empty, in: block.frame), "Undo didn't close the text up")
        redo()
        XCTAssertNil(photograph().change(since: full, in: block.frame), "Redo didn't put the pear back in the middle")
        drag(from: middle(of: pear), to: shelf)
        XCTAssertNil(photograph().change(since: empty, in: block.frame), "The text didn't close up as it was")
        undo()
        XCTAssertNil(photograph().change(since: full, in: block.frame), "Undo didn't put the pear back in the middle")
    }

    /// Making the first frame shorter pushes its last words into the second one, and what was there into the third.
    func testResizingAFramePassesTextToTheNext() {
        open("links")
        let first = item("first"), second = item("second"), before = (first.label, second.label)
        let all = words(in: "first", "second", "third")
        first.tap()
        let foot = first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1))
        drag(from: foot, to: foot.withOffset(CGVector(dx: 0, dy: -first.frame.height * 0.4)))

        XCTAssertLessThan(first.label.count, before.0.count, "The frame has no less text in it")
        XCTAssertTrue(before.0.hasPrefix(String(first.label.prefix(80))), "The first frame starts somewhere else")
        XCTAssertNotEqual(second.label, before.1, "The next frame didn't take up the words")
        XCTAssertTrue(all.hasPrefix(words(in: "first", "second", "third")), "Words went missing between the frames")
        undo()
        XCTAssertEqual(first.label, before.0, "Undo didn't bring the words back")
        XCTAssertEqual(second.label, before.1)
    }

    // MARK: Linking

    /// The story on the page doesn't fit in three frames. The fourth is empty until it's linked to the third.
    func testLinkingFramesAndUnlinkingThem() {
        open("links")
        let third = item("third"), fourth = item("fourth"), tools = app.segmentedControls.buttons
        XCTAssertEqual(fourth.label, "Empty text frame")
        XCTAssertTrue(third.isOverset, "The story should be too long for three frames")

        tools["Link"].tap()
        third.tap()
        fourth.tap()
        XCTAssertTrue(third.wait(for: \.isOverset, toEqual: false, timeout: 5),
                      "The frame is still marked, though the story carries on")
        let rest = fourth.label
        XCTAssertGreaterThan(rest.count, 100, "The story didn't carry on in the frame it was linked to")

        tools["Unlink"].tap()
        third.tap()
        XCTAssertTrue(fourth.wait(for: \.label, toEqual: "Empty text frame", timeout: 5),
                      "There's still text in the frame that was unlinked")
        XCTAssertTrue(third.isOverset, "Nothing says that the story doesn't fit any more")

        undo()
        XCTAssertEqual(fourth.label, rest, "Undo didn't mend the link")
        undo()
        XCTAssertEqual(fourth.label, "Empty text frame", "Undo didn't break the link that was made first")
    }

    // MARK: Clipping paths

    /// A photograph that hasn't been cut out keeps text off all of its box. A loop with a waist, drawn in it with a finger, cuts
    /// it out, and text comes in on both sides of the waist.
    func testCuttingAPictureOutByHand() throws {
        open("pictures")
        let block = item("block"), picture = item("photograph")
        drag(from: middle(of: picture), to: middle(of: block))
        let boxed = photograph(), box = picture.frame, width = box.width * 0.6, height = box.height * 0.42
        /// Places along the loop, or so far outside it.
        func loop(_ beyond: CGFloat) -> [CGPoint] {
            stride(from: 0, to: 2 * CGFloat.pi, by: .pi / 40).map { angle in
                let x = cos(angle), y = sin(angle), waist = 0.35 + 1.3 * y * y
                let way = CGVector(dx: width * y * (2.6 * x * x - waist), dy: height * x), out = beyond / hypot(way.dx, way.dy)
                return CGPoint(x: box.midX + width * x * waist + out * way.dy, y: box.midY + height * y - out * way.dx)
            }
        }
        let left = CGRect(x: box.minX, y: box.midY - box.height * 0.1, width: box.width * 0.12, height: box.height * 0.2)
        let sides = [left, left.offsetBy(dx: box.width - left.width, dy: 0)]
        for side in sides { XCTAssertEqual(boxed.amount(of: .paper, in: side), 0, "The photograph isn't in front of the text") }

        picture.tap()
        app.segmentedControls.buttons["Draw Path"].tap()
        try Finger.draw(through: loop(0))
        app.buttons["tool-done"].tap()
        let cut = photograph()
        XCTAssertFalse(loop(-5).map(cut.kind).contains(.paper), "Part of what's inside the line has been cut away")
        XCTAssertEqual(Set(loop(6).map(cut.kind)), [.paper], "There's something too close to the outside of the line")
        for side in sides { XCTAssertGreaterThan(cut.amount(of: .ink, in: side), 5, "The text didn't come in to the waist") }
        XCTAssertFalse(block.isOverset, "Some of the text has no room")

        undo()
        XCTAssertNil(photograph().change(since: boxed, in: block.frame), "Undo didn't put the photograph back in its box")
    }

    // MARK: Settings

    /// With three columns there's text in the middle of the frame, and with two there's the gutter.
    func testChangingTheNumberOfColumns() {
        open("columns")
        let frame = item("three"), all = words(in: "three")
        frame.tap()
        let columns = control(app.steppers["columns"]), box = frame.frame
        let middle = CGRect(x: box.midX - 2, y: box.minY + 4, width: 4, height: box.height * 0.6)
        XCTAssertGreaterThan(Photograph.take().amount(of: .ink, in: middle), 0)

        columns.buttons.element(boundBy: 0).tap()
        XCTAssertEqual(Photograph.take().amount(of: .ink, in: middle), 0,
                       "There's text where the space between two columns should be")
        XCTAssertEqual(words(in: "three"), all, "The same words should be there in two columns")
        undo()
        XCTAssertGreaterThan(Photograph.take().amount(of: .ink, in: middle), 0, "Undo didn't bring the third column back")
    }

    /// The iPad lies on its side, because then the inspector stands beside the page on every version of iPadOS.
    func testGivingAFrameTheShapeOfAnEllipse() {
        XCUIDevice.shared.orientation = .landscapeLeft
        open("columns")
        let frame = item("three")
        frame.tap()
        let shape = control(app.buttons["frame-shape"]), box = frame.frame, before = Photograph.take()
        // Inside the box and outside the ellipse, and clear of the handle in the corner.
        let corner = CGRect(x: box.minX + 14, y: box.minY + 14, width: box.width * 0.08 - 14, height: box.height * 0.2 - 14)
        XCTAssertGreaterThan(before.amount(of: .ink, in: corner), 0)

        shape.tap()
        app.buttons["Ellipse"].tap()
        XCTAssertTrue(shape.waitForExistence(timeout: 5))
        let after = Photograph.take()
        XCTAssertEqual(after.amount(of: .ink, in: corner), 0, "There's text in the corner, outside the ellipse")
        XCTAssertGreaterThan(after.amount(of: .ink, in: box), before.amount(of: .ink, in: box) / 2, "The ellipse isn't filled")
        undo()
        XCTAssertNil(Photograph.take().change(since: before, in: box), "Undo didn't put the text back")
    }

    func testChoosingBalancedLines() {
        XCUIDevice.shared.orientation = .landscapeLeft
        open("wrapping")
        let frame = item("standard"), all = words(in: "standard")
        frame.tap()
        let mode = control(app.buttons["wrapping"]), before = Photograph.take()
        XCTAssertTrue("\(mode.label) \(mode.value ?? "")".contains("Standard"))

        mode.tap()
        app.buttons["Balanced"].tap()
        XCTAssertTrue(mode.waitForExistence(timeout: 5))
        XCTAssertTrue("\(mode.label) \(mode.value ?? "")".contains("Balanced"))
        XCTAssertNotNil(Photograph.take().change(since: before, in: frame.frame), "The lines end where they did before")
        XCTAssertEqual(words(in: "standard"), all, "The words should be the same, however they're divided into lines")
        undo()
        XCTAssertNil(Photograph.take().change(since: before, in: frame.frame), "Undo didn't put the lines back")
    }

    /// Beside the shorter lines of a quote, text comes into the quote's frame. It doesn't once the frame is what it goes around.
    func testDraggingAQuoteThatTextFollowsLineByLine() {
        XCUIDevice.shared.orientation = .landscapeLeft
        open("quotes")
        let quote = item("stream"), all = words(in: "chapter"), place = quote.frame
        func check(_ when: String) {
            let photograph = photograph(), around = quote.frame.insetBy(dx: -20, dy: -20)
            XCTAssertGreaterThan(photograph.amount(of: .ink, in: quote.frame), 60, "\(when), the text keeps clear of the whole frame")
            XCTAssertGreaterThan(photograph.distanceFromInkToColor(in: around) ?? 0, 5, "\(when), the text is too close to the quote")
        }
        check("To begin with")
        drag(from: middle(of: quote), to: middle(of: quote).withOffset(CGVector(dx: 40, dy: 70)))
        XCTAssertGreaterThan(quote.frame.midY, place.midY + 40, "The quote didn't come along")
        check("After a drag")

        quote.tap()
        let shape = app.buttons["runaround-shape"]
        // It's further down in the inspector.
        let columns = control(app.steppers["columns"]).coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
        columns.press(forDuration: 0.05, thenDragTo: columns.withOffset(CGVector(dx: 0, dy: -400)), withVelocity: .default,
                      thenHoldForDuration: 0.1)
        XCTAssertTrue(shape.waitForExistence(timeout: 5))
        XCTAssertTrue("\(shape.label) \(shape.value ?? "")".contains("Lines of text"))
        shape.tap()
        app.buttons["Box"].tap()
        XCTAssertTrue(shape.waitForExistence(timeout: 5))
        XCTAssertEqual(photograph().amount(of: .ink, in: quote.frame), 0, "There's text in the box it's supposed to go around")
        undo()
        check("After undoing that")
        XCTAssertEqual(words(in: "chapter"), all, "Words went missing")
    }

    /// The lines of a poem slide aside for a balloon, and go back when it has gone. None of them is broken, so the poem stays as
    /// long as it was. It gets longer as soon as its text goes beside the balloon.
    func testDraggingABalloonThroughAPoem() {
        XCUIDevice.shared.orientation = .landscapeLeft
        open("sliding")
        let balloon = item("balloon"), poem = item("poem")
        // The page moves over when the inspector opens, so that's done before there are any pictures of it.
        balloon.tap()
        _ = control(app.buttons["runaround-shape"])
        func end(of photograph: Photograph) -> CGFloat { photograph.extent(of: .ink, in: poem.frame)?.maxY ?? 0 }
        /// To the foot of the page, where it's too far from the poem to move any of it.
        func putAway() {
            let place = middle(of: balloon)
            drag(from: place, to: place.withOffset(CGVector(dx: 0, dy: item("try").frame.midY + 40 - balloon.frame.midY)))
        }
        putAway()
        let before = photograph()

        drag(from: middle(of: balloon), to: middle(of: poem))
        let after = photograph()
        XCTAssertNotNil(after.change(since: before, in: poem.frame.divided(atDistance: 60, from: .maxXEdge).slice),
                        "No line made way for the balloon")
        XCTAssertEqual(end(of: after), end(of: before), accuracy: 2, "A line was broken")

        balloon.tap()
        let behavior = app.buttons["runaround-behavior"]
        // It's further down in the inspector.
        let shape = control(app.buttons["runaround-shape"]).coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
        shape.press(forDuration: 0.05, thenDragTo: shape.withOffset(CGVector(dx: 0, dy: -250)), withVelocity: .default,
                    thenHoldForDuration: 0.1)
        XCTAssertTrue(behavior.waitForExistence(timeout: 5))
        XCTAssertTrue("\(behavior.label) \(behavior.value ?? "")".contains("Slides aside for it"))
        behavior.tap()
        app.buttons["Goes beside it"].tap()
        XCTAssertTrue(behavior.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(end(of: photograph()), end(of: before) + 20, "The text beside the balloon isn't broken anew")
        undo()
        XCTAssertNil(photograph().change(since: after, in: poem.frame), "Undo didn't make the lines whole again")

        putAway()
        XCTAssertNil(photograph().change(since: before, in: poem.frame), "The lines didn't go back")
    }

    /// A tale opens for a pair of glasses, and closes again behind them. Its other lines stay as they are, only further down. If
    /// the text goes beside the glasses instead, those after them are broken anew.
    func testDraggingGlassesThroughATale() {
        XCUIDevice.shared.orientation = .landscapeLeft
        open("room")
        let glasses = item("glasses"), tale = item("tale")
        glasses.tap()
        let shape = control(app.buttons["runaround-shape"])
        /// The last lines, all of which are below the glasses.
        func rest(_ photograph: Photograph) -> [ClosedRange<CGFloat>] { photograph.lines(in: tale.frame).suffix(8) }
        func isSame(_ lines: [ClosedRange<CGFloat>], as others: [ClosedRange<CGFloat>]) -> Bool {
            lines.count == others.count && zip(lines, others).allSatisfy {
                abs($0.lowerBound - $1.lowerBound) < 1.5 && abs($0.upperBound - $1.upperBound) < 1.5
            }
        }
        let open = photograph(), start = middle(of: glasses)
        drag(from: start, to: start.withOffset(CGVector(dx: 0, dy: item("try").frame.midY - glasses.frame.midY)))
        let closed = photograph()
        XCTAssertGreaterThan(open.extent(of: .ink, in: tale.frame)?.maxY ?? 0,
                             (closed.extent(of: .ink, in: tale.frame)?.maxY ?? .infinity) + 40, "The text didn't close")
        XCTAssertTrue(isSame(rest(open), as: rest(closed)), "The lines after the glasses were broken anew")

        drag(from: middle(of: glasses), to: start.withOffset(CGVector(dx: 0, dy: -30)))
        XCTAssertTrue(isSame(rest(photograph()), as: rest(closed)), "The lines after the glasses were broken anew")
        drag(from: middle(of: glasses), to: start)
        glasses.tap()
        let behavior = app.buttons["runaround-behavior"]
        let place = shape.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
        place.press(forDuration: 0.05, thenDragTo: place.withOffset(CGVector(dx: 0, dy: -250)), withVelocity: .default,
                    thenHoldForDuration: 0.1)
        XCTAssertTrue(behavior.waitForExistence(timeout: 5))
        behavior.tap()
        app.buttons["Goes beside it"].tap()
        XCTAssertTrue(behavior.waitForExistence(timeout: 5))
        XCTAssertFalse(isSame(rest(photograph()), as: rest(closed)), "The lines after the glasses weren't broken anew")
        undo()
        XCTAssertTrue(isSame(rest(photograph()), as: rest(closed)), "Undo didn't put the lines back")
    }

    // MARK: Typing

    /// The text on the page changes while someone types, and one undo takes all of it back. When they've finished, the keyboard
    /// makes way for the page, and for the next one they open, even if they've turned the iPad in the meantime.
    func testTypingInAStory() {
        open("magazine")
        let body = item("body"), before = body.label
        body.tap()
        control(app.buttons["edit-text"]).tap()
        let editor = app.textViews["story-text"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let start = editor.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 16, dy: 24))
        start.tap()
        editor.typeText("Stop press. ")
        XCTAssertTrue(body.label.contains("Stop press. "), "What was typed isn't on the page")
        // Typing from here puts the keyboard on the screen away, and the next touch brings it back. That had better not be the
        // one on the button, because the button moves up to make room.
        start.tap()
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 5)
        app.buttons["story-done"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "The keyboard is still up")
        undo()
        XCTAssertEqual(body.label, before, "One undo didn't take back what was typed")
        redo()

        XCUIDevice.shared.orientation = .landscapeLeft
        choose("pictures")
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(window.width, window.height)
        XCTAssertGreaterThan(item("label 2").frame.maxY, window.height * 0.8,
                             "The page doesn't have the whole height of the window")

        let pear = item("pear"), place = pear.frame
        drag(from: middle(of: pear), to: middle(of: item("block")))
        XCTAssertNotEqual(pear.frame, place, "The pear didn't move")
        undo()
        XCTAssertEqual(pear.frame, place, "Undo didn't put the pear back")
        XCTAssertFalse(app.buttons["undo"].isEnabled, "What was typed on the other page can be undone from here")
    }

    // MARK: Text in a SwiftUI layout

    func testTextRunsRoundAViewThatIsDragged() {
        openWithoutInspector("swiftui")
        let column = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Nothing on this page'")).firstMatch
        XCTAssertTrue(column.waitForExistence(timeout: 10))
        _ = Photograph.take() // Which means that nothing is still moving.
        // This is the order VoiceOver reads in as well.
        let read = app.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " ")
        let places = ["Nothing on this page", "The badge works", "This one only counts"]
            .compactMap { read.range(of: $0)?.lowerBound }
        XCTAssertTrue(places.count == 3 && places == places.sorted(),
                      "The columns aren't read in the order of the story: \(read)")

        let before = column.label, badge = middle(of: app.staticTexts["badge"])
        drag(from: badge, to: badge.withOffset(CGVector(dx: -110, dy: -80)))
        XCTAssertLessThan(column.label.count, before.count, "The column should hold less with the badge in the middle of it")
        app.buttons["put-back"].tap()
        XCTAssertTrue(column.wait(for: \.label, toEqual: before, timeout: 5), "The text didn't close up again")
    }

    /// Two fingers make the pear smaller, the next two make it larger, and two more turn it. Each pair goes on from where the
    /// last one left it.
    func testResizingAViewAndTurningIt() {
        openWithoutInspector("swiftui")
        let pear = app.images["pear"], before = pear.frame
        pear.pinch(withScale: 0.6, velocity: -1)
        let small = pear.frame
        XCTAssertLessThan(small.width, before.width * 0.8, "The pear didn't get any smaller")
        pear.pinch(withScale: 1.2, velocity: 1)
        let large = pear.frame
        XCTAssertGreaterThan(large.width, small.width * 1.2, "The pear didn't get any larger")
        pear.rotate(0.8, withVelocity: 1)
        XCTAssertGreaterThan(pear.frame.width / pear.frame.height, large.width / large.height * 1.2, "The pear wasn't turned")
        app.buttons["put-back"].tap()
        XCTAssertTrue(pear.wait(for: \.frame, toEqual: before, timeout: 5), "The pear wasn't put back")
    }

    /// However many columns there are and wherever the cable is, all the words of the telegram are there. When it's sent again,
    /// they come in one after another.
    func testATelegramAroundACable() {
        openWithoutInspector("changes")
        let cable = item("cable"), columns = app.segmentedControls.buttons
        let start = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'The Queen desires to'")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 10), "There's no message")
        /// All that's been sent so far, from one column to the next.
        func message() -> String {
            let others = ["Word by Word", "Valentia to Trinity Bay", "The Queen’s message to the President"]
            return app.staticTexts.allElementsBoundByIndex.map(\.label)
                .filter { text in !others.contains { text.hasPrefix($0) } }.joined(separator: " ")
        }
        func words(_ text: String) -> [Substring] { text.split(whereSeparator: \.isWhitespace) }
        let whole = message(), all = words(whole)
        XCTAssertEqual(all.count, 94, "This isn't the whole message: \(whole)")
        for count in ["2 Columns", "3 Columns"] {
            columns[count].tap()
            let last = Photograph.take()
            XCTAssertEqual(words(message()), all, "Words went missing in \(count)")
            drag(from: middle(of: cable), to: middle(of: cable).withOffset(CGVector(dx: -90, dy: -70)))
            XCTAssertNotNil(Photograph.take().change(since: last, in: app.windows.firstMatch.frame), "The cable didn't move")
            XCTAssertEqual(words(message()), all, "Words went missing with the cable elsewhere in \(count)")
        }

        openWithoutInspector("changes", animations: true)
        XCTAssertTrue(start.waitForExistence(timeout: 10), "Nothing came in")
        let first = words(start.label)
        XCTAssertLessThan(first.count, 60, "It all came at once")
        let hasGrown = NSPredicate { _, _ in MainActor.assumeIsolated { words(start.label).count > first.count + 5 } }
        wait(for: [expectation(for: hasGrown, evaluatedWith: nil)], timeout: 15)
        XCTAssertEqual(words(start.label).prefix(first.count), first[...], "The words that were there have changed")
    }

    /// The type gets smaller with every way that's counted, so that the heart is always full and has room for all of the words.
    func testCountingTheWays() {
        openWithoutInspector("scaling")
        let sonnet = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'HOW DO I'")).firstMatch
        XCTAssertTrue(sonnet.waitForExistence(timeout: 10))
        let more = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'Increment'")).firstMatch, heart = sonnet.frame
        XCTAssertLessThan(heart.maxX, app.windows.firstMatch.frame.maxX, "VoiceOver outlines more than the heart")
        var last = Photograph.take()
        for (ways, end) in zip(4..., ["PRAISE.", "FAITH.", "SAINTS,—", "LIFE!—", "DEATH."]) {
            more.tap()
            let next = Photograph.take(), text = sonnet.label.replacingOccurrences(of: "\u{2060}", with: "")
            XCTAssertTrue(text.hasSuffix(end), "The last words of \(ways) ways have no room: \(text)")
            // Every word is somewhere else, so this is how far they reach.
            let reach = next.change(since: last, in: heart)?.height ?? 0
            XCTAssertGreaterThan(reach, heart.height * 0.72, "The heart isn't full with \(ways) ways")
            last = next
        }
    }

    /// While the poem is read, what hasn't been said is dark. Words that have been stay lit, and all are once it stops.
    func testReadingAloud() {
        openWithoutInspector("words")
        let poem = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'The Owl and the Pussy-Cat'")).firstMatch
        XCTAssertTrue(poem.waitForExistence(timeout: 10))
        let before = Photograph.take(), title = poem.frame.divided(atDistance: 50, from: .minYEdge).slice
        let last = poem.frame.divided(atDistance: 200, from: .maxYEdge).slice, button = item("read")
        button.tap()
        XCTAssertTrue(button.wait(for: \.label, toEqual: "Stop", timeout: 5))
        let isRead = NSPredicate { _, _ in
            MainActor.assumeIsolated {
                let now = Photograph.now()
                return now.change(since: before, in: title) == nil && now.change(since: before, in: last) != nil
            }
        }
        wait(for: [expectation(for: isRead, evaluatedWith: nil)], timeout: 20)
        button.tap()
        XCTAssertTrue(button.wait(for: \.label, toEqual: "Read Aloud", timeout: 5))
        XCTAssertNil(Photograph.take().change(since: before, in: poem.frame), "Some of the words are still dark")
    }

    // MARK: Helpers

    private func open(_ page: String, animations: Bool = false) {
        app.launchArguments = ["-page", page, "-animations", animations ? "YES" : "NO"]
        app.launch()
        fillScreen()
    }

    /// Opens a page that has no inspector. SwiftUI brings back the one that was open when the app was last used, and iPadOS 26.5
    /// sometimes keeps its place free then. So it's closed first, on a page that has one.
    private func openWithoutInspector(_ page: String, animations: Bool = false) {
        open("columns")
        _ = item("three")
        let setting = app.switches.firstMatch
        if setting.exists, app.windows.firstMatch.frame.contains(setting.frame) { app.buttons["show-inspector"].tap() }
        open(page, animations: animations)
    }

    /// From iPadOS 26 on, the app opens in the window it was last left in. These tests need one that's as large as the screen,
    /// and an app that has never seen it any smaller.
    private func fillScreen() {
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard"), window = app.windows.firstMatch
        let ofThisApp = NSPredicate(format: "identifier BEGINSWITH 'window-controls:' AND identifier ENDSWITH '.CircumflexDemo'")
        let controls = system.buttons.matching(ofThisApp).firstMatch, screen = XCUIScreen.main.screenshot().image.size
        XCTAssertTrue(window.waitForExistence(timeout: 10), "The app has no window")
        guard controls.exists, window.frame.size != screen else { return }
        controls.tap()
        system.buttons["Zoom-button"].tap()
        XCTAssertTrue(window.wait(for: \.frame.size, toEqual: screen, timeout: 5), "The window doesn't fill the screen")
        app.launch()
    }

    /// Chooses another page from the list, which is out of sight until it's asked for.
    private func choose(_ page: String) {
        let row = app.buttons["page-\(page)"], button = app.buttons["Show Sidebar"]
        if !row.exists {
            XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 5), "There's no way to the list of pages")
            button.tap()
        }
        XCTAssertTrue(row.waitForExistence(timeout: 5), "\(page) isn't in the list of pages")
        row.tap()
    }

    /// Something on the canvas, by the id of its page item.
    private func item(_ id: String) -> XCUIElement {
        let item = app.descendants(matching: .any).matching(identifier: id).firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 10), "There's no \(id) on the page")
        return item
    }

    /// Something in the inspector, which is opened if it isn't yet. A closed one may still be there, beyond the edge of the screen.
    private func control(_ control: XCUIElement) -> XCUIElement {
        let window = app.windows.firstMatch.frame
        if !control.waitForExistence(timeout: 2) || !window.contains(control.frame) { app.buttons["show-inspector"].tap() }
        XCTAssertTrue(control.waitForExistence(timeout: 5), "It isn't in the inspector")
        return control
    }

    /// The letters in some frames, one after another. Where lines end and which words are hyphenated makes no difference.
    private func words(in frames: String...) -> String { frames.map { item($0).label }.joined().filter(\.isLetter) }

    /// The place on the screen where the middle of something is now. It stays there when the thing is moved.
    private func middle(of element: XCUIElement) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: element.frame.midX, dy: element.frame.midY))
    }

    private func drag(from start: XCUICoordinate, to end: XCUICoordinate) { start.press(forDuration: 0.1, thenDragTo: end) }

    /// On iPadOS 18 an open inspector lies over the tools of an upright page. Touching anything beside it closes it.
    private func undo() {
        let button = app.buttons["undo"]
        if !button.isHittable { app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.5)).tap() }
        button.tap()
    }

    private func redo() { app.buttons["redo"].tap() }

    /// The page with its title selected, so that there are no handles on anything else.
    private func photograph() -> Photograph {
        item("title").tap()
        return .take()
    }
}

private extension XCUIElement {
    /// Whether a text frame says there's more text than it has room for.
    var isOverset: Bool { value as? String == "Some of the text doesn't fit" }
}
