import CoreGraphics
import CoreText
import Foundation

/// A Greek jar with an ampersand on it, painted in code.
///
/// It has a waist, a shoulder, a foot and two handles you can see through, which makes it good to run text around. The
/// decoration is worked out on the surface of the jar, as an angle around it and a height, and then wrapped around it.
enum Amphora {
    /// The size it's drawn at. It fills this, with a little room all around.
    static let size = CGSize(width: 760, height: 1180)

    private static let axis: CGFloat = 380, top: CGFloat = 46, height: CGFloat = 1090
    /// How much of the circles around the jar shows, as you look at it from a little above.
    private static let tilt: CGFloat = 0.085

    private static let clay = rgb(0.83, 0.45, 0.24), glaze = rgb(0.105, 0.075, 0.065)

    /// The distance from the axis to the outside at each height, both as fractions of the jar's height.
    private static let profile: [(y: CGFloat, r: CGFloat)] = [
        (0, 0.146), (0.012, 0.150), (0.034, 0.143), (0.050, 0.108), (0.062, 0.090), (0.10, 0.081), (0.16, 0.080), (0.215, 0.088),
        (0.245, 0.103), (0.275, 0.140), (0.31, 0.196), (0.355, 0.246), (0.41, 0.278), (0.47, 0.289), (0.53, 0.284), (0.60, 0.262),
        (0.68, 0.222), (0.76, 0.174), (0.84, 0.124), (0.90, 0.088), (0.932, 0.072), (0.944, 0.074), (0.952, 0.098),
        (0.962, 0.122), (0.985, 0.128), (1, 0.126),
    ]

    static func draw(in context: CGContext) {
        context.saveGState()
        handles(in: context)
        body(in: context)
        mouth(in: context)
        context.restoreGState()
    }

    // MARK: Shape

    /// The profile between its points, as a smooth curve that never overshoots them.
    private static func radius(_ y: CGFloat) -> CGFloat {
        let y = min(max(y, 0), 1), next = max(1, profile.firstIndex { $0.y >= y } ?? profile.count - 1)
        let a = profile[next - 1], b = profile[next], t = (y - a.y) / (b.y - a.y)
        func slope(_ index: Int) -> CGFloat {
            guard index > 0, index < profile.count - 1 else { return 0 }
            let before = (profile[index].r - profile[index - 1].r) / (profile[index].y - profile[index - 1].y)
            let after = (profile[index + 1].r - profile[index].r) / (profile[index + 1].y - profile[index].y)
            return before * after <= 0 ? 0 : 2 * before * after / (before + after)
        }
        let step = b.y - a.y, u = 1 - t
        let above = (1 + 2 * t) * u * u * a.r + t * u * u * step * slope(next - 1)
        let below = t * t * (3 - 2 * t) * b.r - t * t * u * step * slope(next)
        return (above + below) * height
    }

    /// A point on the front of the jar: how far around it is in radians, with 0 facing you, and how far down.
    private static func point(_ angle: CGFloat, _ y: CGFloat) -> CGPoint {
        let r = radius(y)
        return CGPoint(x: axis + r * sin(angle), y: top + y * height + tilt * r * cos(angle))
    }

    private static let outline: CGPath = {
        let path = CGMutablePath(), steps = 400
        path.move(to: point(-.pi / 2, 0))
        for step in 1...steps { path.addLine(to: point(-.pi / 2, CGFloat(step) / CGFloat(steps))) }
        for step in 1...60 { path.addLine(to: point(-.pi / 2 + .pi * CGFloat(step) / 60, 1)) }
        for step in 0...steps { path.addLine(to: point(.pi / 2, 1 - CGFloat(step) / CGFloat(steps))) }
        for step in 1...60 {
            let angle = .pi / 2 + .pi * CGFloat(step) / 60, r = radius(0)
            path.addLine(to: CGPoint(x: axis + r * sin(angle), y: top + tilt * r * cos(angle)))
        }
        path.closeSubpath()
        return path
    }()

    // MARK: Painting

    private static func body(in context: CGContext) {
        context.saveGState()
        context.addPath(outline)
        context.clip()
        context.setFillColor(clay)
        context.fill(CGRect(origin: .zero, size: size))
        decoration(in: context)
        shading(in: context)
        context.restoreGState()
    }

    private static func decoration(in context: CGContext) {
        context.setFillColor(glaze)
        // The black parts: lip, shoulder, the panels either side of the front, the base and the foot.
        band(0, 0.052, in: context)
        band(0.232, 0.262, in: context)
        band(0.897, 1, in: context)
        band(0.335, 0.7475, in: context)
        // The panel, left the color of the clay.
        context.setFillColor(clay)
        let panel: ClosedRange<CGFloat> = -0.86...0.86
        band(0.352, 0.690, from: panel.lowerBound, to: panel.upperBound, in: context)
        context.setFillColor(glaze)

        // The neck: a chain of lozenges between lines.
        band(0.066, 0.070, in: context)
        band(0.214, 0.218, in: context)
        for index in -7...7 {
            let middle = CGFloat(index) * 0.34
            fill([(middle - 0.15, 0.142), (middle, 0.084), (middle + 0.15, 0.142), (middle, 0.200)], in: context)
        }
        context.setFillColor(clay)
        for index in -7...7 {
            let middle = CGFloat(index) * 0.34
            fill([(middle - 0.082, 0.142), (middle, 0.110), (middle + 0.082, 0.142), (middle, 0.174)], in: context)
        }
        context.setFillColor(glaze)
        for index in -7...7 {
            let middle = CGFloat(index) * 0.34
            fill([(middle - 0.034, 0.142), (middle, 0.129), (middle + 0.034, 0.142), (middle, 0.155)], in: context)
        }

        // Tongues on the shoulder.
        for index in -20...20 {
            let middle = CGFloat(index) * 0.115
            fill([(middle - 0.036, 0.270), (middle + 0.036, 0.270), (middle + 0.040, 0.310), (middle + 0.022, 0.324),
                  (middle, 0.328), (middle - 0.022, 0.324), (middle - 0.040, 0.310)], in: context)
        }

        // A Greek key along the top and the foot of the panel.
        key(from: panel.lowerBound + 0.03, to: panel.upperBound - 0.03, 0.360, 0.392, in: context)
        key(from: panel.lowerBound + 0.03, to: panel.upperBound - 0.03, 0.650, 0.682, in: context)
        band(0.3975, 0.4005, from: panel.lowerBound, to: panel.upperBound, in: context)
        band(0.6415, 0.6445, from: panel.lowerBound, to: panel.upperBound, in: context)
        ampersand(in: context)

        // A line around the jar under the panel, and rays rising from the foot.
        context.setFillColor(clay)
        band(0.7215, 0.7270, in: context)
        context.setFillColor(glaze)
        for index in -12...12 {
            let middle = CGFloat(index) * 0.21
            fill([(middle - 0.082, 0.906), (middle, 0.766), (middle + 0.082, 0.906)], in: context)
        }
        context.setFillColor(clay)
        band(0.9595, 0.9625, in: context)
    }

    /// The figure in the panel, where there'd usually be a hero.
    private static func ampersand(in context: CGContext) {
        let font = CTFontCreateWithName("Baskerville-Italic" as CFString, 1000, nil)
        var character: UniChar = 0x26, glyph: CGGlyph = 0
        guard CTFontGetGlyphsForCharacters(font, &character, &glyph, 1),
              let path = CTFontCreatePathForGlyph(font, glyph, nil) else { return }
        let bounds = path.boundingBoxOfPath, tall: CGFloat = 0.200, wide = tall * bounds.width / bounds.height
        // Curves are cut into short lines first, so that they bend around the jar too.
        context.addPath(wrap(path, steps: 14) { p in
            let across = (p.x - bounds.midX) / bounds.width * wide * height
            let y = 0.521 - (p.y - bounds.midY) / bounds.height * tall
            return point(asin(min(max(across / radius(y), -1), 1)), y)
        })
        context.setFillColor(glaze)
        context.fillPath(using: .winding)
    }

    private static func band(_ from: CGFloat, _ to: CGFloat, from left: CGFloat = -.pi / 2, to right: CGFloat = .pi / 2,
                             in context: CGContext) {
        fill([(left, from), (right, from), (right, to), (left, to)], in: context)
    }

    private static func key(from left: CGFloat, to right: CGFloat, _ from: CGFloat, _ to: CGFloat, in context: CGContext) {
        let count = 11, width = (right - left) / CGFloat(count), line = (to - from) / 7
        func box(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, at start: CGFloat) {
            band(from + y0 * line, from + y1 * line, from: start + x0 * width / 8, to: start + x1 * width / 8, in: context)
        }
        for index in 0..<count {
            let start = left + CGFloat(index) * width
            box(0, 0, 1.15, 7, at: start)
            box(0, 0, 7, 1, at: start)
            box(5.85, 0, 7, 5, at: start)
            box(2.7, 4, 7, 5, at: start)
            box(2.7, 2, 3.85, 5, at: start)
            box(0, 6, 8, 7, at: start)
        }
    }

    /// Fills a shape given by points on the jar.
    private static func fill(_ points: [(CGFloat, CGFloat)], in context: CGContext) {
        let path = CGMutablePath()
        for (index, a) in points.enumerated() {
            let b = points[(index + 1) % points.count], steps = max(1, Int(abs(b.0 - a.0) / 0.04), Int(abs(b.1 - a.1) / 0.004))
            for step in 0..<steps {
                let t = CGFloat(step) / CGFloat(steps), p = point(a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t)
                if path.isEmpty { path.move(to: p) } else { path.addLine(to: p) }
            }
        }
        path.closeSubpath()
        context.addPath(path)
        context.fillPath()
    }

    private static func wrap(_ path: CGPath, steps: Int, _ place: (CGPoint) -> CGPoint) -> CGPath {
        let result = CGMutablePath()
        var last = CGPoint.zero
        path.applyWithBlock { pointer in
            let element = pointer.pointee, points = element.points
            func add(to end: CGPoint, _ curve: (CGFloat) -> CGPoint) {
                for step in 1...steps { result.addLine(to: place(curve(CGFloat(step) / CGFloat(steps)))) }
                last = end
            }
            switch element.type {
            case .moveToPoint: last = points[0]; result.move(to: place(last))
            case .addLineToPoint:
                let a = last, b = points[0]
                add(to: b) { t in CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
            case .addQuadCurveToPoint:
                let a = last, c = points[0], b = points[1]
                add(to: b) { t in
                    let u = 1 - t
                    return CGPoint(x: u * u * a.x + 2 * u * t * c.x + t * t * b.x, y: u * u * a.y + 2 * u * t * c.y + t * t * b.y)
                }
            case .addCurveToPoint:
                let a = last, c = points[0], d = points[1], b = points[2]
                add(to: b) { t in
                    let u = 1 - t, p = u * u * u, q = 3 * u * u * t, r = 3 * u * t * t, s = t * t * t
                    return CGPoint(x: p * a.x + q * c.x + r * d.x + s * b.x, y: p * a.y + q * c.y + r * d.y + s * b.y)
                }
            case .closeSubpath: result.closeSubpath()
            @unknown default: break
            }
        }
        return result
    }

    // MARK: Light

    /// Light from the upper left: the far side falls away into shadow, and the glaze catches a highlight.
    private static func shading(in context: CGContext) {
        let shades: [(CGFloat, CGFloat)] = [(0, 0.62), (0.10, 0.30), (0.24, 0.03), (0.38, 0), (0.62, 0.16), (0.84, 0.50),
                                            (0.95, 0.70), (1, 0.58)]
        let shade = gradient(shades.map { ($0, rgb(0.05, 0.02, 0.02, $1)) })
        let glow = gradient([(0.12, rgb(1, 0.93, 0.82, 0)), (0.27, rgb(1, 0.93, 0.82, 0.22)), (0.44, rgb(1, 0.93, 0.82, 0))])
        // Each row of the jar has its own width, so each has its own slice of the gradient.
        for row in 0..<Int(size.height) {
            let y = (CGFloat(row) - top) / height, r = radius(y)
            context.saveGState()
            context.clip(to: CGRect(x: 0, y: CGFloat(row), width: size.width, height: 1))
            for gradient in [shade, glow] {
                context.drawLinearGradient(gradient, start: CGPoint(x: axis - r, y: 0), end: CGPoint(x: axis + r, y: 0),
                                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            context.restoreGState()
        }
        // The shine, soft at the edges because it's drawn many times over, a little narrower each time.
        let shines: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (-0.62, 0.300, 0.66, 0.115, 0.050), (-0.60, 0.078, 0.205, 0.10, 0.045),
            (-0.60, 0.004, 0.036, 0.20, 0.022), (0.98, 0.36, 0.62, 0.05, 0.016),
        ]
        for (angle, from, to, width, strength) in shines {
            for step in 0..<12 {
                let t = CGFloat(step) / 12, w = width * (1 - t), inset = (to - from) * 0.30 * t
                context.setFillColor(rgb(1, 0.97, 0.92, strength))
                context.addPath(streak(angle, from + inset, to - inset, w))
                context.fillPath()
            }
        }
        // Darker where the lip overhangs the neck, and where the jar meets its foot.
        for (from, to) in [(0.052, 0.100), (0.932, 0.952)] as [(CGFloat, CGFloat)] {
            for step in 0..<10 {
                context.setFillColor(rgb(0.04, 0.02, 0.02, 0.075))
                band(from, from + (to - from) * (1 - CGFloat(step) / 10), in: context)
            }
        }
    }

    private static func streak(_ angle: CGFloat, _ from: CGFloat, _ to: CGFloat, _ width: CGFloat) -> CGPath {
        let path = CGMutablePath(), steps = 40
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps), p = point(angle - width * sin(t * .pi).squareRoot(), from + (to - from) * t)
            if step == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        for step in 0...steps {
            let t = 1 - CGFloat(step) / CGFloat(steps)
            path.addLine(to: point(angle + width * sin(t * .pi).squareRoot(), from + (to - from) * t))
        }
        path.closeSubpath()
        return path
    }

    /// The inside of the lip, which you can see because you're looking from a little above.
    private static func mouth(in context: CGContext) {
        let outer = radius(0) * 0.985, inner = radius(0) * 0.80, middle = top
        func ring(_ r: CGFloat) -> CGRect { CGRect(x: axis - r, y: middle - r * tilt, width: 2 * r, height: 2 * r * tilt) }
        context.setFillColor(rgb(0.20, 0.145, 0.125))
        context.fillEllipse(in: ring(outer))
        context.setFillColor(rgb(0.03, 0.02, 0.02))
        context.fillEllipse(in: ring(inner))
        context.saveGState()
        context.addEllipse(in: ring(inner))
        context.clip()
        context.setFillColor(rgb(0.42, 0.21, 0.12, 0.55))
        context.fillEllipse(in: ring(inner).offsetBy(dx: 0, dy: inner * tilt * 1.15))
        context.restoreGState()
        context.setStrokeColor(rgb(1, 0.95, 0.88, 0.25))
        context.setLineWidth(1.5)
        context.addArc(center: CGPoint(x: axis, y: middle / tilt), radius: outer - 1,
                       startAngle: 0.70 * .pi, endAngle: 0.95 * .pi, clockwise: false)
        let arc = context.path
        context.beginPath()
        if let arc {
            var squash = CGAffineTransform(scaleX: 1, y: tilt)
            if let flat = arc.copy(using: &squash) { context.addPath(flat); context.strokePath() }
        }
    }

    /// Two loops from under the lip to the shoulder, each a tube lit from the upper left.
    private static func handles(in context: CGContext) {
        for side in [-1, 1] as [CGFloat] {
            func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: axis + side * x * height, y: top + y * height) }
            let path = CGMutablePath()
            path.move(to: at(0.070, 0.086))
            path.addCurve(to: at(0.198, 0.150), control1: at(0.120, 0.056), control2: at(0.186, 0.082))
            path.addCurve(to: at(0.176, 0.325), control1: at(0.208, 0.212), control2: at(0.196, 0.270))
            context.setLineCap(.butt)
            let strokes: [(CGFloat, CGFloat, CGColor)] = [
                (37, 0, rgb(0.055, 0.035, 0.03)), (31, -1.5, glaze), (22, -4, rgb(0.17, 0.12, 0.10)),
                (12, -6.5, rgb(0.27, 0.20, 0.17)), (5, -8.5, rgb(0.52, 0.43, 0.38, 0.75)),
            ]
            for (width, shift, color) in strokes {
                context.saveGState()
                context.translateBy(x: shift, y: shift * 0.5)
                context.setStrokeColor(color)
                context.setLineWidth(width)
                context.addPath(path)
                context.strokePath()
                context.restoreGState()
            }
        }
    }

    private static func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }

    private static func gradient(_ stops: [(CGFloat, CGColor)]) -> CGGradient {
        let colors = stops.map(\.1) as CFArray
        return CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: stops.map(\.0))!
    }
}
