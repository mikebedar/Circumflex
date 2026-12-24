import CoreGraphics
import simd

/// An outline taken apart into points that can be moved one at a time.
///
/// It's made of closed loops, any number of them. The side from one point to the next is a curve, pulled toward the handle
/// that leaves the first point and the one that arrives at the second. Where neither has a handle the side is straight.
/// Which way a loop runs matters, because one that runs the other way from the loop around it is a hole. Nothing here turns
/// a loop around.
///
/// Places are in the picture's unit square, as they are in a ``UnitPath``. Few pictures are square on the screen, so whatever
/// has to judge a distance or an angle is given `screen`, the transform that takes the unit square there.
struct EditableOutline: Equatable {
    enum Handle: CaseIterable {
        case incoming, outgoing

        var other: Handle { self == .incoming ? .outgoing : .incoming }
    }

    struct Point: Equatable {
        var position: SIMD2<Double>
        /// What the side that arrives at the point is pulled toward. A handle that's at the point itself doesn't pull.
        var incoming: SIMD2<Double>
        /// What the side that leaves the point is pulled toward.
        var outgoing: SIMD2<Double>

        subscript(handle: Handle) -> SIMD2<Double> {
            get { handle == .incoming ? incoming : outgoing }
            set { if handle == .incoming { incoming = newValue } else { outgoing = newValue } }
        }

        /// Whether the outline goes through the point without turning a corner, which it does when the handles are in line.
        /// It's read from the handles, not stored, so it survives being saved as a path.
        var isSmooth: Bool {
            let before = position - incoming, after = outgoing - position
            return simd_dot(before, after) > 0
                && abs(before.x * after.y - before.y * after.x) <= 0.01 * simd_length(before) * simd_length(after)
        }
    }

    /// Which point: the loop it's in, and how far around the loop it comes.
    struct Index: Hashable {
        var loop: Int
        var point: Int
    }

    /// Somewhere on the outline: the point its side leaves from, and how far along the side it is, from 0 to 1.
    struct Place: Equatable {
        var side: Index
        var along: Double
    }

    var loops: [[Point]]

    init(loops: [[Point]] = []) { self.loops = loops }

    var isEmpty: Bool { loops.isEmpty }

    var indices: [Index] { loops.indices.flatMap { loop in loops[loop].indices.map { Index(loop: loop, point: $0) } } }

    subscript(index: Index) -> Point {
        get { loops[index.loop][index.point] }
        set { loops[index.loop][index.point] = newValue }
    }

    /// The point next to another, going the way of its handle.
    func index(from index: Index, by handle: Handle = .outgoing) -> Index {
        let count = loops[index.loop].count
        return Index(loop: index.loop, point: (index.point + (handle == .outgoing ? 1 : count - 1)) % count)
    }

    /// The side that a point's handle pulls, starting from the point.
    func side(from index: Index, by handle: Handle = .outgoing) -> Cubic {
        let start = self[index], end = self[self.index(from: index, by: handle)]
        return Cubic(start: start.position, control1: start[handle], control2: end[handle.other], end: end.position)
    }
}

// MARK: Paths

extension EditableOutline {
    /// Takes a path apart without changing its shape. Loops left open are closed with a straight side, as they are when a
    /// path is filled.
    init(_ path: UnitPath) {
        self.init()
        var loop: [Point] = [], start: SIMD2<Double>?
        func isHere(_ place: SIMD2<Double>, _ other: SIMD2<Double>) -> Bool { simd_distance(place, other) < 1e-9 }
        func finish() {
            // A loop that's drawn back to where it began has its first point twice.
            if loop.count > 1, let last = loop.last, isHere(last.position, loop[0].position) {
                loop.removeLast()
                if last.incoming != last.position { loop[0].incoming = last.incoming }
            }
            if loop.count > 2 || loop.contains(where: { $0.incoming != $0.position || $0.outgoing != $0.position }) {
                loops.append(loop)
            }
            loop = []
        }
        func add(_ end: CGPoint, _ controls: ((SIMD2<Double>) -> (SIMD2<Double>, SIMD2<Double>))? = nil) {
            let end = SIMD2(end)
            guard let first = start, end.isFinite else { return }
            let last = loop.last?.position ?? first, (leaving, arriving) = controls?(last) ?? (last, end)
            guard leaving.isFinite, arriving.isFinite, ![leaving, arriving, end].allSatisfy({ isHere($0, last) }) else { return }
            if loop.isEmpty { loop = [Point(position: first, incoming: first, outgoing: first)] }
            loop[loop.count - 1].outgoing = leaving
            loop.append(Point(position: end, incoming: arriving, outgoing: end))
        }
        for element in path.elements {
            switch element {
            case .move(let place):
                finish()
                start = SIMD2(place).isFinite ? SIMD2(place) : nil
            case .line(let end):
                add(end)
            case .quad(let end, let control):
                add(end) { (mix($0, SIMD2(control), t: 2 / 3), mix(SIMD2(end), SIMD2(control), t: 2 / 3)) }
            case .curve(let end, let control1, let control2):
                add(end) { _ in (SIMD2(control1), SIMD2(control2)) }
            case .close:
                finish()
            }
        }
        finish()
    }

    /// The outline as a path, with every loop closed.
    var path: UnitPath {
        var elements: [UnitPath.Element] = []
        for loop in loops.indices where !loops[loop].isEmpty {
            elements.append(.move(loops[loop][0].position.cgPoint))
            for point in loops[loop].indices {
                let side = side(from: Index(loop: loop, point: point))
                if !side.isStraight {
                    elements.append(.curve(side.end.cgPoint, control1: side.control1.cgPoint, control2: side.control2.cgPoint))
                } else if point < loops[loop].count - 1 {
                    elements.append(.line(side.end.cgPoint))
                }
            }
            elements.append(.close)
        }
        return UnitPath(elements: elements)
    }
}

// MARK: Changing it

extension EditableOutline {
    /// Moves a point, and its handles with it.
    mutating func movePoint(_ index: Index, to place: SIMD2<Double>) {
        guard place.isFinite else { return }
        let point = self[index], limits = limits(margin: 0), position = simd_clamp(place, limits.least, limits.most)
        self[index].position = position
        for handle in Handle.allCases { setHandle(handle, of: index, to: point[handle] + (position - point.position), in: self) }
    }

    /// Moves a handle. If the point is smooth it stays smooth: the other handle turns to stay in line, and keeps its length.
    mutating func moveHandle(_ handle: Handle, of index: Index, to place: SIMD2<Double>, on screen: CGAffineTransform) {
        guard place.isFinite else { return }
        let before = self, point = self[index], position = point.position.applying(screen), limits = limits(margin: Self.margin)
        self[index][handle] = simd_clamp(place, limits.least, limits.most)
        let way = (position - self[index][handle].applying(screen)).unit
        guard point.isSmooth, way != .zero else { return }
        let other = position + way * simd_distance(point[handle.other].applying(screen), position)
        setHandle(handle.other, of: index, to: other.applying(screen.inverted()), in: before)
    }

    /// Adds a point to the outline without changing its shape. Returns the new point's index.
    @discardableResult
    mutating func addPoint(at place: Place) -> Index {
        let (before, after) = side(from: place.side).split(at: place.along)
        self[index(from: place.side)].incoming = after.control2
        self[place.side].outgoing = before.control1
        let index = Index(loop: place.side.loop, point: place.side.point + 1)
        let point = Point(position: before.end, incoming: before.control2, outgoing: after.control1)
        loops[index.loop].insert(point, at: index.point)
        return index
    }

    /// Removes a point, and its loop with it when that leaves fewer than three.
    ///
    /// Without a corner the outline cuts across. Without a point that it only goes through, it stays as near as it can to
    /// where it was, so taking away a point that was added puts back the curve that was there.
    mutating func removePoint(_ index: Index, on screen: CGAffineTransform) {
        guard loops[index.loop].count > 3 else { return removeLoop(index.loop) }
        let previous = self.index(from: index, by: .incoming), next = self.index(from: index), outline = self
        let before = side(from: previous).applying(screen), after = side(from: index).applying(screen)
        let start = before.directions.fromStart, end = after.directions.fromEnd
        if !(before.isStraight && after.isStraight), simd_dot(before.directions.fromEnd, after.directions.fromStart) < -0.9 {
            // If one curve was split to make the point, its handles say how far along it was.
            var lengths = (simd_distance(before.control2, before.end), simd_distance(after.start, after.control1))
            if min(lengths.0, lengths.1) == 0 {
                lengths = (simd_distance(before.start, before.end), simd_distance(after.start, after.end))
            }
            let share = lengths.0 / (lengths.0 + lengths.1), steps = (0...12).map { Double($0) / 12 }
            let curve = Cubic.fit(steps.map(before.point) + steps.dropFirst().map(after.point),
                                  at: steps.map { $0 * share } + steps.dropFirst().map { share + $0 * (1 - share) },
                                  fromStart: start, fromEnd: end).curve
            setHandle(.outgoing, of: previous, to: curve.control1.applying(screen.inverted()), in: outline)
            setHandle(.incoming, of: next, to: curve.control2.applying(screen.inverted()), in: outline)
        }
        loops[index.loop].remove(at: index.point)
    }

    /// Takes a loop away, and the holes in it as well. With nothing around them they'd be filled.
    private mutating func removeLoop(_ index: Int) {
        let loop = loops.remove(at: index), shape = EditableOutline(loops: [loop]).path.cgPath(in: .unit)
        loops.removeAll { hole in
            hole.area * loop.area < 0 && hole.contains { shape.contains($0.position.cgPoint, using: .winding) }
        }
    }

    /// Makes a smooth point a sharp corner, or a corner smooth.
    mutating func switchCorner(_ index: Index, on screen: CGAffineTransform) {
        let outline = self, point = self[index]
        if point.isSmooth {
            self[index] = Point(position: point.position, incoming: point.position, outgoing: point.position)
            return
        }
        // The outline is made to go through the point halfway between the ways it arrives and leaves. A side that had no
        // handle there gets one about as long as a circle's would be.
        let sides = Handle.allCases.map { side(from: index, by: $0).applying(screen) }
        let back = sides[0].directions.fromStart, ahead = sides[1].directions.fromStart
        let way = simd_distance(ahead, back) > 1e-6 ? (ahead - back).unit : SIMD2(-ahead.y, ahead.x)
        for (handle, side) in zip(Handle.allCases, sides) {
            let hasHandle = side.control1 != side.start
            let length = hasHandle ? simd_distance(side.start, side.control1) : simd_distance(side.start, side.end) / 3
            let place = side.start + way * (handle == .outgoing ? length : -length)
            setHandle(handle, of: index, to: place.applying(screen.inverted()), in: outline)
        }
    }

    /// Moves all of the outline, as far as the edges of the picture.
    mutating func move(by offset: SIMD2<Double>) {
        let bounds = path.cgPath(in: .unit).boundingBoxOfPath
        guard offset.isFinite, !bounds.isNull else { return }
        let least = simd_min(.zero, SIMD2(-bounds.minX, -bounds.minY))
        let most = simd_max(.zero, SIMD2(1 - bounds.maxX, 1 - bounds.maxY))
        let offset = simd_clamp(offset, least, most)
        loops = loops.map { loop in
            loop.map { Point(position: $0.position + offset, incoming: $0.incoming + offset, outgoing: $0.outgoing + offset) }
        }
    }

    /// Handles may go this far off the picture, which lets a curve run right along its edge.
    private static let margin = 0.2

    /// How far things can be moved: `margin` past the edges of the picture, or as far out as the outline is already. One that
    /// was made somewhere else may be well outside, and nothing pulls it in.
    private func limits(margin: Double) -> (least: SIMD2<Double>, most: SIMD2<Double>) {
        var least = SIMD2(repeating: -margin), most = SIMD2(repeating: 1 + margin)
        for point in loops.joined() {
            for place in margin > 0 ? [point.position, point.incoming, point.outgoing] : [point.position] {
                (least, most) = (simd_min(least, place), simd_max(most, place))
            }
        }
        return (least, most)
    }

    /// Puts a handle where it's asked for, or as far that way as it can go. `outline` is what it was before the change.
    private mutating func setHandle(_ handle: Handle, of index: Index, to place: SIMD2<Double>, in outline: EditableOutline) {
        let position = self[index].position, reach = place - position, limits = outline.limits(margin: Self.margin)
        guard place.isFinite, simd_length(reach) > 1e-9 else { self[index][handle] = position; return }
        var share = 1.0
        for axis in 0...1 {
            if place[axis] > limits.most[axis] { share = min(share, (limits.most[axis] - position[axis]) / reach[axis]) }
            if place[axis] < limits.least[axis] { share = min(share, (limits.least[axis] - position[axis]) / reach[axis]) }
        }
        self[index][handle] = share < 1 ? position + reach * share : place
    }
}

// MARK: Finding things

extension EditableOutline {
    /// The nearest of `points` to a place on the screen, if there's one within `reach`.
    func nearestPoint(to place: SIMD2<Double>, within reach: Double, among points: [Index],
                      on screen: CGAffineTransform) -> Index? {
        let distances = points.map { (index: $0, distance: simd_distance(self[$0].position.applying(screen), place)) }
        return distances.filter { $0.distance <= reach }.min { $0.distance < $1.distance }?.index
    }

    /// The nearest place on the outline to a place on the screen, if there's one within `reach`.
    func nearestPlace(to place: SIMD2<Double>, within reach: Double, on screen: CGAffineTransform) -> Place? {
        var best: (place: Place, distance: Double)?
        for index in indices {
            let side = side(from: index).applying(screen), limit = best?.distance ?? reach
            // A curve stays within the box around its ends and handles, so most needn't be looked at closely.
            let least = simd_min(simd_min(side.start, side.end), simd_min(side.control1, side.control2))
            let most = simd_max(simd_max(side.start, side.end), simd_max(side.control1, side.control2))
            guard simd_distance(simd_clamp(place, least, most), place) <= limit else { continue }
            let (along, distance) = side.nearest(to: place)
            if distance <= limit { best = (Place(side: index, along: along), distance) }
        }
        return best?.place
    }

    /// The points worth showing at the size the outline is on the screen: the ones that say most about its shape, no closer
    /// together than `spacing`. `selected` is always one of them.
    func landmarks(spacing: Double, including selected: Index?, on screen: CGAffineTransform) -> [Index] {
        let places = indices.map { index in
            let here = self[index].position.applying(screen)
            let before = self[self.index(from: index, by: .incoming)].position.applying(screen) - here
            let after = self[self.index(from: index)].position.applying(screen) - here
            // How much the outline would lose if it went straight past the point.
            let weight = index == selected ? .infinity : abs(before.x * after.y - before.y * after.x)
            return (index: index, place: here, weight: weight)
        }
        var shown: [(index: Index, place: SIMD2<Double>)] = []
        for (_, point) in places.enumerated().sorted(by: { ($1.element.weight, $0.offset) < ($0.element.weight, $1.offset) }) {
            if shown.allSatisfy({ simd_distance($0.place, point.place) >= spacing }) { shown.append((point.index, point.place)) }
        }
        return shown.map(\.index)
    }
}

// MARK: Traced outlines

extension EditableOutline {
    /// Turns an outline made of many short straight sides into curves, with corners only where there really are some.
    ///
    /// Some programs trace pictures that way, and nobody could change the shape by moving one of hundreds of points. The curves
    /// stay within about half a percent of the picture's size of where the sides were, so it looks the same.
    mutating func simplify(on screen: CGAffineTransform) {
        let tolerance = max(hypot(screen.a, screen.b), hypot(screen.c, screen.d)) * 0.003
        guard loops.joined().count > 24, loops.joined().allSatisfy({ $0.incoming == $0.position && $0.outgoing == $0.position }),
              tolerance > 0, tolerance.isFinite, screen.isInvertible else { return }
        for loop in loops.indices {
            let line = loops[loop].map { $0.position.applying(screen) }
            // It could be too large to measure.
            guard line.perimeter.isFinite else { continue }
            let fitted = LoopFitter(line, tolerance: tolerance).points()
            if !fitted.isEmpty, fitted.count < loops[loop].count { loops[loop] = fitted.applying(screen.inverted()) }
        }
    }
}

extension CGRect {
    /// The square that an outline is drawn in.
    static let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
}

extension CGAffineTransform {
    /// Whether places can be taken back where they came from, which they can't be from a picture that's squashed flat.
    var isInvertible: Bool {
        let area = a * d - b * c
        return area != 0 && area.isFinite && tx.isFinite && ty.isFinite
    }
}

extension [EditableOutline.Point] {
    /// Roughly how large the loop is. It's negative if it runs the other way.
    fileprivate var area: Double { flatMap { [$0.incoming, $0.position, $0.outgoing] }.area }

    func applying(_ transform: CGAffineTransform) -> [EditableOutline.Point] {
        map {
            let isStraight = ($0.incoming == $0.position, $0.outgoing == $0.position), position = $0.position.applying(transform)
            return EditableOutline.Point(position: position, incoming: isStraight.0 ? position : $0.incoming.applying(transform),
                                         outgoing: isStraight.1 ? position : $0.outgoing.applying(transform))
        }
    }
}
