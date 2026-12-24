import CoreGraphics
import Testing
import simd
@testable import Circumflex

@Suite("What a line drawn by hand is taken to mean")
struct StrokeTests {
    private static let hands: [Sketch.Hand] = [.careful, .normal, .fast], middle = SIMD2(150.0, 150)

    /// The outline that comes of drawing something.
    private static func outline(_ samples: [SIMD2<Double>]) -> EditableOutline {
        EditableOutline(loops: Stroke(samples, tolerance: 2.5)?.outline() ?? [])
    }

    private static func corners(of outline: EditableOutline) -> [SIMD2<Double>] {
        outline.loops.joined().filter { !$0.isSmooth }.map(\.position)
    }

    /// How far an outline is from a circle around the middle, where it's worst.
    private static func distance(from outline: EditableOutline, toCircle radius: Double) -> Double {
        outline.cgPath.loops.joined().map { abs(simd_distance($0, middle) - radius) }.max() ?? .infinity
    }

    @Test("A circle is a few smooth curves, close to a circle", arguments: hands, [true, false])
    func circle(hand: Sketch.Hand, isClockwise: Bool) {
        for seed in 0..<8 {
            let way = Sketch.circle(150, 150, 100, from: Double(seed), turns: isClockwise ? 1 : -1)
            let outline = Self.outline(hand.draw(way, seed: seed))
            #expect(outline.loops.count == 1, "seed \(seed)")
            #expect((3...8).contains(outline.indices.count), "seed \(seed)")
            #expect(Self.corners(of: outline).isEmpty, "seed \(seed)")
            #expect(Self.distance(from: outline, toCircle: 100) < 12, "seed \(seed)")
        }
    }

    @Test("Corners that were meant are kept, and there are no others", arguments: [
        ("square", Sketch.polygon((50, 50), (250, 50), (250, 250), (50, 250))),
        ("star", Sketch.star(150, 155, 125)),
        ("triangle", Sketch.polygon((150, 40), (270, 250), (40, 240))),
    ])
    func corners(name: String, way: [SIMD2<Double>]) {
        for seed in 0..<8 {
            let outline = Self.outline(Sketch.Hand.careful.draw(way, seed: seed)), corners = Self.corners(of: outline)
            #expect(corners.count == way.count - 1, "seed \(seed)")
            #expect(outline.indices.count <= way.count + 1, "seed \(seed)")
            for corner in way { #expect(corners.contains { simd_distance($0, corner) < 7 }, "seed \(seed) at \(corner)") }
            #expect(outline.cgPath.distance(to: EditableOutline(polygons: way).cgPath) < 7, "seed \(seed)")
        }
    }

    @Test("A finger cuts corners short, and the outline makes up for some of that")
    func cutShort() throws {
        let square = Sketch.polygon((50, 50), (250, 50), (250, 250), (50, 250))
        var drawn = 0.0, fitted = 0.0
        for seed in 0..<12 {
            let samples = Sketch.Hand.normal.draw(square, seed: seed), corners = Self.corners(of: Self.outline(samples))
            // The first is where the line starts and ends, so no finger goes around it.
            for corner in square[1...3] {
                drawn += samples.distance(to: corner)
                fitted += try #require(corners.map { simd_distance($0, corner) }.min(), "seed \(seed)")
            }
        }
        #expect(fitted < drawn * 0.8)
    }

    @Test("Something lopsided is a few curves that keep to the line", arguments: hands)
    func blob(hand: Sketch.Hand) {
        for seed in 0..<12 {
            let samples = hand.draw(Sketch.blob(150, 150, 110, seed: seed), seed: seed), outline = Self.outline(samples)
            #expect(outline.loops.count == 1, "seed \(seed)")
            #expect((3...14).contains(outline.indices.count), "seed \(seed)")
            // The ends of the line may be trimmed or eased together, so they don't count.
            let path = outline.cgPath
            let furthest = samples.dropFirst(12).dropLast(12).map { path.distance(to: $0) }.max() ?? .infinity
            #expect(furthest < 6, "seed \(seed)")
        }
    }

    @Test("It doesn't matter whether the ends meet, cross, pass each other or fall short", arguments: [0.85, 0.93, 1, 1.06, 1.2, 2])
    func ends(turns: Double) {
        for seed in 0..<10 {
            let outline = Self.outline(Sketch.Hand.normal.draw(Sketch.circle(150, 150, 100, from: 1, turns: turns), seed: seed))
            #expect(outline.loops.count == 1, "seed \(seed)")
            #expect(Self.corners(of: outline).isEmpty, "seed \(seed)")
            #expect((3...9).contains(outline.indices.count), "seed \(seed)")
            #expect(Self.distance(from: outline, toCircle: 100) < 14, "seed \(seed)")
        }
    }

    @Test("Ends that carry on past a corner are cut off, and don't stick out like whiskers")
    func whiskers() {
        let square = Sketch.polygon((50, 50), (250, 50), (250, 250), (50, 250))
        for seed in 0..<10 {
            let way = [SIMD2(22, 50)] + square.dropFirst().dropLast() + [SIMD2(50, 24)]
            let outline = Self.outline(Sketch.Hand.careful.draw(way, seed: seed))
            #expect(outline.cgPath.distance(to: EditableOutline(polygons: square).cgPath) < 9, "seed \(seed)")
            #expect(Self.corners(of: outline).count == 4, "seed \(seed)")
        }
    }

    @Test("A line that crosses itself goes around everything it goes around, and doesn't cross itself any more")
    func crossings() {
        let eight = (0...200).map { step in
            let angle = Double(step) / 200 * 2 * .pi
            return SIMD2(150 + 100 * sin(angle), 150 + 70 * sin(2 * angle))
        }
        for seed in 0..<8 {
            let outline = Self.outline(Sketch.Hand.normal.draw(eight, seed: seed)), path = outline.cgPath
            #expect(outline.loops.count == 2, "seed \(seed)")
            for place in [SIMD2(85.0, 150), SIMD2(215, 150)] { #expect(outline.contains(place, on: .identity), "seed \(seed)") }
            #expect(!outline.contains(SIMD2(150, 100), on: .identity), "seed \(seed)")
            // Both ways of telling what's inside agree when nothing crosses.
            for place in Sketch.grid(over: CGRect(x: 30, y: 60, width: 240, height: 180), step: 8) {
                let isInside = path.contains(place.cgPoint, using: .winding)
                #expect(isInside == path.contains(place.cgPoint, using: .evenOdd), "seed \(seed) at \(place)")
            }
        }
    }

    @Test("Lines that go around nothing come to nothing", arguments: [
        ("nothing", []),
        ("a tap", [SIMD2(100, 100)]),
        ("a finger held still", (0..<500).map { SIMD2(100 + sin(Double($0)), 100 + cos(Double($0) * 1.7)) }),
        ("a dash", (0..<8).map { SIMD2(100 + Double($0), 100) }),
        ("places that don't exist", [SIMD2(.nan, 1), SIMD2(1, .infinity), SIMD2(-.infinity, .nan)]),
        ("places too far away to measure", Sketch.circle(0, 0, 100).map { $0 * 1e200 }),
        ("there and back", (0...100).map { SIMD2(Double($0) * 3, 100) } + (0...100).map { SIMD2(300 - Double($0) * 3, 100) }),
    ] as [(String, [SIMD2<Double>])])
    func nothing(name: String, samples: [SIMD2<Double>]) {
        #expect(Self.outline(samples).isEmpty)
    }

    @Test("Places that don't exist, or are the same as the last one, make no difference")
    func gappy() {
        let samples = Sketch.Hand.normal.draw(Sketch.circle(150, 150, 100), seed: 3)
        let gappy = samples.enumerated().flatMap { index, sample in
            let extra = index.isMultiple(of: 7) ? [SIMD2(.nan, .nan), sample] : index.isMultiple(of: 5) ? [SIMD2(.infinity, 0)] : []
            return [sample] + extra
        }
        #expect(Self.outline(gappy) == Self.outline(samples))
    }

    @Test("The smallest things that can be drawn are what was drawn", arguments: [12.0, 16, 25])
    func small(radius: Double) {
        for seed in 0..<8 {
            let outline = Self.outline(Sketch.Hand.careful.draw(Sketch.circle(150, 150, radius), seed: seed))
            #expect(outline.loops.count == 1, "seed \(seed)")
            #expect(Self.distance(from: outline, toCircle: radius) < 5, "seed \(seed)")
        }
    }

    @Test("A very long line is dealt with, and doesn't take long", .timeLimit(.minutes(1)))
    func long() {
        var random = Sketch.Random(9), place = SIMD2(500.0, 500)
        let scribble = (0..<60_000).map { _ in
            place = simd_clamp(place + random.place(-9...9), .zero, SIMD2(1000, 1000))
            return place
        }
        #expect(Self.outline(scribble).isSound)
        let roundAndRound = Self.outline((0..<40).flatMap { _ in Sketch.circle(500, 500, 400).map { $0 + random.place(-1...1) } })
        #expect(roundAndRound.loops.count == 1)
        #expect(roundAndRound.indices.count < 16)
        #expect(Self.outline((0...1000).map { SIMD2(cos(Double($0) / 159), sin(Double($0) / 159)) * 1e7 }).isSound)
    }

    @Test("How far a line is from having come around is a share of its length")
    func gap() throws {
        let straight = try #require(Stroke((0...60).map { SIMD2(Double($0) * 5, 0) }, tolerance: 2.5))
        let half = try #require(Stroke(Sketch.circle(150, 150, 100, turns: 0.5), tolerance: 2.5))
        let round = try #require(Stroke(Sketch.circle(150, 150, 100), tolerance: 2.5))
        #expect(straight.gap > 0.95)
        #expect(abs(half.gap - 2 / .pi) < 0.05)
        #expect(round.gap < 0.02)
    }
}
