import Testing
import UIKit
@testable import Circumflex

/// A finger that goes where a test says.
private final class Finger: UITouch {
    var place: CGPoint
    private let target: UIView?
    init(_ x: CGFloat, _ y: CGFloat, on view: UIView? = nil) { (place, target) = (CGPoint(x: x, y: y), view) }
    override var view: UIView? { target }
    override func location(in view: UIView?) -> CGPoint { place }
}

/// All the fingers on the screen, wherever they are.
private final class Fingers: UIEvent {
    private let fingers: [Finger]
    init(_ fingers: [Finger]) { self.fingers = fingers }
    override var allTouches: Set<UITouch>? { Set(fingers) }
}

/// UIKit only lets a recognizer change its state while real touches are going on, so this one keeps its own.
private final class Recognizer: FingersRecognizer {
    private var recorded = State.possible
    override var state: State { get { recorded } set { recorded = newValue } }
    override func reset() { super.reset(); recorded = .possible }
}

@MainActor @Suite("Following fingers")
struct FingersRecognizerTests {
    private let view = UIView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
    private let fingers = Recognizer(), event = UIEvent()

    init() {
        view.addGestureRecognizer(fingers)
        // There's something to hold in the left half, and it can be held with two fingers.
        fingers.canHold = { $0.allSatisfy { $0.x < 150 } }
    }

    @Test("It gives up at once where there's nothing to hold, so that a scroll view can scroll")
    func nothing() {
        fingers.touchesBegan([Finger(200, 100)], with: event)
        #expect(fingers.state == .failed)
    }

    @Test("It starts once a finger has moved a little, and nothing jumps when it does")
    func starts() {
        let finger = Finger(50, 60)
        fingers.touchesBegan([finger], with: event)
        #expect(fingers.state == .possible)
        finger.place = CGPoint(x: 53, y: 64)
        fingers.touchesMoved([finger], with: event)
        #expect(fingers.state == .possible)
        finger.place = CGPoint(x: 56, y: 68)
        fingers.touchesMoved([finger], with: event)
        #expect(fingers.state == .began)
        #expect(fingers.starts == [CGPoint(x: 50, y: 60)] && fingers.places == [CGPoint(x: 56, y: 68)])
        // Five points along the way it went.
        #expect(abs(fingers.bases[0].x - 53) < 0.001 && abs(fingers.bases[0].y - 64) < 0.001)
    }

    @Test("How far it has to move is measured on the screen, whether that's zoomed in or out", arguments: [0.25, 1, 8])
    func zoomed(_ zoom: CGFloat) {
        fingers.zoom = { zoom }
        let finger = Finger(50, 60)
        fingers.touchesBegan([finger], with: event)
        finger.place.x = 50 + 4.9 / zoom
        fingers.touchesMoved([finger], with: event)
        #expect(fingers.state == .possible)
        finger.place.x = 50 + 7 / zoom
        fingers.touchesMoved([finger], with: event)
        #expect(fingers.state == .began && abs(fingers.bases[0].x - (50 + 5 / zoom)) < 0.001)
    }

    @Test("A tap isn't a drag")
    func tap() {
        let finger = Finger(50, 60)
        fingers.touchesBegan([finger], with: event)
        fingers.touchesEnded([finger], with: event)
        #expect(fingers.state == .failed)
    }

    @Test("A second finger can join in only where there's something to stretch, and a third makes no difference")
    func second() {
        let one = Finger(50, 60), two = Finger(90, 60), three = Finger(70, 90)
        fingers.touchesBegan([one], with: event)
        fingers.touchesBegan([two], with: event)
        fingers.touchesBegan([three], with: event)
        #expect(fingers.state == .possible && fingers.starts.count == 2)
        fingers.reset()
        fingers.touchesBegan([one], with: event)
        fingers.touchesBegan([Finger(200, 60)], with: event)
        #expect(fingers.state == .failed)
    }

    @Test("With one finger on an item and one outside the canvas, someone's zooming", arguments: [false, true])
    func pinchFromOutside(_ isOutside: Bool) {
        let around = UIView(), inner = UIView()
        around.addSubview(view)
        view.addSubview(inner)
        let one = Finger(50, 60, on: view), all = Fingers([one, Finger(90, 60, on: isOutside ? around : inner)])
        fingers.touchesBegan([one], with: all)
        one.place.x = 70
        fingers.touchesMoved([one], with: all)
        #expect(fingers.state == (isOutside ? .failed : .began))
    }

    @Test("It goes on while one of two fingers is lifted, and ends with the last")
    func lifting() {
        let one = Finger(50, 60), two = Finger(90, 60)
        fingers.touchesBegan([one, two], with: event)
        two.place.x = 120
        fingers.touchesMoved([two], with: event)
        #expect(fingers.state == .began && fingers.places.count == 2)
        fingers.touchesEnded([one], with: event)
        #expect(fingers.state == .changed && fingers.places == [CGPoint(x: 120, y: 60)])
        fingers.touchesEnded([two], with: event)
        #expect(fingers.state == .ended)
        fingers.reset()
        fingers.touchesBegan([one], with: event)
        one.place.x = 80
        fingers.touchesMoved([one], with: event)
        fingers.touchesCancelled([one], with: event)
        #expect(fingers.state == .cancelled)
    }

    @Test("Scrolling and zooming around the canvas wait for it, and nothing within it does")
    func waiting() {
        let scroll = UIScrollView(), inner = UIScrollView(), other = UIScrollView()
        scroll.addSubview(view)
        view.addSubview(inner)
        #expect(fingers.shouldBeRequiredToFail(by: scroll.panGestureRecognizer))
        #expect(!fingers.shouldBeRequiredToFail(by: inner.panGestureRecognizer))
        #expect(!fingers.shouldBeRequiredToFail(by: other.panGestureRecognizer))
        let tap = UITapGestureRecognizer()
        scroll.addGestureRecognizer(tap)
        #expect(!fingers.shouldBeRequiredToFail(by: tap))
    }
}
