import XCTest

/// A finger that draws a line.
///
/// XCTest's own drags only go straight. This makes one that bends, out of the parts that theirs are made of. Those aren't
/// published, so a test that needs them is skipped if they're ever taken away.
@MainActor
enum Finger {
    static func draw(through places: [CGPoint]) throws {
        guard let first = places.first else { return }
        guard let path = make("XCPointerEventPath", as: TouchPath.self),
              let record = make("XCSynthesizedEventRecord", as: TouchRecord.self)
        else { throw XCTSkip("XCTest can't draw a curved line any more") }
        let step = 0.02
        _ = path.begin(at: first, offset: 0)
        for (index, place) in places.enumerated().dropFirst() { path.move(to: place, offset: Double(index) * step) }
        path.lift(offset: Double(places.count) * step)
        _ = record.begin("Draw a line", orientation: UIInterfaceOrientation.portrait.rawValue)
        record.add(path)
        try record.send()
    }

    private static func make<Part>(_ name: String, as part: Part.Type) -> Part? {
        let new = (NSClassFromString(name) as AnyObject?)?.perform(NSSelectorFromString("alloc"))
        return new.map { unsafeBitCast($0.takeRetainedValue(), to: part) }
    }
}

@objc private protocol TouchPath {
    @objc(initForTouchAtPoint:offset:) func begin(at place: CGPoint, offset: TimeInterval) -> AnyObject
    @objc(moveToPoint:atOffset:) func move(to place: CGPoint, offset: TimeInterval)
    @objc(liftUpAtOffset:) func lift(offset: TimeInterval)
}

@objc private protocol TouchRecord {
    @objc(initWithName:interfaceOrientation:) func begin(_ name: String, orientation: Int) -> AnyObject
    @objc(addPointerEventPath:) func add(_ path: AnyObject)
    @objc(synthesizeWithError:) func send() throws
}
