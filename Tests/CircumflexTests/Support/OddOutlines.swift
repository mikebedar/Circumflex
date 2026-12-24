import CoreText
import UIKit
@testable import Circumflex

/// Outlines that nobody would think to try, because the ones that people draw and bring with them are never the ones you
/// thought of.
extension UnitPath {
    private static let unit = CGRect(x: 0, y: 0, width: 1, height: 1)

    /// One of any number of outlines made up at random, each of a few parts that may overlap, cross themselves, have holes in
    /// them and islands in those, run off the edges of the unit square, or never be closed. The same number always gives the same
    /// one.
    static func odd(_ number: Int) -> UnitPath {
        var random = Seeded(UInt64(number) &* 7919 &+ 3)
        let path = CGMutablePath()
        for _ in 0..<random.number(1...4) {
            let center = CGPoint(x: random.fraction(0.05...0.95), y: random.fraction(0.05...0.95))
            let size = random.fraction(0.25...0.6)
            let place = CGAffineTransform(translationX: center.x, y: center.y).rotated(by: random.fraction(0...6.28))
                .scaledBy(x: size, y: size)
            switch random.number(0...6) {
            case 0, 1: path.addPath(blob(&random), transform: place)
            case 2: path.addPath(scribble(&random), transform: place)
            case 3, 4:
                // A shape, a hole or something solid inside it, and something inside that.
                let shape = blob(&random)
                for (level, scale) in [1, 0.65, 0.3].prefix(random.number(2...3)).enumerated() {
                    let smaller = place.scaledBy(x: scale, y: scale)
                    path.addPath(level == 1 && random.chance(0.7) ? UIBezierPath(cgPath: shape).reversing().cgPath : shape,
                                 transform: smaller)
                }
            case 5:
                // Bars laid across each other, some of which cancel out where they cross.
                for _ in 0..<random.number(2...4) {
                    let bar = UIBezierPath(rect: CGRect(x: -1, y: random.fraction(-0.8...0.6), width: 2,
                                                        height: random.fraction(0.1...0.4)))
                    path.addPath((random.chance(0.3) ? bar.reversing() : bar).cgPath,
                                 transform: place.rotated(by: random.fraction(0...3.14)))
                }
            default:
                // Lines that go nowhere and have nothing inside them.
                path.move(to: center)
                path.addLine(to: CGPoint(x: random.fraction(0...1), y: random.fraction(0...1)))
                path.addLine(to: center)
                path.move(to: CGPoint(x: random.fraction(0...1), y: random.fraction(0...1)))
            }
        }
        return UnitPath(path, in: unit)
    }

    /// A lopsided shape with dents in it, in straight lines or curves, about 1 across from its middle at the origin.
    private static func blob(_ random: inout Seeded) -> CGPath {
        let count = random.number(3...11), isCurved = random.chance(0.6), path = CGMutablePath()
        let corners = (0..<count).map { corner in
            let angle = CGFloat(corner) / CGFloat(count) * 2 * .pi, reach = random.fraction(0.3...1)
            return CGPoint(x: cos(angle) * reach, y: sin(angle) * reach)
        }
        func middle(_ index: Int) -> CGPoint {
            let a = corners[index % count], b = corners[(index + 1) % count]
            return CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        }
        path.move(to: isCurved ? middle(0) : corners[0])
        for index in 1...count {
            if isCurved { path.addQuadCurve(to: middle(index), control: corners[index % count]) } else {
                path.addLine(to: corners[index % count])
            }
        }
        if random.chance(0.7) { path.closeSubpath() }
        return path
    }

    /// Round and round and across itself, and not always back to where it began.
    private static func scribble(_ random: inout Seeded) -> CGPath {
        func point() -> CGPoint { CGPoint(x: random.fraction(-1...1), y: random.fraction(-1...1)) }
        let path = CGMutablePath()
        path.move(to: point())
        for _ in 0..<random.number(3...6) {
            if random.chance(0.7) { path.addCurve(to: point(), control1: point(), control2: point()) } else {
                path.addLine(to: point())
            }
        }
        if random.chance(0.5) { path.closeSubpath() }
        return path
    }

    /// Letters of the system font, whose strokes are drawn separately and overlap.
    static func letters(_ string: String) -> UnitPath {
        let path = CGMutablePath()
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: string,
            attributes: [.font: UIFont.systemFont(ofSize: 400, weight: .bold)]))
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let count = CTRunGetGlyphCount(run), font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
            var glyphs = [CGGlyph](repeating: 0, count: count), positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &positions)
            for (glyph, position) in zip(glyphs, positions) {
                // Fonts are drawn with y going up.
                if let letter = CTFontCreatePathForGlyph(font, glyph, nil) {
                    path.addPath(letter, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: position.x, ty: 0))
                }
            }
        }
        return UnitPath(path, in: path.boundingBoxOfPath)
    }

    /// A band that winds around twice, with more room between its turns than it takes up itself.
    static let spiral: UnitPath = {
        let turns = stride(from: CGFloat(0), through: 1, by: 1 / 120)
        func point(_ along: CGFloat, _ reach: CGFloat) -> CGPoint {
            let angle = along * 4.4 * .pi, from = 0.06 + along * 0.38 + reach
            return CGPoint(x: 0.5 + cos(angle) * from, y: 0.5 + sin(angle) * from)
        }
        return polygon(turns.map { point($0, 0.025) } + turns.reversed().map { point($0, -0.025) })
    }()

    /// A bar along the top with five teeth hanging from it, and gaps twice as wide as they are.
    static let comb = polygon([CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 0)] + (0..<5).flatMap { tooth in
        let left = CGFloat(tooth) * 3 / 13
        return [CGPoint(x: left, y: 1), CGPoint(x: left + 1 / 13, y: 1)]
            + (tooth < 4 ? [CGPoint(x: left + 1 / 13, y: 0.15), CGPoint(x: left + 3 / 13, y: 0.15)] : [])
    })

    /// The same comb on its side, with its teeth pointing to the right.
    static let rake = UnitPath(comb.cgPath(in: unit), in: unit).turned

    /// Fourteen little triangles with nothing to join them.
    static let scatter: UnitPath = {
        let path = CGMutablePath()
        for piece in 0..<14 {
            let center = CGPoint(x: 0.1 + 0.2 * CGFloat(piece % 5) + (piece / 5 == 1 ? 0.08 : 0),
                                 y: 0.12 + 0.36 * CGFloat(piece / 5))
            let turn = CGFloat(piece) * 0.9
            path.addLines(between: (0..<3).map {
                CGPoint(x: center.x + cos(turn + CGFloat($0) * 2.1) * 0.06, y: center.y + sin(turn + CGFloat($0) * 2.1) * 0.06)
            })
            path.closeSubpath()
        }
        return UnitPath(path, in: unit)
    }()

    /// The coast of an island, with two thousand points.
    static let coast: UnitPath = {
        var random = Seeded(11), reaches: [CGFloat] = [0.4, 0.4], wander: CGFloat = 0.17
        // Every point is halfway between two others and a little out of place, and then every point is halfway between those.
        for _ in 0..<11 {
            var finer = [reaches[0]]
            for (from, to) in zip(reaches, reaches.dropFirst()) {
                finer += [(from + to) / 2 + random.fraction(-wander...wander), to]
            }
            reaches = finer
            wander /= 1.75
        }
        return polygon(reaches.dropLast().enumerated().map { index, reach in
            let angle = CGFloat(index) / 2048 * 2 * .pi
            return CGPoint(x: 0.5 + cos(angle) * reach, y: 0.5 + sin(angle) * reach)
        })
    }()

    /// Two ellipses, one inside the other, that both run the same way around.
    static let solidRing = UnitPath(elements: ellipse.elements
        + UnitPath(CGPath(ellipseIn: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5), transform: nil), in: unit).elements)

    /// Three in which a line goes somewhere and comes straight back, and the two ends of that line. Core Graphics loses part of
    /// what's inside the first and the last of them, and finds something in the other that isn't there.
    static let doubledBack: [(corners: [CGPoint], line: [CGPoint])] = [
        (3, [(3, 1), (2, 2), (2, 1), (1, 1)], [(1, 1), (2, 1)]),
        (8, [(6, 2), (6, 4), (4, 2), (8, 2)], [(6, 2), (8, 2)]),
        (4, [(4, 0), (1, 2), (2, 0), (1, 0)], [(1, 0), (2, 0)]),
    ].map { (size: CGFloat, corners: [(CGFloat, CGFloat)], line: [(CGFloat, CGFloat)]) in
        (corners.map { CGPoint(x: $0.0 / size, y: $0.1 / size) }, line.map { CGPoint(x: $0.0 / size, y: $0.1 / size) })
    }

    /// With x and y changed over.
    private var turned: UnitPath {
        var over = CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)
        return UnitPath(cgPath(in: Self.unit).copy(using: &over)!, in: Self.unit)
    }
}

extension Seeded {
    mutating func fraction(_ range: ClosedRange<CGFloat>) -> CGFloat { .random(in: range, using: &self) }
}
