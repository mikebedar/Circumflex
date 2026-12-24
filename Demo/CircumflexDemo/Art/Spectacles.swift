import CoreGraphics

/// A pair of tortoiseshell reading glasses, painted in code. You can see through the lenses, so its outline has two holes.
enum Spectacles {
    static let size = CGSize(width: 1240, height: 460)

    static func draw(in context: CGContext) {
        // A tint so faint that it doesn't count as part of the picture when its outline is traced.
        context.setFillColor(rgb(0.45, 0.70, 0.85, 0.06))
        for line in rims { context.addPath(line) }
        context.fillPath()

        context.saveGState()
        context.addPath(frame)
        context.clip()
        tortoiseshell(in: context)
        polish(bridge, within: bridgeArea.subtracting(rimArea), in: context)
        for line in rims { polish(line, within: rimArea, in: context) }
        context.addPath(frame)
        context.setLineWidth(7)
        context.setStrokeColor(rgb(0.12, 0.05, 0.02, 0.6))
        context.strokePath()
        context.restoreGState()
        rivets(in: context)
    }

    // MARK: Shape

    private static let centers = [CGPoint(x: 350, y: 226), CGPoint(x: 890, y: 226)]

    /// The line down the middle of each rim: rounder at the foot than at the top, as reading glasses are.
    private static let rims = centers.map { center in
        let path = CGMutablePath()
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: center.x + x, y: center.y + y) }
        path.move(to: p(0, -186))
        path.addCurve(to: p(214, -34), control1: p(136, -186), control2: p(214, -132))
        path.addCurve(to: p(0, 196), control1: p(214, 100), control2: p(116, 196))
        path.addCurve(to: p(-214, -34), control1: p(-116, 196), control2: p(-214, 100))
        path.addCurve(to: p(0, -186), control1: p(-214, -132), control2: p(-136, -186))
        path.closeSubpath()
        return path
    }

    private static let bridge = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 548, y: 176))
        path.addCurve(to: CGPoint(x: 692, y: 176), control1: CGPoint(x: 582, y: 112), control2: CGPoint(x: 658, y: 112))
        return path
    }()

    private static let rimArea = rims.map { stroked($0, 42) }.reduce(CGPath(rect: .zero, transform: nil)) { $0.union($1) }
    private static let bridgeArea = stroked(bridge, 38)

    /// The rims, the bridge between them, and the ends where the arms are hinged, as one outline.
    private static let frame = {
        var frame = rimArea.union(bridgeArea)
        for (center, side) in zip(centers, [CGFloat(-1), 1]) {
            let end = CGMutablePath()
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: center.x + side * x, y: center.y + y) }
            end.move(to: p(150, -168))
            end.addCurve(to: p(300, -142), control1: p(196, -156), control2: p(276, -162))
            end.addCurve(to: p(300, -84), control1: p(318, -126), control2: p(318, -98))
            end.addCurve(to: p(222, 0), control1: p(258, -58), control2: p(236, -40))
            end.closeSubpath()
            frame = frame.union(end)
        }
        // Whatever strays into a lens is trimmed off.
        return rims.reduce(frame) { $0.subtracting($1.subtracting(rimArea)) }
    }()

    private static func stroked(_ path: CGPath, _ width: CGFloat) -> CGPath {
        path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 1)
    }

    // MARK: Painting

    /// Amber with dark clouds in it, the same ones every time.
    private static func tortoiseshell(in context: CGContext) {
        context.setFillColor(rgb(0.74, 0.42, 0.14))
        context.fill(CGRect(origin: .zero, size: size))
        var seed: UInt64 = 11
        func random() -> CGFloat {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return CGFloat(seed >> 40) / CGFloat(1 << 24)
        }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
        for index in 0..<620 {
            let isPale = index.isMultiple(of: 3), strength = isPale ? 0.30 + random() * 0.35 : 0.45 + random() * 0.45
            let colors = [strength, strength * 0.8, 0].map { isPale ? rgb(0.95, 0.66, 0.27, $0) : rgb(0.15, 0.06, 0.03, $0) }
            guard let cloud = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: [0, 0.6, 1]) else { return }
            context.saveGState()
            context.translateBy(x: random() * size.width, y: random() * size.height)
            context.rotate(by: random() * .pi)
            context.scaleBy(x: 1, y: 0.4 + random() * 0.4)
            context.drawRadialGradient(cloud, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 9 + random() * 26,
                                       options: [])
            context.restoreGState()
        }
    }

    /// Rounds a part of the frame off: darker underneath, and bright along the line where it catches the light.
    private static func polish(_ line: CGPath, within area: CGPath, in context: CGContext) {
        func trace(dx: CGFloat, dy: CGFloat, width: CGFloat, _ color: CGColor) {
            var shift = CGAffineTransform(translationX: dx, y: dy)
            guard let moved = line.copy(using: &shift) else { return }
            context.addPath(moved)
            context.setLineWidth(width)
            context.setStrokeColor(color)
            context.strokePath()
        }
        context.saveGState()
        context.addPath(area)
        context.clip()
        for step in 0..<8 { trace(dx: 4, dy: 16, width: 26 - CGFloat(step) * 3, rgb(0.08, 0.02, 0.01, 0.10)) }
        for step in 0..<8 { trace(dx: -2, dy: -8, width: 17 - CGFloat(step) * 2, rgb(1, 0.92, 0.78, 0.07)) }
        trace(dx: -2, dy: -9, width: 2.6, rgb(1, 0.98, 0.94, 0.6))
        context.restoreGState()
    }

    /// The two pins at each end that hold the hinges.
    private static func rivets(in context: CGContext) {
        for (center, side) in zip(centers, [CGFloat(-1), 1]) {
            for x in [CGFloat(244), 278] {
                let pin = CGRect(x: center.x + side * x - 7, y: center.y - 121, width: 14, height: 14)
                context.setFillColor(rgb(0.20, 0.13, 0.09))
                context.fillEllipse(in: pin.insetBy(dx: -2, dy: -2))
                context.setFillColor(rgb(0.78, 0.77, 0.74))
                context.fillEllipse(in: pin)
                context.setFillColor(rgb(1, 1, 1, 0.9))
                context.fillEllipse(in: CGRect(x: pin.minX + 3, y: pin.minY + 2, width: 6, height: 5))
            }
        }
    }

    private static func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }
}
