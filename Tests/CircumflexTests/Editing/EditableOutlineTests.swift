import CoreGraphics
import Testing
import simd
@testable import Circumflex

@Suite("An outline taken apart into points")
struct EditableOutlineTests {
    private typealias Index = EditableOutline.Index

    /// Wide pictures and tall ones, turned or not, as they'd be on the screen.
    nonisolated static let screens = [
        CGAffineTransform(scaleX: 300, y: 300),
        CGAffineTransform(a: 600, b: 0, c: 0, d: 120, tx: 20, ty: 40),
        CGAffineTransform(rotationAngle: 0.6).scaledBy(x: 140, y: 420).concatenating(CGAffineTransform(translationX: 300, y: 50)),
        CGAffineTransform(rotationAngle: -2).scaledBy(x: -500, y: 200),
    ]
    /// A circle with a square hole, and a crooked shape beside it that's partly straight and partly curved.
    private static let pieces = EditableOutline(UnitPath({
        let path = CGMutablePath()
        path.addEllipse(in: CGRect(x: 0.1, y: 0.1, width: 0.5, height: 0.8))
        path.addLines(between: Sketch.polygon((0.25, 0.35), (0.25, 0.65), (0.45, 0.65), (0.45, 0.35)).map(\.cgPoint))
        path.closeSubpath()
        path.move(to: CGPoint(x: 0.7, y: 0.2))
        path.addLine(to: CGPoint(x: 0.95, y: 0.25))
        path.addQuadCurve(to: CGPoint(x: 0.8, y: 0.85), control: CGPoint(x: 0.99, y: 0.7))
        path.addCurve(to: CGPoint(x: 0.7, y: 0.2), control1: CGPoint(x: 0.6, y: 0.8), control2: CGPoint(x: 0.8, y: 0.4))
        path.closeSubpath()
        return path
    }(), in: .unit))

    // MARK: Paths

    @Test("A path comes back with every loop the same shape, and running the same way", arguments: [
        "rectangle": .rectangle, "ellipse": .ellipse, "pieces": pieces.path,
        "outside the picture": UnitPath(CGPath(ellipseIn: CGRect(x: -2, y: 0.5, width: 5, height: 9), transform: nil), in: .unit),
    ].merging(Sketch.letters.map { (String($0), Sketch.letter($0)) }) { $1 })
    func roundTrip(name: String, path: UnitPath) {
        let before = path.cgPath(in: .unit), after = EditableOutline(path).cgPath
        #expect(after.distance(to: before) < 1e-3)
        #expect(after.loops.count == before.loops.count)
        for (before, after) in zip(before.loops, after.loops) { #expect(abs(before.area - after.area) < 1e-4) }
    }

    @Test("A second trip changes nothing at all", arguments: Sketch.letters)
    func roundTripAgain(letter: Character) {
        let once = EditableOutline(Sketch.letter(letter))
        #expect(EditableOutline(once.path) == once)
    }

    @Test("Loops left open are closed, as they are when they're filled")
    func open() {
        let corner = [CGPoint(x: 0.1, y: 0.1), CGPoint(x: 0.9, y: 0.1), CGPoint(x: 0.9, y: 0.9)]
        let path = UnitPath(elements: [.move(corner[0]), .line(corner[1]), .line(corner[2])])
        let outline = EditableOutline(path)
        #expect(outline.loops.map(\.count) == [3])
        #expect(outline.path.elements == path.elements + [.close])
    }

    @Test("Coming back to the start doesn't make a second point there")
    func closedTwice() {
        #expect(EditableOutline(.rectangle).loops.map(\.count) == [4])
        #expect(EditableOutline(.ellipse).loops.map(\.count) == [4])
        #expect(EditableOutline(.ellipse).loops[0].allSatisfy { $0.isSmooth })
    }

    @Test("Drawing on after a loop is closed starts from where it began")
    func afterClosing() {
        let lines = [(0.9, 0.5), (0.9, 0.9), (0.1, 0.5), (0.1, 0.1)].map { UnitPath.Element.line(CGPoint(x: $0.0, y: $0.1)) }
        let path = UnitPath(elements: [.move(CGPoint(x: 0.5, y: 0.5))] + lines[..<2] + [.close] + lines[2...] + [.close])
        #expect(EditableOutline(path).cgPath.distance(to: path.cgPath(in: .unit)) < 1e-9)
        #expect(EditableOutline(path).loops.map(\.count) == [3, 3])
    }

    @Test("Paths with nothing in them, or with places that don't exist, come to nothing or to what's left", arguments: [
        ([], 0),
        ([.close, .close], 0),
        ([.line(CGPoint(x: 1, y: 1))], 0),
        ([.move(.zero), .close, .move(CGPoint(x: 1, y: 1))], 0),
        ([.move(.zero), .line(CGPoint(x: 1, y: 0)), .close], 0),
        ([.move(.zero), .line(.zero), .line(.zero), .close], 0),
        ([.move(CGPoint(x: Double.nan, y: 0)), .line(CGPoint(x: 1, y: 0)), .line(CGPoint(x: 1, y: 1)), .close], 0),
        ([.move(.zero), .line(CGPoint(x: 1, y: 0)), .line(CGPoint(x: Double.infinity, y: 0)), .line(CGPoint(x: 1, y: 1))], 1),
        ([.move(.zero), .curve(.zero, control1: CGPoint(x: 1, y: 0), control2: CGPoint(x: 0, y: 1)), .close], 1),
    ] as [([UnitPath.Element], Int)])
    func awkward(elements: [UnitPath.Element], loops: Int) {
        let outline = EditableOutline(UnitPath(elements: elements))
        #expect(outline.loops.count == loops)
        #expect(outline.loops.joined().allSatisfy { $0.position.isFinite && $0.incoming.isFinite && $0.outgoing.isFinite })
        #expect(outline.isEmpty == outline.path.elements.isEmpty)
    }

    // MARK: Adding and removing

    @Test("A point can be added anywhere without moving the outline", arguments: 0..<40)
    func addPoint(seed: Int) {
        var random = Sketch.Random(seed)
        var outline = seed.isMultiple(of: 2) ? Self.pieces : EditableOutline(Sketch.letter(Sketch.letters[seed]))
        let before = outline, sides = outline.indices, side = sides[Int(random.number(0...Double(sides.count) - 0.001))]
        let place = EditableOutline.Place(side: side, along: random.number(0.01...0.99))
        let new = outline.addPoint(at: place)
        #expect(outline.indices.count == before.indices.count + 1, "seed \(seed)")
        #expect(simd_distance(outline[new].position, before.side(from: side).point(at: place.along)) < 1e-12, "seed \(seed)")
        #expect(outline.cgPath.distance(to: before.cgPath) < 1e-3, "seed \(seed)")
        // Exactly the same places, not only nearly.
        let old = before.side(from: side)
        for share in stride(from: 0, through: 1, by: 0.125) {
            for (part, along) in [(side, share * place.along), (new, place.along + share * (1 - place.along))] {
                let here = outline.side(from: part).point(at: share)
                let miss = old.isStraight ? [old.start, old.end].distance(to: here) : simd_distance(here, old.point(at: along))
                #expect(miss < 1e-12, "seed \(seed)")
            }
        }

        // Taking it away again puts back what was there.
        outline.removePoint(new, on: Self.screens[seed % 4])
        #expect(outline.indices.count == before.indices.count, "seed \(seed)")
        #expect(outline.cgPath.distance(to: before.cgPath) < 1e-3, "seed \(seed)")
    }

    @Test("Taking away points until there are two left takes the loop away, and any hole in it",
          arguments: zip(0..<3, [[2], [0, 2], [0, 1]]))
    func removeLoop(loop: Int, others: [Int]) {
        var outline = Self.pieces
        while outline.loops.count == 3 {
            #expect(outline.loops[loop].count > 2)
            outline.removePoint(Index(loop: loop, point: outline.loops[loop].count - 1), on: Self.screens[0])
        }
        #expect(outline.loops == others.map { Self.pieces.loops[$0] })
    }

    @Test("Without one of its corners, an outline is cut across there and not bulged")
    func removeCorner() throws {
        var outline = EditableOutline(.rectangle)
        outline.removePoint(Index(loop: 0, point: 1), on: Self.screens[1])
        #expect(outline.loops[0].map(\.position) == [SIMD2(0, 0), SIMD2(1, 1), SIMD2(0, 1)])
        #expect(outline.loops[0].allSatisfy { $0.incoming == $0.position && $0.outgoing == $0.position })
        // The same goes for a corner between two curves, which is what's on the right here.
        outline = EditableOutline(.ellipse)
        let corner = try #require(outline.indices.first { outline[$0].position == SIMD2(1, 0.5) })
        outline.switchCorner(corner, on: Self.screens[0])
        outline.removePoint(corner, on: Self.screens[0])
        #expect(outline.cgPath.boundingBoxOfPath.maxX < 0.75)
    }

    // MARK: Moving

    @Test("A point takes its handles with it, and nothing else")
    func movePoint() {
        var outline = Self.pieces
        let index = Index(loop: 2, point: 2), before = outline[index], offset = SIMD2(-0.02, 0.03)
        outline.movePoint(index, to: before.position + offset)
        for part in [\EditableOutline.Point.position, \.incoming, \.outgoing] {
            #expect(simd_distance(before[keyPath: part] + offset, outline[index][keyPath: part]) < 1e-12)
        }
        outline[index] = before
        #expect(outline == Self.pieces)
    }

    @Test("Turning one handle of a smooth point turns the other, however the picture is stretched", arguments: screens)
    func moveHandle(screen: CGAffineTransform) {
        var outline = EditableOutline(.ellipse)
        let index = Index(loop: 0, point: 1), before = outline[index], target = before.outgoing + SIMD2(0.05, 0.08)
        outline.moveHandle(.outgoing, of: index, to: target, on: screen)
        let point = outline[index], place = point.position.applying(screen)
        #expect(point.outgoing == target)
        #expect(point.isSmooth)
        let ahead = point.outgoing.applying(screen) - place, back = point.incoming.applying(screen) - place
        #expect(abs(simd_dot(ahead.unit, back.unit) + 1) < 1e-9)
        #expect(abs(simd_length(back) - simd_distance(before.incoming.applying(screen), before.position.applying(screen))) < 1e-6)
    }

    @Test("The two handles of a corner have nothing to do with each other")
    func moveCornerHandle() {
        var outline = Self.pieces
        let index = Index(loop: 2, point: 2), before = outline[index]
        #expect(!before.isSmooth)
        outline.moveHandle(.incoming, of: index, to: SIMD2(0.9, 0.9), on: Self.screens[2])
        #expect(outline[index].incoming == SIMD2(0.9, 0.9))
        #expect(outline[index].outgoing == before.outgoing)
    }

    @Test("A smooth point becomes a corner and a corner becomes smooth, on any picture", arguments: screens)
    func switchCorner(screen: CGAffineTransform) {
        for index in Self.pieces.indices {
            var outline = Self.pieces
            let wasSmooth = outline[index].isSmooth, position = outline[index].position
            outline.switchCorner(index, on: screen)
            #expect(outline[index].isSmooth == !wasSmooth)
            #expect(outline[index].position == position)
            // It's still what it was after it's been saved.
            #expect(EditableOutline(outline.path)[index].isSmooth == !wasSmooth)
            outline.switchCorner(index, on: screen)
            #expect(outline[index].isSmooth == wasSmooth)
        }
    }

    @Test("Moving all of it stops at the edges of the picture",
          arguments: [SIMD2(5.0, 0), SIMD2(-5, 0), SIMD2(0, 5), SIMD2(0, -5), SIMD2(0.02, -0.01)])
    func moveAll(offset: SIMD2<Double>) {
        var outline = Self.pieces
        outline.move(by: offset)
        let before = Self.pieces.cgPath.boundingBoxOfPath, after = outline.cgPath.boundingBoxOfPath
        #expect(CGRect.unit.insetBy(dx: -1e-9, dy: -1e-9).contains(after))
        #expect(abs(after.width - before.width) < 1e-9 && abs(after.height - before.height) < 1e-9)
        #expect(after != before)
    }

    @Test("Points can't be moved off the picture, and handles only a little way")
    func limits() {
        var outline = EditableOutline(.ellipse)
        let index = Index(loop: 0, point: 0)
        outline.movePoint(index, to: SIMD2(40, -9))
        #expect(outline[index].position == SIMD2(1, 0))
        outline.moveHandle(.outgoing, of: index, to: SIMD2(40, -9), on: Self.screens[0])
        #expect(outline[index].outgoing == SIMD2(1.2, -0.2))
        for place in [outline[index].incoming, outline[index].outgoing] {
            #expect(simd_reduce_max(simd_abs(place - 0.5)) < 0.7 + 1e-9)
        }
    }

    @Test("What came from outside the picture stays there, and can be moved about out there")
    func cameFromOutside() {
        let far = EditableOutline(UnitPath(CGPath(ellipseIn: CGRect(x: -1, y: -2, width: 4, height: 5), transform: nil), in: .unit))
        let rightmost = far.indices.max { far[$0].position.x < far[$1].position.x }
        guard let rightmost else { Issue.record("There ought to be points"); return }
        var outline = far
        outline.movePoint(rightmost, to: SIMD2(2.5, 1))
        #expect(outline[rightmost].position == SIMD2(2.5, 1))
        for index in far.indices where index != rightmost { #expect(outline[index] == far[index]) }
        outline = far
        outline.move(by: SIMD2(0.1, 0.1))
        #expect(outline == far, "There's no room for it to move, so it mustn't")
    }

    @Test("Any series of changes leaves an outline that can still be filled and changed", arguments: 0..<60)
    func randomChanges(seed: Int) {
        var random = Sketch.Random(seed)
        var outline = seed.isMultiple(of: 3) ? EditableOutline(Sketch.letter(Sketch.letters[seed])) : Self.pieces
        let screen = Self.screens[seed % 4], nowhere = [SIMD2(.nan, 0), SIMD2(.infinity, 1), SIMD2(1e300, -1e300)]
        // Handles can go a little way off the picture, and pull the outline after them. When all of it moves, they go with it.
        var reach = 0.7
        for step in 0..<80 where !outline.isEmpty {
            let index = outline.indices[Int(random.number(0...Double(outline.indices.count) - 0.001))]
            // Now and then somewhere that's impossible.
            let place = random.chance(0.1) ? nowhere[step % 3] : random.place(-0.5...1.5)
            switch Int(random.number(0...7.99)) {
            case 0, 1: outline.movePoint(index, to: place)
            case 2, 3: outline.moveHandle(random.chance(0.5) ? .incoming : .outgoing, of: index, to: place, on: screen)
            case 4: outline.addPoint(at: EditableOutline.Place(side: index, along: random.number(0...1)))
            case 5: outline.removePoint(index, on: screen)
            case 6: outline.switchCorner(index, on: screen)
            default:
                outline.move(by: place - 0.5)
                reach = .infinity
            }
            #expect(outline.isSound, "seed \(seed), step \(step)")
            #expect(outline.loops.allSatisfy { $0.count > 2 }, "seed \(seed), step \(step)")
            for point in outline.loops.joined() {
                #expect(simd_reduce_max(simd_abs(point.position - 0.5)) <= 0.7 + 1e-9, "seed \(seed), step \(step)")
                for place in [point.incoming, point.outgoing] {
                    #expect(simd_reduce_max(simd_abs(place - 0.5)) <= reach + 1e-9, "seed \(seed), step \(step)")
                }
            }
            #expect(outline.path.elements.filter { $0 == .close }.count == outline.loops.count, "seed \(seed), step \(step)")
        }
    }

    // MARK: Finding

    @Test("The nearest place on the outline is found on pictures that are turned and stretched", arguments: screens)
    func nearestPlace(screen: CGAffineTransform) throws {
        var random = Sketch.Random(5)
        let outline = Self.pieces
        // Every side as a great many places, looked through one by one.
        let all = outline.indices.flatMap { side in
            (0...4000).map { outline.side(from: side).point(at: Double($0) / 4000).applying(screen) }
        }
        for _ in 0..<60 {
            let place = random.place(-0.2...1.2).applying(screen), nearest = all.map { simd_distance($0, place) }.min() ?? 0
            let found = try #require(outline.nearestPlace(to: place, within: 1000, on: screen))
            let there = outline.side(from: found.side).point(at: found.along).applying(screen)
            #expect(abs(simd_distance(there, place) - nearest) < 0.15)
            #expect(outline.nearestPlace(to: place, within: nearest + 0.2, on: screen) != nil)
            #expect(outline.nearestPlace(to: place, within: nearest - 0.2, on: screen) == nil)
        }
    }

    @Test("The nearest point is the nearest on the screen, whatever it is in the picture")
    func nearestPoint() {
        // On a picture this wide, the second is nearer to the place in the unit square, and much further on the screen.
        let outline = EditableOutline(polygons: Sketch.polygon((0.5, 0.2), (0.6, 0.45), (0.9, 0.9)))
        let screen = CGAffineTransform(scaleX: 1000, y: 100), place = SIMD2(0.5, 0.42).applying(screen)
        let second = Index(loop: 0, point: 1)
        #expect(outline.nearestPoint(to: place, within: 30, among: outline.indices, on: screen) == Index(loop: 0, point: 0))
        #expect(outline.nearestPoint(to: place, within: 20, among: outline.indices, on: screen) == nil)
        #expect(outline.nearestPoint(to: place, within: 200, among: [second], on: screen) == second)
    }

    @Test("The points that are shown are far enough apart to touch, and are the ones that matter most", arguments: screens)
    func landmarks(screen: CGAffineTransform) throws {
        // A star with a great many points along its sides that make no difference.
        var outline = EditableOutline(polygons: Sketch.star(0.5, 0.5, 0.5))
        let corners = Set(outline.loops[0].map(\.position))
        for side in stride(from: 9, through: 0, by: -1) {
            for along in [0.9, 0.7, 0.5, 0.3] { outline.addPoint(at: .init(side: Index(loop: 0, point: side), along: along)) }
        }
        let usual = outline.landmarks(spacing: 26, including: nil, on: screen)
        if screen == Self.screens[0] { #expect(corners.isSubset(of: Set(usual.map { outline[$0].position }))) }
        // One that there isn't room for is shown all the same while it's selected.
        let selected = try #require(outline.indices.first { !usual.contains($0) })
        let shown = outline.landmarks(spacing: 26, including: selected, on: screen)
        #expect(shown.contains(selected))
        let places = shown.map { outline[$0].position.applying(screen) }
        for (index, place) in places.enumerated() { #expect(places[..<index].allSatisfy { simd_distance($0, place) >= 26 }) }
        // Any that isn't shown is too close to one that is.
        for index in outline.indices where !shown.contains(index) {
            #expect(places.contains { simd_distance($0, outline[index].position.applying(screen)) < 26 })
        }
    }

    // MARK: Traced outlines

    @Test("A traced outline becomes a few curves that look the same", arguments: [
        ("circle", Sketch.circle(0.5, 0.5, 0.45 * 200).map { ($0 - 0.5) / 200 + 0.5 }, 10, 0),
        ("blob", Sketch.blob(0, 0, 100, seed: 4).map { $0 / 260 + 0.5 }, 14, 0),
        ("star", Sketch.star(0, 0, 0.5).map { $0 + 0.5 }, 10, 10),
    ])
    func traced(name: String, line: [SIMD2<Double>], most: Int, corners: Int) {
        let places = line.evenlySpaced(count: 300), screen = CGAffineTransform(scaleX: 500, y: 500)
        let before = EditableOutline(polygons: places + places.prefix(1))
        var outline = before
        outline.simplify(on: screen)
        #expect(outline.loops.count == 1)
        #expect(outline.indices.count <= most)
        #expect(outline.loops.joined().filter { !$0.isSmooth }.count == corners)
        #expect(outline.cgPath.distance(to: before.cgPath) < 0.006)
        #expect(outline.areas.map { $0 > 0 } == before.areas.map { $0 > 0 })
    }

    @Test("Outlines with curves in them, or few points, or too large to measure, aren't simplified")
    func notTraced() {
        let polygon = EditableOutline(polygons: Sketch.circle(0, 0, 8).map { $0 * 0.3 / 8 + 0.5 })
        #expect(polygon.indices.count == 24)
        var curved = EditableOutline(polygons: Sketch.circle(0.5, 0.5, 90).map { $0 / 200 + 0.5 })
        curved.switchCorner(Index(loop: 0, point: 4), on: .identity)
        let enormous = [1e160, 1e304].map { size in EditableOutline(polygons: Sketch.circle(0, 0, 90).map { $0 * size }) }
        for before in [polygon, curved, Self.pieces, EditableOutline()] + enormous {
            var after = before
            after.simplify(on: CGAffineTransform(scaleX: 500, y: 500))
            #expect(after == before)
        }
    }

    @Test("A picture that isn't anywhere, or is squashed flat, changes nothing and crashes nothing", arguments: [
        CGAffineTransform(scaleX: 0, y: 0), CGAffineTransform(scaleX: 100, y: 0), CGAffineTransform(scaleX: .nan, y: 1),
        CGAffineTransform(a: .infinity, b: 0, c: 0, d: 1, tx: .infinity, ty: 0), CGAffineTransform(scaleX: 1e-200, y: 1e-200),
        CGAffineTransform(scaleX: 1e200, y: 1e200),
    ])
    func nowhere(screen: CGAffineTransform) {
        let index = Index(loop: 0, point: 1)
        for start in [Self.pieces, EditableOutline(polygons: Sketch.circle(0.5, 0.5, 90).map { $0 / 200 + 0.5 })] {
            var outline = start
            outline.simplify(on: screen)
            outline.moveHandle(.incoming, of: index, to: SIMD2(0.4, 0.4), on: screen)
            outline.switchCorner(index, on: screen)
            outline.removePoint(index, on: screen)
            #expect(outline.isSound)
            _ = outline.landmarks(spacing: 26, including: index, on: screen)
            _ = outline.nearestPlace(to: SIMD2(10, 10), within: 20, on: screen)
            _ = outline.contains(SIMD2(10, 10), on: screen)
        }
    }
}
