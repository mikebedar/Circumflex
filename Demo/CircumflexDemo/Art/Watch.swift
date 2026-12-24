import UIKit

/// A gold watch on its chain, a little before six.
enum Watch {
    static let size = CGSize(width: 312, height: 1132)
    static let image = UIImage.drawn("A gold watch on a chain", CGSize(width: size.width * 2, height: size.height * 2)) {
        $0.scaleBy(x: 2, y: 2)
        draw(in: $0)
    }

    private static func draw(in context: CGContext) {
        let gold = [
            UIColor(red: 0.98, green: 0.87, blue: 0.55, alpha: 1), UIColor(red: 0.80, green: 0.58, blue: 0.20, alpha: 1),
            UIColor(red: 0.50, green: 0.32, blue: 0.09, alpha: 1), UIColor(red: 0.91, green: 0.74, blue: 0.38, alpha: 1),
        ]
        let edge = UIColor(red: 0.33, green: 0.20, blue: 0.05, alpha: 1), middle = p(150, 508), around: CGFloat = 134
        // Every other link of the chain is seen from the side.
        let line = [
            p(301, -14), p(299, 106), p(302, 226), p(299, 346), p(303, 456), p(287, 536), p(224, 590), p(196, 658),
            p(224, 728), p(204, 788), p(160, 816),
        ]
        let chain = smooth(line, count: 40).evenly(14.2)
        for index in 0..<(chain.count - 1) {
            let a = chain[index], b = chain[index + 1], angle = atan2(b.y - a.y, b.x - a.x), flat = index.isMultiple(of: 2)
            context.saveGState()
            context.translateBy(x: a.x, y: a.y)
            context.rotate(by: angle)
            let link = CGPath.rounded(CGRect(x: -9.5, y: flat ? -5.6 : -2, width: 19, height: flat ? 11.2 : 4), flat ? 5.4 : 2)
            if flat {
                context.stroke(link, edge, width: 4.6)
                context.stroke(link, gold[1], width: 3)
                context.stroke(link, gold[0].withAlphaComponent(0.8), width: 1)
            } else {
                context.fill(link, gold[2])
                context.stroke(link, edge, width: 0.8)
            }
            context.restoreGState()
        }
        context.translateBy(x: 0, y: 472)
        func disc(_ r: CGFloat) -> CGPath {
            .oval(CGRect(x: middle.x - r, y: middle.y - r, width: 2 * r, height: 2 * r))
        }
        // The bow and the crown.
        context.stroke(.oval(CGRect(x: 128, y: 328, width: 44, height: 36)), edge, width: 10)
        context.stroke(.oval(CGRect(x: 128, y: 328, width: 44, height: 36)), gold[1], width: 7.6)
        let crown = CGPath.rounded(CGRect(x: 135, y: 356, width: 30, height: 24), 5)
        context.pour([gold[2], gold[0], gold[1], gold[2]], into: crown, from: p(135, 0), to: p(165, 0))
        for x in stride(from: 139.0, through: 161, by: 4.4) {
            context.stroke(.drawn { $0.addLines(between: [p(x, 358), p(x, 378)]) }, edge.withAlphaComponent(0.5), width: 0.9)
        }
        context.stroke(crown, edge, width: 1)
        context.pour(gold, into: disc(around), from: p(60, 400), to: p(240, 620))
        context.stroke(disc(around - 0.6), edge, width: 1.2)
        context.pour(gold.reversed(), into: disc(around - 9), from: p(60, 400), to: p(240, 620))
        context.pour(
            [UIColor(red: 1, green: 0.995, blue: 0.97, alpha: 1), UIColor(red: 0.945, green: 0.925, blue: 0.865, alpha: 1)],
            into: disc(around - 15), from: p(90, 410), to: p(210, 610))
        context.stroke(disc(around - 15), edge, width: 1.2)
        let ink = UIColor(red: 0.12, green: 0.10, blue: 0.09, alpha: 1)
        for minute in 0..<60 {
            let angle = CGFloat(minute) / 30 * .pi, outer = around - 22, inner = outer - (minute % 5 == 0 ? 8 : 4)
            let mark = [inner, outer].map { p(middle.x + sin(angle) * $0, middle.y - cos(angle) * $0) }
            context.stroke(.drawn { $0.addLines(between: mark) }, ink, width: minute % 5 == 0 ? 2 : 0.8)
        }
        let numerals = [NSAttributedString.Key.font: UIFont(name: "BodoniSvtyTwoITCTT-Bold", size: 25)!, .foregroundColor: ink]
        UIGraphicsPushContext(context)
        for (hour, numeral) in ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"].enumerated() {
            let text = NSAttributedString(string: numeral, attributes: numerals), size = text.size()
            context.saveGState()
            context.translateBy(x: middle.x, y: middle.y)
            context.rotate(by: CGFloat(hour) / 6 * .pi)
            text.draw(at: p(-size.width / 2, -(around - 32) - 3))
            context.restoreGState()
        }
        UIGraphicsPopContext()
        // The hands, a little wider in the middle.
        let blue = UIColor(red: 0.13, green: 0.19, blue: 0.34, alpha: 1)
        for (angle, long, wide) in [(5.92 / 6 * .pi, 58, 7.5), (57.0 / 30 * .pi, 88, 5.5)] as [(CGFloat, CGFloat, CGFloat)] {
            let tip = p(middle.x + sin(angle) * long, middle.y - cos(angle) * long)
            let tail = p(middle.x - sin(angle) * 14, middle.y + cos(angle) * 14)
            let along = (0...20).map { CGFloat($0) / 20 }
            let spine = along.map { p(tail.x + (tip.x - tail.x) * $0, tail.y + (tip.y - tail.y) * $0) }
            context.fill(.ribbon(spine, widths: along.map { wide * max(0.12, sin(.pi * pow($0, 1.8))) }), blue)
        }
        context.fill(disc(6), blue)
        context.inside(disc(around - 15)) {
            let light = UIColor(white: 1, alpha: 0.42)
            context.glow(light, at: p(104, 436), radius: 74, stretch: CGSize(width: 1.3, height: 0.42), turned: -0.7)
        }
    }

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
}
