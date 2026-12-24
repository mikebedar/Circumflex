import CoreGraphics

/// A ripe pear with a leaf on its stalk, painted in code. It's bright enough to show up on black as well as on white.
enum Pear {
    static let size = CGSize(width: 700, height: 1000)

    static func draw(in context: CGContext, withLeaf hasLeaf: Bool = true) {
        stalk(in: context)
        body(in: context)
        if hasLeaf { leaf(in: context) }
    }

    private static func body(in context: CGContext) {
        let outline = CGMutablePath()
        outline.move(to: p(342, 212))
        outline.addCurve(to: p(441, 338), control1: p(398, 200), control2: p(436, 254))
        outline.addCurve(to: p(640, 702), control1: p(448, 470), control2: p(638, 520))
        outline.addCurve(to: p(424, 966), control1: p(642, 868), control2: p(540, 978))
        outline.addCurve(to: p(338, 958), control1: p(392, 963), control2: p(370, 956))
        outline.addCurve(to: p(58, 700), control1: p(178, 992), control2: p(58, 868))
        outline.addCurve(to: p(250, 330), control1: p(58, 520), control2: p(238, 470))
        outline.addCurve(to: p(342, 212), control1: p(256, 250), control2: p(292, 206))
        outline.closeSubpath()

        context.saveGState()
        context.addPath(outline)
        context.clip()
        context.setFillColor(rgb(0.80, 0.74, 0.24))
        context.fill(CGRect(origin: .zero, size: size))
        // Greener at the neck, blushed on the side that faced the sun, and shaded away from the light.
        glow(at: p(345, 260), 0, 330, rgb(0.55, 0.66, 0.20, 0.75), rgb(0.55, 0.66, 0.20, 0), in: context)
        glow(at: p(548, 640), 0, 300, rgb(0.86, 0.34, 0.14, 0.62), rgb(0.86, 0.34, 0.14, 0), in: context)
        speckles(in: context)
        glow(at: p(275, 590), 190, 480, rgb(0.24, 0.16, 0.02, 0), rgb(0.24, 0.14, 0.02, 0.80), in: context)
        glow(at: p(330, 1010), 0, 260, rgb(0.24, 0.14, 0.02, 0.50), rgb(0.24, 0.14, 0.02, 0), in: context)
        glow(at: p(348, 205), 0, 70, rgb(0.24, 0.16, 0.02, 0.70), rgb(0.24, 0.16, 0.02, 0), in: context)
        glow(at: p(205, 610), 0, 170, rgb(1, 0.98, 0.78, 0.60), rgb(1, 0.98, 0.78, 0), in: context)
        glow(at: p(302, 330), 0, 62, rgb(1, 0.98, 0.80, 0.40), rgb(1, 0.98, 0.80, 0), in: context)
        context.restoreGState()
    }

    /// The same speckles every time, thicker toward the neck.
    private static func speckles(in context: CGContext) {
        var seed: UInt64 = 7
        func random() -> CGFloat {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return CGFloat(seed >> 40) / CGFloat(1 << 24)
        }
        for _ in 0..<900 {
            let x = random() * size.width, y = 210 + random() * random() * 780, r = 0.9 + random() * 1.9
            context.setFillColor(rgb(0.38, 0.27, 0.06, 0.16 + random() * 0.26))
            context.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        }
    }

    private static func stalk(in context: CGContext) {
        let path = CGMutablePath()
        path.move(to: p(333, 232))
        path.addCurve(to: p(372, 60), control1: p(334, 170), control2: p(350, 108))
        path.addCurve(to: p(398, 66), control1: p(380, 50), control2: p(396, 54))
        path.addCurve(to: p(357, 232), control1: p(372, 116), control2: p(358, 172))
        path.closeSubpath()
        context.setFillColor(rgb(0.36, 0.24, 0.11))
        context.addPath(path)
        context.fillPath()
        context.saveGState()
        context.addPath(path)
        context.clip()
        context.setStrokeColor(rgb(0.72, 0.56, 0.32, 0.75))
        context.setLineWidth(7)
        context.move(to: p(338, 232))
        context.addCurve(to: p(378, 62), control1: p(339, 170), control2: p(354, 110))
        context.strokePath()
        context.restoreGState()
    }

    static func leaf(in context: CGContext) {
        let base = p(362, 142), tip = p(618, 92)
        let outline = CGMutablePath()
        outline.move(to: base)
        outline.addCurve(to: tip, control1: p(410, 38), control2: p(536, 22))
        outline.addCurve(to: base, control1: p(566, 170), control2: p(440, 204))
        outline.closeSubpath()
        context.saveGState()
        context.addPath(outline)
        context.clip()
        context.setFillColor(rgb(0.29, 0.47, 0.17))
        context.fill(CGRect(origin: .zero, size: size))
        glow(at: p(470, 60), 0, 150, rgb(0.62, 0.76, 0.34, 0.85), rgb(0.62, 0.76, 0.34, 0), in: context)
        glow(at: p(500, 190), 0, 110, rgb(0.08, 0.20, 0.06, 0.65), rgb(0.08, 0.20, 0.06, 0), in: context)
        // The middle rib, and veins on either side of it.
        context.setStrokeColor(rgb(0.80, 0.88, 0.58, 0.70))
        context.setLineWidth(4)
        context.move(to: base)
        context.addQuadCurve(to: tip, control: p(480, 94))
        context.strokePath()
        context.setLineWidth(1.6)
        for step in 1...6 {
            let t = CGFloat(step) / 7.5, u = 1 - t
            let x = u * u * base.x + 2 * u * t * 480 + t * t * tip.x, y = u * u * base.y + 2 * u * t * 94 + t * t * tip.y
            context.move(to: p(x, y))
            context.addQuadCurve(to: p(x + 52, y - 60), control: p(x + 34, y - 22))
            context.move(to: p(x, y))
            context.addQuadCurve(to: p(x + 66, y + 50), control: p(x + 40, y + 12))
        }
        context.strokePath()
        context.restoreGState()
    }

    /// A round gradient from one color to another, for light and shade.
    private static func glow(at center: CGPoint, _ inner: CGFloat, _ outer: CGFloat, _ from: CGColor, _ to: CGColor,
                             in context: CGContext) {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let gradient = CGGradient(colorsSpace: space, colors: [from, to] as CFArray, locations: [0, 1]) else { return }
        context.drawRadialGradient(gradient, startCenter: center, startRadius: inner, endCenter: center, endRadius: outer,
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private static func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }
}
