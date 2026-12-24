import Circumflex
import UIKit

/// A closed line for a carp to swim along.
nonisolated struct Round {
    private let points: [CGPoint]
    private let length: CGFloat

    /// Past some places and back to the first, without a corner anywhere.
    init(past places: [CGPoint]) {
        // A little of it is drawn twice, so that it's as smooth where it closes as anywhere else.
        let count = places.count, twice = smooth((0...count + 4).map { places[$0 % count] })
        let line = Array(twice[24...24 + 12 * count])
        length = zip(line, line.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
        points = line.evenly(length / 720)
    }

    /// Where something is that's some part of the way around, or a distance behind that, and which way it's going.
    func place(_ time: CGFloat, behind distance: CGFloat = 0) -> (point: CGPoint, angle: CGFloat) {
        let way = time - distance / length, spot = (way - way.rounded(.down)) * CGFloat(points.count - 1)
        let index = min(Int(spot), points.count - 2)
        let a = points[index], b = points[index + 1], part = spot - CGFloat(index)
        return (CGPoint(x: a.x + (b.x - a.x) * part, y: a.y + (b.y - a.y) * part), atan2(b.y - a.y, b.x - a.x))
    }
}

/// A carp from above, bending as it swims.
nonisolated struct Koi {
    let length: CGFloat
    /// The line of its back, from its nose to where the tail begins.
    private let spine: [CGPoint]
    private let body: CGPath
    /// Two in front and two smaller ones behind them.
    private let fins: [CGPath]
    private let tail: CGPath
    /// A smooth line around all of it.
    private let room: CGPath
    /// The box that all of it fits in, with room for its shadow.
    let frame: CGRect

    /// How wide it is from its nose to its tail, as a part of its length.
    private static let widths = smooth([0.080, 0.128, 0.160, 0.180, 0.186, 0.176, 0.152, 0.120, 0.086, 0.054, 0.012], count: 6)

    /// How wide the water is that it needs, from its nose to the end of its tail, as a part of its length.
    private static let room = smooth(
        [0.10, 0.27, 0.38, 0.44, 0.43, 0.37, 0.31, 0.26, 0.21, 0.18, 0.19, 0.22, 0.22, 0.10], count: 6)

    /// A carp that's some part of the way around, from 0 to 1, and beats its tail so many times before it's back.
    init(length: CGFloat, on round: Round, at time: CGFloat, beats: Int) {
        let beat = time * CGFloat(beats), count = 60
        let spine = (0...count).map { index in
            // Its body bends the way it came, and a wave runs along it that gets larger toward the tail.
            let s = CGFloat(index) / CGFloat(count), (point, angle) = round.place(time, behind: s * length * 0.8)
            let off = length * (0.006 + 0.046 * s * s) * sin(2 * .pi * (beat - s * 0.9))
            return CGPoint(x: point.x - sin(angle) * off, y: point.y + cos(angle) * off)
        }
        let sway = 0.14 * sin(2 * .pi * beat), wag = 0.34 * sin(2 * .pi * (beat - 0.86))
        func leaf(from s: CGFloat, off: CGFloat, turned: CGFloat, long: CGFloat, wide: CGFloat, curl: CGFloat) -> CGPath {
            .leaf(from: spine.place(s, off: off * length), turned: turned, long: long * length, wide: wide * length,
                  stalk: 0.02 * length, curl: curl)
        }

        self.length = length
        self.spine = spine
        body = .ribbon(spine, widths: Koi.widths.enumerated().map { index, width in
            // Its nose is round.
            let nose = min(1, (CGFloat(index) + 0.04) / 4.5)
            return width * length * 1.08 * (1 - (1 - nose) * (1 - nose)).squareRoot()
        })
        fins = [
            leaf(from: 0.24, off: 0.070, turned: 0.98 + sway, long: 0.185, wide: 0.085, curl: -0.65),
            leaf(from: 0.24, off: -0.070, turned: -0.98 + sway, long: 0.185, wide: 0.085, curl: 0.65),
            leaf(from: 0.60, off: 0.050, turned: 0.72 + sway, long: 0.100, wide: 0.044, curl: -0.5),
            leaf(from: 0.60, off: -0.050, turned: -0.72 + sway, long: 0.100, wide: 0.044, curl: 0.5),
        ]
        // Two long halves with a notch between them.
        let halves = [
            leaf(from: 0.965, off: 0.004, turned: 0.26 + wag * 0.6, long: 0.27, wide: 0.076, curl: wag + 0.1),
            leaf(from: 0.965, off: -0.004, turned: -0.26 + wag * 0.6, long: 0.27, wide: 0.076, curl: wag - 0.1),
        ]
        tail = .drawn { path in for half in halves { path.addPath(half) } }
        // It goes on from the spine to the end of the tail, and doesn't mind what the fins are doing.
        let end = spine.place(1), way = end.angle + wag * 0.5
        let rest = (1...18).map { step in
            let far = CGFloat(step) / 18 * 0.27 * length
            return CGPoint(x: end.point.x + cos(way) * far, y: end.point.y + sin(way) * far)
        }
        room = .ribbon(spine + rest, widths: Koi.room.map { $0 * length })
        frame = ([body, tail, room] + fins).reduce(CGRect.null) { $0.union($1.boundingBoxOfPath) }.insetBy(dx: -10, dy: -10)
    }

    /// The line that text keeps away from.
    var outline: UnitPath { UnitPath(room, in: frame) }

    /// Drawn with so many pixels to a point.
    func image(scale: CGFloat = 3) -> UIImage {
        .drawn(CGSize(width: frame.width * scale, height: frame.height * scale)) { context in
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -frame.minX, y: -frame.minY)
            draw(in: context, scale: scale)
        }
    }

    private func draw(in context: CGContext, scale: CGFloat) {
        let base = UIColor(red: 0.985, green: 0.968, blue: 0.935, alpha: 1)
        let finish = UIColor(red: 0.93, green: 0.90, blue: 0.86, alpha: 0.86)
        context.saveGState()
        context.setShadow(
            offset: CGSize(width: 4 * scale, height: 6 * scale), blur: 7.3 * scale,
            color: UIColor(red: 0.10, green: 0.20, blue: 0.20, alpha: 0.30).cgColor)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        for fin in fins + [tail] { context.fill(fin, finish) }
        context.fill(body, base)
        context.endTransparencyLayer()
        context.restoreGState()
        rays(in: context)
        context.inside(body) {
            saddles(UIColor(red: 0.83, green: 0.20, blue: 0.09, alpha: 1), in: context)
            scales(in: context)
            // Round, with the light on the middle of its back.
            for width in [0.15, 0.10, 0.06, 0.025] {
                context.stroke(body, UIColor(red: 0.16, green: 0.12, blue: 0.10, alpha: 0.068), width: width * length)
            }
            let light = spine.place(0.34)
            context.glow(UIColor(white: 1, alpha: 0.40), at: light.point, radius: 0.2 * length,
                         stretch: CGSize(width: 1.6, height: 0.26), turned: light.angle)
        }
        // The fin along its back, then its eyes.
        let back = (34...72).map { spine.place(CGFloat($0) / 100).point }
        let height = back.indices.map { pow(sin(.pi * pow(CGFloat($0) / CGFloat(back.count - 1), 0.5)), 0.7) }
        context.fill(.ribbon(back, widths: height.map { 0.026 * length * $0 }),
                     UIColor(red: 0.30, green: 0.20, blue: 0.15, alpha: 0.30))
        context.setLineCap(.round)
        for side in [-1, 1] as [CGFloat] {
            let eye = spine.place(0.105, off: side * 0.058 * length).point, r = 0.0105 * length
            context.fill(.oval(CGRect(x: eye.x - r, y: eye.y - r, width: 2 * r, height: 2 * r)), UIColor(white: 0.08, alpha: 1))
        }
    }

    /// Red in three places along its back.
    private func saddles(_ red: UIColor, in context: CGContext) {
        for (s, off, long, wide) in [
            (0.10, 0.0, 0.085, 0.062), (0.345, 0.012, 0.135, 0.092), (0.62, -0.012, 0.115, 0.070), (0.87, 0.0, 0.052, 0.04),
        ] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            let middle = spine.place(s, off: off * length)
            var points: [CGPoint] = []
            for step in 0..<40 {
                let t = 2 * .pi * CGFloat(step) / 40, wave = 1 + 0.10 * sin(3 * t + s * 20) + 0.07 * sin(5 * t + s * 47)
                let x = cos(t) * long * length * wave, y = sin(t) * wide * length * wave
                points.append(CGPoint(x: middle.point.x + x * cos(middle.angle) - y * sin(middle.angle),
                                      y: middle.point.y + x * sin(middle.angle) + y * cos(middle.angle)))
            }
            let saddle = CGPath.drawn { path in
                path.addLines(between: points)
                path.closeSubpath()
            }
            context.fill(saddle, red)
        }
    }

    private func scales(in context: CGContext) {
        let ink = UIColor(red: 0.45, green: 0.20, blue: 0.10, alpha: 0.13)
        context.stroke(
            .drawn { path in
                for row in 0..<30 {
                    let s = 0.24 + CGFloat(row) * 0.024, shift: CGFloat = row.isMultiple(of: 2) ? 0 : 0.5, r = 0.0135 * length
                    // Further out there's no body left to have any.
                    let reach = Koi.widths[Int(s * CGFloat(Koi.widths.count - 1))] * 0.54 * length + r
                    for column in -5...5 {
                        let off = (CGFloat(column) + shift) * 0.0215 * length
                        guard abs(off) < reach else { continue }
                        let (point, angle) = spine.place(s, off: off)
                        path.move(to: CGPoint(x: point.x + r * cos(angle - 1.2), y: point.y + r * sin(angle - 1.2)))
                        path.addArc(center: point, radius: r, startAngle: angle - 1.2, endAngle: angle + 1.2, clockwise: false)
                    }
                }
            }, ink, width: 0.0034 * length)
    }

    /// Fine lines from the root of each fin to its edge.
    private func rays(in context: CGContext) {
        let ink = UIColor(red: 0.32, green: 0.20, blue: 0.14, alpha: 0.17)
        for (fin, s, side) in [(fins[0], 0.24, 1), (fins[1], 0.24, -1), (tail, 0.965, 0)] as [(CGPath, CGFloat, CGFloat)] {
            let root = spine.place(s, off: side * 0.07 * length)
            context.inside(fin) {
                context.stroke(
                    .drawn { path in
                        for ray in -9...9 {
                            let angle = root.angle + side * 0.75 + CGFloat(ray) / 10
                            path.move(to: root.point)
                            path.addLine(to: CGPoint(x: root.point.x + cos(angle) * 0.3 * length,
                                                     y: root.point.y + sin(angle) * 0.3 * length))
                        }
                    }, ink, width: 0.0026 * length)
            }
        }
    }
}

nonisolated private extension [CGPoint] {
    /// A point beside a spine, and the way the spine runs there.
    func place(_ s: CGFloat, off: CGFloat = 0) -> (point: CGPoint, angle: CGFloat) {
        let index = Swift.min(Swift.max(Int(s * CGFloat(count - 1)), 1), count - 2)
        let angle = atan2(self[index + 1].y - self[index - 1].y, self[index + 1].x - self[index - 1].x)
        return (CGPoint(x: self[index].x - sin(angle) * off, y: self[index].y + cos(angle) * off), angle)
    }
}

nonisolated private extension CGPath {
    /// A fin: it grows out of a root, gets wide, and comes to a point.
    static func leaf(
        from root: (point: CGPoint, angle: CGFloat), turned: CGFloat, long: CGFloat, wide: CGFloat, stalk: CGFloat, curl: CGFloat
    ) -> CGPath {
        let count = 24
        var points = [root.point]
        for index in 0..<count {
            let angle = root.angle + turned + curl * CGFloat(index) / CGFloat(count), step = long / CGFloat(count)
            points.append(CGPoint(x: points[index].x + cos(angle) * step, y: points[index].y + sin(angle) * step))
        }
        return .ribbon(
            points,
            widths: (0...count).map { index in
                let t = CGFloat(index) / CGFloat(count)
                return max(0.6, wide * pow(sin(.pi * pow(t, 0.72)), 0.8) + stalk * (1 - t))
            })
    }
}
