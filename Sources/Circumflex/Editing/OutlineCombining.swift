import CoreGraphics
import simd

extension EditableOutline {
    /// What a loop drawn by hand does to an outline that's there already.
    enum Effect: Equatable {
        case add, cut
    }

    /// Whether a place on the screen is inside the outline. What's inside is what non-zero winding says, as everywhere else.
    func contains(_ place: SIMD2<Double>, on screen: CGAffineTransform) -> Bool {
        cgPath.contains(place.applying(screen.inverted()).cgPoint, using: .winding)
    }

    private var cgPath: CGPath { path.cgPath(in: .unit) }

    /// Adds what's inside `shape` to what's inside the outline, or cuts it out.
    ///
    /// Cut from the middle it leaves a hole, which is a loop that runs the other way from the one around it. Only the loops
    /// that `shape` could touch are looked at. The others stay exactly as they are, and so does every point that can be seen
    /// and isn't affected.
    ///
    /// A hand that goes over a line again never follows it exactly, so where the two meet there are specks, cracks as thin as
    /// a hair, and points almost on top of each other. Nobody could do anything with those, so whatever is thinner than
    /// `width` on the screen is closed up.
    mutating func apply(_ effect: Effect, _ shape: EditableOutline, closing width: Double, on screen: CGAffineTransform) {
        // Loops that are nowhere near each other can't have anything to do with each other.
        var near = shape.loops.map(\.box), touched = EditableOutline(), rest = loops
        while let index = rest.firstIndex(where: { loop in near.contains { $0.intersects(loop.box) } }) {
            near.append(rest[index].box)
            touched.loops.append(rest.remove(at: index))
        }
        // Any strokes that overlap are joined up first. After that, a point that was on neither outline is where the two cross.
        let before = touched.cgPath.normalized(using: .winding)
        let after = effect == .add
            ? before.union(shape.cgPath, using: .winding) : before.subtracting(shape.cgPath, using: .winding)
        var result = EditableOutline(UnitPath(after, in: .unit))
        let old = Set(EditableOutline(UnitPath(before, in: .unit)).loops.joined().map(\.position))
        let new = Set(shape.loops.joined().map(\.position))
        var crossings = Set(result.loops.joined().map(\.position)).subtracting(old).subtracting(new)
        let isChanged = result.loops.map { $0.contains { new.contains($0.position) || crossings.contains($0.position) } }
        while let index = result.indices.first(where: { crossings.contains(result[$0].position) }) {
            crossings.remove(result[index].position)
            result.closeUp(from: index, narrowerThan: width, keeping: old, on: screen)
        }
        loops = rest + zip(result.loops, isChanged).filter { loop, isChanged in
            let places = loop.places(on: screen)
            return !isChanged || loop.count > 1 && abs(places.area) > places.perimeter * width / 2
        }.map(\.0)
    }

    /// Joins the two sides that meet at a point for as long as they run side by side.
    private mutating func closeUp(from start: Index, narrowerThan width: Double, keeping old: Set<SIMD2<Double>>,
                                  on screen: CGAffineTransform) {
        var index = start
        while loops[index.loop].count > 1, let handle = Handle.allCases.first(where: { handle in
            let other = side(from: index, by: handle.other).applying(screen)
            return side(from: index, by: handle).applying(screen).stays(within: width, of: other)
        }) {
            // The shorter side goes, and the longer one is joined on where the shorter one ended.
            let end = self.index(from: index, by: handle), farEnd = self.index(from: index, by: handle.other)
            let longer = side(from: index, by: handle.other)
            let rest = longer.split(at: longer.applying(screen).nearest(to: self[end].position.applying(screen)).t).1
            let offset = rest.start - self[end].position
            if old.contains(self[end].position) {
                self[end][handle.other] = rest.control1 - offset
            } else {
                self[end].position = rest.start
                self[end][handle] += offset
                self[end][handle.other] = rest.control1
            }
            self[farEnd][handle] = rest.control2
            loops[index.loop].remove(at: index.point)
            index = Index(loop: index.loop, point: end.point > index.point ? end.point - 1 : end.point)
        }
    }
}

private extension [EditableOutline.Point] {
    /// A box that the loop can't be outside.
    var box: CGRect {
        let all = flatMap { [$0.position, $0.incoming, $0.outgoing] }
        let least = all.reduce(all[0]) { simd_min($0, $1) }, most = all.reduce(all[0]) { simd_max($0, $1) }
        return CGRect(x: least.x, y: least.y, width: most.x - least.x, height: most.y - least.y)
    }

    /// Places along the loop on the screen, close enough together to measure it by.
    func places(on screen: CGAffineTransform) -> [SIMD2<Double>] {
        indices.flatMap { index in
            let here = self[index], next = self[(index + 1) % count]
            let side = Cubic(start: here.position, control1: here.outgoing, control2: next.incoming, end: next.position)
            return (0..<16).map { side.applying(screen).point(at: Double($0) / 16) }
        }
    }
}
