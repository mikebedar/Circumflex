import Testing
import UIKit
@testable import Circumflex

/// What an item in front keeps text out of, worked out from the model and Core Graphics and never from the engine, so that the
/// two can only agree if they're both right.
///
/// Every edge of the item's outline is swept by the outset, which makes a convex piece. A line can't use the places where a
/// piece crosses it, nor anything between two pieces that's inside the outline. It's slow and simple, as a second opinion
/// should be.
final class KeepOut {
    /// The documentation leaves a little open, such as how an outset turns a corner, and a traced outline is only so exact.
    /// `least` is the smallest area that keeps the promise, for telling whether text is too close. `most` is the largest, for
    /// telling whether there was room that text should have used.
    enum Bound { case least, most }

    let item: PageItem
    let runaround: Runaround
    private let bound: Bound
    private let outline: Outline
    private let pieces: [Piece]
    /// The same pieces by how far down they are, so that a line only has to look at those near it. One may be on several shelves,
    /// and `isFirst` says which of them is the highest.
    private let shelves: [[(piece: Piece, isFirst: Bool)]]
    private let reach: CGRect
    private let fromFrame: CGAffineTransform
    /// The same item with the other bound.
    private lazy var other: KeepOut? = makeOther()
    private let makeOther: () -> KeepOut?
    private var areas: [[ClosedRange<CGFloat>]: [ClosedRange<CGFloat>]] = [:]
    private var tops: [CGFloat: CGFloat] = [:]
    private var leans: [CGFloat: [CGFloat]] = [:]

    /// `nil` when it makes no difference to the frame, because the item has no runaround or no size, or there's nothing inside its
    /// outline. That comes for both bounds, and doesn't depend on where the item is.
    init?(_ item: PageItem, over frame: PageItem, bound: Bound, outlines: (least: Outline, most: Outline)) {
        guard let runaround = item.runaround, !item.frame.standardized.isEmpty else { return nil }
        self.item = item
        self.runaround = runaround
        self.bound = bound
        outline = bound == .least ? outlines.least : outlines.most
        makeOther = { KeepOut(item, over: frame, bound: bound == .least ? .most : .least, outlines: outlines) }
        let toFrame = item.toPage.concatenating(frame.toPage.inverted())
        fromFrame = toFrame.inverted()
        // Turned inside out, it keeps text inside it, but only in a frame that it's over. It's certain to be if both outlines
        // are, and it could be if either is.
        if runaround.isInverted {
            let page = CGRect(origin: .zero, size: frame.frame.standardized.size), margin = 0.3 + outline.give
            let isOver = [outlines.least, outlines.most].map {
                $0.touches(page, after: toFrame, by: bound == .least ? margin : -margin)
            }
            guard bound == .least ? !isOver.contains(false) : isOver.contains(true) else { return nil }
        }
        let sweep = Self.sweep(runaround, bound: bound, give: outline.give)
            .map { CGPoint(x: $0.x * toFrame.a + $0.y * toFrame.c, y: $0.x * toFrame.b + $0.y * toFrame.d) }
        let pieces = outline.loops.flatMap { loop in
            let corners = loop.map { $0.applying(toFrame) }
            return corners.indices.map { Piece(from: corners[$0], to: corners[($0 + 1) % corners.count], sweptBy: sweep) }
        }
        guard let first = pieces.first else { return nil }
        self.pieces = pieces
        reach = pieces.reduce(first.box) { $0.union($1.box) }
        var shelves = [[(piece: Piece, isFirst: Bool)]](repeating: [], count: 64)
        for piece in pieces {
            let range = Self.shelves(piece.box.minY...piece.box.maxY, of: reach)
            for shelf in range { shelves[shelf].append((piece, shelf == range.lowerBound)) }
        }
        self.shelves = shelves
    }

    private static func shelves(_ band: ClosedRange<CGFloat>, of reach: CGRect) -> ClosedRange<Int> {
        func shelf(_ y: CGFloat) -> Int { Int(((y - reach.minY) / Swift.max(reach.height, 1) * 64).clamped(to: 0...63)) }
        return shelf(band.lowerBound)...shelf(band.upperBound)
    }

    /// Everywhere that's within the outset of the origin, as a polygon. Text to the left of a shape stays `left` away from it,
    /// so it reaches that far to the left. Text inside a shape stays `left` away from the left of it, which is to the right.
    private static func sweep(_ runaround: Runaround, bound: Bound, give: CGFloat) -> [CGPoint] {
        var outset = runaround.outset
        if runaround.isInverted {
            outset = Edges(top: outset.bottom, left: outset.right, bottom: outset.top, right: outset.left)
        }
        switch bound {
        case .most:
            let extra = give + 0.1
            let (left, right) = (-outset.left - extra, outset.right + extra)
            let (top, bottom) = (-outset.top - extra, outset.bottom + extra)
            return [(right, bottom), (left, bottom), (left, top), (right, top)].map { CGPoint(x: $0, y: $1) }
        case .least:
            // Where there's less outset than that, the outline itself has been pulled in by the rest.
            let less = min(give, outset.least) + 0.1
            guard max(outset.left, outset.right, outset.top, outset.bottom) > less else { return [.zero] }
            return (0..<24).map { step in
                let angle = CGFloat(step) / 24 * 2 * .pi, x = cos(angle), y = sin(angle)
                return CGPoint(x: x * max(0, (x > 0 ? outset.right : outset.left) - less),
                               y: y * max(0, (y > 0 ? outset.bottom : outset.top) - less))
            }
        }
    }

    /// The parts of `across` that a line between two heights can't use because of this item, left to right and not touching.
    /// `across` is the width of a column, and `head` and `foot` are the ends of it. It's all in the coordinates of the frame.
    func blocked(_ band: ClosedRange<CGFloat>, across column: ClosedRange<CGFloat>, head: CGFloat,
                 foot: CGFloat) -> [ClosedRange<CGFloat>] {
        if [.jumpOver, .jumpToNextColumn].contains(runaround.behavior), !runaround.isInverted {
            let top = top(across: column, head: head, foot: foot)
            guard top < .infinity else { return [] }
            // The text could stop above all of the item, or only above what's in its own column.
            let isAbove = band.upperBound <= (bound == .least ? top : reach.minY)
            if runaround.behavior == .jumpToNextColumn { return isAbove ? [] : [column] }
            if bound == .most { return isAbove || band.lowerBound >= reach.maxY ? [] : [column] }
        }
        let spans = area(in: band, across: column)
        guard !runaround.isInverted, let first = spans.first, let last = spans.last else { return spans }
        guard ![.jumpOver, .jumpToNextColumn].contains(runaround.behavior) else { return [column] }
        var side = runaround.behavior == .makeRoom && runaround.side == .both ? .largest : runaround.side
        if side == .largest {
            let leans = [self, other].flatMap { $0?.leans(across: column, head: head, foot: foot) ?? [] }
            // When there's as good as no difference, or it depends on what isn't written down, like how closely that's measured, it
            // could be either side.
            guard let low = leans.min(), let high = leans.max(), low > 1.5 || high < -1.5 else {
                return bound == .most ? [column] : spans
            }
            side = low > 0 ? .left : .right
        }
        return switch side {
        case .left: [first.lowerBound...column.upperBound]
        case .right: [column.lowerBound...last.upperBound]
        default: spans
        }
    }

    /// The parts of `across` where the item itself is, or anything within the outset of it, between two heights.
    func area(in band: ClosedRange<CGFloat>, across column: ClosedRange<CGFloat>) -> [ClosedRange<CGFloat>] {
        if let known = areas[[band, column]] { return known }
        var spans: [ClosedRange<CGFloat>] = []
        let near = Self.shelves(band, of: reach)
        for shelf in near {
            for (piece, isFirst) in shelves[shelf] where isFirst || shelf == near.lowerBound {
                // Most of them are right beside the one before, and add nothing to it.
                let last = spans.last ?? .infinity ... .infinity
                guard piece.box.minX < last.lowerBound || piece.box.maxX > last.upperBound,
                      let span = piece.reach(in: band)?.clipped(to: column) else { continue }
                if span.lowerBound <= last.upperBound, span.upperBound >= last.lowerBound {
                    spans[spans.count - 1] = min(span.lowerBound, last.lowerBound)...max(span.upperBound, last.upperBound)
                } else {
                    spans.append(span)
                }
            }
        }
        spans = spans.merged()
        // Between the pieces the outline doesn't cross the line, so one point says whether all of it is inside.
        for gap in spans.gaps(in: column) where isSolid(at: CGPoint(x: gap.middle, y: band.middle)) != runaround.isInverted {
            spans.append(gap)
        }
        // Something that only just touches the column may as well not.
        let area = spans.merged().filter { $0.width > (bound == .least ? 0.3 : 0.001) }
        areas[[band, column]] = area
        return area
    }

    /// How much more room there is on the left of the item than on the right, on average down as much of it as is in a column. It's
    /// measured in tall steps and in short ones.
    private func leans(across column: ClosedRange<CGFloat>, head: CGFloat, foot: CGFloat) -> [CGFloat] {
        if let known = leans[column.lowerBound] { return known }
        let top = max(head, reach.minY), depth = max(0, min(foot, reach.maxY) - top)
        let leans = [32, 64].map { count -> CGFloat in
            let differences = (0..<count).compactMap { step -> CGFloat? in
                let y = top + CGFloat(step) / CGFloat(count) * depth
                let spans = area(in: y...(y + depth / CGFloat(count)), across: column)
                guard let first = spans.first, let last = spans.last else { return nil }
                return (first.lowerBound - column.lowerBound) - (column.upperBound - last.upperBound)
            }
            return differences.isEmpty ? 0 : differences.reduce(0, +) / CGFloat(differences.count)
        }
        self.leans[column.lowerBound] = leans
        return leans
    }

    /// The highest place in a column that the item reaches, or infinity if it's nowhere in it. An item that's above the column
    /// or below it isn't something that the text in it meets.
    private func top(across column: ClosedRange<CGFloat>, head: CGFloat, foot: CGFloat) -> CGFloat {
        if let known = tops[column.lowerBound] { return known }
        let slack: CGFloat = bound == .least ? 0.3 : 0
        let inside = (column.lowerBound + slack)...max(column.lowerBound + slack, column.upperBound - slack)
        let within = pieces.compactMap { $0.turned.reach(in: inside) }.filter {
            $0.upperBound > head + slack && $0.lowerBound < foot - slack
        }
        let isOver = isSolid(at: CGPoint(x: column.middle, y: head))
        let top = isOver ? head : within.map { max(head, $0.lowerBound) }.min() ?? .infinity
        tops[column.lowerBound] = top
        return top
    }

    private func isSolid(at point: CGPoint) -> Bool { outline.contains(point.applying(fromFrame)) }

    /// From how far up to how far down it reaches in a column, or `nil` if it doesn't come into it.
    func extent(in column: CGRect) -> ClosedRange<CGFloat>? {
        let across = column.minX...column.maxX, top = max(column.minY, reach.minY), bottom = reach.maxY
        guard top < bottom, !area(in: top...bottom, across: across).isEmpty else { return nil }
        /// The place between two others where it stops being true that it's in some band.
        func end(from start: CGFloat, to end: CGFloat, _ isIn: (CGFloat) -> Bool) -> CGFloat {
            var (near, far) = (start, end)
            while abs(far - near) > 0.01 {
                let middle = (near + far) / 2
                if isIn(middle) { near = middle } else { far = middle }
            }
            return far
        }
        let foot = end(from: top, to: bottom) { !area(in: $0...bottom, across: across).isEmpty }
        let head = end(from: bottom, to: top) { !area(in: top...$0, across: across).isEmpty }
        return min(head, foot)...foot
    }

    /// An edge of an outline, swept by the outset.
    private struct Piece {
        let corners: [CGPoint]
        let box: CGRect

        init(corners: [CGPoint]) {
            self.corners = corners
            var low = corners[0], high = corners[0]
            for corner in corners {
                low = CGPoint(x: min(low.x, corner.x), y: min(low.y, corner.y))
                high = CGPoint(x: max(high.x, corner.x), y: max(high.y, corner.y))
            }
            box = CGRect(x: low.x, y: low.y, width: high.x - low.x, height: high.y - low.y)
        }

        /// The sweep's corners run around by increasing angle. The half of them that face back along the edge are placed at its
        /// start, and the other half at its end.
        init(from a: CGPoint, to b: CGPoint, sweptBy sweep: [CGPoint]) {
            let across = CGPoint(x: a.y - b.y, y: b.x - a.x)
            var first = 0, last = 0
            for (index, corner) in sweep.enumerated() {
                let distance = corner.x * across.x + corner.y * across.y
                if distance > sweep[first].x * across.x + sweep[first].y * across.y { first = index }
                if distance < sweep[last].x * across.x + sweep[last].y * across.y { last = index }
            }
            var corners: [CGPoint] = [], index = first
            corners.append(CGPoint(x: b.x + sweep[first].x, y: b.y + sweep[first].y))
            while true {
                corners.append(CGPoint(x: a.x + sweep[index].x, y: a.y + sweep[index].y))
                if index == last { break }
                index = (index + 1) % sweep.count
            }
            while index != first {
                corners.append(CGPoint(x: b.x + sweep[index].x, y: b.y + sweep[index].y))
                index = (index + 1) % sweep.count
            }
            self.init(corners: corners)
        }

        /// The same piece with x and y changed over.
        var turned: Piece { Piece(corners: corners.map { CGPoint(x: $0.y, y: $0.x) }) }

        /// How far across the part of the piece that's between two heights reaches.
        func reach(in band: ClosedRange<CGFloat>) -> ClosedRange<CGFloat>? {
            guard box.minY <= band.upperBound, box.maxY >= band.lowerBound else { return nil }
            var low = CGFloat.infinity, high = -CGFloat.infinity, from = corners[corners.count - 1]
            for to in corners {
                let upper = from.y < to.y ? from : to, lower = from.y < to.y ? to : from
                from = to
                guard upper.y <= band.upperBound, lower.y >= band.lowerBound else { continue }
                let slope = lower.y > upper.y ? (lower.x - upper.x) / (lower.y - upper.y) : 0
                let start = upper.y < band.lowerBound ? upper.x + slope * (band.lowerBound - upper.y) : upper.x
                let end = lower.y > band.upperBound ? upper.x + slope * (band.upperBound - upper.y) : lower.x
                low = min(low, start, end)
                high = max(high, start, end)
            }
            return low <= high ? low...high : nil
        }
    }
}

extension KeepOut {
    /// The outline that text should follow around an item, in the item's own coordinates.
    struct Outline {
        /// The edges of what's inside it, as straight lines. No two of these loops cross, and there are none around nothing.
        let loops: [[CGPoint]]
        /// How far a correct outline may be from this one: hardly at all when it was drawn, and a little when it's traced from
        /// pixels.
        let give: CGFloat
        private let path: CGPath

        /// `block` is the text in the item, if that's what text goes around.
        init(of item: PageItem, _ block: Block? = nil, bound: Bound) {
            let picture = item.picture, runaround = item.runaround
            let box = CGRect(origin: .zero, size: item.frame.standardized.size), image = picture?.imageRect(in: box.size) ?? box
            let showing = CGPath(rect: image.intersection(box), transform: nil)
            let source: ClippingPath? = switch runaround?.shape {
            case .box, .lines, nil: nil
            case .clippingPath: picture?.clippingPath
            case .contour(let path): path
            }
            let isInverted = runaround?.isInverted == true
            if let block {
                var isGenerous = (bound == .most) != isInverted
                // Turned inside out, one that may have nothing in it keeps text out of either everywhere or nowhere.
                if isInverted, block.outline(isGenerous: false, box: box).isEmpty { isGenerous = bound == .most }
                self.init(block.outline(isGenerous: isGenerous, box: box), hasHoles: true, isGenerous: isGenerous)
                return
            }
            var path: CGPath, give: CGFloat = 0, isCut = false
            switch source {
            case nil: path = CGPath(rect: box, transform: nil)
            case .path(let drawn):
                path = drawn.cgPath(in: image)
                isCut = runaround?.shape == .clippingPath
            case .alphaChannel(_, _, let smoothness), .nonWhiteAreas(_, _, let smoothness):
                // It counts everywhere the picture is in its box, whatever a clipping path of its own hides.
                path = (picture.map { Artwork.outline(of: $0.image, by: source!) } ?? .rectangle).cgPath(in: image)
                isCut = true
                let pixel = picture.map { image.width / max(1, $0.image.size.width * $0.image.scale) } ?? 0
                give = smoothness * max(image.width, image.height) + 1.5 * pixel + 0.3
                let short = give - (runaround?.outset.least ?? 0)
                if bound == .least, short > 0 {
                    let edge = path.flattened(threshold: 0.02)
                        .copy(strokingWithWidth: 2 * short, lineCap: .round, lineJoin: .round, miterLimit: 1)
                    path = isInverted ? path.union(edge) : path.subtracting(edge)
                }
            }
            // It isn't written down whether text that's kept inside a shape may use a hole that the shape is said not to have.
            let hasHoles = runaround?.ignoresHoles == false || isInverted && bound == .most, limits = isCut ? showing : nil
            var isGenerous = (bound == .most) != isInverted
            // Turned inside out, one with nothing in it but hairs keeps text out of either everywhere or nowhere.
            let strict = isInverted ? Outline(path, cutTo: limits, give: give, hasHoles: hasHoles) : nil
            if strict?.loops.isEmpty == true { isGenerous = bound == .most }
            self.init(path, cutTo: limits, give: give, hasHoles: hasHoles, isGenerous: isGenerous)
        }

        /// What's inside a path is what non-zero winding says, less what's outside `limits`, and with no holes also whatever that
        /// goes right around.
        ///
        /// Whether something is a hole when its wall, or the way out of it, is no thicker than a hair is anybody's guess. Nor is
        /// it written down whether it still is one when its wall has been cut off. A generous outline takes it for one, and any
        /// other doesn't.
        init(_ path: CGPath, cutTo limits: CGPath? = nil, give: CGFloat = 0, hasHoles: Bool, isGenerous: Bool = false) {
            self.give = give
            // Core Graphics cuts curves off a little way from where they really end, but not straight lines. And it only knows
            // what's inside an outline that was left open once that's been closed, though it fills one that hasn't.
            let path = Self.path(Self.corners(of: path.flattened(threshold: 0.02)))
            let showing = limits?.boundingBoxOfPath.insetBy(dx: 0.3, dy: 0.3) ?? .infinite
            // Where a line goes somewhere and comes straight back, it now and then gets what's inside wrong. So it's held to what
            // the path itself says all along its edges, and tries again with the corners moved by a hair until it's right. A
            // traced outline never does that.
            let places = (give > 0 ? [] : Self.places(beside: path)).map { ($0, isInside: path.contains($0, using: .winding)) }
            var result: CGPath, tries: UInt64 = 0, isRight: Bool
            repeat {
                // It takes a path apart into loops that don't cross, all of which have the inside on only one side.
                let simple = Self.shaken(path, tries).normalized(using: .winding)
                result = Self.workedOut(simple, limits, hasHoles, isGenerous)
                isRight = places.allSatisfy { place, isInside in
                    simple.contains(place, using: .evenOdd) == isInside
                        && (!isInside || !showing.contains(place) || result.contains(place, using: .evenOdd))
                        || Self.isOnTheEdge(place, of: path)
                }
                tries += 1
            } while !isRight && tries < 20
            if !isRight { Issue.record("Core Graphics can't make out what's inside \(path)") }
            loops = Self.loops(of: result)
            self.path = Self.path(loops)
        }

        private static func workedOut(_ simple: CGPath, _ limits: CGPath?, _ hasHoles: Bool, _ isGenerous: Bool) -> CGPath {
            var path = simple
            func cut() { if let limits { path = path.intersection(limits) } }
            if !isGenerous { cut() }
            if !hasHoles, !path.isEmpty {
                let edge = path.copy(strokingWithWidth: 1, lineCap: .butt, lineJoin: .bevel, miterLimit: 1)
                path = isGenerous ? Self.filled(path.union(edge)) : path.union(Self.filled(path.subtracting(edge)))
            }
            if isGenerous { cut() } else { path = Self.withoutHairs(path) }
            return path
        }

        /// Places on either side of the edges of a path, all along them.
        private static func places(beside path: CGPath) -> [CGPoint] {
            let edges = corners(of: path).flatMap { Array(zip($0, $0.dropFirst() + $0.prefix(1))) }
            let lengths = edges.map { hypot($1.x - $0.x, $1.y - $0.y) }, spacing = max(3, lengths.reduce(0, +) / 500)
            var places: [CGPoint] = [], next = spacing / 2
            for ((a, b), length) in zip(edges, lengths) {
                while next < length {
                    let (along, aside) = (next / length, 0.2 / length)
                    let (x, y) = (a.x + (b.x - a.x) * along, a.y + (b.y - a.y) * along)
                    places.append(CGPoint(x: x + (a.y - b.y) * aside, y: y + (b.x - a.x) * aside))
                    places.append(CGPoint(x: x - (a.y - b.y) * aside, y: y - (b.x - a.x) * aside))
                    next += spacing
                }
                next -= length
            }
            return places
        }

        private static func isOnTheEdge(_ place: CGPoint, of path: CGPath) -> Bool {
            let around = [(0.05, 0), (-0.05, 0), (0, 0.05), (0, -0.05)].map { CGPoint(x: place.x + $0, y: place.y + $1) }
            return Set(around.map { path.contains($0, using: .winding) }).count > 1
        }

        private static func shaken(_ path: CGPath, _ seed: UInt64) -> CGPath {
            guard seed > 0 else { return path }
            var random = Seeded(seed)
            func moved(_ point: CGPoint) -> CGPoint {
                CGPoint(x: point.x + random.fraction(-0.001...0.001), y: point.y + random.fraction(-0.001...0.001))
            }
            return Self.path(corners(of: path).map { $0.map(moved) })
        }

        func contains(_ point: CGPoint) -> Bool { path.contains(point, using: .evenOdd) }

        /// The outline that text keeps out of, for the even-odd rule, or `nil` if there's nothing in it.
        static func edge(of item: PageItem, _ block: Block?) -> CGPath? {
            let path = Outline(of: item, block, bound: .least).path
            return path.isEmpty ? nil : path
        }

        /// Whether any of it is further than a distance inside a rectangle, once it's been moved.
        func touches(_ rect: CGRect, after transform: CGAffineTransform, by distance: CGFloat) -> Bool {
            var transform = transform
            let rect = rect.insetBy(dx: distance, dy: distance)
            guard !rect.isNull, let moved = path.copy(using: &transform) else { return false }
            return !moved.intersection(CGPath(rect: rect, transform: nil), using: .evenOdd).isEmpty
        }

        /// What's too thin to be seen, less than about a fiftieth of a point, may count or not. It's gone from what a path has in
        /// common with itself moved a hair in each of four directions, and moving that back in all four brings back the rest.
        private static func withoutHairs(_ path: CGPath) -> CGPath {
            func moved(_ path: CGPath) -> [CGPath] {
                [0.3, 0.8, 1.3, 1.8].compactMap { angle in
                    var move = CGAffineTransform(translationX: 0.018 * cos(angle * .pi), y: 0.018 * sin(angle * .pi))
                    return path.copy(using: &move)
                }
            }
            let inner = moved(path).reduce(path) { $0.intersection($1) }
            return moved(inner).reduce(inner) { $0.union($1) }
        }

        /// When all of a path's loops run the same way around, whatever is inside any of them is inside the path.
        private static func filled(_ path: CGPath) -> CGPath {
            Self.path(loops(of: path).map { area($0) < 0 ? $0.reversed() : $0 }).normalized(using: .winding)
        }

        private static func loops(of path: CGPath) -> [[CGPoint]] {
            corners(of: path.flattened(threshold: 0.05)).filter { abs(area($0)) > 0.0001 }
        }

        /// The corners of each of the outlines in a path of straight lines.
        private static func corners(of path: CGPath) -> [[CGPoint]] {
            var outlines: [[CGPoint]] = []
            path.applyWithBlock { element in
                switch element.pointee.type {
                case .moveToPoint: outlines.append([element.pointee.points[0]])
                case .addLineToPoint: outlines[outlines.count - 1].append(element.pointee.points[0])
                default: break
                }
            }
            return outlines
        }

        private static func path(_ loops: [[CGPoint]]) -> CGPath {
            let path = CGMutablePath()
            for loop in loops {
                path.addLines(between: loop)
                path.closeSubpath()
            }
            return path
        }

        private static func area(_ loop: [CGPoint]) -> CGFloat {
            zip(loop, loop.dropFirst() + loop.prefix(1)).reduce(0) { sum, side in
                sum + ((side.0.x - loop[0].x) * (side.1.y - loop[0].y) - (side.1.x - loop[0].x) * (side.0.y - loop[0].y)) / 2
            }
        }
    }
}

extension PageItem {
    /// From the item's own coordinates to the page's: the box is turned clockwise about its center.
    var toPage: CGAffineTransform {
        CGAffineTransform(translationX: frame.midX, y: frame.midY).rotated(by: rotation.radians)
            .translatedBy(x: -frame.width / 2, y: -frame.height / 2)
    }
}

private extension Edges {
    var least: CGFloat { min(left, right, top, bottom) }
}

private extension CGFloat {
    func clamped(to range: ClosedRange<CGFloat>) -> CGFloat { Swift.min(range.upperBound, Swift.max(range.lowerBound, self)) }
}

extension ClosedRange<CGFloat> {
    var width: CGFloat { upperBound - lowerBound }
    var middle: CGFloat { (lowerBound + upperBound) / 2 }

    /// The part of it that's inside another, or `nil` if none is.
    func clipped(to whole: ClosedRange<CGFloat>) -> ClosedRange<CGFloat>? {
        let low = Swift.max(lowerBound, whole.lowerBound), high = Swift.min(upperBound, whole.upperBound)
        return low <= high ? low...high : nil
    }
}

extension [ClosedRange<CGFloat>] {
    /// The same stretches from left to right, with those that touch joined together.
    func merged() -> [ClosedRange<CGFloat>] {
        var merged: [ClosedRange<CGFloat>] = []
        for span in sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = merged.last, span.lowerBound <= last.upperBound {
                merged[merged.count - 1] = last.lowerBound...Swift.max(last.upperBound, span.upperBound)
            } else {
                merged.append(span)
            }
        }
        return merged
    }

    /// The parts of `whole` between these stretches, which must already be merged.
    func gaps(in whole: ClosedRange<CGFloat>) -> [ClosedRange<CGFloat>] {
        var gaps: [ClosedRange<CGFloat>] = [], start = whole.lowerBound
        for span in self {
            if span.lowerBound > start { gaps.append(start...Swift.min(span.lowerBound, whole.upperBound)) }
            start = Swift.max(start, span.upperBound)
            if start >= whole.upperBound { return gaps }
        }
        if start < whole.upperBound { gaps.append(start...whole.upperBound) }
        return gaps
    }
}
