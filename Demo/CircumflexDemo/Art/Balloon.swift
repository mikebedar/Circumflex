import UIKit

/// The Montgolfiers’ balloon, blue and gold, with two gentlemen on board.
enum Balloon {
    static let image = UIImage.drawn("A blue and gold balloon with two men in its gallery", CGSize(width: 1000, height: 1500)) {
        $0.scaleBy(x: 2.5, y: 2.5)
        draw(in: $0)
    }

    private static let gold = UIColor(red: 0.88, green: 0.68, blue: 0.25, alpha: 1)
    private static let bronze = UIColor(red: 0.45, green: 0.29, blue: 0.08, alpha: 1)
    private static let crimson = UIColor(red: 0.64, green: 0.12, blue: 0.13, alpha: 1)

    private static let envelope = CGPath.drawn { path in
        path.move(to: p(200, 6))
        path.addCurve(to: p(392, 200), control1: p(314, 6), control2: p(392, 92))
        path.addCurve(to: p(262, 452), control1: p(392, 312), control2: p(312, 372))
        path.addLine(to: p(138, 452))
        path.addCurve(to: p(8, 200), control1: p(88, 372), control2: p(8, 312))
        path.addCurve(to: p(200, 6), control1: p(8, 92), control2: p(86, 6))
        path.closeSubpath()
    }

    /// Half as wide as the balloon is at a height.
    private static func reach(_ y: CGFloat) -> CGFloat {
        let box = envelope.copy(strokingWithWidth: 0.01, lineCap: .butt, lineJoin: .miter, miterLimit: 1).boundingBoxOfPath
        var low: CGFloat = 0, high = box.width / 2
        for _ in 0..<20 {
            let half = (low + high) / 2
            if envelope.contains(p(200 + half, y)) { low = half } else { high = half }
        }
        return low
    }

    /// A line around the balloon, seen from below. `turn` goes from -1 at the left edge to 1 at the right.
    private static func around(_ y: CGFloat, _ turn: CGFloat, reach: CGFloat) -> CGPoint {
        p(200 + reach * turn, y - 0.13 * reach * (1 - turn * turn).squareRoot())
    }

    private static func band(_ y: CGFloat, width: CGFloat) -> CGPath {
        let reach = reach(y)
        return .ribbon(
            (0...60).map { around(y, sin((CGFloat($0) / 60 - 0.5) * .pi), reach: reach) },
            widths: Array(repeating: width, count: 61))
    }

    private static func draw(in context: CGContext) {
        gallery(in: context)
        context.pour(
            [UIColor(red: 0.21, green: 0.36, blue: 0.62, alpha: 1), UIColor(red: 0.11, green: 0.20, blue: 0.43, alpha: 1)],
            into: envelope, from: p(120, 40), to: p(330, 420))
        context.inside(envelope) {
            // The seams between the strips of cloth.
            for seam in -5...5 {
                let turn = sin(CGFloat(seam) / 6 * .pi / 2)
                var squeeze = CGAffineTransform(a: turn, b: 0, c: 0, d: 1, tx: 200 * (1 - turn), ty: 0)
                if let line = envelope.copy(using: &squeeze) { context.stroke(line, gold.withAlphaComponent(0.30), width: 0.8) }
            }
            for (y, width) in [(66, 5), (112, 13), (286, 13), (352, 8)] as [(CGFloat, CGFloat)] {
                context.fill(band(y, width: width + 3), bronze)
                context.fill(band(y, width: width), gold)
                if width > 9 { context.fill(band(y, width: 5), crimson) }
            }
            for turn in [-62, -31, 0, 31, 62] as [CGFloat] { placed(at: 96, turn, in: context) { lily(in: context) } }
            for turn in [-72, 0, 72] as [CGFloat] { placed(at: 218, turn, in: context) { sun(in: context) } }
            for turn in [-37, 37] as [CGFloat] { placed(at: 214, turn, in: context) { cipher(in: context) } }
            swags(from: 292, in: context)
            // The drapery at the neck.
            for strip in 0..<14 {
                let a = -90 + CGFloat(strip) * 180 / 14, b = a + 180 / 14
                let top = reach(360), foot = reach(450)
                context.fill(
                    .drawn { path in
                        path.addLines(between: [
                            around(360, sin(a * .pi / 180), reach: top), around(360, sin(b * .pi / 180), reach: top),
                            around(458, sin(b * .pi / 180), reach: foot), around(458, sin(a * .pi / 180), reach: foot),
                        ])
                        path.closeSubpath()
                    }, strip.isMultiple(of: 2) ? crimson : gold)
            }
            // Round, and lit from the left. The dark side is ruled, as an engraver would have done it.
            let shade = UIColor(red: 0.03, green: 0.05, blue: 0.14, alpha: 1)
            for width in stride(from: 90.0, through: 6, by: -6) {
                context.stroke(envelope, shade.withAlphaComponent(0.026), width: width)
            }
            for line in 0..<118 {
                let y = 8 + CGFloat(line) * 3.9, reach = reach(y)
                let points = (0...14).map { around(y, 0.34 + 0.66 * CGFloat($0) / 14, reach: reach) }
                context.fill(
                    .ribbon(points, widths: (0...14).map { 0.15 + 1.35 * CGFloat($0) / 14 }), shade.withAlphaComponent(0.34))
            }
            let light = UIColor(white: 1, alpha: 0.34)
            context.glow(light, at: p(118, 128), radius: 96, stretch: CGSize(width: 0.72, height: 1.2), turned: 0.5)
        }
        context.stroke(envelope, UIColor(red: 0.07, green: 0.10, blue: 0.20, alpha: 1), width: 1.4)
    }

    /// Draws something on the balloon, as narrow as it looks that far around.
    private static func placed(at y: CGFloat, _ degrees: CGFloat, in context: CGContext, _ draw: () -> Void) {
        let turn = degrees * .pi / 180, spot = around(y, sin(turn), reach: reach(y))
        context.saveGState()
        context.translateBy(x: spot.x, y: spot.y)
        context.scaleBy(x: cos(turn), y: 1)
        draw()
        context.restoreGState()
    }

    private static func sun(in context: CGContext) {
        for ray in 0..<24 {
            let angle = CGFloat(ray) / 12 * .pi, long: CGFloat = ray.isMultiple(of: 2) ? 47 : 37
            context.fill(
                .drawn { path in
                    path.addLines(between: [
                        p(cos(angle - 0.12) * 24, sin(angle - 0.12) * 24), p(cos(angle) * long, sin(angle) * long),
                        p(cos(angle + 0.12) * 24, sin(angle + 0.12) * 24),
                    ])
                    path.closeSubpath()
                }, gold)
        }
        context.fill(.oval(CGRect(x: -25, y: -25, width: 50, height: 50)), bronze)
        context.pour(
            [UIColor(red: 1, green: 0.88, blue: 0.52, alpha: 1), gold],
            into: .oval(CGRect(x: -23.5, y: -23.5, width: 47, height: 47)),
            from: p(-14, -18), to: p(16, 20))
        context.setLineCap(.round)
        for side in [-1, 1] as [CGFloat] {
            context.stroke(
                .drawn { path in
                    path.move(to: p(side * 4, -7))
                    path.addQuadCurve(to: p(side * 13, -6), control: p(side * 9, -11))
                }, bronze, width: 1.4)
            context.fill(.oval(CGRect(x: side * 8.5 - 1.8, y: -4, width: 3.6, height: 3.2)), bronze)
        }
        context.stroke(
            .drawn { path in
                path.move(to: p(1, -5))
                path.addQuadCurve(to: p(-2, 6), control: p(-4, 4))
                path.addLine(to: p(2, 6.5))
                path.move(to: p(-7, 12))
                path.addQuadCurve(to: p(7, 12), control: p(0, 17))
            }, bronze, width: 1.4)
    }

    /// The King’s two Ls, one the reflection of the other.
    private static func cipher(in context: CGContext) {
        let letter = Glyph("L", UIFont(name: "SnellRoundhand-Black", size: 74)!, gold)
        guard case .path(let outline) = letter.outline else { return }
        let path = outline.cgPath(
            in: CGRect(
                x: -letter.size.width * 0.36, y: -letter.size.height / 2, width: letter.size.width, height: letter.size.height))
        for path in [path, path.mirrored(about: 0)] {
            context.stroke(path, bronze, width: 2.4)
            context.fill(path, gold)
        }
    }

    private static func lily(in context: CGContext) {
        let side = CGPath.drawn { path in
            path.move(to: p(1.5, 4))
            path.addCurve(to: p(13, 0), control1: p(4, -11), control2: p(15, -10))
            path.addCurve(to: p(4, 5), control1: p(10, -5), control2: p(7, -2))
            path.closeSubpath()
        }
        let middle = CGPath.drawn { path in
            path.move(to: p(0, -17))
            path.addCurve(to: p(0, 13), control1: p(7.5, -7), control2: p(4, -1))
            path.addCurve(to: p(0, -17), control1: p(-4, -1), control2: p(-7.5, -7))
        }
        for path in [
            side, side.mirrored(about: 0), middle, CGPath(rect: CGRect(x: -6.5, y: 3.4, width: 13, height: 2.8), transform: nil),
        ] { context.fill(path, gold) }
    }

    /// Cloth hung in loops from a line around the balloon.
    private static func swags(from y: CGFloat, in context: CGContext) {
        let reach = reach(y), count = 9
        for swag in 0..<count {
            let a = (-90 + CGFloat(swag) * 180 / CGFloat(count)) * .pi / 180, b = a + .pi / CGFloat(count)
            let from = around(y, sin(a), reach: reach), to = around(y, sin(b), reach: reach),
                low = p((from.x + to.x) / 2, max(from.y, to.y) + 52)
            for (drop, color) in [(1.0, bronze), (0.94, crimson), (0.52, gold), (0.40, crimson)] as [(CGFloat, UIColor)] {
                context.fill(
                    .drawn { path in
                        path.move(to: from)
                        path.addQuadCurve(to: to, control: p(low.x, from.y + (low.y - from.y) * drop))
                        path.closeSubpath()
                    }, color)
            }
        }
    }

    /// The gallery, the fire in the middle of it, and the travelers with their hats off.
    private static func gallery(in context: CGContext) {
        let cord = UIColor(red: 0.30, green: 0.22, blue: 0.14, alpha: 1)
        for x in stride(from: 122.0, through: 278, by: 15.6) {
            context.stroke(.drawn { $0.addLines(between: [p(200 + (x - 200) * 0.8, 440), p(x, 508)]) }, cord, width: 0.9)
        }
        let fire = CGPath.oval(CGRect(x: 172, y: 446, width: 56, height: 62))
        context.pour(
            [UIColor(red: 1, green: 0.78, blue: 0.30, alpha: 1), UIColor(red: 0.87, green: 0.30, blue: 0.10, alpha: 1)],
            into: fire, from: p(200, 500), to: p(200, 446))
        for (x, side, coat) in [
            (126, -1, UIColor(red: 0.20, green: 0.33, blue: 0.24, alpha: 1)),
            (274, 1, UIColor(red: 0.15, green: 0.18, blue: 0.36, alpha: 1)),
        ] as [(CGFloat, CGFloat, UIColor)] {
            context.fill(
                .drawn { path in
                    path.move(to: p(x - 6, 478))
                    path.addLine(to: p(x + 6, 478))
                    path.addLine(to: p(x + 10, 516))
                    path.addLine(to: p(x - 10, 516))
                    path.closeSubpath()
                }, coat)
            context.fill(CGPath(rect: CGRect(x: x - 1.6, y: 479, width: 3.2, height: 14), transform: nil), .white)
            context.fill(
                .oval(CGRect(x: x - 5, y: 466, width: 10, height: 12)),
                UIColor(red: 0.91, green: 0.74, blue: 0.60, alpha: 1))
            context.fill(.oval(CGRect(x: x - 6, y: 463.5, width: 12, height: 7.5)), UIColor(white: 0.86, alpha: 1))
            context.setLineCap(.round)
            context.stroke(
                .drawn { $0.addLines(between: [p(x + side * 5, 483), p(x + side * 16, 477), p(x + side * 20, 463)]) }, coat,
                width: 4.4)
            context.fill(
                .drawn { path in
                    path.move(to: p(x + side * 20 - 9, 463))
                    path.addQuadCurve(to: p(x + side * 20 + 9, 463), control: p(x + side * 20, 448))
                    path.addQuadCurve(to: p(x + side * 20 - 9, 463), control: p(x + side * 20, 467))
                }, UIColor(white: 0.11, alpha: 1))
        }
        let rail = CGPath.rounded(CGRect(x: 104, y: 502, width: 192, height: 34), 9)
        context.pour(
            [crimson, UIColor(red: 0.42, green: 0.06, blue: 0.08, alpha: 1)], into: rail, from: p(200, 502), to: p(200, 536))
        for loop in 0..<8 {
            let x = 104 + CGFloat(loop) * 24
            context.stroke(
                .drawn { path in
                    path.move(to: p(x + 1, 508))
                    path.addQuadCurve(to: p(x + 23, 508), control: p(x + 12, 531))
                }, gold, width: 2.6)
        }
        for y in [502, 533] as [CGFloat] {
            context.fill(.rounded(CGRect(x: 101, y: y, width: 198, height: 5), 2.5), gold)
        }
        context.stroke(rail, bronze, width: 0.8)
    }

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
}
