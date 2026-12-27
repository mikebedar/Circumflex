import CoreGraphics

/// An item in front of a text frame, as the frame's lines meet it.
///
/// Everything here is in the text frame's own coordinates: the origin is at its top left, and lines run along x however the
/// frame is turned on the page.
struct Obstacle: Equatable {
    /// The part of the frame it can affect. A line wholly outside this is set as if the obstacle weren't there, which is how
    /// the composer knows what it can leave alone when one moves. Any of them can be infinite.
    let left: CGFloat
    let right: CGFloat
    let top: CGFloat
    let bottom: CGFloat
    /// Gaps it leaves that are narrower than this are no use to text.
    let minimumTextWidth: CGFloat
    /// Whether text is set as if it weren't there, and its lines slide out of the way afterwards.
    let slidesLines: Bool
    /// Whether text is set as if it weren't there, and is opened for it afterwards.
    let opensText: Bool

    /// Everywhere that's closed to text.
    private let closed: Silhouette
    private let behavior: Runaround.Behavior
    private let side: Runaround.Side
    /// Whether it's in the way in each of the frame's columns, if text has to jump there.
    private let isInTheWay: [CGRect: Bool]
    /// Which side of it has more room in each of them, if that's what decides where text goes.
    private let roomierSides: [CGRect: Runaround.Side]

    /// `nil` when the item can't affect the frame's text: it has no runaround, or it's nowhere near. An item beside the frame
    /// counts if it's within `margin` of it.
    init?(_ item: PageItem, over frame: PageItem, contours: ContourCache, margin: CGFloat = 0) {
        guard let runaround = item.runaround, let area = contours.area(of: item), let reach = area.reach else { return nil }
        let toFrame = item.placement.transform(to: frame.placement), page = frame.box
        (slidesLines, opensText) = (runaround.slidesLines, runaround.opensText)
        let near = runaround.isInverted ? page : page.insetBy(dx: -margin, dy: slidesLines ? -LineSlider.farthest : 0)
        // Most things are nowhere near, and their boxes are enough to tell.
        guard reach.applying(toFrame).intersects(near) else { return nil }
        let closed = Silhouette(area.closed, toFrame)
        guard let bounds = closed.bounds, (runaround.isInverted ? Silhouette(area.shape, toFrame) : closed).touches(near)
        else { return nil }
        self.closed = closed
        behavior = runaround.isInverted || slidesLines || opensText ? .beside : runaround.behavior
        side = runaround.isInverted ? .both : opensText && runaround.side == .both ? .largest : runaround.side
        minimumTextWidth = runaround.minimumTextWidth
        (left, right, top) = (bounds.minX, bounds.maxX, bounds.minY)
        bottom = behavior == .jumpToNextColumn ? .infinity : bounds.maxY
        func inEachColumn<Fact>(_ fact: (CGRect) -> Fact) -> [CGRect: Fact] {
            Dictionary((frame.textFrame?.columnRects(in: page.size) ?? []).map { ($0, fact($0)) }) { first, _ in first }
        }
        isInTheWay = behavior == .beside ? [:] : inEachColumn(closed.touches)
        roomierSides = behavior == .beside && side == .largest ? inEachColumn(closed.roomierSide) : [:]
    }

    /// The box on the page that an item can matter in, or `nil` if it never matters. It's no obstacle to a text frame whose own
    /// box on the page, `margin` included, doesn't meet this one.
    static func reach(of item: PageItem, contours: ContourCache) -> CGRect? {
        // Text can be turned, so what's above it may be anywhere around it.
        let around = item.runaround?.slidesLines == true ? LineSlider.farthest : 0
        return contours.area(of: item)?.reach?.applying(item.placement.toPage).insetBy(dx: -around, dy: -around)
    }

    /// The parts of `column` that a line between two heights can't use, left to right and not overlapping.
    func blocked(from minY: CGFloat, to maxY: CGFloat, in column: CGRect) -> [Span] {
        let measure = Span(column.minX, column.maxX)
        guard behavior == .beside else {
            return maxY > top && minY < bottom && isInTheWay[column] ?? closed.touches(column) ? [measure] : []
        }
        let spans = covered(from: minY, to: maxY, in: column)
        guard side != .both, let first = spans.first, let last = spans.last else { return spans }
        return [openSide(in: column) == .left ? Span(first.start, measure.end) : Span(measure.start, last.end)]
    }

    /// Which side of it text goes to in a column, if it goes to one of them only.
    func openSide(in column: CGRect) -> Runaround.Side {
        side == .left || side == .right ? side : roomierSides[column] ?? closed.roomierSide(in: column)
    }

    /// How far down it comes in a column, or `nil` if it's nowhere in it.
    func foot(in column: CGRect) -> CGFloat? {
        let lowest = min(bottom, column.maxY)
        var above = max(top, column.minY), below = lowest
        guard above < below, !covered(from: above, to: lowest, in: column).isEmpty else { return nil }
        while below - above > Silhouette.rounding {
            let middle = (above + below) / 2
            // In a column that's tall beyond all measure there needn't be a number between the two.
            guard middle > above, middle < below else { break }
            if covered(from: middle, to: lowest, in: column).isEmpty { below = middle } else { above = middle }
        }
        return below
    }

    /// Whether the part of it that's in a column is taller than something.
    func isTaller(than height: CGFloat, in column: CGRect) -> Bool {
        guard let foot = foot(in: column), foot - height > column.minY else { return false }
        return !covered(from: column.minY, to: foot - height, in: column).isEmpty
    }

    /// The parts of a line between two heights that it covers itself, whatever it does to the text beside it.
    func covered(from minY: CGFloat, to maxY: CGFloat, in rect: CGRect) -> [Span] {
        // Something that only borders on a column can seem to be in it by a hair, and mustn't close a whole side.
        closed.covered(from: minY, to: maxY).joined(in: Span(rect.minX, rect.maxX)).filter { $0.width > Silhouette.rounding }
    }

    /// The next place below `y` where a line could have more room than it has at `y`, as far as this obstacle goes, or infinity
    /// if there isn't one. Where there's a little more with every step down, it's no more than a point away.
    func nextOpening(below y: CGFloat, height: CGFloat, in column: CGRect) -> CGFloat {
        guard !blocked(from: y, to: y + height, in: column).isEmpty else { return .infinity }
        // Anything nearer than this may only be `y` itself, and looking there again would never end.
        let nearest = y + Silhouette.rounding
        guard behavior == .beside else { return max(nearest, bottom) }
        let next = closed.nextEnd(from: y, in: Span(column.minX, column.maxX))
        return max(nearest, next > nearest ? next : min(y + 1, bottom))
    }
}

private extension Silhouette {
    /// Which side of the area has more room in a column. It goes by all of the area that's in the column, so that text doesn't
    /// change sides part of the way down.
    func roomierSide(in column: CGRect) -> Runaround.Side {
        guard let bounds else { return .left }
        let measure = Span(column.minX, column.maxX), top = max(bounds.minY, column.minY), lines = 32
        let height = (min(bounds.maxY, column.maxY) - top) / CGFloat(lines)
        var difference: CGFloat = 0
        for line in 0..<lines where height > 0 {
            let y = top + CGFloat(line) * height, spans = covered(from: y, to: y + height).joined(in: measure)
            guard let first = spans.first, let last = spans.last else { continue }
            difference += (first.start - measure.start) - (measure.end - last.end)
        }
        return difference >= 0 ? .left : .right
    }
}
