import Accelerate
import UIKit
@testable import Circumflex

/// Where an item closes a text frame, worked out slowly and from first principles, to check the package's answers against.
///
/// It takes the item's outline apart into short straight pieces. A place is closed if it's inside the outline or close enough to
/// one of the pieces, and that's looked at one place at a time. Nothing here is taken from the way the package does it.
struct BruteForce {
    private typealias Piece = (a: CGPoint, b: CGPoint)

    /// How far out the package may be.
    let slack: CGFloat
    private let runaround: Runaround
    private let item: PageItem
    private let frame: PageItem
    /// The outline as it was drawn, in the item's own coordinates.
    private var outline: [Piece] = []
    /// Where the picture shows, if that matters.
    private var limits: CGRect?
    private var holes: Holes?
    /// The edge of the shape before anything is added to it: the outline without what crosses the shape itself.
    private var edge: [Piece] = []
    /// What's only part of the edge if a hole that's barely shut isn't one.
    private var doubtful: [Piece] = []
    /// Whether a box grows into a bigger box, however much is added to it.
    private var keepsCorners = false

    init(_ item: PageItem, over frame: PageItem, slack: CGFloat = 0.05) {
        self.item = item
        self.frame = frame
        self.slack = slack
        runaround = item.runaround!
        let box = CGRect(origin: .zero, size: item.frame.size)
        let path: UnitPath?
        switch runaround.shape {
        case .box, .lines: path = nil
        case .clippingPath: if case .path(let drawn) = item.picture?.clippingPath { path = drawn } else { path = nil }
        case .contour(.path(let drawn)): path = drawn
        case .contour: path = nil
        }
        guard let path else {
            keepsCorners = true
            outline = Self.pieces(of: CGPath(rect: box, transform: nil))
            edge = outline
            return
        }
        // The image keeps its proportions unless it's stretched, and it's in the middle of the box.
        var place = box
        if let picture = item.picture, picture.scaling != .stretch, picture.image.size.width > 0, picture.image.size.height > 0 {
            let size = picture.image.size, across = box.width / size.width, down = box.height / size.height
            let scale = picture.scaling == .fit ? min(across, down) : max(across, down)
            place = CGRect(x: box.midX - size.width * scale / 2, y: box.midY - size.height * scale / 2,
                           width: size.width * scale, height: size.height * scale)
        }
        let drawn = path.cgPath(in: place)
        outline = Self.pieces(of: drawn)
        if runaround.ignoresHoles { holes = Holes(drawn) }
        var lines = Self.cutWhereTheyCross(outline)
        if case .clippingPath = runaround.shape {
            let limits = place.intersection(box), corners = Self.corners(of: limits)
            let sides = zip(corners, corners.dropFirst() + corners.prefix(1)).map { (a: $0, b: $1) }
            self.limits = limits
            lines = lines.compactMap { Self.part(of: $0, in: limits) } + Self.cut(sides, where: outline)
        }
        // A line is part of the edge if it's inside on one side of it only.
        for line in lines {
            let length = hypot(line.b.x - line.a.x, line.b.y - line.a.y)
            guard length > 1e-7 else { continue }
            let middle = CGPoint(x: (line.a.x + line.b.x) / 2, y: (line.a.y + line.b.y) / 2)
            let dx = (line.b.y - line.a.y) / length * 1e-5, dy = (line.a.x - line.b.x) / length * 1e-5
            let left = isClosed(CGPoint(x: middle.x + dx, y: middle.y + dy))
            let right = isClosed(CGPoint(x: middle.x - dx, y: middle.y - dy))
            if let left, let right { if left != right { edge.append(line) } } else { doubtful.append(line) }
        }
    }

    // MARK: Questions

    /// The part of a column between two heights, or as much of it as decides whether `x` is closed to a line there.
    func region(at x: CGFloat, from minY: CGFloat, to maxY: CGFloat, in column: CGRect, _ side: Runaround.Side) -> [CGPoint] {
        let left = side == .left ? column.minX : x, right = side == .right ? column.maxX : x
        return [CGPoint(x: left, y: minY), CGPoint(x: right, y: minY), CGPoint(x: right, y: maxY), CGPoint(x: left, y: maxY)]
    }

    /// Whether no part of a region of the text frame can be closed, even if everything is `slack` nearer than it should be.
    func isSurelyOpen(_ region: [CGPoint]) -> Bool {
        let region = region.map(toItem)
        guard isShrunk else {
            return !region.contains { isClosed($0) != false } && !isReached(region, slack: slack, by: edge + doubtful)
        }
        // Making a shape smaller is making what's outside it larger.
        let places = samples(of: region, every: slack)
        func isClosedStill(_ place: CGPoint) -> Bool {
            isClosed(place) != false && isClear(around: place, slack: -1.5 * slack, of: edge)
        }
        guard !places.contains(where: isClosedStill) else { return false }
        let far = max(-runaround.outset.top, -runaround.outset.left, -runaround.outset.bottom, -runaround.outset.right) * 1.5
        let outside = Array(deepPlaces(false, within: far, of: region))
        var last: CGPoint?
        return places.allSatisfy { place in
            // What was near enough to one place often is to the next one too.
            if let last, isClose(place, to: last) { return true }
            last = outside.first { isClose(place, to: $0) }
            return last != nil
        }
    }

    /// Whether some part of a region of the text frame has to be closed, even if everything is `slack` further off than it
    /// should be.
    func isSurelyClosed(_ region: [CGPoint]) -> Bool {
        let region = region.map(toItem)
        guard !isShrunk else {
            let edge = edge + doubtful
            return samples(of: region, every: slack).contains {
                isClosed($0) == true && isClear(around: $0, slack: slack, of: edge)
            }
        }
        guard region.contains(where: { isClosed($0) == true }) || isReached(region, slack: -slack, by: edge) else { return false }
        let (radius, sides) = reach(slack: 0), wide = Self.region(region, widenedBy: sides)
        return deepPlaces(true, within: radius, of: wide).contains { Self.isWithin(radius, of: wide, ($0, $0)) }
    }

    /// Places in or near a region that are at least `slack` inside the shape, or that far outside it. Something that's near
    /// enough to matter, but is only a sliver, has none. It doesn't have to be found.
    private func deepPlaces(_ isInside: Bool, within radius: CGFloat, of region: [CGPoint]) -> some Sequence<CGPoint> {
        let besideEdge = edge.lazy.filter { Self.isWithin(radius + slack, of: region, $0) }.flatMap { piece -> [CGPoint] in
            let length = hypot(piece.b.x - piece.a.x, piece.b.y - piece.a.y), far = slack * 1.01 / length
            let across = CGVector(dx: (piece.b.y - piece.a.y) * far, dy: (piece.a.x - piece.b.x) * far)
            return samples(of: [piece.a, piece.b], every: slack).flatMap {
                [CGPoint(x: $0.x + across.dx, y: $0.y + across.dy), CGPoint(x: $0.x - across.dx, y: $0.y - across.dy)]
            }
        }
        let all = edge + doubtful
        return [AnySequence(samples(of: region, every: slack)), AnySequence(besideEdge)].lazy.joined().filter { place in
            isClosed(place) == isInside && !all.contains { Self.distance(place, $0) < slack }
        }
    }

    /// How far a path is from another, going all the way along it: at most, and on average.
    static func distance(along path: CGPath, to other: CGPath) -> (most: CGFloat, average: CGFloat) {
        let pieces = pieces(of: other)
        let distances = Self.pieces(of: path).flatMap { a, b -> [CGFloat] in
            let steps = max(1, Int(hypot(b.x - a.x, b.y - a.y)))
            return (0..<steps).map { step in
                let place = Self.place(CGFloat(step) / CGFloat(steps), of: (a, b))
                return pieces.reduce(.infinity) { min($0, distance(place, $1)) }
            }
        }
        return (distances.max() ?? 0, distances.reduce(0, +) / CGFloat(max(1, distances.count)))
    }

    /// The box around the grown shape in the frame's coordinates, if it has an end.
    var bounds: CGRect? {
        let edge = edge + doubtful, out = runaround.outset
        guard !runaround.isInverted, !isShrunk, !edge.isEmpty else { return nil }
        let box = CGRect(holding: edge.flatMap { [toFrame($0.a), toFrame($0.b)] })
        if !keepsCorners && out.isUniform { return box.insetBy(dx: -out.top, dy: -out.top) }
        let origin = toFrame(.zero)
        let brush = CGRect(x: -out.left, y: -out.top, width: out.left + out.right, height: out.top + out.bottom)
        let reach = CGRect(holding: Self.corners(of: brush).map(toFrame)).offsetBy(dx: -origin.x, dy: -origin.y)
        return CGRect(x: box.minX + reach.minX, y: box.minY + reach.minY,
                      width: box.width + reach.width, height: box.height + reach.height)
    }

    // MARK: The shape

    private var isShrunk: Bool { let out = runaround.outset; return min(out.top, out.left, out.bottom, out.right) < 0 }

    /// Whether a point in the item's own coordinates is closed before anything is added. `nil` if that can't be told, which
    /// happens inside a hole that's only just shut.
    private func isClosed(_ point: CGPoint) -> Bool? {
        if let limits, !limits.contains(point) { return runaround.isInverted }
        return isInOutline(point).map { $0 != runaround.isInverted }
    }

    private func isInOutline(_ point: CGPoint) -> Bool? {
        if Self.winding(of: outline, round: point) != 0 { return true }
        guard let holes else { return false }
        // A picture can't tell which side of a line something is on. So this goes by the nearest place that's clear of lines and
        // has none between it and the point.
        return holes.places(near: point).first { place in
            !outline.contains { Self.isCrossing($0, (point, place.middle)) }
        }?.isHole
    }

    private static func cutWhereTheyCross(_ pieces: [Piece]) -> [Piece] {
        // Only pieces that are over one another from left to right can cross.
        let sorted = pieces.sorted { min($0.a.x, $0.b.x) < min($1.a.x, $1.b.x) }
        var stops = [[CGFloat]](repeating: [], count: sorted.count)
        for (index, piece) in sorted.enumerated() {
            let right = max(piece.a.x, piece.b.x)
            for other in sorted.indices[(index + 1)...] {
                guard min(sorted[other].a.x, sorted[other].b.x) <= right else { break }
                stops[index] += crossings(of: piece, with: sorted[other])
                stops[other] += crossings(of: sorted[other], with: piece)
            }
        }
        return zip(sorted, stops).flatMap { cut($0, at: $1) }
    }

    private static func cut(_ pieces: [Piece], where others: [Piece]) -> [Piece] {
        pieces.flatMap { piece in cut(piece, at: others.flatMap { crossings(of: piece, with: $0) }) }
    }

    private static func cut(_ piece: Piece, at stops: [CGFloat]) -> [Piece] {
        let stops = [0] + stops.sorted() + [1]
        return zip(stops, stops.dropFirst()).map { (place($0, of: piece), place($1, of: piece)) }
    }

    /// The point that's some part of the way along a piece.
    private static func place(_ part: CGFloat, of piece: Piece) -> CGPoint {
        CGPoint(x: piece.a.x + (piece.b.x - piece.a.x) * part, y: piece.a.y + (piece.b.y - piece.a.y) * part)
    }

    private static func corners(of rect: CGRect) -> [CGPoint] {
        [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
         CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
    }

    /// How far along a piece another one crosses it, or ends on it.
    private static func crossings(of piece: Piece, with other: Piece) -> [CGFloat] {
        let (a, b) = piece, (c, d) = other
        guard max(a.y, b.y) >= min(c.y, d.y), min(a.y, b.y) <= max(c.y, d.y) else { return [] }
        let dx = b.x - a.x, dy = b.y - a.y, square = dx * dx + dy * dy
        guard square > 0 else { return [] }
        let from = (dx * (c.y - a.y) - dy * (c.x - a.x)) / square.squareRoot()
        let to = (dx * (d.y - a.y) - dy * (d.x - a.x)) / square.squareRoot()
        func along(_ p: CGPoint) -> CGFloat { ((p.x - a.x) * dx + (p.y - a.y) * dy) / square }
        var stops = [(c, from), (d, to)].filter { abs($0.1) < 1e-6 }.map { along($0.0) }
        if stops.isEmpty, (from < 0) != (to < 0) {
            stops = [along(place(from / (from - to), of: other))]
        }
        return stops.filter { $0 > 0 && $0 < 1 }
    }

    /// Straight pieces that are never more than a hundredth of a point from the path.
    private static func pieces(of path: CGPath) -> [Piece] {
        var pieces: [Piece] = [], at = CGPoint.zero, start = CGPoint.zero
        func follow(to end: CGPoint, bend: CGFloat, _ place: (CGFloat) -> CGPoint) {
            let steps = max(1, Int((bend / 0.08).squareRoot().rounded(.up)))
            for step in 1...steps {
                let next = step == steps ? end : place(CGFloat(step) / CGFloat(steps))
                pieces.append((at, next))
                at = next
            }
        }
        func bend(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> CGFloat { hypot(a.x - 2 * b.x + c.x, a.y - 2 * b.y + c.y) }
        path.applyWithBlock { element in
            let points = element.pointee.points, a = at
            switch element.pointee.type {
            case .moveToPoint:
                if at != start { pieces.append((at, start)) }
                (at, start) = (points[0], points[0])
            case .addLineToPoint:
                pieces.append((at, points[0]))
                at = points[0]
            case .addQuadCurveToPoint:
                let (b, c) = (points[0], points[1])
                follow(to: c, bend: 2 * bend(a, b, c)) { t in
                    let s = 1 - t
                    return CGPoint(x: s * s * a.x + 2 * s * t * b.x + t * t * c.x, y: s * s * a.y + 2 * s * t * b.y + t * t * c.y)
                }
            case .addCurveToPoint:
                let (b, c, d) = (points[0], points[1], points[2])
                follow(to: d, bend: 6 * max(bend(a, b, c), bend(b, c, d))) { t in
                    let s = 1 - t, i = s * s * s, j = 3 * s * s * t, k = 3 * s * t * t, l = t * t * t
                    return CGPoint(x: i * a.x + j * b.x + k * c.x + l * d.x, y: i * a.y + j * b.y + k * c.y + l * d.y)
                }
            default:
                if at != start { pieces.append((at, start)) }
                at = start
            }
        }
        if at != start { pieces.append((at, start)) }
        return pieces
    }

    /// How many times an outline goes around a point.
    private static func winding(of outline: [Piece], round point: CGPoint) -> Int {
        var winding = 0
        for (a, b) in outline where (a.y <= point.y) != (b.y <= point.y) {
            let side = (b.x - a.x) * (point.y - a.y) - (point.x - a.x) * (b.y - a.y)
            if a.y <= point.y { if side > 0 { winding += 1 } } else if side < 0 { winding -= 1 }
        }
        return winding
    }

    private static func part(of piece: Piece, in rect: CGRect) -> Piece? {
        var from: CGFloat = 0, to: CGFloat = 1
        let dx = piece.b.x - piece.a.x, dy = piece.b.y - piece.a.y
        for (change, room) in [(-dx, piece.a.x - rect.minX), (dx, rect.maxX - piece.a.x),
                               (-dy, piece.a.y - rect.minY), (dy, rect.maxY - piece.a.y)] {
            if change == 0, room < 0 { return nil }
            if change < 0 { from = max(from, room / change) } else if change > 0 { to = min(to, room / change) }
        }
        return from <= to ? (place(from, of: piece), place(to, of: piece)) : nil
    }

    // MARK: Distances

    /// How far the shape reaches beyond itself: the same all around, or as far as each side of a rectangle.
    private func reach(slack: CGFloat) -> (radius: CGFloat, sides: Edges) {
        // What's kept clear inside a shape is the same as what everything outside it reaches from the other side.
        let out = runaround.outset
        if !keepsCorners && out.isUniform { return (max(0, out.top + slack), .zero) }
        let sides = runaround.isInverted ? Edges(top: out.bottom, left: out.right, bottom: out.top, right: out.left) : out
        return (0, Edges(top: max(0, sides.top + slack), left: max(0, sides.left + slack),
                         bottom: max(0, sides.bottom + slack), right: max(0, sides.right + slack)))
    }

    /// The places that something has to be to reach a region, apart from being less than the radius away from it.
    private static func region(_ region: [CGPoint], widenedBy sides: Edges) -> [CGPoint] {
        guard sides != .zero else { return region }
        return hull(region.flatMap { corner in
            corners(of: CGRect(x: corner.x - sides.right, y: corner.y - sides.bottom,
                               width: sides.left + sides.right, height: sides.top + sides.bottom))
        })
    }

    /// Whether anything on a piece gets within `radius` of a region, which has to be convex.
    private static func isWithin(_ radius: CGFloat, of region: [CGPoint], _ piece: Piece) -> Bool {
        isInside(piece.a, region) || region.indices.contains {
            distance(piece, (region[$0], region[($0 + 1) % region.count])) <= radius
        }
    }

    /// Whether any of a number of pieces does.
    private static func isWithin(_ radius: CGFloat, of region: [CGPoint], anyOf pieces: [Piece]) -> Bool {
        let around = CGRect(holding: region).insetBy(dx: -radius - 0.001, dy: -radius - 0.001)
        return pieces.contains { piece in
            guard max(piece.a.x, piece.b.x) >= around.minX, min(piece.a.x, piece.b.x) <= around.maxX,
                  max(piece.a.y, piece.b.y) >= around.minY, min(piece.a.y, piece.b.y) <= around.maxY else { return false }
            return isWithin(radius, of: region, piece)
        }
    }

    private func isReached(_ region: [CGPoint], slack: CGFloat, by pieces: [Piece]) -> Bool {
        let (radius, sides) = reach(slack: slack)
        return Self.isWithin(radius, of: Self.region(region, widenedBy: sides), anyOf: pieces)
    }

    /// When the shape is made smaller, whether a point is so far inside it that it's still in it.
    private func isClear(around point: CGPoint, slack: CGFloat, of edge: [Piece]) -> Bool {
        let (radius, around) = surroundings(of: point, slack: slack)
        return !Self.isWithin(radius, of: around, anyOf: edge)
    }

    /// When the shape is made smaller, whether a point is so near another, which is outside it, that it's no longer in it.
    private func isClose(_ point: CGPoint, to outside: CGPoint) -> Bool {
        let (radius, around) = surroundings(of: point, slack: 0)
        return Self.isWithin(radius, of: around, (outside, outside))
    }

    /// Everything that has to be in the shape for a point to stay in it when it's made smaller.
    private func surroundings(of point: CGPoint, slack: CGFloat) -> (radius: CGFloat, region: [CGPoint]) {
        let out = runaround.outset
        if !keepsCorners && out.isUniform { return (max(0, slack - out.top), [point]) }
        let sides = runaround.isInverted ? Edges(top: out.bottom, left: out.right, bottom: out.top, right: out.left) : out
        let left = min(point.x, point.x + sides.left - slack), right = max(point.x, point.x - sides.right + slack)
        let top = min(point.y, point.y + sides.top - slack), bottom = max(point.y, point.y - sides.bottom + slack)
        return (0, Self.corners(of: CGRect(x: left, y: top, width: right - left, height: bottom - top)))
    }

    private func samples(of region: [CGPoint], every step: CGFloat) -> [CGPoint] {
        region.indices.flatMap { index -> [CGPoint] in
            let a = region[index], b = region[(index + 1) % region.count], steps = Int(hypot(b.x - a.x, b.y - a.y) / step) + 1
            return (0..<steps).map { Self.place(CGFloat($0) / CGFloat(steps), of: (a, b)) }
        }
    }

    private static func distance(_ p: CGPoint, _ piece: (a: CGPoint, b: CGPoint)) -> CGFloat {
        let dx = piece.b.x - piece.a.x, dy = piece.b.y - piece.a.y, square = dx * dx + dy * dy
        let part = square > 0 ? max(0, min(1, ((p.x - piece.a.x) * dx + (p.y - piece.a.y) * dy) / square)) : 0
        return hypot(piece.a.x + dx * part - p.x, piece.a.y + dy * part - p.y)
    }

    private static func distance(_ p: Piece, _ q: Piece) -> CGFloat {
        isCrossing(p, q) ? 0 : min(min(distance(p.a, q), distance(p.b, q)), min(distance(q.a, p), distance(q.b, p)))
    }

    private static func isCrossing(_ p: Piece, _ q: Piece) -> Bool {
        func side(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> CGFloat { (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) }
        return side(p.a, p.b, q.a) * side(p.a, p.b, q.b) < 0 && side(q.a, q.b, p.a) * side(q.a, q.b, p.b) < 0
    }

    private static func isInside(_ p: CGPoint, _ region: [CGPoint]) -> Bool {
        var isLeft = false, isRight = false
        for (a, b) in zip(region, region.dropFirst() + region.prefix(1)) {
            let side = (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)
            if side > 0 { isRight = true } else if side < 0 { isLeft = true }
        }
        return isLeft != isRight
    }

    /// The corners of the smallest convex shape that holds some points.
    private static func hull(_ points: [CGPoint]) -> [CGPoint] {
        let points = points.sorted { ($0.x, $0.y) < ($1.x, $1.y) }
        func half(_ points: [CGPoint]) -> [CGPoint] {
            var kept: [CGPoint] = []
            for p in points {
                while let b = kept.last, let a = kept.dropLast().last,
                      (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x) <= 0 { kept.removeLast() }
                kept.append(p)
            }
            return kept.dropLast()
        }
        return half(points) + half(points.reversed())
    }

    // MARK: Turning

    private func toItem(_ point: CGPoint) -> CGPoint { Self.turnBack(Self.turn(point, frame), item) }
    private func toFrame(_ point: CGPoint) -> CGPoint { Self.turnBack(Self.turn(point, item), frame) }

    /// From an item's own coordinates to the page's: it's turned about its middle.
    private static func turn(_ p: CGPoint, _ item: PageItem) -> CGPoint {
        let c = cos(item.rotation), s = sin(item.rotation), x = p.x - item.frame.width / 2, y = p.y - item.frame.height / 2
        return CGPoint(x: item.frame.midX + c * x - s * y, y: item.frame.midY + s * x + c * y)
    }

    private static func turnBack(_ p: CGPoint, _ item: PageItem) -> CGPoint {
        let c = cos(item.rotation), s = sin(item.rotation), x = p.x - item.frame.midX, y = p.y - item.frame.midY
        return CGPoint(x: item.frame.width / 2 + c * x + s * y, y: item.frame.height / 2 - s * x + c * y)
    }
}

/// Which places an outline shuts in without their being inside it, going by a small picture of it.
private struct Holes {
    private enum Place { case inside, outside, hole, unclear }

    private let origin: CGPoint
    private let scale: CGFloat
    private let width: Int
    private let height: Int
    private var places: [Place]

    init(_ path: CGPath) {
        let bounds = path.boundingBoxOfPath, box = (bounds.isNull ? .zero : bounds).insetBy(dx: -4, dy: -4)
        let scale = 500 / max(box.width, box.height)
        (origin, self.scale) = (box.origin, scale)
        let width = Int((box.width * scale).rounded(.up)), height = Int((box.height * scale).rounded(.up))
        (self.width, self.height) = (width, height)

        /// 255 inside the outline and 0 outside it, with a line some pixels wide along its edge.
        func picture(edge: CGFloat, width edgeWidth: CGFloat) -> [UInt8] {
            var pixels = [UInt8](repeating: 0, count: width * height)
            pixels.withUnsafeMutableBytes { bytes in
                let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                        bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                        bitmapInfo: CGImageAlphaInfo.none.rawValue)!
                context.setShouldAntialias(false)
                context.translateBy(x: 0, y: CGFloat(height))
                context.scaleBy(x: scale, y: -scale)
                context.translateBy(x: -box.minX, y: -box.minY)
                context.setFillColor(gray: 1, alpha: 1)
                context.addPath(path)
                context.fillPath()
                context.setLineWidth(edgeWidth / scale)
                context.setStrokeColor(gray: edge, alpha: 1)
                context.addPath(path)
                context.strokePath()
            }
            return pixels
        }
        /// Paint poured in from outside.
        func painted(_ pixels: [UInt8], corners: Int32) -> [UInt8] {
            var pixels = pixels
            pixels.withUnsafeMutableBytes { bytes in
                var buffer = vImage_Buffer(data: bytes.baseAddress, height: vImagePixelCount(height),
                                           width: vImagePixelCount(width), rowBytes: width)
                vImageFloodFill_Planar8(&buffer, nil, 0, 0, 128, corners, vImage_Flags(kvImageNoFlags))
            }
            return pixels
        }
        // Where paint gets to even though the outline is made thicker is outside. Where it doesn't, even though the outline is
        // made thinner, is a hole. Each stretch of what's not inside the outline has to be all one or all the other.
        let plain = picture(edge: 1, width: 1)
        let tight = painted(picture(edge: 1, width: 3), corners: 4), leaky = painted(picture(edge: 0, width: 3), corners: 8)
        places = plain.map { $0 == 0 ? .unclear : .inside }
        var isSeen = plain.map { $0 != 0 }
        for start in plain.indices where !isSeen[start] {
            var stretch = [start], next = 0, isOutside = false, isHole = false
            isSeen[start] = true
            while next < stretch.count {
                let pixel = stretch[next], x = pixel % width
                next += 1
                if tight[pixel] == 128 { isOutside = true } else if leaky[pixel] == 0 { isHole = true }
                let besides = [(pixel - 1, x > 0), (pixel + 1, x < width - 1), (pixel - width, true), (pixel + width, true)]
                for (beside, isThere) in besides where isThere && plain.indices.contains(beside) && !isSeen[beside] {
                    isSeen[beside] = true
                    stretch.append(beside)
                }
            }
            if isOutside != isHole { for pixel in stretch { places[pixel] = isHole ? .hole : .outside } }
        }
    }

    /// Places near a point that aren't inside the outline, nearest first, and whether each is in a hole, or `nil` if that's too
    /// close to call.
    func places(near point: CGPoint) -> [(middle: CGPoint, isHole: Bool?)] {
        let x = Int(((point.x - origin.x) * scale).rounded(.down)), y = Int(((point.y - origin.y) * scale).rounded(.down))
        guard x > 1, y > 1, x < width - 2, y < height - 2 else { return [(point, false)] }
        let pixels = (-2...2).flatMap { row in (-2...2).map { (x: x + $0, y: y + row) } }
        let found = pixels.compactMap { x, y -> (middle: CGPoint, isHole: Bool?)? in
            let place = places[y * width + x]
            let middle = CGPoint(x: origin.x + (CGFloat(x) + 0.5) / scale, y: origin.y + (CGFloat(y) + 0.5) / scale)
            return place == .inside ? nil : (middle, place == .unclear ? nil : place == .hole)
        }
        func distance(_ place: CGPoint) -> CGFloat { hypot(place.x - point.x, place.y - point.y) }
        return found.sorted { distance($0.middle) < distance($1.middle) }
    }
}

private extension CGRect {
    init(holding points: [CGPoint]) {
        let xs = points.map(\.x), ys = points.map(\.y), left = xs.min() ?? 0, top = ys.min() ?? 0
        self.init(x: left, y: top, width: (xs.max() ?? 0) - left, height: (ys.max() ?? 0) - top)
    }
}
