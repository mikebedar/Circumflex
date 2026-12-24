import CoreGraphics

/// An area, given by closed outlines made of straight lines. What's inside them is what Core Graphics would fill by the winding
/// rule, so outer edges and the edges of holes run opposite ways around.
struct Outline: Equatable {
    private(set) var contours: [[CGPoint]] = []
    /// Whether it's everything outside the outlines, rather than what's inside them.
    private(set) var isInsideOut = false

    /// How far the lines may be from the curves they stand in for.
    private static let tolerance: CGFloat = 0.02

    private init(contours: [[CGPoint]], isInsideOut: Bool = false) {
        self.contours = contours
        self.isInsideOut = isInsideOut
    }

    init(_ rect: CGRect) {
        guard rect.width > 0, rect.height > 0 else { return }
        contours = [[CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                     CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]]
    }

    /// What's inside a path. Parts of it that were left open are closed, and what's too fine to see is left out.
    init(_ path: CGPath) {
        // Sums go wrong on anything far larger than a page.
        let bounds = path.boundingBoxOfPath
        guard bounds.width > 0, bounds.height > 0, max(bounds.width, bounds.height) < 1_000_000 else { return }
        contours = path.flattened(threshold: Self.tolerance).corners.map { $0.thinned(within: Self.tolerance) }.shaken
        // It would take minutes to find everywhere that thousands of lines cross each other. A scribble like that has hardly a
        // gap in it, so it counts as solid.
        self = crossings < 100_000 ? withoutHairs : Outline(bounds)
    }

    /// Roughly how many times its edges cross each other, going by a sample of them.
    private var crossings: Int {
        let edges = contours.flatMap { zip($0, $0.dropFirst() + $0.prefix(1)) }, sample = 20_000
        guard edges.count > 400 else { return 0 }
        let found = (0..<sample).reduce(0) { found, index in
            let (a, b) = edges[index * 7919 % edges.count], (c, d) = edges[index * 104_729 % edges.count]
            let first = a.vector(to: b), second = c.vector(to: d)
            let isCrossing = first.cross(a.vector(to: c)) * first.cross(a.vector(to: d)) < 0
                && second.cross(c.vector(to: a)) * second.cross(c.vector(to: b)) < 0
            return found + (isCrossing ? 1 : 0)
        }
        // One or two could be chance.
        return found < 5 ? 0 : edges.count * edges.count / 2 / sample * found
    }

    var path: CGPath {
        let path = CGMutablePath()
        for contour in contours {
            path.addLines(between: contour)
            path.closeSubpath()
        }
        return path
    }

    /// The smallest box that holds the area, or `nil` if there's nothing in it.
    var bounds: CGRect? {
        if isInsideOut { return .infinite }
        guard var low = contours.first?.first else { return nil }
        var high = low
        for contour in contours {
            for point in contour {
                low = CGPoint(x: min(low.x, point.x), y: min(low.y, point.y))
                high = CGPoint(x: max(high.x, point.x), y: max(high.y, point.y))
            }
        }
        return CGRect(x: low.x, y: low.y, width: high.x - low.x, height: high.y - low.y)
    }

    func applying(_ transform: CGAffineTransform) -> Outline {
        Outline(contours: contours.map { $0.map { $0.applying(transform) } }, isInsideOut: isInsideOut)
    }
}

// MARK: Making others from it

extension Outline {
    /// Everything that isn't in the area.
    var inverted: Outline { Outline(contours: contours.map { $0.reversed() }, isInsideOut: !isInsideOut) }

    /// The area with its holes filled in, and with them whatever they had inside.
    var filled: Outline {
        let outer = contours.filter { $0.signedArea > 0 }
        return outer.count == contours.count ? self : Outline(contours: outer).simplified()
    }

    /// The part of the area that's inside a rectangle.
    func clipped(to rect: CGRect) -> Outline {
        guard let bounds, !rect.contains(bounds) else { return self }
        return Outline(contours: path.intersection(CGPath(rect: rect, transform: nil), using: .winding).corners).simplified()
    }

    /// The same area to within `tolerance`, with outlines that don't cross themselves or each other.
    func simplified(within tolerance: CGFloat = Self.tolerance) -> Outline {
        // Core Graphics can't work with an area that has no end, so it gets a sheet with room to spare.
        let bounds = Outline(contours: contours).bounds ?? .zero
        let sheet = isInsideOut ? Outline(bounds.insetBy(dx: -1, dy: -1)).contours : []
        // What comes back can have corners so close together that they no longer say which way an edge runs. Those go.
        var simple = Outline(contours: sheet + contours).path.normalized(using: .winding).corners
            .map { $0.thinned(within: tolerance) }.filter { $0.count > 2 }
        if isInsideOut, let edge = simple.indices.max(by: { simple[$0].signedArea < simple[$1].signedArea }) {
            simple.remove(at: edge)
        }
        return Outline(contours: simple, isInsideOut: isInsideOut)
    }

    /// The area with its edge moved out by `outset`, or in where that's negative.
    ///
    /// When the distance is the same all around, the edge moves that far whichever way it faces, which makes corners around. When
    /// it isn't, the area grows as a rectangle does: what faces left moves left, what faces up moves up, and so on.
    ///
    /// The new outlines can cross themselves and each other, unless it's to be `simplified`, which takes longer.
    func grown(by outset: Edges, simplified: Bool = false) -> Outline {
        let out = outset.map { max(0, $0) }, back = outset.map { max(0, -$0) }
        guard simplified || back != .zero else { return out == .zero ? self : swept(with: Self.brush(out)) }
        // Taking something off the area is the same as adding it to everything else.
        let larger = widened(by: out)
        return back == .zero ? larger : larger.inverted.widened(by: back.mirrored).inverted
    }

    /// The area grown by an outset that isn't negative, and simplified.
    private func widened(by outset: Edges) -> Outline {
        guard outset != .zero else { return simplified() }
        // It grows only a little at first. That's enough for most edges that are very close to others to meet them and be gone.
        // If they all went the whole way, thousands of them could cross each other, and take seconds.
        let brush = Self.brush(outset)
        return [0.02, 0.18, 0.8].reduce(self) { area, part in
            area.swept(with: brush.map { CGPoint(x: $0.x * part, y: $0.y * part) }).simplified()
        }
    }

    /// The area without the lines and cracks that rounding leaves where edges nearly meet. They're too fine to see, but text
    /// would keep as far from one of them as from anything else.
    private var withoutHairs: Outline {
        // What's thinner than this disappears when the edge moves out, in and out again, and it doesn't come back.
        let hair: CGFloat = 0.0005, out = Self.brush(Edges(hair)), back = Self.brush(Edges(2 * hair))
        return simplified(within: hair / 10).swept(with: out).simplified(within: hair / 10)
            .inverted.swept(with: back).simplified(within: hair / 10).inverted.swept(with: out).simplified()
    }

    /// What a single point grows into: a circle if the distance is the same all around, and otherwise a rectangle.
    private static func brush(_ outset: Edges) -> [CGPoint] {
        guard outset.isUniform else {
            return [CGPoint(x: -outset.left, y: -outset.top), CGPoint(x: outset.right, y: -outset.top),
                    CGPoint(x: outset.right, y: outset.bottom), CGPoint(x: -outset.left, y: outset.bottom)]
        }
        // There's a corner at the very top, bottom, left and right, so level and upright edges move by exactly the distance.
        let radius = outset.top, step = 2 * acos(max(0, 1 - tolerance / radius))
        let corners = 4 * Int(min(90, (.pi / 2 / step).rounded(.up)))
        return (0..<corners).map { corner in
            let angle = 2 * .pi * CGFloat(corner) / CGFloat(corners)
            return CGPoint(x: radius * cos(angle), y: radius * sin(angle))
        }
    }

    /// Everywhere that a brush reaches when its middle goes all over the area, whose outlines mustn't cross.
    ///
    /// Along each edge, the corner of the brush that's furthest out draws the new edge. Where the outline turns outwards, the
    /// brush's own edge joins one new edge to the next. Where it turns inwards they overlap, and a straight line will do. So
    /// every line drawn is somewhere the brush has been, and though they cross, what's inside them by the winding rule is
    /// exactly everywhere it has been.
    private func swept(with brush: [CGPoint]) -> Outline {
        // There's nothing left of a hole that the brush doesn't fit into.
        let smallest = brush.signedArea
        return Outline(contours: contours.filter { $0.signedArea > 0 || -$0.signedArea > smallest }.map { contour in
            let edges = contour.indices.map { contour[$0].vector(to: contour[$0 + 1 < contour.count ? $0 + 1 : 0]) }
            let furthest = edges.map { edge in
                var corner = 0, reach = -CGFloat.infinity
                for (index, point) in brush.enumerated() {
                    let distance = point.x * edge.dy - point.y * edge.dx
                    if distance > reach { (corner, reach) = (index, distance) }
                }
                return corner
            }
            var drawn: [CGPoint] = [], before = contour.count - 1
            for (index, point) in contour.enumerated() {
                var corner = furthest[before]
                func draw() { drawn.append(CGPoint(x: point.x + brush[corner].x, y: point.y + brush[corner].y)) }
                draw()
                let isOutwards = edges[before].cross(edges[index]) >= 0
                while corner != furthest[index] {
                    corner = isOutwards ? (corner + 1) % brush.count : furthest[index]
                    draw()
                }
                before = index
            }
            return drawn
        }, isInsideOut: isInsideOut)
    }
}

// MARK: Points

private extension [[CGPoint]] {
    /// The same outlines with every point moved a little, each in another direction. It's far too little to see, but it keeps
    /// lines from running exactly along each other. Where they do, Core Graphics sometimes leaves out part of what's inside.
    var shaken: [[CGPoint]] {
        var angle: CGFloat = 0
        return map { contour in
            contour.map { point in
                angle += 1
                return CGPoint(x: point.x + 0.0003 * cos(angle), y: point.y + 0.0003 * sin(angle))
            }
        }
    }
}

extension [CGPoint] {
    /// How large the area inside a closed outline is. It's negative if the outline runs counterclockwise.
    var signedArea: CGFloat {
        guard var previous = last else { return 0 }
        var twice: CGFloat = 0
        for point in self {
            twice += previous.x * point.y - point.x * previous.y
            previous = point
        }
        return twice / 2
    }

    /// A closed outline without the points it can do without: straight lines between those that are left pass within `tolerance`
    /// of the others.
    func thinned(within tolerance: CGFloat) -> [CGPoint] { corners(within: tolerance).map { self[$0] } }

    /// Which points of a closed outline have to be kept for straight lines between them to pass within `tolerance` of the
    /// others. The first always is.
    func corners(within tolerance: CGFloat) -> [Int] {
        guard count > 2 else { return Array<Int>(indices) }
        // The point furthest from a straight line has to be kept if it's too far away, and then the same goes for the points on
        // either side of it. The first line goes from the first point back to itself.
        var isKept = [Bool](repeating: false, count: count), pending = [(0, count)]
        isKept[0] = true
        while let (start, end) = pending.popLast() {
            let a = self[start], line = a.vector(to: self[end % count]), length = line.dx * line.dx + line.dy * line.dy
            var worst = tolerance * tolerance, furthest: Int?
            for index in stride(from: start + 1, to: end, by: 1) {
                let point = a.vector(to: self[index])
                let along = length > 0 ? Swift.min(1, Swift.max(0, (point.dx * line.dx + point.dy * line.dy) / length)) : 0
                let dx = point.dx - along * line.dx, dy = point.dy - along * line.dy, distance = dx * dx + dy * dy
                if distance > worst { (worst, furthest) = (distance, index) }
            }
            if let furthest {
                isKept[furthest] = true
                pending += [(start, furthest), (furthest, end)]
            }
        }
        return indices.filter { isKept[$0] }
    }
}

extension CGPoint {
    func vector(to other: CGPoint) -> CGVector { CGVector(dx: other.x - x, dy: other.y - y) }
}

extension CGVector {
    /// More than zero if another way to go is to the right of this one, and less if it's to the left.
    func cross(_ other: CGVector) -> CGFloat { dx * other.dy - dy * other.dx }
}

private extension CGPath {
    /// The points of each part of a path that has no curves in it.
    var corners: [[CGPoint]] {
        var contours: [[CGPoint]] = []
        applyWithBlock { element in
            switch element.pointee.type {
            case .moveToPoint: contours.append([element.pointee.points[0]])
            case .addLineToPoint: contours[contours.count - 1].append(element.pointee.points[0])
            // Anything drawn after a part is closed starts where that part did.
            default: contours.append(Array(contours[contours.count - 1].prefix(1)))
            }
        }
        return contours.map { $0.filter { $0.x.isFinite && $0.y.isFinite } }
    }
}

extension Edges {
    /// Each distance on the opposite edge.
    var mirrored: Edges { Edges(top: bottom, left: right, bottom: top, right: left) }

    func map(_ change: (CGFloat) -> CGFloat) -> Edges {
        Edges(top: change(top), left: change(left), bottom: change(bottom), right: change(right))
    }
}
