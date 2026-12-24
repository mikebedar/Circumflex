import UIKit

/// A violin from the front, in millimeters.
enum Violin {
    static let size = CGSize(width: 232, height: 610)
    static let image = UIImage.drawn("A violin", CGSize(width: size.width * 3, height: size.height * 3)) { context in
        context.scaleBy(x: 3, y: 3)
        context.translateBy(x: size.width / 2, y: 246)
        draw(in: context)
    }

    /// The middle of the top edge of the body is at the origin.
    private static func draw(in context: CGContext) {
        let shade = UIColor(red: 0.24, green: 0.08, blue: 0.03, alpha: 1)
        let ebony = UIColor(red: 0.09, green: 0.075, blue: 0.07, alpha: 1)
        let body = CGPath.drawn { path in
            path.addPath(half)
            path.addPath(half.mirrored(about: 0))
        }
        neck(in: context, ebony: ebony)
        context.pour(
            [UIColor(red: 0.80, green: 0.42, blue: 0.15, alpha: 1), UIColor(red: 0.62, green: 0.25, blue: 0.08, alpha: 1)],
            into: body, from: .zero, to: p(0, 356))
        context.inside(body) {
            // Spruce, straight in the grain and finest in the middle.
            var chance = Chance(5)
            var x: CGFloat = -106
            while x < 106 {
                context.setStrokeColor(shade.withAlphaComponent(chance.next(0.03...0.17)).cgColor)
                context.setLineWidth(chance.next(0.25...0.7))
                context.move(to: p(x, -2))
                context.addLine(to: p(x + chance.next(-0.6...0.6), 358))
                context.strokePath()
                x += 0.9 + abs(x) / 90 + chance.next(0...0.5)
            }
            let light = UIColor(red: 1, green: 0.74, blue: 0.36, alpha: 0.62)
            context.glow(light, at: p(0, 62), radius: 62, stretch: CGSize(width: 1, height: 0.86))
            context.glow(light, at: p(0, 190), radius: 60, stretch: CGSize(width: 0.72, height: 1.5))
            context.glow(light, at: p(0, 286), radius: 78, stretch: CGSize(width: 1, height: 0.72))
            // Darker toward the edge, where the arch turns away from the light.
            for width in stride(from: 58.0, through: 6, by: -2) {
                context.stroke(body, shade.withAlphaComponent(0.024), width: width)
            }
            // The purfling, a thin line let into the wood along the edge.
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            context.stroke(body, shade.withAlphaComponent(0.9), width: 9.2)
            context.setBlendMode(.clear)
            context.stroke(body, .black, width: 7.6)
            context.endTransparencyLayer()
            context.glow(UIColor(white: 1, alpha: 0.34), at: p(-58, 52), radius: 30, stretch: CGSize(width: 0.42, height: 1.2),
                         turned: 0.5)
            context.glow(UIColor(white: 1, alpha: 0.26), at: p(-78, 284), radius: 40, stretch: CGSize(width: 0.32, height: 1.2),
                         turned: -0.12)
        }
        context.stroke(body, shade, width: 1.1)
        for path in [hole, hole.mirrored(about: 0)] {
            context.fill(path, UIColor(red: 0.10, green: 0.04, blue: 0.02, alpha: 1))
        }
        fittings(in: context, ebony: ebony)
    }

    /// The right half of the outline, from the neck down.
    private static let half = CGPath.drawn { path in
        path.move(to: p(0, 0))
        path.addCurve(to: p(84, 66), control1: p(46, -3), control2: p(84, 20))
        path.addCurve(to: p(79, 127), control1: p(84, 94), control2: p(66, 104))
        path.addLine(to: p(76.5, 130))
        path.addCurve(to: p(55, 172), control1: p(62, 134), control2: p(55, 150))
        path.addCurve(to: p(93.5, 218), control1: p(55, 198), control2: p(67, 216))
        path.addLine(to: p(95.5, 221.5))
        path.addCurve(to: p(104, 287), control1: p(83, 236), control2: p(104, 252))
        path.addCurve(to: p(0, 356), control1: p(104, 338), control2: p(56, 357))
        path.closeSubpath()
    }

    /// The sound hole on the left, which is an f. The one on the right is its reflection.
    private static let hole = CGPath.drawn { path in
        let spine = smooth([
            p(-26, 171), p(-26.5, 164.5), p(-32, 163), p(-36.5, 172), p(-40, 197), p(-43.5, 222), p(-48.5, 231), p(-54, 229),
            p(-54, 223),
        ])
        let widths = smooth([1.4, 1.2, 1.6, 3.4, 4.8, 3.4, 1.6, 1.2, 1.4])
        path.addPath(.ribbon(spine, widths: widths))
        path.addEllipse(in: CGRect(x: -29.2, y: 168.2, width: 6.4, height: 6.4))
        path.addEllipse(in: CGRect(x: -58, y: 217.6, width: 8.2, height: 8.2))
    }

    private static func neck(in context: CGContext, ebony: UIColor) {
        let wood = [
            UIColor(red: 0.50, green: 0.20, blue: 0.07, alpha: 1), UIColor(red: 0.84, green: 0.50, blue: 0.21, alpha: 1),
            UIColor(red: 0.44, green: 0.16, blue: 0.05, alpha: 1),
        ]
        for (y, side) in [(-151, 1), (-163, -1), (-178, 1), (-190, -1)] as [(CGFloat, CGFloat)] {
            context.stroke(.drawn { $0.addLines(between: [p(0, y), p(side * 24, y + 1)]) }, ebony, width: 3.4)
            context.fill(.oval(CGRect(x: side * 29 - 8.5, y: y - 5.6, width: 17, height: 13)), ebony)
            context.glow(UIColor(white: 1, alpha: 0.35), at: p(side * 27, y - 1), radius: 5)
        }
        let head = CGPath.drawn { path in
            path.move(to: p(-12, -128))
            path.addCurve(to: p(-9, -198), control1: p(-13, -150), control2: p(-9, -180))
            path.addCurve(to: p(-20, -214), control1: p(-13, -200), control2: p(-20, -204))
            path.addCurve(to: p(0, -240), control1: p(-20, -230), control2: p(-12, -240))
            path.addCurve(to: p(20, -214), control1: p(12, -240), control2: p(20, -230))
            path.addCurve(to: p(9, -198), control1: p(20, -204), control2: p(13, -200))
            path.addCurve(to: p(12, -128), control1: p(9, -180), control2: p(13, -150))
            path.closeSubpath()
        }
        context.pour(wood, into: head, from: p(-16, 0), to: p(16, 0))
        context.inside(head) {
            // The turns of the scroll, seen from the edge: two grooves over the top with a ridge between them.
            for side in [-1, 1] as [CGFloat] {
                let groove = smooth([
                    p(side * 6, -198), p(side * 8.5, -206), p(side * 9, -218), p(side * 7, -229), p(side * 4, -238),
                ])
                context.fill(.ribbon(groove, widths: smooth([0.5, 4, 5, 4, 0.5])),
                             UIColor(red: 0.26, green: 0.09, blue: 0.03, alpha: 0.55))
                context.glow(UIColor(red: 0.2, green: 0.06, blue: 0.02, alpha: 0.8), at: p(side * 20, -209), radius: 9)
            }
            context.fill(
                .rounded(CGRect(x: -5.5, y: -197, width: 11, height: 66), 5),
                UIColor(red: 0.17, green: 0.06, blue: 0.03, alpha: 0.9))
            context.glow(
                UIColor(red: 1, green: 0.86, blue: 0.6, alpha: 0.7), at: p(0, -222), radius: 14,
                stretch: CGSize(width: 0.2, height: 1))
        }
        context.stroke(head, UIColor(red: 0.26, green: 0.09, blue: 0.03, alpha: 1), width: 0.9)
        let stem = CGPath.drawn { $0.addLines(between: [p(-13, -130), p(13, -130), p(17, 6), p(-17, 6)]) }
        context.pour(wood, into: stem, from: p(-16, 0), to: p(16, 0))
    }

    private static func fittings(in context: CGContext, ebony: UIColor) {
        let sheen = [
            UIColor(white: 0.05, alpha: 1), UIColor(white: 0.30, alpha: 1), UIColor(white: 0.10, alpha: 1),
            UIColor(white: 0.04, alpha: 1),
        ]
        let board = CGPath.drawn { path in
            path.move(to: p(-12, -131))
            path.addLine(to: p(12, -131))
            path.addLine(to: p(21, 139))
            path.addQuadCurve(to: p(-21, 139), control: p(0, 143))
            path.closeSubpath()
        }
        context.pour(sheen, into: board, from: p(-20, 0), to: p(20, 0), at: [0, 0.36, 0.7, 1])
        let tail = CGPath.drawn { path in
            path.move(to: p(-21, 246))
            path.addQuadCurve(to: p(21, 246), control: p(0, 238))
            path.addCurve(to: p(9, 344), control1: p(20, 290), control2: p(13, 320))
            path.addQuadCurve(to: p(-9, 344), control: p(0, 350))
            path.addCurve(to: p(-21, 246), control1: p(-13, 320), control2: p(-20, 290))
        }
        context.pour(sheen, into: tail, from: p(-20, 0), to: p(20, 0), at: [0, 0.36, 0.7, 1])
        context.fill(CGPath(rect: CGRect(x: -14, y: 351, width: 28, height: 6), transform: nil), ebony)
        // The bridge stands between the notches of the sound holes.
        let bridge = CGPath.drawn { path in
            path.move(to: p(-21, 199))
            path.addCurve(to: p(-17, 190.5), control1: p(-21, 195), control2: p(-20, 192))
            path.addQuadCurve(to: p(17, 190.5), control: p(0, 184))
            path.addCurve(to: p(21, 199), control1: p(20, 192), control2: p(21, 195))
            path.addLine(to: p(12, 199))
            path.addQuadCurve(to: p(-12, 199), control: p(0, 194.5))
            path.closeSubpath()
        }
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: 5), blur: 7, color: UIColor(white: 0, alpha: 0.5).cgColor)
        context.fill(bridge, UIColor(red: 0.90, green: 0.72, blue: 0.46, alpha: 1))
        context.restoreGState()
        context.stroke(bridge, UIColor(red: 0.42, green: 0.23, blue: 0.09, alpha: 1), width: 0.7)
        for string in 0..<4 {
            let across = CGFloat(string) - 1.5
            context.stroke(
                .drawn { $0.addLines(between: [p(across * 5.4, -131), p(across * 10.6, 188), p(across * 9, 248)]) },
                UIColor(red: 0.93, green: 0.88, blue: 0.78, alpha: 0.95), width: 0.55 + 0.17 * CGFloat(3 - string))
        }
    }

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
}
