import UIKit

/// The first Atlantic cable, cut through and painted in code: seven copper wires in gutta-percha, with tarred hemp around that,
/// and eighteen strands of iron wire on the outside.
enum Cable {
    static let image = UIImage.drawn("A piece of the first Atlantic cable, cut through", CGSize(width: 600, height: 600)) {
        $0.translateBy(x: 300, y: 300)
        draw(in: $0)
    }

    private static let iron = [UIColor(white: 0.80, alpha: 1), UIColor(white: 0.46, alpha: 1), UIColor(white: 0.20, alpha: 1)]
    private static let copper = [
        UIColor(red: 1.00, green: 0.80, blue: 0.62, alpha: 1), UIColor(red: 0.80, green: 0.43, blue: 0.22, alpha: 1),
        UIColor(red: 0.42, green: 0.17, blue: 0.07, alpha: 1),
    ]

    private static func draw(in context: CGContext) {
        // Tar holds the strands together.
        context.fill(disc(294), UIColor(red: 0.10, green: 0.08, blue: 0.07, alpha: 1))
        for strand in 0..<18 {
            let angle = CGFloat(strand) / 18 * 2 * .pi
            wires(at: CGPoint(x: cos(angle) * 248, y: sin(angle) * 248), size: 14, turned: angle, iron, in: context)
        }
        hemp(in: context)
        let percha = [UIColor(red: 0.36, green: 0.22, blue: 0.14, alpha: 1), UIColor(red: 0.17, green: 0.09, blue: 0.06, alpha: 1)]
        context.pour(percha, into: disc(146), from: CGPoint(x: -100, y: -100), to: CGPoint(x: 90, y: 100))
        context.glow(UIColor(white: 1, alpha: 0.16), at: CGPoint(x: -58, y: -72), radius: 78)
        wires(at: .zero, size: 20, turned: 0.3, copper, in: context)
    }

    /// Seven wires: one in the middle, and six around it.
    private static func wires(at center: CGPoint, size: CGFloat, turned angle: CGFloat, _ colors: [UIColor],
                              in context: CGContext) {
        for wire in 0..<7 {
            let angle = angle + CGFloat(wire) / 6 * 2 * .pi, way = wire == 6 ? 0 : 2 * size
            let middle = CGPoint(x: center.x + cos(angle) * way, y: center.y + sin(angle) * way)
            context.pour(colors, into: disc(size - 0.6, at: middle),
                         from: CGPoint(x: middle.x - size * 0.7, y: middle.y - size * 0.8),
                         to: CGPoint(x: middle.x + size * 0.7, y: middle.y + size * 0.9))
        }
    }

    /// Fibers that go around, some of them paler than others.
    private static func hemp(in context: CGContext) {
        context.fill(disc(204), UIColor(red: 0.30, green: 0.20, blue: 0.11, alpha: 1))
        var seed: UInt64 = 5
        func random(_ range: ClosedRange<CGFloat>) -> CGFloat {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return range.lowerBound + (range.upperBound - range.lowerBound) * CGFloat(seed >> 40) / CGFloat(1 << 24)
        }
        for _ in 0..<1400 {
            let fiber = CGMutablePath(), start = random(0...2 * .pi), shade = random(0...1)
            fiber.addArc(center: .zero, radius: random(148...202), startAngle: start, endAngle: start + random(0.05...0.32),
                         clockwise: false)
            let color = UIColor(red: 0.26 + 0.42 * shade, green: 0.17 + 0.33 * shade, blue: 0.09 + 0.20 * shade, alpha: 0.6)
            context.stroke(fiber, color, width: 1.6)
        }
    }

    private static func disc(_ radius: CGFloat, at center: CGPoint = .zero) -> CGPath {
        .oval(CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
    }
}
