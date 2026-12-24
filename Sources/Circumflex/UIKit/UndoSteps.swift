import Foundation

/// The steps of undo that a canvas has added for the page it shows.
///
/// An undo manager doesn't keep the target of a step, and is often there for longer than the canvas is: a window has one, for
/// instance. So this is the target instead. The steps keep it, and it takes them back when the canvas goes or shows another page.
@MainActor final class UndoSteps {
    private let managers = NSHashTable<UndoManager>.weakObjects()
    private var isOver = false

    /// Adds a step that takes back a change to a canvas's page.
    func add(_ after: PageLayout, from before: PageLayout, on canvas: LayoutCanvasView, to manager: UndoManager) {
        guard after != before, !isOver else { return }
        managers.add(manager)
        // In a group of its own it's a step of its own, whatever else happens before the app gets to the next event.
        let groupsByEvent = manager.groupsByEvent
        manager.groupsByEvent = false
        manager.beginUndoGrouping()
        manager.registerUndo(withTarget: self) { [self, weak canvas, weak manager] _ in
            guard let canvas, let manager else { return }
            let (page, restored) = canvas.takeBack(after, to: before)
            // What can be done again is what has just been undone, which may be less than was done at first.
            add(restored, from: page, on: canvas, to: manager)
        }
        manager.endUndoGrouping()
        manager.groupsByEvent = groupsByEvent
    }

    /// Takes all the steps back. There won't be any more.
    ///
    /// That has to wait until no group is open, or the undo manager would say for ever after that there's something to undo.
    /// There's a group for whatever happens in this event, and an app can keep one open for as long as it likes.
    func forget() {
        isOver = true
        for manager in managers.allObjects {
            NotificationCenter.default.addObserver(self, selector: #selector(closed), name: .NSUndoManagerDidCloseUndoGroup,
                                                   object: manager)
            takeBack(from: manager)
        }
    }

    @objc private func closed(_ notification: Notification) {
        if let manager = notification.object as? UndoManager { takeBack(from: manager) }
    }

    private func takeBack(from manager: UndoManager) {
        if manager.groupingLevel == 0 { manager.removeAllActions(withTarget: self) }
    }
}
