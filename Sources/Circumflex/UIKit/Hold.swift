import CoreGraphics

/// An item in someone's fingers, from when they take hold of it until they let go.
///
/// It's told where the fingers are and works out where that puts the item. Everything is in the page's coordinates, and it
/// knows nothing of views or touches.
struct Hold {
    /// What the item is held by.
    enum Part: Equatable {
        case whole
        case handle(Handle)
    }

    /// The item where the fingers have put it.
    private(set) var item: PageItem
    /// What it has settled on.
    private(set) var lines: [SettledLine] = []

    private let part: Part
    private let page: CGRect
    private let places: SettlingPlaces
    /// How large a point of the screen is on the page.
    private let point: CGFloat
    /// The item and the fingers as they were when a finger was last put down or lifted.
    private var start: PageItem
    private var fingers: [CGPoint]

    /// Boxes aren't made smaller than this, unless they are already.
    static let smallest: CGFloat = 12

    init(_ item: PageItem, by part: Part, on page: PageLayout, fingers: [CGPoint], point: CGFloat) {
        self.item = item
        self.part = part
        self.page = CGRect(origin: .zero, size: page.size)
        self.point = point
        self.fingers = fingers
        places = SettlingPlaces(on: page, for: item.id)
        start = item
    }

    /// Follows the fingers. When there are more or fewer of them than before, the item stays where it is and they carry on
    /// from there.
    mutating func move(_ fingers: [CGPoint]) {
        guard fingers.count == self.fingers.count, let from = self.fingers.first, let to = fingers.first else {
            start = item
            self.fingers = fingers
            return
        }
        lines = []
        switch part {
        case .whole where fingers.count > 1: stretch(from: (from, self.fingers[1]), to: (to, fingers[1]))
        case .whole: drag(from: from, to: to)
        case .handle(.turn): turn(from: from, to: to)
        case .handle(let handle): resize(handle, by: CGVector(dx: to.x - from.x, dy: to.y - from.y))
        }
    }

    private mutating func drag(from: CGPoint, to: CGPoint) {
        // The point it's held by stays on the page, so that it can't be left where nobody could reach it.
        let within = page.union(CGRect(origin: from, size: .zero))
        let dx = min(max(to.x, within.minX), within.maxX) - from.x, dy = min(max(to.y, within.minY), within.maxY) - from.y
        let bounds = start.bounds.offsetBy(dx: dx, dy: dy)
        let x = settle([bounds.minX, bounds.maxX], center: bounds.midX, on: places.x, isVertical: true)
        let y = settle([bounds.minY, bounds.maxY], center: bounds.midY, on: places.y, isVertical: false)
        item.frame.origin = CGPoint(x: start.frame.origin.x + dx + x, y: start.frame.origin.y + dy + y)
    }

    private mutating func resize(_ handle: Handle, by offset: CGVector) {
        let layout = HandleLayout(size: start.box.size, point: point)
        var target = layout.position(of: handle).applying(start.placement.toPage)
        target.x += offset.dx
        target.y += offset.dy
        // The edges of a box that's askew don't line up with anything.
        if start.isSquare {
            let turned = CGAffineTransform(rotationAngle: start.rotation)
            let across = CGPoint(x: handle.edges.dx, y: handle.edges.dy).applying(turned)
            if abs(across.x) > 0.5 { target.x += settle([target.x], on: places.x, isVertical: true) }
            if abs(across.y) > 0.5 { target.y += settle([target.y], on: places.y, isVertical: false) }
        }
        item = start.resized(by: handle, to: target, smallest: Self.smallest)
        // The box may have been too small already for the edge to get there.
        let bounds = item.bounds
        lines.removeAll { line in
            let edges = line.isVertical ? [bounds.minX, bounds.maxX] : [bounds.minY, bounds.maxY]
            return !edges.contains { abs($0 - line.position) < 0.001 }
        }
    }

    private mutating func turn(from: CGPoint, to: CGPoint) {
        let center = CGPoint(x: start.frame.midX, y: start.frame.midY)
        item.rotation = Self.settledAngle(start.rotation + center.angle(to: to) - center.angle(to: from))
    }

    /// Scales, turns and moves the item so that the places the two fingers are on stay under them.
    private mutating func stretch(from: (CGPoint, CGPoint), to: (CGPoint, CGPoint)) {
        let before = hypot(from.1.x - from.0.x, from.1.y - from.0.y), after = hypot(to.1.x - to.0.x, to.1.y - to.0.y)
        let size = start.box.size
        guard before > 0, size.width > 0, size.height > 0 else { return }
        let least = max(min(1, Self.smallest / size.width), min(1, Self.smallest / size.height))
        let scale = max(least, after / before)
        let rotation = Self.settledAngle(start.rotation + to.0.angle(to: to.1) - from.0.angle(to: from.1))
        let middle = CGPoint(x: (from.0.x + from.1.x) / 2, y: (from.0.y + from.1.y) / 2)
        let arm = CGPoint(x: start.frame.midX - middle.x, y: start.frame.midY - middle.y)
            .applying(CGAffineTransform(rotationAngle: rotation - start.rotation).scaledBy(x: scale, y: scale))
        let center = CGPoint(x: (to.0.x + to.1.x) / 2 + arm.x, y: (to.0.y + to.1.y) / 2 + arm.y)
        item.rotation = rotation
        item.frame = CGRect(x: center.x - size.width * scale / 2, y: center.y - size.height * scale / 2,
                            width: size.width * scale, height: size.height * scale)
    }

    /// How far to move edges and a center so that they settle, noting the lines they settle on.
    private mutating func settle(_ edges: [CGFloat], center: CGFloat? = nil, on places: SettlingPlaces.Axis,
                                 isVertical: Bool) -> CGFloat {
        let pairs = edges.flatMap { edge in places.edges.map { ($0, $0 - edge) } }
            + (center.map { center in places.centers.map { ($0, $0 - center) } } ?? [])
        let shift = Settling(hold: 4 * point, reach: 10 * point).shift(toward: pairs.map(\.1))
        let met = Set(pairs.filter { abs($0.1 - shift) < 0.001 }.map(\.0))
        lines += met.sorted().map { SettledLine(isVertical: isVertical, position: $0) }
        return shift
    }

    /// An angle, or the multiple of 45 degrees it's close to, between -180 and 180 degrees.
    private static func settledAngle(_ angle: CGFloat) -> CGFloat {
        let step = CGFloat.pi / 4, turns = (angle / step).rounded(.down)
        let shift = Settling(hold: 0.05, reach: 0.14).shift(toward: [turns * step - angle, (turns + 1) * step - angle])
        return (angle + shift).remainder(dividingBy: 2 * .pi)
    }
}

extension PageItem {
    /// The item resized so that one of its handles is at a point of the page, or as near as it can be. The opposite handle
    /// stays exactly where it is, and the box never turns inside out.
    func resized(by handle: Handle, to target: CGPoint, smallest: CGFloat) -> PageItem {
        let size = box.size, edges = handle.edges, turned = CGAffineTransform(rotationAngle: rotation)
        let fixed = CGPoint(x: size.width / 2 * (1 - edges.dx), y: size.height / 2 * (1 - edges.dy)).applying(placement.toPage)
        let reach = CGPoint(x: target.x - fixed.x, y: target.y - fixed.y).applying(turned.inverted())
        let width = edges.dx == 0 ? size.width : max(min(smallest, size.width), reach.x * edges.dx)
        let height = edges.dy == 0 ? size.height : max(min(smallest, size.height), reach.y * edges.dy)
        let arm = CGPoint(x: edges.dx * width / 2, y: edges.dy * height / 2).applying(turned)
        var item = self
        item.frame = CGRect(x: fixed.x + arm.x - width / 2, y: fixed.y + arm.y - height / 2, width: width, height: height)
        return item
    }

    /// The smallest upright box around the item as it lies on the page.
    var bounds: CGRect { box.applying(placement.toPage) }

    /// Whether the item's sides run along the page's.
    var isSquare: Bool { abs(sin(2 * rotation)) < 0.000001 }
}

private extension CGPoint {
    /// The direction of another point from this one.
    func angle(to other: CGPoint) -> CGFloat { atan2(other.y - y, other.x - x) }
}
