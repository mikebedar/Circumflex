import CoreGraphics
import simd

/// A line drawn by hand around part of a picture, made into the outline it was meant to be.
///
/// It works on the screen, not in the picture, because that's where a hand's accuracy is judged.
struct Stroke {
    /// How far the outline may stray from the line. A finger wavers by about this much, so anything smaller is an accident.
    let tolerance: Double
    /// The line, evenly spaced, from where it's joined to where it gets back there.
    private var loop: [SIMD2<Double>]
    /// How far apart its ends were, as a fraction of its length: nothing if it came all the way around, 1 if it's straight.
    let gap: Double

    /// `nil` if the line is too short to be meant as anything, or too long to measure.
    init?(_ samples: [SIMD2<Double>], tolerance: Double) {
        self.tolerance = tolerance
        let samples = samples.filter(\.isFinite)
        // Where the finger rests it trembles, so a new place only counts once it's clear of the one before.
        let length = zip(samples, samples.dropFirst()).reduce(0) { $0 + simd_distance($1.0, $1.1) }
        let spacing = max(tolerance, length / 1500)
        guard var last = samples.first, spacing > 0, spacing.isFinite else { return nil }
        var line = [last]
        for sample in samples {
            let distance = simd_distance(sample, last)
            guard distance >= spacing else { continue }
            for step in 1...Int(distance / spacing) { line.append(last + (sample - last) * (Double(step) * spacing / distance)) }
            last = line[line.count - 1]
        }
        guard line.count >= 8 else { return nil }

        // Join it where the ends cross or come closest, cutting off what's left over. Cutting costs something too, or a
        // figure of eight would lose half of itself, and it costs more when it only makes a gap smaller.
        let reach = line.count * 3 / 10, end = line.count - 1
        var best = (cost: Double.infinity, first: 0, last: end)
        for first in 0...reach {
            for last in (end - reach)...end {
                let distance = simd_distance(line[first], line[last])
                let cost = distance + Double(first + end - last) * spacing * (distance < spacing ? 0.2 : 0.5)
                if cost < best.cost { best = (cost, first, last) }
            }
        }
        var loop = Array(line[best.first...best.last])
        // Ends that pass side by side are eased together, half the way each, so that there's no step where they join.
        let count = loop.count, near = min(6, count / 4)
        let leaving = (loop[near] - loop[0]).unit, arriving = (loop[count - 1] - loop[count - 1 - near]).unit
        if simd_dot(leaving, arriving) > 0.7 {
            let across = SIMD2(-leaving.y - arriving.y, leaving.x + arriving.x).unit
            let step = across * simd_dot(loop[count - 1] - loop[0], across) / 2
            let reach = min(count / 4, 4 + Int(simd_length(step) * 8 / spacing))
            for index in 0..<reach {
                let share = 0.5 + 0.5 * cos(.pi * Double(index) / Double(reach))
                loop[index] += step * share
                loop[count - 1 - index] -= step * share
            }
        }
        // Ends that head for each other are joined by a curve that carries on the way they were going, and any others by a
        // straight line.
        let across = loop[0] - loop[count - 1], distance = simd_length(across)
        gap = distance / (Double(count - 1) * spacing)
        if gap < 0.2, min(simd_dot(arriving, across), simd_dot(leaving, across)) > distance * 0.7 {
            let bridge = Cubic(start: loop[count - 1], control1: loop[count - 1] + arriving * (distance * 0.4),
                               control2: loop[0] - leaving * (distance * 0.4), end: loop[0])
            loop += stride(from: spacing, to: distance, by: spacing).map { bridge.point(at: $0 / distance) }
        }
        self.loop = loop
    }

    /// Decides what was meant where the line runs along the edge of an outline that it will be added to or cut from.
    ///
    /// Nobody can follow an edge exactly. Where the line comes within `width` of one and leaves on the side it came from, it
    /// was meant to touch the edge and no more. So when it's adding it's moved over the edge, or what it adds would be a
    /// hair's breadth away and not joined on. When it's cutting it's moved off, so as not to shave the edge.
    mutating func settle(along outline: EditableOutline, _ effect: EditableOutline.Effect, within width: Double,
                         on screen: CGAffineTransform) {
        let clear = loop.map { place -> SIMD2<Double>? in
            guard let edge = outline.nearestPlace(to: place, within: width, on: screen) else { return nil }
            let side = outline.side(from: edge.side).applying(screen), nearest = side.point(at: edge.along)
            let way = (side.point(at: min(edge.along + 0.001, 1)) - side.point(at: max(edge.along - 0.001, 0))).unit
            let across = SIMD2(-way.y, way.x) * width
            return outline.contains(nearest + across, on: screen) == (effect == .add) ? nearest + across : nearest - across
        }
        guard let first = clear.firstIndex(of: nil) else { loop = clear.compactMap { $0 }; return }
        var last = first
        for step in 1...loop.count {
            let index = (first + step) % loop.count
            guard clear[index] == nil else { continue }
            if (last + 1) % loop.count != index {
                let isInside = outline.contains(loop[index], on: screen)
                // A thin rim that a cut leaves standing may well be the handle of a cup.
                if isInside == outline.contains(loop[last], on: screen), !isInside || effect == .add {
                    var near = (last + 1) % loop.count
                    while near != index {
                        loop[near] = clear[near] ?? loop[near]
                        near = (near + 1) % loop.count
                    }
                }
            }
            last = index
        }
    }

    /// What the line goes around, as loops of points in the coordinates it was drawn in.
    func outline() -> [[EditableOutline.Point]] {
        // A line that crosses itself is made into loops that don't, around everything it goes around.
        let drawn = CGMutablePath()
        drawn.addLines(between: loop.map(\.cgPoint))
        drawn.closeSubpath()
        var rings: [[SIMD2<Double>]] = []
        drawn.normalized(using: .winding).applyWithBlock { element in
            switch element.pointee.type {
            case .moveToPoint: rings.append([SIMD2(element.pointee.points[0])])
            case .addLineToPoint: rings[rings.count - 1].append(SIMD2(element.pointee.points[0]))
            default: break
            }
        }
        let largest = rings.map { abs($0.area) }.max() ?? 0
        return rings.filter { abs($0.area) > max(largest / 20, $0.perimeter * tolerance / 2) }.map {
            LoopFitter($0, tolerance: tolerance).points()
        }
    }
}

/// Fits a loop of curves to a closed line: as few as stay close to it, joined smoothly except where it turns a corner.
struct LoopFitter {
    /// A place where one curve can end and the next one start.
    private struct Joint {
        let index: Int
        let place: SIMD2<Double>
        /// Which way the outline goes through it, or `nil` if it turns a corner there.
        let way: SIMD2<Double>?
        /// What it adds to the cost of a loop to have a joint here.
        let cost: Double
    }

    private let tolerance: Double
    /// Evenly spaced places around the line.
    private let places: [SIMD2<Double>]
    /// For each place, what it would cost to go smoothly past all the corners before it.
    private var smoothing = [0.0]
    private var joints: [Joint] = []

    init(_ line: [SIMD2<Double>], tolerance: Double) {
        self.tolerance = tolerance
        places = line.evenlySpaced(count: Int(min(max(line.perimeter / tolerance, 48), 3000)))
        findJoints()
    }

    private func place(_ index: Int) -> SIMD2<Double> { places[(index % places.count + places.count) % places.count] }

    /// The way the line goes at a place, evened out over `reach` places either side.
    private func way(at index: Int, reach: Int) -> SIMD2<Double> {
        var sum = SIMD2<Double>.zero
        for step in 1...reach { sum += (place(index + step) - place(index - step)) * Double(step) }
        return sum.unit
    }

    /// Finds everywhere a curve might end: the places where the line turns sharply, and enough in between.
    private mutating func findJoints() {
        let count = places.count
        let ways = places.indices.map { way(at: $0, reach: 2) }
        func turn(at index: Int, over reach: Int) -> Double {
            let dot = simd_dot(ways[(index + count - reach) % count], ways[(index + reach) % count])
            return acos(min(max(dot, -1), 1)) * 180 / .pi
        }
        let turns = places.indices.map { turn(at: $0, over: 2) }
        for index in places.indices {
            let isSharpest = turns[index] > 25 && (-4...4).allSatisfy { step in
                let other = turns[(index + step + count) % count]
                return other < turns[index] || (other == turns[index] && step >= 0)
            }
            // A corner does all its turning in one place, and a bend goes on turning either side.
            let share = isSharpest ? turns[index] / max(turn(at: index, over: 6), turns[index]) : 0
            let certainty = min(max((share - 0.5) / 0.3, 0), 1) * min(max((turns[index] - 20) / 25, 0), 1)
            smoothing.append(smoothing[index] + certainty)
            if certainty > 0 {
                joints.append(Joint(index: index, place: corner(at: index), way: nil, cost: (1 - certainty) * 0.6))
            }
            if certainty > 0 || index % 4 == 0 {
                let middle = (place(index - 1) + place(index + 1)) * 0.25 + place(index) * 0.5
                joints.append(Joint(index: index, place: middle, way: way(at: index, reach: 3), cost: certainty))
            }
        }
    }

    /// Where a corner was meant to be. A finger cuts corners, so it's where the lines either side of it would meet, if that
    /// isn't far from where the finger went.
    private func corner(at index: Int) -> SIMD2<Double> {
        let before = place(index - 2), after = place(index + 2)
        let a = (before - place(index - 6)).unit, b = (place(index + 6) - after).unit
        let across = a.x * b.y - a.y * b.x, between = after - before
        guard abs(across) > 0.3 else { return place(index) }
        let meeting = before + a * ((between.x * b.y - between.y * b.x) / across)
        return simd_distance(meeting, place(index)) < tolerance * 1.5 ? meeting : place(index)
    }

    /// The loop's points, in order.
    func points() -> [EditableOutline.Point] {
        let count = joints.count, longest = places.count / 3
        guard count > 2 else { return [] }
        // What every curve that could be part of the loop costs, by the joint it starts at and how many joints it spans.
        var costs: [[Double]] = []
        for first in 0..<count {
            var options: [Double] = [.infinity], misses = 0, hasOption = false
            while options.count < count, misses < 3 {
                let last = first + options.count, end = index(of: last)
                if end - joints[first].index > longest, hasOption { break }
                var cost = Double.infinity
                // Where a long curve ends only matters roughly, unless it's at a corner.
                let isWorthTrying = options.count % max(1, options.count / 6) == 0 || joints[last % count].way == nil
                if end > joints[first].index, isWorthTrying {
                    let (fit, isClose) = self.cost(first, last)
                    if isClose || !hasOption { cost = fit }
                    misses = isClose ? 0 : misses + 1
                    hasOption = true
                }
                options.append(cost)
            }
            costs.append(options)
        }
        // The cheapest way around. Some curve goes over the start of the line or ends there, so the way around can start at any
        // of the joints that one could end at.
        let furthest = costs.indices.map { $0 + costs[$0].count - 1 - count }.max() ?? 0
        var best = (cost: Double.infinity, route: [Int]())
        for start in 0...max(furthest, 0) {
            var totals = [Double](repeating: .infinity, count: count + 1), arrivals = [Int](repeating: 0, count: count + 1)
            totals[0] = 0
            for step in 0..<count where totals[step] < best.cost {
                let options = costs[(start + step) % count]
                for span in options.indices where step + span <= count {
                    let total = totals[step] + options[span]
                    if total < totals[step + span] { (totals[step + span], arrivals[step + span]) = (total, step) }
                }
            }
            guard totals[count] < best.cost else { continue }
            var route = [start + count]
            while let step = route.last, step > start { route.append(start + arrivals[step - start]) }
            best = (totals[count], route.reversed())
        }
        let curves = zip(best.route, best.route.dropFirst()).map { curve($0, $1).curve }
        return curves.indices.map { index in
            let before = curves[(index + curves.count - 1) % curves.count], after = curves[index]
            return EditableOutline.Point(position: after.start, incoming: before.control2, outgoing: after.control1)
        }
    }

    /// How far around the line a joint is. Joints count on past the last one when the loop goes over the start of the line.
    private func index(of joint: Int) -> Int { joints[joint % joints.count].index + joint / joints.count * places.count }

    /// What a curve adds to the cost of the loop: one for being there, and more the further it is from the line. The second
    /// part of the answer is whether it's close enough to use.
    private func cost(_ first: Int, _ last: Int) -> (Double, Bool) {
        let (curve, error) = curve(first, last), from = joints[first % joints.count], to = joints[last % joints.count]
        var cost = 1 + (error / tolerance) * (error / tolerance) + to.cost
        // Corners it goes over.
        cost += smoothing[to.index] - smoothing[from.index + 1] + (to.index <= from.index ? smoothing[places.count] : 0)
        // Curves of much the same length look best, and are easiest to change.
        let share = Double(index(of: last) - index(of: first)) / Double(places.count / 3)
        cost += share * share / 2
        // A smooth point with next to no handle is a corner in disguise.
        let least = 0.15 * simd_distance(curve.start, curve.end)
        if from.way != nil { cost += max(0, 1 - simd_distance(curve.start, curve.control1) / least) }
        if to.way != nil { cost += max(0, 1 - simd_distance(curve.end, curve.control2) / least) }
        return (cost, error <= tolerance)
    }

    /// The best curve from one joint to another.
    private func curve(_ first: Int, _ last: Int) -> (curve: Cubic, error: Double) {
        let from = joints[first % joints.count], to = joints[last % joints.count]
        // Next to a corner, the line has been rounded off by the finger.
        let start = index(of: first) + (from.way == nil ? 3 : 1), end = index(of: last) - (to.way == nil ? 3 : 1)
        var samples = [from.place]
        for index in stride(from: start, through: end, by: max(1, (end - start) / 16)) { samples.append(place(index)) }
        samples.append(to.place)
        if from.way == nil, to.way == nil {
            // From one corner to the next, what's nearly straight was meant to be.
            let line = to.place - from.place, across = SIMD2(-line.y, line.x).unit
            let error = samples.reduce(0) { max($0, abs(simd_dot($1 - from.place, across))) }
            if error <= tolerance {
                return (Cubic(start: from.place, control1: from.place, control2: to.place, end: to.place), error)
            }
        }
        return Cubic.fit(samples, fromStart: from.way, fromEnd: to.way.map { -$0 }, tolerance: tolerance)
    }
}

extension [SIMD2<Double>] {
    /// The length of the closed line through these places.
    var perimeter: Double {
        guard let last else { return 0 }
        return zip([last] + self, self).reduce(0) { $0 + simd_distance($1.0, $1.1) }
    }

    /// The area the closed line goes around, negative if it goes around counterclockwise on the screen.
    var area: Double {
        guard let last else { return 0 }
        return zip([last] + self, self).reduce(0) { $0 + $1.0.x * $1.1.y - $1.0.y * $1.1.x } / 2
    }

    /// `count` places the same distance apart along the closed line through these.
    func evenlySpaced(count: Int) -> [SIMD2<Double>] {
        guard let first else { return [] }
        let step = perimeter / Double(count)
        var result: [SIMD2<Double>] = [], traveled = 0.0, last = first
        for next in dropFirst() + [first] {
            let length = simd_distance(last, next)
            while result.count < count, Double(result.count) * step <= traveled + length {
                let along = length > 0 ? (Double(result.count) * step - traveled) / length : 0
                result.append(last + (next - last) * along)
            }
            traveled += length
            last = next
        }
        while result.count < count { result.append(first) }
        return result
    }
}
