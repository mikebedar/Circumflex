import CoreGraphics

/// One of the places that the selected item is resized and turned by.
enum Handle: Hashable, Sendable, CaseIterable {
    case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left, turn

    /// Which edges of the box it moves. -1 is the left or top one, 1 the right or bottom one, and 0 is neither.
    var edges: CGVector {
        switch self {
        case .topLeft: CGVector(dx: -1, dy: -1)
        case .top: CGVector(dx: 0, dy: -1)
        case .topRight: CGVector(dx: 1, dy: -1)
        case .right: CGVector(dx: 1, dy: 0)
        case .bottomRight: CGVector(dx: 1, dy: 1)
        case .bottom: CGVector(dx: 0, dy: 1)
        case .bottomLeft: CGVector(dx: -1, dy: 1)
        case .left: CGVector(dx: -1, dy: 0)
        case .turn: .zero
        }
    }
}

/// Where an item's handles are, in the item's own coordinates.
///
/// They're the same size on screen whatever the scale of the page.
struct HandleLayout: Equatable {
    /// Where the handle that turns the item is: above it, or somewhere else when that's out of sight.
    enum TurnPlace: CaseIterable {
        case above, below, inside
    }

    let size: CGSize
    /// How large a point of the screen is on the page.
    let point: CGFloat
    var turnPlace = TurnPlace.above

    func position(of handle: Handle) -> CGPoint {
        let middle = CGPoint(x: size.width / 2, y: size.height / 2), stem = 44 * point
        guard handle == .turn else {
            return CGPoint(x: middle.x * (1 + handle.edges.dx), y: middle.y * (1 + handle.edges.dy))
        }
        return switch turnPlace {
        case .above: CGPoint(x: middle.x, y: -stem)
        case .below: CGPoint(x: middle.x, y: size.height + stem)
        case .inside: CGPoint(x: middle.x, y: stem)
        }
    }

    /// The handle under a finger, or `nil` if there isn't one.
    ///
    /// A handle can be hit anywhere in a square 44 points across. Inside the box it takes up no more than a quarter of the
    /// way across, because a small item needs a middle to move it by. What it loses there it gains outside.
    func handle(at finger: CGPoint) -> Handle? {
        let reach = 22 * point
        func hits(_ distance: CGFloat, edge: CGFloat, side: CGFloat) -> Bool {
            let inwards = edge == 0 ? reach : min(reach, side / 4), outwards = edge == 0 ? distance : distance * edge
            return outwards >= -inwards && outwards <= 2 * reach - inwards
        }
        func distance(_ handle: Handle) -> CGFloat {
            let position = position(of: handle)
            return hypot(finger.x - position.x, finger.y - position.y)
        }
        return Handle.allCases.filter { handle in
            let position = position(of: handle)
            return hits(finger.x - position.x, edge: handle.edges.dx, side: size.width)
                && hits(finger.y - position.y, edge: handle.edges.dy, side: size.height)
        }.min { distance($0) < distance($1) }
    }
}
