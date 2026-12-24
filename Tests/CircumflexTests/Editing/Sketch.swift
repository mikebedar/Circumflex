import CoreText
import Testing
import UIKit
import simd
@testable import Circumflex

/// Shapes to draw around, a hand to draw them with, and ways to measure what came of it. Everything is in points on the screen.
enum Sketch {
    /// Random numbers that are the same every time, for a given seed.
    struct Random: RandomNumberGenerator {
        private var state: UInt64
        init(_ seed: Int) { state = UInt64(bitPattern: Int64(seed)) &* 0x9E37_79B9_7F4A_7C15 &+ 0x123_4567 }

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var x = state
            x = (x ^ (x >> 30)) &* 0xBF58_476D_1CE4_E5B9
            x = (x ^ (x >> 27)) &* 0x94D0_49BB_1331_11EB
            return x ^ (x >> 31)
        }

        mutating func number(_ range: ClosedRange<Double>) -> Double { .random(in: range, using: &self) }
        mutating func place(_ range: ClosedRange<Double>) -> SIMD2<Double> { SIMD2(number(range), number(range)) }
        mutating func chance(_ share: Double) -> Bool { number(0...1) < share }

        mutating func normal() -> Double { (-2 * log(number(1e-12...1))).squareRoot() * cos(2 * .pi * number(0...1)) }
    }

    /// A finger that goes where someone means it to, more or less. It slows down for bends and cuts them short, drifts off the
    /// line and trembles, and the screen adds a little noise of its own.
    struct Hand: Sendable, CustomTestStringConvertible {
        /// How fast it goes where the way is straight, in points a second.
        var speed = 420.0
        var drift = 1.2

        static let careful = Hand(speed: 160, drift: 0.8), normal = Hand(), fast = Hand(speed: 900, drift: 2)

        var testDescription: String { "\(speed) points a second" }

        /// Where it's reported, 120 times a second, on its way along a path.
        func draw(_ path: [SIMD2<Double>], seed: Int) -> [SIMD2<Double>] {
            var random = Random(seed)
            let way = zip(path, path.dropFirst()).flatMap { from, to in
                let count = max(1, Int(simd_distance(from, to)))
                return (0..<count).map { mix(from, to, t: Double($0) / Double(count)) }
            } + path.suffix(1)
            func place(_ index: Int) -> SIMD2<Double> { way[min(max(index, 0), way.count - 1)] }
            func bend(at index: Int) -> Double {
                acos(min(max(simd_dot((place(index) - place(index - 6)).unit, (place(index + 6) - place(index)).unit), -1), 1))
            }
            let phases = (0..<8).map { _ in random.number(0...2 * .pi) }, paces = (0..<4).map { _ in random.number(0.7...1.3) }
            func wave(_ time: Double, _ rate: Double, _ phase: Int) -> Double { sin(time * rate + phases[phase]) }
            var along = 0.0, pace = speed / 5, finger = place(0), velocity = SIMD2<Double>.zero, time = 0.0
            var samples: [SIMD2<Double>] = []
            while along < Double(way.count) - 0.5 {
                for _ in 0..<8 {
                    let ahead = stride(from: 0, through: 24, by: 4).map { bend(at: Int(along) + $0) * (1 - Double($0) / 40) }
                        .reduce(0, max)
                    let mood = 1 + 0.25 * wave(time, 2.1 * paces[0], 0) + 0.15 * wave(time, 5.3 * paces[1], 1), step = 1.0 / 960
                    pace += (max(speed * 0.12, speed * mood / (1 + 3.2 * ahead * ahead)) - pace) * step / 0.05
                    along += pace * step
                    time += step
                    // It's pulled after the place that's meant, and always a little late.
                    velocity += ((place(Int(along)) - finger) * 2066 - velocity * 91) * step
                    finger += velocity * step
                }
                let off = SIMD2(wave(time, 3.7 * paces[2], 2) + 0.6 * wave(time, 7.9, 3),
                                wave(time, 3.1 * paces[3], 4) + 0.6 * wave(time, 8.7, 5))
                let tremble = SIMD2(wave(time, 57, 6), wave(time, 60, 7)) * 0.35
                let noise = SIMD2(random.normal(), random.normal()) * 0.25
                samples.append(finger + off * drift * 0.7 + tremble + noise)
            }
            return samples
        }
    }

    // MARK: Shapes

    static func polygon(_ corners: (Double, Double)...) -> [SIMD2<Double>] {
        (corners + corners.prefix(1)).map { SIMD2($0.0, $0.1) }
    }

    static func circle(_ x: Double, _ y: Double, _ radius: Double, from start: Double = 0, turns: Double = 1) -> [SIMD2<Double>] {
        let count = max(8, Int(radius * abs(turns) * 3))
        return (0...count).map {
            let angle = start + Double($0) / Double(count) * 2 * .pi * turns
            return SIMD2(x, y) + SIMD2(cos(angle), sin(angle)) * radius
        }
    }

    static func star(_ x: Double, _ y: Double, _ radius: Double) -> [SIMD2<Double>] {
        (0...10).map {
            let angle = Double($0) / 5 * .pi - .pi / 2
            return SIMD2(x, y) + SIMD2(cos(angle), sin(angle)) * radius * ($0.isMultiple(of: 2) ? 1 : 0.45)
        }
    }

    /// Something round but lopsided, different for every seed.
    static func blob(_ x: Double, _ y: Double, _ radius: Double, seed: Int) -> [SIMD2<Double>] {
        var random = Random(seed)
        let waves = (2...5).map { (Double($0), random.number(0.03...0.16), random.number(0...2 * .pi)) }, count = Int(radius * 3)
        return (0...count).map { step in
            let angle = Double(step) / Double(count) * 2 * .pi, reach = waves.reduce(1) { $0 + $1.1 * sin($1.0 * angle + $1.2) }
            return SIMD2(x, y) + SIMD2(cos(angle), sin(angle)) * radius * reach
        }
    }

    /// A mug and the space inside its handle, as someone would draw around them. The mug is 40 to 265 across and 60 to 255 down.
    static let mug = places(along: {
        $0.move(to: CGPoint(x: 40, y: 60))
        $0.addLine(to: CGPoint(x: 185, y: 60))
        $0.addLine(to: CGPoint(x: 183, y: 95))
        $0.addCurve(to: CGPoint(x: 265, y: 150), control1: CGPoint(x: 240, y: 85), control2: CGPoint(x: 265, y: 110))
        $0.addCurve(to: CGPoint(x: 175, y: 225), control1: CGPoint(x: 265, y: 200), control2: CGPoint(x: 220, y: 225))
        $0.addLine(to: CGPoint(x: 172, y: 240))
        $0.addQuadCurve(to: CGPoint(x: 155, y: 255), control: CGPoint(x: 170, y: 255))
        $0.addLine(to: CGPoint(x: 70, y: 255))
        $0.addQuadCurve(to: CGPoint(x: 53, y: 240), control: CGPoint(x: 55, y: 255))
    })
    static let insideHandle = places(along: {
        $0.move(to: CGPoint(x: 188, y: 118))
        $0.addCurve(to: CGPoint(x: 243, y: 152), control1: CGPoint(x: 225, y: 108), control2: CGPoint(x: 243, y: 125))
        $0.addCurve(to: CGPoint(x: 180, y: 202), control1: CGPoint(x: 243, y: 185), control2: CGPoint(x: 215, y: 202))
    })

    private static func places(along draw: (CGMutablePath) -> Void) -> [SIMD2<Double>] {
        let path = CGMutablePath()
        draw(path)
        path.closeSubpath()
        return path.loops.first ?? []
    }

    /// A character of the system font, filling the unit square. Its strokes are drawn separately, and overlap.
    static func letter(_ character: Character) -> UnitPath {
        let font = UIFont.systemFont(ofSize: 100, weight: .bold) as CTFont, text = Array(String(character).utf16)
        var glyphs = [CGGlyph](repeating: 0, count: text.count)
        CTFontGetGlyphsForCharacters(font, text, &glyphs, text.count)
        guard let path = CTFontCreatePathForGlyph(font, glyphs[0], nil) else { return UnitPath() }
        var flip = CGAffineTransform(scaleX: 1, y: -1)
        let upright = path.copy(using: &flip) ?? path
        return UnitPath(upright, in: upright.boundingBoxOfPath)
    }

    /// Places in rows, `step` apart.
    static func grid(over rect: CGRect, step: Double) -> [SIMD2<Double>] {
        stride(from: rect.minY + step / 2, to: rect.maxY, by: step).flatMap { y in
            stride(from: rect.minX + step / 2, to: rect.maxX, by: step).map { SIMD2($0, y) }
        }
    }

    static let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789&@%é$?gß")
}

// MARK: Measuring

extension EditableOutline {
    /// One made of straight sides, for each closed line.
    init(polygons: [SIMD2<Double>]...) {
        self.init(loops: polygons.map { $0.dropLast().map { Point(position: $0, incoming: $0, outgoing: $0) } })
    }

    /// As Core Graphics sees it.
    var cgPath: CGPath { path.cgPath(in: .unit) }

    /// Whether every loop could be filled and changed: with some points in it, all of them somewhere.
    var isSound: Bool {
        loops.allSatisfy { loop in
            loop.count > 1 && loop.allSatisfy { $0.position.isFinite && $0.incoming.isFinite && $0.outgoing.isFinite }
        }
    }

    /// How large each loop is. It's negative for one that runs the other way, as a hole does.
    var areas: [Double] { cgPath.loops.map(\.area) }
}

extension CGPath {
    /// The path as Core Graphics flattens it, a closed line for each loop.
    var loops: [[SIMD2<Double>]] {
        var loops: [[SIMD2<Double>]] = []
        let box = boundingBoxOfPath
        flattened(threshold: max(box.width, box.height) / 5000).applyWithBlock { element in
            switch element.pointee.type {
            case .moveToPoint: loops.append([SIMD2(element.pointee.points[0])])
            case .addLineToPoint: loops[loops.count - 1].append(SIMD2(element.pointee.points[0]))
            case .closeSubpath: if let first = loops.last?.first { loops[loops.count - 1].append(first) }
            default: break
            }
        }
        return loops.filter { $0.count > 1 }
    }

    /// How far a place is from the nearest edge, inside or out.
    func distance(to place: SIMD2<Double>) -> Double { loops.map { $0.distance(to: place) }.min() ?? .infinity }

    /// The furthest that any part of either path is from the other, give or take a five thousandth of their size.
    func distance(to other: CGPath) -> Double {
        func furthest(_ from: [[SIMD2<Double>]], _ to: [[SIMD2<Double>]]) -> Double {
            let places = Array(from.joined())
            return stride(from: 0, to: places.count, by: max(1, places.count / 300)).map { index in
                to.map { $0.distance(to: places[index]) }.min() ?? .infinity
            }.max() ?? 0
        }
        let (mine, others) = (loops, other.loops)
        return max(furthest(mine, others), furthest(others, mine))
    }
}

extension [SIMD2<Double>] {
    /// How far a place is from the line through these.
    func distance(to place: SIMD2<Double>) -> Double {
        guard var from = first else { return .infinity }
        var least = simd_distance_squared(place, from)
        for to in self {
            let way = to - from, length = simd_length_squared(way), along = length > 0 ? simd_dot(place - from, way) / length : 0
            least = Swift.min(least, simd_distance_squared(place, along <= 0 ? from : along >= 1 ? to : from + way * along))
            from = to
        }
        return least.squareRoot()
    }
}
