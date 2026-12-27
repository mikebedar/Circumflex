import UIKit
@testable import Circumflex

/// An item over a text frame, with everything about them made up at random, and what's wrong with the obstacle it makes.
struct Scene: CustomStringConvertible {
    let seed: Int
    var item: PageItem
    var frame: PageItem

    init(seed: Int) {
        self.seed = seed
        var dice = Dice(seed)
        func turn() -> CGFloat { dice.pick([0, 0, .pi / 2, -.pi, dice.number(-3.2...3.2), dice.number(-3.2...3.2)]) }
        let page = CGRect(x: dice.number(-40...40), y: dice.number(-40...40),
                          width: dice.number(100...360), height: dice.number(100...360))
        frame = .text(id: "text", frame: page, rotation: .radians(turn()), columns: dice.whole(1...3),
                      insets: dice.isLucky(0.2) ? 10 : 0)

        let size = CGSize(width: dice.number(20...260), height: dice.number(20...260)), middle = dice.point(-0.1...1.1)
        let box = CGRect(x: page.minX + middle.x * page.width - size.width / 2,
                         y: page.minY + middle.y * page.height - size.height / 2, width: size.width, height: size.height)
        let path = ClippingPath.path(Shapes.random(&dice)), isShrunk = dice.isLucky(0.12)
        let shape: Runaround.Shape = dice.isLucky(0.5) ? .contour(path) : dice.pick([.clippingPath, .clippingPath, .box])
        func far() -> CGFloat { dice.isLucky(0.3) ? 0 : dice.number(isShrunk ? -9...0 : 0...25) }
        let outset = dice.isLucky(0.6) ? Edges(far()) : Edges(top: far(), left: far(), bottom: far(), right: far())
        let side: Runaround.Side = isShrunk ? .both : dice.pick([.both, .both, .both, .left, .right, .largest])
        let behavior: Runaround.Behavior = isShrunk || dice.isLucky(0.67) ? .beside : dice.pick([.jumpOver, .jumpToNextColumn])
        let runaround = Runaround(shape, outset: outset, side: side, behavior: behavior, isInverted: dice.isLucky(0.2),
                                  ignoresHoles: dice.isLucky(0.5), minimumTextWidth: dice.number(0...50))
        if case .contour = shape, dice.isLucky(0.2) {
            item = .text(id: "item", frame: box, rotation: .radians(turn()), runaround: runaround)
        } else {
            let picture = PageItem.Picture(dice.pick(Self.images), scaling: dice.pick(PageItem.Picture.Scaling.allCases),
                                           clippingPath: dice.isLucky(0.95) ? path : nil)
            item = PageItem(id: "item", frame: box, rotation: .radians(turn()), runaround: runaround, content: .picture(picture))
        }
    }

    init(_ item: PageItem, over frame: PageItem, seed: Int = 0) { (self.item, self.frame, self.seed) = (item, frame, seed) }

    /// Empty pictures, because it's only their proportions that matter.
    private static let images = [UIImage()] + [(1, 1), (3, 1), (2, 3)].map {
        UIGraphicsImageRenderer(size: CGSize(width: $0.0, height: $0.1)).image { _ in }
    }

    var description: String {
        let runaround = item.runaround!, size = item.frame.size
        return "seed \(seed): \(Int(size.width)) x \(Int(size.height)) turned \(item.radians), frame turned \(frame.radians), "
            + "\(runaround.behavior) \(runaround.side), outset \(runaround.outset)\(runaround.isInverted ? ", inverted" : "")"
            + "\(runaround.ignoresHoles ? ", no holes" : "")"
    }

    /// Looks at lines all over the frame, and at both sides of every place where the obstacle says that something begins or ends.
    func problems(contours: ContourCache = ContourCache()) -> [String] {
        var dice = Dice(~seed), problems: [String] = []
        let runaround = item.runaround!, truth = BruteForce(item, over: frame)
        let page = CGRect(origin: .zero, size: frame.frame.size)
        let all = truth.region(at: 0, from: 0, to: page.maxY, in: page, .right)
        guard let obstacle = Obstacle(item, over: frame, contours: contours) else {
            var plain = item
            if runaround.isInverted {
            plain.runaround = Runaround(runaround.shape, outset: 0, ignoresHoles: runaround.ignoresHoles)
        }
            return BruteForce(plain, over: frame).isSurelyClosed(all) ? ["there's no obstacle"] : []
        }
        if let bounds = truth.bounds {
            // A sliver may be left out, so they can be tighter, but only by that.
            let slack = truth.slack, bottom = runaround.behavior == .jumpToNextColumn ? bounds.maxY : obstacle.bottom
            if obstacle.left < bounds.minX - slack || obstacle.right > bounds.maxX + slack || obstacle.top < bounds.minY - slack
                || bottom > bounds.maxY + slack { problems.append("its bounds aren't tight") }
        }
        for column in frame.textFrame!.columnRects(in: page.size) where column.width > 0 && column.height > 0 {
            let whole = Span(column.minX, column.maxX)
            let lines = (0..<5).map { _ -> (top: CGFloat, bottom: CGFloat, spans: [Span]) in
                let top = dice.number(column.minY - 5...column.maxY), bottom = top + dice.pick([0.5, 9, 14, dice.number(1...40)])
                return (top, bottom, obstacle.blocked(from: top, to: bottom, in: column))
            }
            for (top, bottom, spans) in lines where spans != spans.joined(in: whole) {
                problems.append("from \(top) to \(bottom), \(spans) overlap or are out of order")
            }
            for (top, bottom, spans) in lines {
                let next = obstacle.nextOpening(below: top, height: bottom - top, in: column), end = min(next, column.maxY + 50)
                if next <= top { problems.append("the next opening below \(top) is \(next)") }
                // Where there's more room with every step, it only says to look again a point further down.
                guard end > top + 1 else { continue }
                for y in (0..<8).map({ _ in dice.number(top...end) }) + [end - 0.001] {
                    let there = obstacle.blocked(from: y, to: y + bottom - top, in: column)
                    func isStillThere(_ span: Span) -> Bool {
                        there.contains { $0.start < span.start + 0.001 && $0.end > span.end - 0.001 }
                    }
                    if !spans.allSatisfy(isStillThere) {
                        problems.append("a line at \(y) has more room than at \(top), but the next opening is \(next)")
                    }
                }
            }
            if !runaround.isInverted, runaround.behavior == .beside {
                // All of it that's in a column is above its foot there, and some of it comes down to that.
                let foot = obstacle.foot(in: column), below = (foot ?? column.minY) + 0.001
                if below < column.maxY, !obstacle.covered(from: below, to: column.maxY, in: column).isEmpty {
                    problems.append("its foot is at \(foot.map { "\($0)" } ?? "no place") in \(column), and it's below that")
                }
                if let foot, obstacle.covered(from: foot - 0.1, to: foot + 0.001, in: column).isEmpty {
                    problems.append("its foot is at \(foot) in \(column), and there's nothing of it there")
                }
            }
            if !runaround.isInverted, runaround.behavior != .beside {
                let all = truth.region(at: column.minX, from: column.minY, to: column.maxY, in: column, .right)
                for (top, bottom, spans) in lines {
                    let isIn = bottom > obstacle.top && top < obstacle.bottom
                    if spans == [whole], isIn, !truth.isSurelyOpen(all) { continue }
                    if spans == [], !isIn || !truth.isSurelyClosed(all) { continue }
                    problems.append("from \(top) to \(bottom) in \(column), \(spans) is closed though text jumps")
                }
                continue
            }
            // If it's left to the obstacle which side text goes on, that has to be the same one all the way down the column.
            var sides = Set([runaround.isInverted ? .both : runaround.side])
            if sides == [.largest] {
                sides = Set(lines.filter { $0.spans != [whole] }.compactMap(\.spans.first)
                    .map { $0.start > whole.start ? .left : .right })
                if sides.count == 2 { problems.append("text changes sides within a column") }
            }
            guard let side = sides.first else { continue }
            for (top, bottom, spans) in lines {
                let places = (0..<10).map { _ in dice.number(column.minX...column.maxX) }
                    + spans.flatMap { [$0.start - 0.1, $0.start + 0.1, $0.end - 0.1, $0.end + 0.1] }
                for x in places where x > column.minX && x < column.maxX {
                    let isClosed = spans.contains { $0.start <= x && x <= $0.end }
                    let place = truth.region(at: x, from: top, to: bottom, in: column, side)
                    if isClosed ? truth.isSurelyOpen(place) : truth.isSurelyClosed(place) {
                        problems.append("x \(x) from \(top) to \(bottom) is \(isClosed ? "closed" : "open") in \(spans)")
                    }
                }
            }
        }
        return problems
    }
}
