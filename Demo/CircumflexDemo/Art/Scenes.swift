import CoreGraphics
import Circumflex

/// Two pears and a leaf that one of them has lost: a picture in three pieces, with nothing behind them.
enum FallenPears {
    static let size = CGSize(width: 1000, height: 1240)

    static func draw(in context: CGContext) {
        place(at: CGPoint(x: 726, y: 392), turned: 0.09, scale: 0.74, in: context) { Pear.draw(in: $0) }
        place(at: CGPoint(x: 300, y: 985), turned: -1.32, scale: 0.56, in: context) { Pear.draw(in: $0, withLeaf: false) }
        context.saveGState()
        context.translateBy(x: 830, y: 1080)
        context.rotate(by: 0.62)
        context.translateBy(x: -490, y: -115)
        Pear.leaf(in: context)
        context.restoreGState()
    }

    private static func place(at center: CGPoint, turned angle: CGFloat, scale: CGFloat, in context: CGContext,
                              _ draw: (CGContext) -> Void) {
        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.rotate(by: angle)
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -Pear.size.width / 2, y: -Pear.size.height / 2)
        draw(context)
        context.restoreGState()
    }
}

/// The jar on a shelf against a blue wall. Nothing in the picture says where the jar stops, so somebody has to cut it out.
enum JarOnShelf {
    static let size = CGSize(width: 920, height: 1340)

    /// Where the scissors went: straight cuts, and none of them too close.
    static let cut = {
        let path = CGMutablePath()
        path.addLines(between: [
            (252, 78), (464, 36), (676, 66), (716, 178), (756, 226), (764, 352), (730, 462), (836, 604), (822, 786), (702, 1012),
            (590, 1142), (660, 1204), (622, 1276), (326, 1292), (256, 1212), (330, 1138), (210, 1006), (98, 792), (88, 598),
            (190, 466), (152, 356), (164, 222), (212, 172),
        ].map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        return UnitPath(path, in: CGRect(origin: .zero, size: size))
    }()

    static func draw(in context: CGContext) {
        let shelf: CGFloat = 1190
        let (above, below) = CGRect(origin: .zero, size: size).divided(atDistance: shelf, from: .minYEdge)
        wash(from: rgb(0.36, 0.52, 0.56), to: rgb(0.21, 0.34, 0.39), above, in: context)
        wash(from: rgb(0.66, 0.55, 0.42), to: rgb(0.44, 0.34, 0.24), below, in: context)
        // Its shadow, on the wall and on the shelf.
        for step in 0..<36 {
            let spread = CGFloat(step) * 3
            context.setFillColor(rgb(0.05, 0.08, 0.10, 0.013))
            context.fillEllipse(in: CGRect(x: 250 - spread, y: 330 - spread, width: 590 + 2 * spread, height: 780 + 2 * spread))
            context.setFillColor(rgb(0.08, 0.05, 0.03, 0.022))
            context.fillEllipse(in: CGRect(x: 320 - spread, y: 1208 - spread / 4,
                                           width: 420 + 2 * spread, height: 52 + spread / 2))
        }
        context.saveGState()
        context.translateBy(x: 80, y: 74)
        Amphora.draw(in: context)
        context.restoreGState()
    }

    private static func wash(from: CGColor, to: CGColor, _ rect: CGRect, in context: CGContext) {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let gradient = CGGradient(colorsSpace: space, colors: [from, to] as CFArray, locations: [0, 1]) else { return }
        context.saveGState()
        context.clip(to: rect)
        context.drawLinearGradient(gradient, start: rect.origin, end: CGPoint(x: rect.minX, y: rect.maxY), options: [])
        context.restoreGState()
    }

    private static func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }
}
