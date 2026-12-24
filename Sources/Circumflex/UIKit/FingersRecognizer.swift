import UIKit

/// Follows one finger or two, from when they've moved a little until they're lifted.
///
/// It gives up at once when there's nothing under a finger to take hold of, so that a scroll view the canvas is in can
/// scroll. While there is something, the scroll view waits.
class FingersRecognizer: UIGestureRecognizer {
    /// Whether there's something to take hold of where fingers have been put down.
    var canHold: ([CGPoint]) -> Bool = { _ in false }
    /// How much larger the view is on the screen than it is by itself.
    var zoom: () -> CGFloat = { 1 }

    private var touches: [(touch: UITouch, start: CGPoint)] = []
    /// How far a finger may wander in the view before it means to move something. On the screen that's always the same.
    private var slop: CGFloat { 5 / zoom() }

    /// Where the fingers were put down, in the view.
    var starts: [CGPoint] { touches.map(\.start) }
    /// Where the fingers are now, in the view.
    var places: [CGPoint] { touches.map { $0.touch.location(in: view) } }
    /// Where they'd have been if they hadn't wandered. Following them from here, nothing jumps as they start to move.
    var bases: [CGPoint] {
        let slop = slop
        return zip(starts, places).map { start, place in
            let distance = hypot(place.x - start.x, place.y - start.y), part = distance > slop ? slop / distance : 1
            return CGPoint(x: start.x + (place.x - start.x) * part, y: start.y + (place.y - start.y) * part)
        }
    }

    override func touchesBegan(_ new: Set<UITouch>, with event: UIEvent) {
        for touch in new {
            if touches.count < 2 { touches.append((touch, touch.location(in: view))) } else { ignore(touch, for: event) }
        }
        if state != .possible { state = .changed } else if !canHold(starts) { state = .failed }
    }

    override func touchesMoved(_ moved: Set<UITouch>, with event: UIEvent) {
        if state != .possible {
            state = .changed
        } else if zip(starts, places).contains(where: { hypot($1.x - $0.x, $1.y - $0.y) > slop }) {
            state = hasFingerOutside(event) ? .failed : .began
        }
    }

    /// Whether there's a finger outside the canvas too. Then someone's zooming, even if the other is on an item.
    private func hasFingerOutside(_ event: UIEvent) -> Bool {
        guard let view else { return false }
        return event.allTouches?.contains { $0.view?.isDescendant(of: view) == false } ?? false
    }

    override func touchesEnded(_ ended: Set<UITouch>, with event: UIEvent) {
        touches.removeAll { ended.contains($0.touch) }
        state = state == .possible ? .failed : touches.isEmpty ? .ended : .changed
    }

    override func touchesCancelled(_ cancelled: Set<UITouch>, with event: UIEvent) {
        state = state == .possible ? .failed : .cancelled
    }

    override func reset() { touches = [] }

    /// Scrolling and zooming have to wait until it's clear that nothing on the page is being moved.
    override func shouldBeRequiredToFail(by other: UIGestureRecognizer) -> Bool {
        guard other is UIPanGestureRecognizer || other is UIPinchGestureRecognizer, let view, let outer = other.view else {
            return false
        }
        return outer !== view && view.isDescendant(of: outer)
    }
}
