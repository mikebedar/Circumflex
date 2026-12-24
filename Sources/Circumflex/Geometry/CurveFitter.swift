import CoreGraphics

/// Draws a closed outline that was found pixel by pixel with about as few lines and curves as someone would have used.
///
/// It's kept close to the pixels, but there are far fewer points to move about if you want to change it.
struct CurveFitter {
    /// About a pixel apart, all the way around.
    private let points: [CGPoint]
    private let tolerance: CGFloat
    /// How many points to look along to see which way the outline is going. With fewer, it would be the way the steps between
    /// pixels go.
    private let reach: Int

    init(_ points: [CGPoint], within tolerance: CGFloat) {
        self.points = points
        self.tolerance = tolerance
        reach = max(1, min(4, points.count / 8))
    }

    /// Counts on past the last point to the first again, and back past the first to the last.
    private subscript(index: Int) -> CGPoint { points[(index + points.count) % points.count] }

    func draw(in path: CGMutablePath) {
        // Real corners are kept. Everywhere else, each curve runs on smoothly from the one before.
        let corners = Set(points.corners(within: tolerance).map(tip)).filter {
            direction(from: $0 - reach, to: $0).dot(direction(from: $0, to: $0 + reach)) < 0.8
        }.sorted()
        var curves: [Curve] = []
        for (start, end) in zip(corners, corners.dropFirst() + corners.prefix(1).map { $0 + points.count }) {
            curves += fit(from: start, to: end, leaving: direction(from: start, to: min(end, start + reach)),
                          arriving: direction(from: max(start, end - reach), to: end))
        }
        if corners.isEmpty {
            let along = direction(from: -reach, to: reach)
            curves = fit(from: 0, to: points.count, leaving: along, arriving: along)
        }
        guard curves.count > 1 else { return }
        path.move(to: curves[0].start)
        for (index, curve) in curves.enumerated() {
            if !curve.isStraight {
                path.addCurve(to: curve.end, control1: curve.control1, control2: curve.control2)
            } else if index < curves.count - 1 {
                path.addLine(to: curve.end)
            }
        }
        path.closeSubpath()
    }

    /// Pixels blunt a corner, so the point that was found first can be to one side of it. This is the one that sticks out most.
    private func tip(near index: Int) -> Int {
        let start = index - 2 * reach, across = direction(from: start, to: index + 2 * reach)
        let heights = (index - reach...index + reach).map { place in
            (index: place, height: abs(across.cross(self[start].vector(to: self[place]))))
        }
        return ((heights.max { $0.height < $1.height }?.index ?? index) + points.count) % points.count
    }

    private func direction(from start: Int, to end: Int) -> CGVector {
        let way = self[start].vector(to: self[end]), length = hypot(way.dx, way.dy)
        return length > 0 ? CGVector(dx: way.dx / length, dy: way.dy / length) : .zero
    }

    /// Curves that pass close to all the points from one to another. If a single one can't, there's one for each side of the
    /// point it misses by most.
    private func fit(from start: Int, to end: Int, leaving: CGVector, arriving: CGVector) -> [Curve] {
        var curves: [Curve] = [], pending = [(start, end, leaving, arriving)]
        while let (start, end, leaving, arriving) = pending.popLast() {
            let run = (start...end).map { self[$0] }
            if let line = Curve(straightThrough: run, within: max(0.5, tolerance / 2)) { curves.append(line); continue }
            var places = Self.places(of: run), split = run.count / 2
            for attempt in 1...4 {
                let curve = Curve(through: run, at: places, leaving: leaving, arriving: arriving)
                let near = max(0.5, tolerance / 3)
                var worst = near * near, furthest: Int?
                for index in run.indices {
                    let miss = curve.point(at: places[index]).vector(to: run[index]), distance = miss.dot(miss)
                    if distance > worst { (worst, furthest) = (distance, index) }
                }
                guard let furthest else { curves.append(curve); split = 0; break }
                split = furthest
                // If it's not far out, it may do once each point is matched to a closer place on the curve.
                if worst > 16 * near * near || attempt == 4 { break }
                places = zip(run, places).map { point, place in
                    let miss = curve.point(at: place).vector(to: point), speed = curve.speed(at: place), square = speed.dot(speed)
                    return square > 0 ? min(1, max(0, place + miss.dot(speed) / square)) : place
                }
            }
            if split > 0 {
                let middle = start + split, reach = min(reach, split, end - middle)
                let along = direction(from: middle - reach, to: middle + reach)
                pending += [(middle, end, along, arriving), (start, middle, leaving, along)]
            }
        }
        return curves
    }

    /// How far along each point is, from 0 for the first to 1 for the last.
    private static func places(of points: [CGPoint]) -> [CGFloat] {
        var places: [CGFloat] = [0]
        for (a, b) in zip(points, points.dropFirst()) { places.append(places[places.count - 1] + hypot(b.x - a.x, b.y - a.y)) }
        let length = max(places[places.count - 1], .leastNormalMagnitude)
        return places.map { $0 / length }
    }
}

/// A line from one point to another, bent by two more as Core Graphics does it.
private struct Curve {
    let start: CGPoint
    let end: CGPoint
    let control1: CGPoint
    let control2: CGPoint
    let isStraight: Bool

    /// The straight line from the first of some points to the last, or `nil` if any of the others is too far from it.
    init?(straightThrough points: [CGPoint], within tolerance: CGFloat) {
        (start, end) = (points[0], points[points.count - 1])
        (control1, control2, isStraight) = (start, end, true)
        guard start != end, points.corners(within: tolerance).count <= 2 else { return nil }
    }

    /// The curve that passes closest to some points, out of all those that leave the first and arrive at the last in the
    /// right directions.
    init(through points: [CGPoint], at places: [CGFloat], leaving: CGVector, arriving: CGVector) {
        (start, end) = (points[0], points[points.count - 1])
        // Only how far the control points are from the ends is left to find out, and least squares gives both.
        var aa: CGFloat = 0, ab: CGFloat = 0, bb: CGFloat = 0, a: CGFloat = 0, b: CGFloat = 0
        for (point, t) in zip(points, places) {
            let s = 1 - t, near = 3 * s * s * t, far = 3 * s * t * t, first = s * s * s + near, last = t * t * t + far
            let miss = CGPoint(x: first * start.x + last * end.x, y: first * start.y + last * end.y).vector(to: point)
            aa += near * near * leaving.dot(leaving)
            ab -= near * far * leaving.dot(arriving)
            bb += far * far * arriving.dot(arriving)
            a += near * miss.dot(leaving)
            b -= far * miss.dot(arriving)
        }
        let determinant = aa * bb - ab * ab, chord = hypot(end.x - start.x, end.y - start.y)
        var first = (a * bb - b * ab) / determinant, second = (b * aa - a * ab) / determinant
        // When there's nothing to go by, this makes a gentle bend.
        if !(first > 0 && second > 0 && first + second < .infinity) { (first, second) = (chord / 3, chord / 3) }
        control1 = CGPoint(x: start.x + leaving.dx * first, y: start.y + leaving.dy * first)
        control2 = CGPoint(x: end.x - arriving.dx * second, y: end.y - arriving.dy * second)
        isStraight = false
    }

    func point(at t: CGFloat) -> CGPoint {
        let s = 1 - t, a = s * s * s, b = 3 * s * s * t, c = 3 * s * t * t, d = t * t * t
        return CGPoint(x: a * start.x + b * control1.x + c * control2.x + d * end.x,
                       y: a * start.y + b * control1.y + c * control2.y + d * end.y)
    }

    /// Which way it's going at a place, and how fast.
    func speed(at t: CGFloat) -> CGVector {
        let s = 1 - t, a = start.vector(to: control1), b = control1.vector(to: control2), c = control2.vector(to: end)
        return CGVector(dx: 3 * (s * s * a.dx + 2 * s * t * b.dx + t * t * c.dx),
                        dy: 3 * (s * s * a.dy + 2 * s * t * b.dy + t * t * c.dy))
    }
}

private extension CGVector {
    func dot(_ other: CGVector) -> CGFloat { dx * other.dx + dy * other.dy }
}
