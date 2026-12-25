import CoreText
import Circumflex
import UIKit

/// What pictures are drawn with. None of it needs the main thread.
nonisolated extension CGContext {
    /// Fills a shape with colors that change from one point to another.
    func pour(_ colors: [UIColor], into path: CGPath, from a: CGPoint, to b: CGPoint, at stops: [CGFloat]? = nil) {
        inside(path) {
            drawLinearGradient(.through(colors, at: stops), start: a, end: b,
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
    }

    /// Soft light or shade, strongest in the middle and gone at the edge. It can be longer one way than the other.
    func glow(_ color: UIColor, at center: CGPoint, radius: CGFloat, stretch: CGSize = CGSize(width: 1, height: 1),
              turned angle: CGFloat = 0) {
        saveGState()
        translateBy(x: center.x, y: center.y)
        rotate(by: angle)
        scaleBy(x: stretch.width, y: stretch.height)
        drawRadialGradient(.through([color, color.withAlphaComponent(0)]), startCenter: .zero, startRadius: 0,
                           endCenter: .zero, endRadius: radius, options: [])
        restoreGState()
    }

    func inside(_ path: CGPath, _ draw: () -> Void) {
        saveGState()
        addPath(path)
        clip()
        draw()
        restoreGState()
    }

    func fill(_ path: CGPath, _ color: UIColor) {
        setFillColor(color.cgColor)
        addPath(path)
        fillPath()
    }

    func stroke(_ path: CGPath, _ color: UIColor, width: CGFloat) {
        setStrokeColor(color.cgColor)
        setLineWidth(width)
        addPath(path)
        strokePath()
    }
}

nonisolated extension CGGradient {
    static func through(_ colors: [UIColor], at stops: [CGFloat]? = nil) -> CGGradient {
        let space = CGColorSpace(name: CGColorSpace.sRGB)
        return CGGradient(colorsSpace: space, colors: colors.map(\.cgColor) as CFArray, locations: stops)!
    }
}

nonisolated extension CGPath {
    static func oval(_ box: CGRect) -> CGPath { CGPath(ellipseIn: box, transform: nil) }

    static func rounded(_ box: CGRect, _ radius: CGFloat) -> CGPath {
        CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }

    /// Lines or curves, written down as they'd be drawn.
    static func drawn(_ draw: (CGMutablePath) -> Void) -> CGPath {
        let path = CGMutablePath()
        draw(path)
        return path
    }

    /// A shape with a spine: as wide at every point along it as it should be.
    static func ribbon(_ spine: [CGPoint], widths: [CGFloat]) -> CGPath {
        let sides = spine.indices.map { index -> (CGPoint, CGPoint) in
            let a = spine[max(index - 1, 0)], b = spine[min(index + 1, spine.count - 1)]
            let length = max(hypot(b.x - a.x, b.y - a.y), 1e-6)
            let across = CGVector(dx: -(b.y - a.y) / length * widths[index] / 2, dy: (b.x - a.x) / length * widths[index] / 2)
            let p = spine[index]
            return (CGPoint(x: p.x + across.dx, y: p.y + across.dy), CGPoint(x: p.x - across.dx, y: p.y - across.dy))
        }
        return .drawn { path in
            path.addLines(between: sides.map(\.0) + sides.reversed().map(\.1))
            path.closeSubpath()
        }
    }

    /// The same shape on the other side of a vertical line.
    func mirrored(about x: CGFloat) -> CGPath {
        var mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 2 * x, ty: 0)
        return copy(using: &mirror)!
    }
}

/// A smooth curve through some values, `count` of them for each step from one to the next.
nonisolated func smooth(_ values: [CGFloat], count: Int = 12) -> [CGFloat] {
    (0..<(values.count - 1) * count + 1).map { step in
        let index = min(step / count, values.count - 2), t = CGFloat(step) / CGFloat(count) - CGFloat(index)
        let p0 = values[max(index - 1, 0)], p1 = values[index]
        let p2 = values[index + 1], p3 = values[min(index + 2, values.count - 1)]
        return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t)
    }
}

nonisolated func smooth(_ points: [CGPoint], count: Int = 12) -> [CGPoint] {
    zip(smooth(points.map(\.x), count: count), smooth(points.map(\.y), count: count)).map { CGPoint(x: $0, y: $1) }
}

/// Numbers that look random and are the same every time.
struct Chance {
    private var state: UInt64

    init(_ seed: UInt64) { state = seed }

    mutating func next(_ range: ClosedRange<CGFloat> = 0...1) -> CGFloat {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return range.lowerBound + (range.upperBound - range.lowerBound) * CGFloat(state >> 40) / CGFloat(1 << 24)
    }
}

/// A character as a picture, with the outline the typeface gives it for text to follow.
struct Glyph {
    let picture: PageItem.Picture
    let outline: ClippingPath
    let size: CGSize

    /// The font should be about as large as it'll be in pixels.
    init(_ character: Character, _ font: UIFont, _ color: UIColor) {
        var letters = Array(String(character).utf16), glyphs = [CGGlyph](repeating: 0, count: letters.count)
        CTFontGetGlyphsForCharacters(font as CTFont, &letters, &glyphs, letters.count)
        let upright = CTFontCreatePathForGlyph(font as CTFont, glyphs[0], nil)!, box = upright.boundingBoxOfPath
        // Type is drawn from the baseline up, and pictures from the top down.
        var turn = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: -box.minX, ty: box.maxY)
        let path = upright.copy(using: &turn)!
        size = box.size
        picture = PageItem.Picture(.drawn(String(character), box.size) { $0.fill(path, color) })
        outline = .path(UnitPath(path, in: CGRect(origin: .zero, size: box.size)))
    }

    /// The box it fits in at a height.
    func frame(at origin: CGPoint, height: CGFloat) -> CGRect {
        CGRect(origin: origin, size: CGSize(width: size.width * height / size.height, height: height))
    }
}

nonisolated extension [CGPoint] {
    /// Points along a line that are all as far apart as one another.
    func evenly(_ step: CGFloat) -> [CGPoint] {
        var points = [self[0]], left = step
        for (a, b) in zip(self, dropFirst()) {
            let long = hypot(b.x - a.x, b.y - a.y)
            var gone: CGFloat = 0
            while long - gone >= left {
                gone += left
                points.append(CGPoint(x: a.x + (b.x - a.x) * gone / long, y: a.y + (b.y - a.y) * gone / long))
                left = step
            }
            left -= long - gone
        }
        return points
    }
}
