import CoreGraphics

/// An area as lines of text meet it, in the coordinates of the frame they're in.
struct Silhouette: Equatable {
    /// The smallest box that holds the area, or `nil` if there's nothing in it.
    let bounds: CGRect?
    /// The corners of every outline, one outline after another. Each has its first corner again at the end.
    private let points: [CGPoint]
    private let stretches: [Stretch]
    private let isInsideOut: Bool

    /// Some edges that follow one another. Most of an outline is nowhere near any one line of text, and it's quicker to find that
    /// out a stretch at a time.
    private struct Stretch: Equatable {
        /// The points that its edges start from.
        let starts: Range<Int>
        var left = CGFloat.infinity, right = -CGFloat.infinity, top = CGFloat.infinity, bottom = -CGFloat.infinity
    }

    init(_ outline: Outline, _ transform: CGAffineTransform) {
        var points: [CGPoint] = [], stretches: [Stretch] = []
        var all = Stretch(starts: 0..<0)
        points.reserveCapacity(outline.contours.reduce(0) { $0 + $1.count + 1 })
        for contour in outline.contours where !contour.isEmpty {
            let first = points.count, last = first + contour.count
            for point in contour { points.append(point.applying(transform)) }
            points.append(points[first])
            for start in stride(from: first, to: last, by: 16) {
                var stretch = Stretch(starts: start..<min(start + 16, last))
                for index in start...stretch.starts.upperBound {
                    let point = points[index]
                    (stretch.left, stretch.right) = (min(stretch.left, point.x), max(stretch.right, point.x))
                    (stretch.top, stretch.bottom) = (min(stretch.top, point.y), max(stretch.bottom, point.y))
                }
                stretches.append(stretch)
                (all.left, all.right) = (min(all.left, stretch.left), max(all.right, stretch.right))
                (all.top, all.bottom) = (min(all.top, stretch.top), max(all.bottom, stretch.bottom))
            }
        }
        (self.points, self.stretches, isInsideOut) = (points, stretches, outline.isInsideOut)
        let box = CGRect(x: all.left, y: all.top, width: all.right - all.left, height: all.bottom - all.top)
        bounds = outline.isInsideOut ? .infinite : stretches.isEmpty ? nil : box
    }

    /// The parts of the strip between two heights that some of the area is in, in any order and perhaps overlapping.
    func covered(from minY: CGFloat, to maxY: CGFloat) -> [Span] {
        // Look down the strip from anywhere along it. Either an edge crosses it there, or it's the same all the way down. So all
        // it takes is to know where the edges are, and what's inside at the top.
        var spans: [Span] = [], crossings: [(x: CGFloat, turn: Int)] = []
        for stretch in stretches where stretch.top < maxY && stretch.bottom > minY {
            var isFollowing = false
            for index in stretch.starts {
                let from = points[index], to = points[index + 1], isRising = to.y < from.y
                let (upper, lower) = isRising ? (to, from) : (from, to)
                guard upper.y < maxY, lower.y > minY else { isFollowing = false; continue }
                let slope = (lower.x - upper.x) / (lower.y - upper.y)
                let start = upper.y < minY ? upper.x + (minY - upper.y) * slope : upper.x
                let end = lower.y > maxY ? upper.x + (maxY - upper.y) * slope : lower.x
                if upper.y <= minY { crossings.append((start, isRising ? 1 : -1)) }
                // Edges that meet inside the strip cover one part of it between them.
                if isFollowing, from.y >= minY, from.y <= maxY {
                    spans[spans.count - 1].start = min(spans[spans.count - 1].start, start, end)
                    spans[spans.count - 1].end = max(spans[spans.count - 1].end, start, end)
                } else {
                    spans.append(Span(min(start, end), max(start, end)))
                }
                isFollowing = true
            }
        }
        var winding = isInsideOut ? 1 : 0, start = -CGFloat.infinity
        for crossing in crossings.sorted(by: { $0.x < $1.x }) {
            if winding == 0 { start = crossing.x }
            winding += crossing.turn
            if winding == 0 { spans.append(Span(start, crossing.x)) }
        }
        if winding != 0 { spans.append(Span(start, .infinity)) }
        return spans
    }

    /// The first place at or below `y` where the area comes to an end somewhere in a column. Above that, a line that moves down
    /// from `y` only ever loses room to it.
    func nextEnd(from y: CGFloat, in measure: Span) -> CGFloat {
        var next = CGFloat.infinity
        for stretch in stretches where stretch.bottom > y && stretch.top < next
            && stretch.right > measure.start && stretch.left < measure.end {
            for index in stretch.starts {
                let from = points[index], to = points[index + 1]
                // The area is on the right of an edge that you walk along, so it's above the ones that run to the left. Rounding
                // can make an upright edge lean, but not enough to matter.
                guard from.x - to.x > abs(to.y - from.y) * 1e-9, from.x > measure.start, to.x < measure.end,
                      max(from.y, to.y) > y else { continue }
                next = min(next, max(y, min(from.y, to.y)))
            }
        }
        return next
    }

    /// Whether any of the area is in a rectangle. What only borders on it isn't, even if rounding puts it slightly inside.
    func touches(_ rect: CGRect) -> Bool {
        let rect = rect.insetBy(dx: Self.rounding, dy: Self.rounding)
        // Nearly always there's a corner in it, and then there's no need to look at the rest.
        return points.contains(where: rect.contains)
            || !covered(from: rect.minY, to: rect.maxY).joined(in: Span(rect.minX, rect.maxX)).isEmpty
    }

    /// Further than rounding ever moves anything, and too little to matter on a page.
    static let rounding: CGFloat = 0.01
}
