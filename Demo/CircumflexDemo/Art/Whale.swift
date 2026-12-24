import Circumflex
import UIKit

/// A sperm whale, going left: the outline that text stays in, and its eye.
enum Whale {
    /// Everything there is of it, with room above for its breath.
    private static let bounds = CGRect(x: 0, y: -90, width: 1040, height: 550)

    static let outline = UnitPath(path, in: bounds)

    private static let path: CGPath = {
        let path = CGMutablePath()
        // Up the forehead, and along the back to the hump.
        path.move(to: p(36, 196))
        path.addCurve(to: p(100, 70), control1: p(26, 112), control2: p(42, 74))
        path.addCurve(to: p(420, 62), control1: p(200, 60), control2: p(310, 50))
        path.addCurve(to: p(662, 106), control1: p(520, 74), control2: p(600, 100))
        path.addCurve(to: p(706, 140), control1: p(690, 109), control2: p(700, 118))
        path.addCurve(to: p(873, 112), control1: p(784, 190), control2: p(857, 186))
        // The two halves of the tail, with a notch between them.
        path.addCurve(to: p(703, -1), control1: p(859, 74), control2: p(782, 66))
        path.addCurve(to: p(914, 24), control1: p(794, -31), control2: p(882, -20))
        path.addCurve(to: p(1038, -40), control1: p(937, -34), control2: p(976, -52))
        path.addCurve(to: p(960, 104), control1: p(1042, 22), control2: p(970, 54))
        // Back along the belly, down the flipper and up again.
        path.addCurve(to: p(740, 300), control1: p(952, 212), control2: p(856, 266))
        path.addCurve(to: p(470, 380), control1: p(660, 340), control2: p(566, 378))
        path.addCurve(to: p(556, 458), control1: p(492, 408), control2: p(530, 440))
        path.addCurve(to: p(360, 368), control1: p(480, 462), control2: p(400, 428))
        path.addCurve(to: p(246, 340), control1: p(320, 362), control2: p(284, 352))
        // The lower jaw, and the mouth above it.
        path.addCurve(to: p(92, 314), control1: p(196, 332), control2: p(140, 328))
        path.addCurve(to: p(94, 290), control1: p(78, 308), control2: p(80, 292))
        path.addCurve(to: p(310, 280), control1: p(160, 300), control2: p(250, 300))
        path.addCurve(to: p(74, 258), control1: p(230, 276), control2: p(140, 272))
        path.addCurve(to: p(36, 196), control1: p(48, 252), control2: p(40, 226))
        path.closeSubpath()
        // The eye goes around the other way, which makes it a hole.
        path.addArc(center: middleOfEye, radius: 14, startAngle: 2 * .pi, endAngle: 0, clockwise: true)
        path.closeSubpath()
        return path
    }()

    private static let middleOfEye = p(306, 238)

    /// The only thing that's drawn is its eye.
    static let eye = UIImage.drawn("A sperm whale", CGSize(width: bounds.width, height: bounds.height)) { context in
        context.translateBy(x: -bounds.minX, y: -bounds.minY)
        context.setFillColor(CGColor(srgbRed: 0.93, green: 0.96, blue: 0.95, alpha: 0.95))
        context.fillEllipse(in: CGRect(x: middleOfEye.x - 5, y: middleOfEye.y - 5, width: 10, height: 10))
    }

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
}
