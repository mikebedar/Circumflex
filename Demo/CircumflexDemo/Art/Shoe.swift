import Circumflex
import UIKit

/// A red shoe with a high heel, from the side.
enum Shoe {
    static let outline = ClippingPath.path(
        UnitPath(
            .drawn { path in
                path.addPath(upper)
                path.addPath(lining)
            }, in: CGRect(x: 0, y: 0, width: 1000, height: 620)))
    static let image = UIImage.drawn("A red shoe with a high heel", CGSize(width: 1500, height: 930)) { context in
        context.scaleBy(x: 1.5, y: 1.5)
        draw(in: context)
    }

    /// Along the top from the toe to the back, down the heel, and home along the sole.
    private static let upper = CGPath.drawn { path in
        path.move(to: p(14, 578))
        path.addCurve(to: p(322, 446), control1: p(70, 520), control2: p(214, 498))
        path.addCurve(to: p(842, 58), control1: p(520, 452), control2: p(700, 300))
        path.addCurve(to: p(900, 262), control1: p(872, 92), control2: p(916, 190))
        path.addCurve(to: p(872, 604), control1: p(886, 340), control2: p(874, 480))
        path.addLine(to: p(850, 604))
        path.addCurve(to: p(786, 346), control1: p(848, 500), control2: p(846, 390))
        path.addCurve(to: p(326, 598), control1: p(690, 340), control2: p(530, 590))
        path.addLine(to: p(96, 604))
        path.addCurve(to: p(14, 578), control1: p(52, 604), control2: p(18, 598))
        path.closeSubpath()
    }

    /// The far side of it, seen through the opening.
    private static let lining = CGPath.drawn { path in
        path.move(to: p(322, 446))
        path.addCurve(to: p(842, 58), control1: p(470, 410), control2: p(680, 236))
        path.addCurve(to: p(322, 446), control1: p(700, 300), control2: p(520, 452))
    }

    private static func draw(in context: CGContext) {
        let red = UIColor(red: 0.80, green: 0.03, blue: 0.08, alpha: 1), dark = UIColor(red: 0.36, green: 0, blue: 0.03, alpha: 1)
        context.pour(
            [UIColor(red: 0.86, green: 0.68, blue: 0.53, alpha: 1), UIColor(red: 0.55, green: 0.36, blue: 0.25, alpha: 1)],
            into: lining, from: p(500, 300), to: p(620, 420))
        context.pour(
            [red, UIColor(red: 0.70, green: 0.01, blue: 0.06, alpha: 1), dark], into: upper, from: p(420, 300), to: p(560, 640),
            at: [0, 0.55, 1])
        context.inside(upper) {
            // Patent leather: a hard light from above, its reflection further down, and shade where it turns under.
            let shade = UIColor(red: 0.22, green: 0, blue: 0.02, alpha: 1)
            context.glow(
                shade.withAlphaComponent(0.85), at: p(600, 560), radius: 230, stretch: CGSize(width: 1.35, height: 0.42),
                turned: -0.5)
            context.glow(shade.withAlphaComponent(0.55), at: p(180, 612), radius: 180, stretch: CGSize(width: 1.2, height: 0.24))
            context.glow(
                shade.withAlphaComponent(0.7), at: p(916, 330), radius: 190, stretch: CGSize(width: 0.2, height: 1), turned: 0.06)
            context.setShadow(offset: .zero, blur: 18, color: UIColor(white: 1, alpha: 0.9).cgColor)
            let gleam = UIColor(white: 1, alpha: 0.78)
            context.fill(
                .ribbon(smooth([p(92, 552), p(170, 520), p(262, 497), p(330, 486)]), widths: smooth([1, 11, 13, 1])), gleam)
            context.fill(
                .ribbon(smooth([p(842, 120), p(866, 172), p(872, 232), p(866, 286)]), widths: smooth([1, 11, 10, 1])), gleam)
            context.setShadow(offset: .zero, blur: 22, color: UIColor(red: 1, green: 0.45, blue: 0.45, alpha: 0.9).cgColor)
            let reflection = UIColor(red: 1, green: 0.42, blue: 0.42, alpha: 0.42)
            context.fill(
                .ribbon(smooth([p(430, 500), p(560, 444), p(680, 340), p(762, 236)]), widths: smooth([1, 15, 17, 1])), reflection)
            context.fill(
                .ribbon(smooth([p(858, 340), p(861, 430), p(862, 520), p(862, 590)]), widths: smooth([1, 6, 5, 2])), reflection)
        }
        // The edge along the opening, and the sole.
        context.setLineCap(.round)
        context.stroke(
            .drawn { path in
                path.move(to: p(322, 446))
                path.addCurve(to: p(842, 58), control1: p(520, 452), control2: p(700, 300))
            }, dark, width: 4)
        context.stroke(
            .drawn { path in
                path.move(to: p(786, 347))
                path.addCurve(to: p(326, 597), control1: p(690, 341), control2: p(530, 589))
                path.addLine(to: p(96, 603))
                path.addCurve(to: p(18, 584), control1: p(52, 603), control2: p(22, 598))
            }, UIColor(red: 0.12, green: 0.02, blue: 0.02, alpha: 1), width: 5)
    }

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
}
