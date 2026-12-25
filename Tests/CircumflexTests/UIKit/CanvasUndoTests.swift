import Testing
import UIKit
@testable import Circumflex

@MainActor @Suite("Undo, when more has happened than what's undone")
struct CanvasUndoTests {
    /// Something else that can be undone in the same window.
    @MainActor private final class Field {
        private(set) var undone = 0
        func change(_ undoManager: UndoManager) { undoManager.registerUndo(withTarget: self) { $0.undone += 1 } }
    }

    /// Waits until the app would get to the next event.
    private func nextEvent() async {
        await withCheckedContinuation { waiting in RunLoop.main.perform { waiting.resume() } }
    }

    // MARK: The canvas goes, or shows something else

    @Test("Once a canvas has gone, nothing is left of what was done on it", arguments: [true, false])
    func gone(groupsByEvent: Bool) {
        let undoManager = UndoManager()
        undoManager.groupsByEvent = groupsByEvent
        weak var canvas: LayoutCanvasView?
        autoreleasepool {
            let sample = CanvasSample(.newspaper(words: 50), undoManager: undoManager)
            for _ in 0..<3 { sample.canvas.move("picture", by: CGVector(dx: 10, dy: 0)) }
            undoManager.undo()
            #expect(undoManager.canUndo && undoManager.canRedo)
            canvas = sample.canvas
        }
        #expect(canvas == nil && !undoManager.canUndo && !undoManager.canRedo)
        undoManager.undo()
        undoManager.redo()
    }

    @Test("A canvas that goes leaves what else can be undone, even what was only done just now")
    func goneAmongOthers() async {
        let undoManager = UndoManager(), field = Field()
        field.change(undoManager)
        await nextEvent()
        autoreleasepool {
            let sample = CanvasSample(.newspaper(words: 50), undoManager: undoManager)
            for _ in 0..<3 { sample.canvas.move("picture", by: CGVector(dx: 10, dy: 0)) }
            field.change(undoManager)
        }
        await nextEvent()
        var steps = 0
        while undoManager.canUndo, steps < 10 { undoManager.undo(); steps += 1 }
        #expect(steps == 2 && field.undone == 2)
    }

    @Test("A canvas that goes while an app has groups of steps open leaves nothing behind once they're closed", arguments: 1...3)
    func goneInGroup(depth: Int) {
        let undoManager = UndoManager(), field = Field()
        undoManager.groupsByEvent = false
        autoreleasepool {
            let sample = CanvasSample(.newspaper(words: 50), undoManager: undoManager)
            sample.canvas.move("picture", by: CGVector(dx: 10, dy: 0))
            for _ in 0..<depth {
                undoManager.beginUndoGrouping()
                sample.canvas.move("picture", by: CGVector(dx: 10, dy: 0))
            }
            field.change(undoManager)
        }
        for _ in 0..<depth { undoManager.endUndoGrouping() }
        #expect(undoManager.canUndo)
        undoManager.undo()
        #expect(field.undone == 1 && !undoManager.canUndo)
        // A group with nothing else in it isn't anything to undo either.
        autoreleasepool {
            let sample = CanvasSample(.newspaper(words: 50), undoManager: undoManager)
            undoManager.beginUndoGrouping()
            sample.canvas.move("picture", by: CGVector(dx: 10, dy: 0))
        }
        undoManager.endUndoGrouping()
        #expect(!undoManager.canUndo)
    }

    @Test("While an app keeps a group of steps open, a canvas that has gone gives the main thread nothing to do")
    func peaceInGroup() {
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        undoManager.beginUndoGrouping()
        autoreleasepool {
            let sample = CanvasSample(.newspaper(words: 50), undoManager: undoManager)
            sample.canvas.move("picture", by: CGVector(dx: 10, dy: 0))
        }
        // An app with nothing to do goes to sleep, and only goes around its run loop when something wakes it.
        var turns = 0
        let counter = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeTimers.rawValue, true, 0) { _, _ in turns += 1 }
        CFRunLoopAddObserver(CFRunLoopGetMain(), counter, .defaultMode)
        let end = Date(timeIntervalSinceNow: 1)
        while Date() < end { RunLoop.main.run(mode: .default, before: end) }
        CFRunLoopRemoveObserver(CFRunLoopGetMain(), counter, .defaultMode)
        #expect(turns < 2000, "in a second")
        undoManager.endUndoGrouping()
        #expect(!undoManager.canUndo)
    }

    @Test("What was done on a canvas can be undone and done again while it's off the screen, as long as somebody has it")
    func kept() {
        let undoManager = UndoManager(), sample = CanvasSample(.newspaper(words: 50), undoManager: undoManager)
        let canvas = sample.canvas, start = canvas.page
        canvas.move("picture", by: CGVector(dx: 10, dy: 0))
        let moved = canvas.page
        canvas.removeFromSuperview()
        for _ in 0..<2 {
            undoManager.undo()
            #expect(canvas.page == start && !undoManager.canUndo)
            undoManager.redo()
            #expect(canvas.page == moved && !undoManager.canRedo)
        }
    }

    /// Something that's been done to the first page, or that somebody is in the middle of.
    nonisolated private static let deeds: [(name: String, deed: @MainActor @Sendable (CanvasSample) -> Void)] = [
        ("moved", { $0.drag(CGPoint(x: 300, y: 280), to: CGPoint(x: 100, y: 700)) }),
        ("removed", { $0.canvas.selection = "picture"; $0.press("\u{8}") }),
        ("moved and moved back", { $0.canvas.move("picture", by: CGVector(dx: 9, dy: 0)); $0.canvas.undoManager?.undo() }),
        ("still being moved", { $0.canvas.takeHold(at: [CGPoint(x: 300, y: 280)]); $0.canvas.move(to: [CGPoint(x: 350, y: 380)]) }),
        ("still being drawn", {
            $0.canvas.selection = "picture"
            $0.canvas.tool = .clippingPath
            $0.canvas.layoutIfNeeded()
            $0.canvas.editor?.onChange?(.ellipse, false)
        }),
    ]

    @Test("Nothing from one page turns up on the next", arguments: deeds.indices)
    func open(_ index: Int) {
        let sample = CanvasSample(.newspaper(words: 50)), canvas = sample.canvas
        // Pages made from one template have items with the same identifiers.
        var next = PageLayout.newspaper(words: 80)
        next["picture"]?.frame.origin = CGPoint(x: 60, y: 60)
        Self.deeds[index].deed(sample)
        let editor = canvas.editor, heard = sample.pages.count, selections = sample.selections.count
        var flows = 0
        canvas.onFlowChange = { _ in flows += 1 }
        canvas.open(next)
        #expect(canvas.page == next && flows == 1 && canvas.selection == nil && canvas.source == nil)
        #expect(canvas.undoManager?.canUndo == false && canvas.undoManager?.canRedo == false)
        // Whoever is in the middle of something hasn't lifted the finger yet.
        canvas.move(to: [CGPoint(x: 390, y: 410)])
        canvas.letGo()
        editor?.onChange?(.rectangle, true)
        canvas.layoutIfNeeded()
        canvas.undoManager?.undo()
        #expect(canvas.page == next, "\(Self.deeds[index].name)")
        #expect(sample.pages.count == heard && sample.selections.count == selections)

        // From then on it's like any other.
        canvas.selection = "picture"
        canvas.tool = .clippingPath
        canvas.layoutIfNeeded()
        canvas.editor?.onChange?(.ellipse, true)
        canvas.tool = .items
        sample.drag(CGPoint(x: 100, y: 100), to: CGPoint(x: 160, y: 400))
        #expect(canvas.page != next && sample.undoEverything() == 2 && canvas.page == next)
    }

    @Test("An app can open another page as soon as it hears of a change", arguments: [false, true])
    func openInAnswer(undoes: Bool) {
        let sample = CanvasSample(.newspaper(words: 50)), canvas = sample.canvas, next = PageLayout.newspaper(words: 80)
        if undoes { canvas.move("picture", by: CGVector(dx: 10, dy: 0)) }
        canvas.onPageChange = { [unowned canvas] _ in canvas.open(next) }
        if undoes { canvas.undoManager?.undo() } else { canvas.move("picture", by: CGVector(dx: 10, dy: 0)) }
        #expect(canvas.page == next && sample.undoEverything() == 0)
    }

    // MARK: Steps

    @Test("Things done one right after another are undone one at a time")
    func quickly() {
        let undoManager = UndoManager(), sample = CanvasSample(.newspaper(words: 50), undoManager: undoManager)
        sample.canvas.selection = "picture"
        for _ in 0..<3 { sample.press(UIKeyCommand.inputRightArrow) }
        for step in [2, 1, 0] {
            undoManager.undo()
            #expect(sample.canvas.page["picture"]?.frame.minX == 220 + CGFloat(step))
        }
        #expect(!undoManager.canUndo)
    }

    @Test("What an app does in answer to a change is undone along with it")
    func together() {
        let undoManager = UndoManager(), sample = CanvasSample(.newspaper(words: 50), undoManager: undoManager), field = Field()
        sample.canvas.onPageChange = { _ in field.change(undoManager) }
        sample.canvas.move("picture", by: CGVector(dx: 10, dy: 0))
        sample.canvas.onPageChange = nil
        undoManager.undo()
        #expect(field.undone == 1 && sample.canvas.page["picture"]?.frame.minX == 220 && !undoManager.canUndo)
    }

    @Test("Text that an app gives to two frames after they've been linked is still there after undo and redo")
    func textSince() {
        let page = PageLayout(size: TouchSample.pageSize, items: [
            .text(id: "a", frame: CGRect(x: 0, y: 0, width: 200, height: 300)),
            .text(id: "b", frame: CGRect(x: 300, y: 0, width: 200, height: 300)),
        ])
        let sample = CanvasSample(page), canvas = sample.canvas
        canvas.tool = .link
        sample.tap(CGPoint(x: 100, y: 100))
        sample.tap(CGPoint(x: 400, y: 100))
        canvas.page.stories[0].text = Sample.text(Sample.paragraphs(9))
        let written = canvas.page
        #expect(canvas.flow[frame: "b"]?.lines.isEmpty == false)
        canvas.undoManager?.undo()
        #expect(canvas.page.stories.map(\.text) == written.stories.map(\.text) && canvas.page.stories.map(\.frames) == [["a"]])
        #expect(canvas.flow[frame: "a"]?.lines.isEmpty == false && canvas.flow[frame: "b"] == nil)
        canvas.undoManager?.redo()
        #expect(canvas.page == written)
    }

    // MARK: In the middle of drawing an outline

    @Test("With a point of an outline still held, undo takes back all that's been done with it, and no more after that")
    func outlineHeld() throws {
        let square = UnitPath(CGPath(rect: CGRect(x: 0.2, y: 0.2, width: 0.6, height: 0.6), transform: nil),
                              in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let sample = CanvasSample(.newspaper(words: 50, picture: PageItem.Picture(.scene, clippingPath: .path(square))))
        let canvas = sample.canvas
        let start = canvas.page
        canvas.selection = "picture"
        canvas.tool = .clippingPath
        canvas.layoutIfNeeded()
        let editor = try #require(canvas.editor)
        /// Puts a finger on the corner at the top left, wherever that is by now, and moves it.
        func drag(by offset: CGFloat, at time: TimeInterval) throws {
            let box = try #require(editor.path).cgPath(in: CGRect(x: 220, y: 220, width: 160, height: 120)).boundingBoxOfPath
            #expect(editor.touchDown(at: CGPoint(x: box.minX, y: box.minY), time: time, with: .fine))
            editor.touchMoved(through: [CGPoint(x: box.minX + offset / 2, y: box.minY), CGPoint(x: box.minX + offset, y: box.minY)])
        }
        try drag(by: -10, at: 1)
        editor.touchUp(at: 2)
        canvas.layoutIfNeeded()
        let once = canvas.page
        try drag(by: -20, at: 5)
        #expect(once != start && canvas.page != once)
        canvas.undoManager?.undo()
        #expect(canvas.page == start)
        canvas.layoutIfNeeded()
        #expect(editor.path == square && !editor.pen.isDragging)
        try drag(by: -5, at: 9)
        editor.touchUp(at: 10)
        #expect(canvas.page != start && canvas.page != once)
        canvas.undoManager?.undo()
        #expect(canvas.page == start && canvas.undoManager?.canUndo == false)
    }

    @Test("Escape leaves off an outline that's being drawn, and then puts it away")
    func escape() throws {
        let sample = CanvasSample(.newspaper(words: 50)), canvas = sample.canvas, start = canvas.page
        canvas.selection = "picture"
        canvas.tool = .clippingPath
        canvas.layoutIfNeeded()
        try #require(canvas.editor).onChange?(.ellipse, false)
        #expect(canvas.page != start)
        sample.press(UIKeyCommand.inputEscape)
        #expect(canvas.page == start && canvas.selection == "picture" && sample.undoEverything() == 0)
        sample.press(UIKeyCommand.inputEscape)
        canvas.layoutIfNeeded()
        #expect(canvas.selection == nil && canvas.editor == nil)
    }
}
