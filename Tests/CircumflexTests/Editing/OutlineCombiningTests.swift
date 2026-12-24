import CoreGraphics
import Testing
import simd
@testable import Circumflex

/// These work in points on the screen, with the unit square a point across, so the numbers are easy to read.
@Suite("Adding to an outline, and cutting out of it")
struct OutlineCombiningTests {
    private typealias Effect = EditableOutline.Effect

    private static let width = 5.0

    /// What a hand-drawn loop does to an outline.
    private static func stroked(_ outline: EditableOutline, _ way: [SIMD2<Double>], _ effect: Effect, hand: Sketch.Hand = .normal,
                                seed: Int = 1) throws -> EditableOutline {
        var stroke = try #require(Stroke(hand.draw(way, seed: seed), tolerance: width / 2))
        stroke.settle(along: outline, effect, within: width, on: .identity)
        var result = outline
        result.apply(effect, EditableOutline(loops: stroke.outline()), closing: width, on: .identity)
        return result
    }

    /// Lines made into curves, for outlines to begin with.
    private static func outline(_ lines: [SIMD2<Double>]...) -> EditableOutline { outline(lines) }
    private static func outline(_ lines: [[SIMD2<Double>]]) -> EditableOutline {
        EditableOutline(loops: lines.map { LoopFitter($0, tolerance: 2).points() })
    }

    @Test("What's inside afterwards is what was there and what was added, or what was there less what was cut", arguments: 0..<80)
    func inside(seed: Int) {
        var random = Sketch.Random(seed)
        let effect = seed.isMultiple(of: 2) ? Effect.add : .cut
        let middle = random.place(60...240), other = random.place(180...280)
        let shape = Self.outline(Sketch.blob(middle.x, middle.y, random.number(20...90), seed: seed + 500))
        var outline = Self.outline(Sketch.blob(130, 130, random.number(50...100), seed: seed),
                                   Sketch.blob(130, 130, 25, seed: seed + 100).reversed(), Sketch.circle(other.x, other.y, 30))
        let before = outline
        outline.apply(effect, shape, closing: Self.width, on: .identity)
        #expect(outline.isSound, "seed \(seed)")

        let (old, drawn, new) = (before.cgPath, shape.cgPath, outline.cgPath)
        for place in Sketch.grid(over: CGRect(x: -20, y: -20, width: 380, height: 380), step: 5) {
            func isInside(_ path: CGPath) -> Bool { path.contains(place.cgPoint, using: .winding) }
            let expected = effect == .add ? isInside(old) || isInside(drawn) : isInside(old) && !isInside(drawn)
            guard isInside(new) != expected else { continue }
            // Only what's too thin to matter is tidied away, and that's always at an edge.
            #expect(min(old.distance(to: place), drawn.distance(to: place)) < Self.width, "seed \(seed) at \(place)")
        }
    }

    @Test("A hole is a loop that runs the other way, however the loop around it runs", arguments: [false, true])
    func holeDirection(isTurned: Bool) throws {
        let circle = Sketch.circle(150, 150, 100), outline = Self.outline(isTurned ? circle.reversed() : circle)
        let result = try Self.stroked(outline, Sketch.circle(150, 150, 40), .cut)
        let areas = result.areas.sorted { abs($0) > abs($1) }
        #expect(areas.count == 2)
        #expect(areas[0] * areas[1] < 0)
        #expect(!result.contains(SIMD2(150, 150), on: .identity))
        #expect(result.contains(SIMD2(150, 80), on: .identity))
    }

    @Test("What a loop doesn't reach stays exactly as it was", arguments: Sketch.letters)
    func untouched(letter: Character) {
        // The same letter twice, side by side, and a loop drawn on the left of the first.
        let letters = [50.0, 350].map { x in
            let screen = CGAffineTransform(translationX: x, y: 50).scaledBy(x: 200, y: 200)
            return EditableOutline(loops: EditableOutline(Sketch.letter(letter)).loops.map { $0.applying(screen) })
        }
        let drawn = Self.outline(Sketch.circle(50, 150, 30))
        for effect in [Effect.add, .cut] {
            var outline = EditableOutline(loops: letters[0].loops + letters[1].loops)
            outline.apply(effect, drawn, closing: Self.width, on: .identity)
            for loop in letters[1].loops { #expect(outline.loops.contains(loop)) }
            // Nor does anything you can see of the first, unless it's within reach of the loop. What was hidden where its strokes
            // overlap may go.
            let before = letters[0].cgPath, after = outline.cgPath
            func isFar(_ place: SIMD2<Double>) -> Bool {
                simd_distance(place, SIMD2(50, 150)) > 30 + Self.width * 2 && place.x < 300
            }
            for place in after.loops.joined() where isFar(place) {
                #expect(before.distance(to: place) < 0.1, "\(effect) at \(place)")
            }
            for place in Sketch.grid(over: CGRect(x: 45, y: 45, width: 210, height: 210), step: 7) where isFar(place) {
                let isInside = after.contains(place.cgPoint, using: .winding)
                #expect(isInside == before.contains(place.cgPoint, using: .winding), "\(effect) at \(place)")
            }
        }
    }

    /// Lines that cross an edge that's there already, or go along it, which is where a shaky hand leaves specks and cracks.
    private static let meetings: [(name: String, before: [[SIMD2<Double>]], way: [SIMD2<Double>], effect: Effect, loops: Int)] = [
        ("a bite", [Sketch.circle(140, 150, 90)], Sketch.circle(235, 150, 38), .cut, 1),
        ("a bump", [Sketch.circle(140, 150, 90)], Sketch.circle(235, 150, 38), .add, 1),
        ("shaving a straight edge", [Sketch.polygon((50, 50), (250, 50), (250, 250), (50, 250))],
         Sketch.polygon((235, 60), (232, 240), (290, 245), (285, 40), (240, 40)), .cut, 1),
        ("along a straight edge", [Sketch.polygon((50, 50), (200, 50), (200, 250), (50, 250))],
         Sketch.polygon((270, 80), (201, 82), (200, 210), (268, 215)), .add, 1),
        ("along a round edge", [Sketch.circle(120, 155, 85)],
         [SIMD2(290, 90)] + Sketch.circle(120, 155, 86, from: -0.6, turns: 0.19) + [SIMD2(290, 210), SIMD2(290, 90)], .add, 1),
        ("just inside the edge", [Sketch.circle(150, 155, 110)], Sketch.circle(150, 155, 106, from: 0.5), .cut, 2),
        ("around the edge of a hole", [Sketch.circle(150, 155, 120), Sketch.circle(150, 155, 45, turns: -1)],
         Sketch.circle(150, 155, 46, from: 1), .cut, 2),
        ("half of a hole", [Sketch.circle(150, 155, 120), Sketch.circle(150, 155, 45, turns: -1)],
         Sketch.polygon((150, 160), (90, 160), (90, 90), (210, 90), (210, 160)), .add, 2),
    ]

    @Test("Going over an edge leaves nothing too thin or too small to get hold of", arguments: meetings.indices)
    func overAnEdge(scene: Int) throws {
        let (name, lines, way, effect, loops) = Self.meetings[scene], before = Self.outline(lines)
        for seed in 0..<12 {
            let result = try Self.stroked(before, way, effect, seed: seed)
            #expect(result.isSound, "\(name), seed \(seed)")
            // It's joined on, and not left a hair's breadth away.
            #expect(result.loops.count == loops, "\(name), seed \(seed)")
            for loop in result.cgPath.loops { #expect(abs(loop.area) > loop.perimeter * Self.width / 2, "\(name), seed \(seed)") }
            let sides = result.indices.map { result.side(from: $0) }.map { simd_distance($0.start, $0.end) }
            #expect((sides.min() ?? .infinity) > Self.width * 0.9, "\(name), seed \(seed)")
            #expect(result.indices.count < 24, "\(name), seed \(seed)")
        }
    }

    @Test("Cutting out everything leaves nothing, and adding or cutting nothing changes nothing")
    func extremes() {
        let circle = Self.outline(Sketch.circle(150, 150, 60)), everything = Self.outline(Sketch.circle(150, 150, 140))
        var outline = circle
        for _ in 0..<2 {
            outline.apply(.cut, everything, closing: Self.width, on: .identity)
            #expect(outline.isEmpty)
        }
        outline.apply(.add, circle, closing: Self.width, on: .identity)
        #expect(outline.cgPath.distance(to: circle.cgPath) < 0.1)
        for effect in [Effect.add, .cut] {
            outline = circle
            outline.apply(effect, EditableOutline(), closing: Self.width, on: .identity)
            #expect(outline == circle)
        }
    }

    @Test("What's inside is what UIKit would fill, for letters whose strokes overlap", arguments: Sketch.letters)
    func contains(letter: Character) throws {
        let outline = EditableOutline(Sketch.letter(letter)), size = 60
        let context = try #require(CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size,
                                             space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        // The first row in memory is the top of the image, and Core Graphics counts from the bottom.
        context.concatenate(CGAffineTransform(a: Double(size), b: 0, c: 0, d: -Double(size), tx: 0, ty: Double(size)))
        context.setFillColor(gray: 1, alpha: 1)
        context.addPath(Sketch.letter(letter).cgPath(in: .unit))
        context.fillPath()
        let pixels = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        let screen = CGAffineTransform(a: 50, b: 20, c: -30, d: 80, tx: 7, ty: 9)
        for row in 0..<size {
            for column in 0..<size {
                let place = (SIMD2(Double(column), Double(row)) + 0.5) / Double(size), pixel = pixels[row * size + column]
                // Pixels that are neither black nor white are on an edge.
                guard pixel == 0 || pixel == 255 else { continue }
                #expect(outline.contains(place.applying(screen), on: screen) == (pixel == 255), "\(letter) at \(place)")
            }
        }
    }
}
