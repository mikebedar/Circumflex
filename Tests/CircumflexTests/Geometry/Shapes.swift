import CoreText
import UIKit
@testable import Circumflex

/// Numbers that look random, and are the same ones every time for the same seed.
struct Dice: RandomNumberGenerator {
    private var state: UInt64

    init(_ seed: Int) { state = UInt64(bitPattern: Int64(seed)) &* 0xD1B5_4A32_D192_ED03 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func number(_ range: ClosedRange<CGFloat>) -> CGFloat { .random(in: range, using: &self) }
    mutating func whole(_ range: ClosedRange<Int>) -> Int { .random(in: range, using: &self) }
    mutating func pick<T>(_ choices: [T]) -> T { choices[whole(0...choices.count - 1)] }
    mutating func isLucky(_ chance: CGFloat) -> Bool { number(0...1) < chance }
    mutating func point(_ range: ClosedRange<CGFloat> = 0...1) -> CGPoint { CGPoint(x: number(range), y: number(range)) }
}

/// Outlines in the unit square, of every kind someone might draw for text to run around.
enum Shapes {
    static let unit = CGRect(x: 0, y: 0, width: 1, height: 1)

    static func polygon(_ points: [CGPoint]) -> UnitPath {
        UnitPath(elements: points.enumerated().map { $0 == 0 ? .move($1) : .line($1) } + [.close])
    }

    /// A closed curve that bends toward one point after another.
    static func soft(_ points: [CGPoint]) -> UnitPath {
        let middles = zip(points, points.dropFirst() + points.prefix(1)).map {
            CGPoint(x: ($0.x + $1.x) / 2, y: ($0.y + $1.y) / 2)
        }
        let curves = zip(middles, points).map { UnitPath.Element.quad($0, control: $1) }
        return UnitPath(elements: [.move(middles[points.count - 1])] + curves + [.close])
    }

    static func star(points: Int = 5, waist: CGFloat = 0.4) -> UnitPath {
        polygon((0..<points * 2).map { polar(CGFloat($0) * .pi / CGFloat(points) - .pi / 2, $0 % 2 == 0 ? 0.5 : 0.5 * waist) })
    }

    /// A circle in another, which is a hole as long as it runs the other way.
    static func ring(hole: CGFloat = 0.6, isHollow: Bool = true) -> UnitPath {
        let inner = CGPath(ellipseIn: unit.insetBy(dx: (1 - hole) / 2, dy: (1 - hole) / 2), transform: nil)
        return UnitPath(elements: UnitPath.ellipse.elements + UnitPath(isHollow ? inner.reversed : inner, in: unit).elements)
    }

    /// A band that winds round and round.
    static func spiral(turns: CGFloat = 3, thickness: CGFloat = 0.06) -> UnitPath {
        let steps = Int(turns * 40), way = (0...steps).map { step -> (angle: CGFloat, radius: CGFloat) in
            let part = CGFloat(step) / CGFloat(steps)
            return (part * turns * 2 * .pi, part * (0.5 - thickness))
        }
        return polygon(way.map { polar($0.angle, $0.radius) } + way.reversed().map { polar($0.angle, $0.radius + thickness) })
    }

    /// Teeth that hang from a bar.
    static func comb(teeth: Int = 6, bar: CGFloat = 0.2) -> UnitPath {
        let width = 1 / CGFloat(2 * teeth - 1)
        return polygon([CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 0)] + (0..<teeth).flatMap { tooth -> [CGPoint] in
            let left = CGFloat(2 * tooth) * width
            return [CGPoint(x: left, y: tooth == 0 ? 1 : bar), CGPoint(x: left, y: 1), CGPoint(x: left + width, y: 1),
                    CGPoint(x: left + width, y: tooth == teeth - 1 ? 1 : bar)]
        })
    }

    /// Two circles side by side.
    static let islands = UnitPath(elements: [CGFloat(0), 0.65].flatMap {
        UnitPath(CGPath(ellipseIn: CGRect(x: $0, y: 0.2, width: 0.35, height: 0.6), transform: nil), in: unit).elements
    })

    /// A character, stretched over the unit square. Its strokes can overlap, as they do in the system font.
    static func letter(_ character: Character, font: UIFont = .systemFont(ofSize: 400, weight: .bold)) -> UnitPath {
        let characters = Array(String(character).utf16)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count), flip = CGAffineTransform(scaleX: 1, y: -1)
        CTFontGetGlyphsForCharacters(font, characters, &glyphs, characters.count)
        guard let path = CTFontCreatePathForGlyph(font, glyphs[0], &flip) else { return UnitPath() }
        return UnitPath(path, in: path.boundingBoxOfPath)
    }

    private static func polar(_ angle: CGFloat, _ radius: CGFloat) -> CGPoint {
        CGPoint(x: 0.5 + radius * cos(angle), y: 0.5 + radius * sin(angle))
    }

    /// One, two or three of the kinds below, each moved, turned, resized and perhaps run backwards, over one another or apart.
    /// Some of it is usually outside the unit square.
    static func random(_ dice: inout Dice) -> UnitPath {
        let path = CGMutablePath()
        for _ in 0..<dice.pick([1, 1, 1, 2, 3]) {
            let part = one(&dice).cgPath(in: unit), scale = dice.number(0.35...1.15)
            let place = CGAffineTransform(translationX: dice.number(0.3...0.7), y: dice.number(0.3...0.7))
                .rotated(by: dice.number(-3...3)).scaledBy(x: scale, y: scale * dice.number(0.6...1.4))
                .translatedBy(x: -0.5, y: -0.5)
            path.addPath(dice.isLucky(0.3) ? part.reversed : part, transform: place)
            if dice.isLucky(0.1) {
                // A part with nothing inside it.
                path.move(to: dice.point().applying(place))
                if dice.isLucky(0.7) { path.addLine(to: dice.point().applying(place)) }
                if dice.isLucky(0.5) { path.closeSubpath() }
            }
        }
        return UnitPath(path, in: unit)
    }

    private static func one(_ dice: inout Dice) -> UnitPath {
        switch dice.whole(0...11) {
        case 0, 1:
            // Curves and lines from anywhere to anywhere, crossing each other. Some are left open.
            var elements: [UnitPath.Element] = [.move(dice.point())]
            for _ in 0..<dice.whole(2...9) {
                switch dice.whole(0...3) {
                case 0: elements.append(.line(dice.point()))
                case 1: elements.append(.quad(dice.point(), control: dice.point(-0.2...1.2)))
                default: elements.append(.curve(dice.point(), control1: dice.point(-0.3...1.3), control2: dice.point(-0.3...1.3)))
                }
                if dice.isLucky(0.1) { elements += [.close, .move(dice.point())] }
            }
            return UnitPath(elements: elements + (dice.isLucky(0.6) ? [.close] : []))
        case 2:
            // From corner to corner of a coarse grid, so that edges lie along one another and meet at the same points.
            let size = dice.whole(3...10)
            return polygon((0..<dice.whole(4...40)).map { _ in
                CGPoint(x: CGFloat(dice.whole(0...size)) / CGFloat(size), y: CGFloat(dice.whole(0...size)) / CGFloat(size))
            })
        case 3:
            // A soft shape with bays in it.
            let count = dice.whole(5...12)
            return soft((0..<count).map { polar(CGFloat($0) * 2 * .pi / CGFloat(count), dice.number(0.12...0.5)) })
        case 4: return star(points: dice.whole(3...9), waist: dice.number(0.1...0.9))
        case 5: return spiral(turns: dice.number(1.2...4), thickness: dice.number(0.02...0.08))
        case 6: return comb(teeth: dice.whole(2...9), bar: dice.number(0.05...0.5))
        case 7: return ring(hole: dice.number(0.2...0.95), isHollow: dice.isLucky(0.8))
        case 8:
            // A ring in a ring.
            let inset = dice.number(0.15...0.4), place = unit.insetBy(dx: inset, dy: inset)
            let inner = ring(hole: dice.number(0.2...0.9)).cgPath(in: place)
            return UnitPath(elements: ring(hole: dice.number(0.7...0.95)).elements + UnitPath(inner, in: unit).elements)
        case 9:
            let font = dice.isLucky(0.7) ? .systemFont(ofSize: 300, weight: .heavy) : UIFont(name: "Zapfino", size: 300)!
            return letter(dice.pick(Array("A&B8@%gR$§")), font: font)
        case 10:
            // Bits and pieces, some of them over others.
            let path = CGMutablePath()
            for _ in 0..<dice.whole(4...40) {
                let size = CGSize(width: dice.number(0.01...0.2), height: dice.number(0.01...0.2))
                let at = CGRect(origin: dice.point(0...0.9), size: size)
                if dice.isLucky(0.5) { path.addEllipse(in: at) } else { path.addRect(at) }
            }
            return UnitPath(path, in: unit)
        default:
            // Far more points than anyone would draw by hand, as from a scan.
            let count = dice.whole(100...400), roughness = dice.number(0.02...0.3)
            return polygon((0..<count).map { polar(CGFloat($0) * 2 * .pi / CGFloat(count), dice.number(0.5 - roughness...0.5)) })
        }
    }
}

extension CGPath {
    var reversed: CGPath { UIBezierPath(cgPath: self).reversing().cgPath }
}
