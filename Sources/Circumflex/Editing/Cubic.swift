import CoreGraphics
import simd

/// A curve with two handles: one side of an outline.
struct Cubic {
    var start: SIMD2<Double>
    var control1: SIMD2<Double>
    var control2: SIMD2<Double>
    var end: SIMD2<Double>

    /// Whether neither end has a handle, which makes it a straight line.
    var isStraight: Bool { control1 == start && control2 == end }

    func point(at t: Double) -> SIMD2<Double> {
        let s = 1 - t
        return start * (s * s * s) + control1 * (3 * s * s * t) + control2 * (3 * s * t * t) + end * (t * t * t)
    }

    /// The two curves that together follow this one exactly, up to `t` and on from it.
    func split(at t: Double) -> (Cubic, Cubic) {
        guard !isStraight else {
            let middle = point(at: t)
            return (Cubic(start: start, control1: start, control2: middle, end: middle),
                    Cubic(start: middle, control1: middle, control2: end, end: end))
        }
        let a = mix(start, control1, t: t), b = mix(control1, control2, t: t), c = mix(control2, end, t: t)
        let d = mix(a, b, t: t), e = mix(b, c, t: t), middle = mix(d, e, t: t)
        return (Cubic(start: start, control1: a, control2: d, end: middle),
                Cubic(start: middle, control1: e, control2: c, end: end))
    }

    /// The place on the curve nearest to `place`.
    func nearest(to place: SIMD2<Double>) -> (t: Double, distance: Double) {
        func distance(_ t: Double) -> Double { simd_distance(point(at: t), place) }
        // A look at evenly spaced places finds the right stretch, and halving it again and again finds the place.
        var step = 1.0 / 16, best = (t: 0.0, distance: distance(0))
        for t in stride(from: step, through: 1, by: step) {
            let there = distance(t)
            if there < best.distance { best = (t, there) }
        }
        while step > 1e-7 {
            step /= 2
            for t in [best.t - step, best.t + step] where t >= 0 && t <= 1 {
                let there = distance(t)
                if there < best.distance { best = (t, there); break }
            }
        }
        return best
    }

    /// Whether all of this curve is within `distance` of another.
    func stays(within distance: Double, of other: Cubic) -> Bool {
        stride(from: 1, through: 0, by: -0.125).allSatisfy { other.nearest(to: point(at: $0)).distance <= distance }
    }

    /// The same curve drawn from its end to its start.
    var reversed: Cubic { Cubic(start: end, control1: control2, control2: control1, end: start) }

    /// Which way the curve sets off from its start, and which way it would set off from its end if it were drawn backwards.
    /// Both are of length 1, or zero for a curve that goes nowhere.
    var directions: (fromStart: SIMD2<Double>, fromEnd: SIMD2<Double>) {
        func direction(_ from: SIMD2<Double>, _ to: [SIMD2<Double>]) -> SIMD2<Double> {
            to.first { simd_distance($0, from) > 1e-9 }.map { ($0 - from).unit } ?? .zero
        }
        return (direction(start, [control1, control2, end]), direction(end, [control2, control1, start]))
    }

    func applying(_ transform: CGAffineTransform) -> Cubic {
        Cubic(start: start.applying(transform), control1: control1.applying(transform), control2: control2.applying(transform),
              end: end.applying(transform))
    }
}

extension Cubic {
    /// The curve from the first of `samples` to the last that passes closest to the ones between, and how far it is from the
    /// one it misses by most.
    ///
    /// This is Schneider's method: guess how far along the curve each sample is, find the best handles for that by least
    /// squares, then see where the samples really are along it, and go around again. A direction is which way the curve must
    /// leave an end. Without one, it leaves whichever way suits the samples.
    static func fit(_ samples: [SIMD2<Double>], at times: [Double]? = nil, fromStart: SIMD2<Double>? = nil,
                    fromEnd: SIMD2<Double>? = nil, tolerance: Double = 0) -> (curve: Cubic, error: Double) {
        let start = samples[0], end = samples[samples.count - 1], chord = simd_distance(start, end)
        var distances = [0.0]
        for index in samples.indices.dropFirst() {
            distances.append(distances[index - 1] + simd_distance(samples[index - 1], samples[index]))
        }
        let length = max(distances[samples.count - 1], .leastNormalMagnitude)
        var times = times ?? distances.map { $0 / length }
        let straight = Cubic(start: start, control1: mix(start, end, t: 1 / 3), control2: mix(start, end, t: 2 / 3), end: end)
        var best = (curve: straight, error: Double.infinity)
        for _ in 0..<4 {
            var aa = 0.0, ab = 0.0, bb = 0.0, a = SIMD2<Double>.zero, b = SIMD2<Double>.zero
            for index in samples.indices {
                let t = times[index], s = 1 - t, first = 3 * s * s * t, second = 3 * s * t * t
                let rest = samples[index] - start * (s * s * s + first) - end * (t * t * t + second)
                aa += first * first
                ab += first * second
                bb += second * second
                a += rest * first
                b += rest * second
            }
            let startWay = fromStart ?? (a * bb - b * ab).unit, endWay = fromEnd ?? (b * aa - a * ab).unit
            let across = ab * simd_dot(startWay, endWay), alongStart = simd_dot(a, startWay), alongEnd = simd_dot(b, endWay)
            let determinant = aa * bb - across * across
            var startReach = (alongStart * bb - alongEnd * across) / determinant
            var endReach = (alongEnd * aa - alongStart * across) / determinant
            // Too few samples, or awkward ones, can ask for handles that point backwards or are longer than the curve.
            if !(startReach >= 0 && startReach <= length && endReach >= 0 && endReach <= length) {
                (startReach, endReach) = (chord / 3, chord / 3)
            }
            let curve = Cubic(start: start, control1: start + startWay * startReach, control2: end + endWay * endReach, end: end)
            // How far off it is, with each sample moved along it to where it's nearest by one step of Newton's method.
            let one = startWay * (3 * startReach), two = (curve.control2 - curve.control1) * 3 - one
            let three = end - start - one - two
            var error = 0.0
            for index in samples.indices {
                let t = times[index], away = ((three * t + two) * t + one) * t + start - samples[index]
                let speed = (three * (3 * t) + two * 2) * t + one, turn = three * (6 * t) + two * 2
                let slope = simd_dot(speed, speed) + simd_dot(away, turn)
                if slope > 0 { times[index] = min(max(t - simd_dot(away, speed) / slope, 0), 1) }
                error = max(error, simd_length(away))
            }
            let gain = best.error - error
            if gain > 0 { best = (curve, error) }
            // Going around again makes little difference to a curve that's already close, or one that's nowhere near.
            if error < tolerance / 4 || error > tolerance * 4 || gain < tolerance / 20 { break }
        }
        return best
    }
}

extension SIMD2<Double> {
    init(_ point: CGPoint) { self.init(point.x, point.y) }

    var cgPoint: CGPoint { CGPoint(x: x, y: y) }

    var isFinite: Bool { x.isFinite && y.isFinite }

    /// The same way with a length of 1, or zero if it goes nowhere.
    var unit: SIMD2<Double> {
        let length = simd_length(self)
        return length > 0 && length.isFinite ? self / length : .zero
    }

    func applying(_ transform: CGAffineTransform) -> SIMD2<Double> { SIMD2(cgPoint.applying(transform)) }
}
