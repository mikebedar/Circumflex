import CoreGraphics

/// All the columns of a chain of frames, laid end to end as one strip that a story runs down.
///
/// Printers set type in a galley, one long column, and cut it up to fit the page. TextKit can only fill one container, so
/// this does the same: `y` runs on from the foot of each column to the head of the next, in the same frame or the one it's
/// linked to, and `x` is always in the coordinates of the frame the column is in.
struct GalleyStrip {
    struct Column: Equatable {
        /// Which frame of the chain it's in, and which column of the frame it is, in the order they're filled.
        let frame: Int
        let index: Int
        /// Where it is in the frame.
        let rect: CGRect
        /// What's in front of it.
        let obstacles: [Obstacle]
        /// That, and what's next to it, which punctuation mustn't hang into. What the text next to it opens for isn't one of
        /// those: it makes no difference to the text in this column.
        let surroundings: [Obstacle]
        /// Where its head is on the strip.
        let top: CGFloat
        /// How much of each line is left empty at either end.
        var slack = LineSlots.Margins()

        var bottom: CGFloat { top + min(rect.height, GalleyStrip.pitch / 2) }
        /// As much again on either side. Nothing hangs further than that.
        var vicinity: CGRect { Self.vicinity(of: rect) }

        static func vicinity(of rect: CGRect) -> CGRect { rect.insetBy(dx: -rect.width, dy: 0) }

        /// The y in the frame of a y on the strip.
        func frameY(_ y: CGFloat) -> CGFloat { y - top + rect.minY }
    }

    private(set) var columns: [Column]

    /// Every column has the same length of strip to itself, however tall it is, so that changing one doesn't move the rest.
    private static let pitch: CGFloat = 1_000_000
    /// How far a line may overhang the foot of a column or what it's next to, to allow for rounding.
    static let tolerance: CGFloat = 0.01

    init(frames: [FlowFrame], isRightToLeft: Bool = false) {
        var columns: [Column] = []
        for (number, frame) in frames.enumerated() {
            let rects = frame.columnRects(isRightToLeft: isRightToLeft)
            for (index, rect) in rects.enumerated() where rect.width > 0 && rect.height > 0 {
                func obstacles(near rect: CGRect) -> [Obstacle] {
                    frame.obstacles.filter {
                        $0.left < rect.maxX && $0.right > rect.minX && $0.top < rect.maxY && $0.bottom > rect.minY
                    }
                }
                let inside = obstacles(near: rect), around = obstacles(near: Column.vicinity(of: rect))
                columns.append(Column(frame: number, index: index, rect: rect, obstacles: inside,
                                      surroundings: around.filter { !$0.opensText || inside.contains($0) },
                                      top: CGFloat(columns.count) * Self.pitch))
            }
        }
        self.columns = columns
    }

    /// The same strip, with this much of each line in one of the columns left empty at either end.
    func shorteningLines(by slack: LineSlots.Margins, in column: Int) -> GalleyStrip {
        var strip = self
        strip.columns[column].slack = slack
        return strip
    }

    /// All of a line in one of the columns, as it is with nothing in the way. `nil` if its indents leave nothing of it.
    func measure(in column: Int, indents: LineIndents) -> Span? {
        let rect = columns[column].rect, indents = indents.fitted(to: rect.width)
        return indents.applied(to: [indents.reach(in: Span(rect.minX, rect.maxX))], least: Self.tolerance).first
    }

    /// The first column whose foot is at or below `y`.
    func column(at y: CGFloat) -> Int? {
        var low = 0, high = columns.count
        while low < high {
            let middle = (low + high) / 2
            if columns[middle].bottom < y { low = middle + 1 } else { high = middle }
        }
        return low < columns.count ? low : nil
    }

    /// `y` moved down by `distance`, but no further than the foot of the column it's in, because space between paragraphs
    /// isn't carried over to the next one.
    func y(_ y: CGFloat, movedBy distance: CGFloat) -> CGFloat {
        guard let index = column(at: y), y >= columns[index].top else { return y }
        return min(y + distance, columns[index].bottom)
    }

    /// The first place at or below `y` where a line has room.
    ///
    /// - Parameters:
    ///   - lowest: Where to stop looking.
    ///   - hangs: Whether its punctuation can hang outside the column, where there's nothing in the way.
    ///   - isEnough: Whether what has to go on the line fits in the parts of it that are free.
    func slots(atOrBelow y: CGFloat, downTo lowest: CGFloat = .infinity, height: CGFloat, indents: LineIndents,
               hangs: Bool = false, isEnough: (LineSlots) -> Bool = { _ in true }) -> LineSlots? {
        guard let first = column(at: y) else { return nil }
        for number in first..<columns.count where columns[number].top <= lowest {
            let column = columns[number], last = min(lowest, column.bottom - height + Self.tolerance)
            guard let measure = measure(in: number, indents: indents) else { continue }
            func room(at y: CGFloat) -> LineSlots? {
                guard y <= last else { return nil }
                let spans = open(column, at: y, height: height, indents: indents)
                var slots = LineSlots(y: y, column: number, spans: spans, measure: measure)
                if hangs { slots.margins = margins(of: column, beside: measure, at: y, height: height) }
                return slots.spans.isEmpty || !isEnough(slots) ? nil : slots
            }
            var y = max(y, column.top), shut = y, slots = room(at: y)
            while slots == nil, y <= last, let next = next(below: y, height: height, in: column, hangs: hangs) {
                shut = y
                y = next
                slots = room(at: y)
            }
            guard var slots else { continue }
            // The last step may have been a little too long, so go back up to the exact place.
            while slots.y - shut > Self.tolerance {
                let middle = (slots.y + shut) / 2
                if let there = room(at: middle) { slots = there } else { shut = middle }
            }
            return slots
        }
        return nil
    }

    /// The next place down to look for room, or `nil` if a line never has more of it than here. That takes something in its way
    /// to come to an end, or to get narrower.
    private func next(below y: CGFloat, height: CGFloat, in column: Column, hangs: Bool) -> CGFloat? {
        let top = column.frameY(y), rect = hangs ? column.vicinity : column.rect
        let nearby = hangs ? column.surroundings : column.obstacles
        let next = nearby.map { $0.nextOpening(below: top, height: height, in: rect) }.min()
        return next.flatMap { $0 < .infinity ? y + $0 - top : nil }
    }

    /// The parts of a line at `y` that nothing is in the way of.
    private func open(_ column: Column, at y: CGFloat, height: CGFloat, indents: LineIndents) -> [Span] {
        let top = column.frameY(y), indents = indents.fitted(to: column.rect.width)
        let line = indents.reach(in: Span(column.rect.minX, column.rect.maxX))
        var blocked: [Span] = [], narrowest: CGFloat = 0
        for obstacle in column.obstacles {
            guard obstacle.top < top + height - Self.tolerance, obstacle.bottom > top + Self.tolerance else { continue }
            // Two parts of one outline leave as much room between them as two outlines do.
            let spans = obstacle.blocked(from: top + Self.tolerance, to: top + height - Self.tolerance, in: column.rect)
            guard !spans.isEmpty else { continue }
            blocked += spans
            narrowest = max(narrowest, obstacle.minimumTextWidth)
        }
        var parts = blocked.gaps(in: line), slack = column.slack
        if slack.left > 0, slack.right > 0 {
            // It's centered text that has some at both ends, and that stays in the middle of each part.
            parts = parts.map { Span($0.start + slack.left, $0.end - slack.right) }
            slack = .init()
        }
        return indents.applied(to: parts, least: max(narrowest, Self.tolerance), and: slack)
    }

    /// How far it's clear on either side of a line's measure.
    private func margins(of column: Column, beside measure: Span, at y: CGFloat, height: CGFloat) -> LineSlots.Margins {
        let top = column.frameY(y), vicinity = column.vicinity
        var margins = LineSlots.Margins(left: measure.start - vicinity.minX, right: vicinity.maxX - measure.end)
        for obstacle in column.surroundings where !obstacle.opensText {
            for span in obstacle.covered(from: top + Self.tolerance, to: top + height - Self.tolerance, in: vicinity) {
                if span.start < measure.start { margins.left = min(margins.left, max(0, measure.start - span.end)) }
                if span.end > measure.end { margins.right = min(margins.right, max(0, span.start - measure.end)) }
            }
        }
        return margins
    }

    /// A part of the strip that's different from what it was.
    struct Change: Equatable {
        let span: Span
        /// Whether it's only next to the column, and so makes no difference to text that doesn't hang.
        var isBeside = false
    }

    /// The parts of this strip that are different from another. Text that doesn't come near them is set the same way on both.
    func changes(from old: GalleyStrip) -> [Change] {
        var changes: [Change] = []
        for number in 0..<max(columns.count, old.columns.count) {
            let head = CGFloat(number) * Self.pitch, whole = Span(head, head + Self.pitch)
            guard number < columns.count, number < old.columns.count else { changes.append(Change(span: whole)); continue }
            let new = columns[number], old = old.columns[number]
            if new == old { continue }
            guard new.rect.origin == old.rect.origin, new.rect.width == old.rect.width else {
                changes.append(Change(span: whole))
                continue
            }
            if new.rect.height != old.rect.height {
                changes.append(Change(span: Span(min(new.bottom, old.bottom), whole.end)))
            }
            for (these, others) in [(new, old), (old, new)] {
                for obstacle in these.surroundings where !others.surroundings.contains(obstacle) {
                    let top = head + obstacle.top - new.rect.minY, bottom = head + obstacle.bottom - new.rect.minY
                    changes.append(Change(span: Span(max(whole.start, top), min(whole.end, bottom)),
                                          isBeside: !these.obstacles.contains(obstacle)))
                }
            }
        }
        return changes
    }
}

/// How far a line's text is kept from the ends of the room it has.
///
/// Beside a picture, that room doesn't start at the edge of the column. If indents were counted from there regardless, a
/// picture at the edge would swallow them, and you couldn't see where a paragraph begins.
struct LineIndents: Equatable {
    /// From the end the text starts at.
    var head: CGFloat = 0
    /// From the end it runs to, as in a paragraph style: zero or less. A positive one is how far text may run from the edge
    /// of the column that it starts at.
    var tail: CGFloat = 0
    var isRightToLeft = false

    /// How much of a column they leave for text at least, unless it's narrower than that itself.
    static let leastLeft: CGFloat = 24

    /// The same indents, or smaller ones in a column that's too narrow for them. If they left nothing of it, the text would have
    /// nowhere to go, nor would anything that comes after it.
    func fitted(to width: CGFloat) -> LineIndents {
        var fitted = self
        let least = min(width, Self.leastLeft)
        if tail > 0 { fitted.tail = max(tail, least) }
        let most = (tail > 0 ? min(fitted.tail, width) : width) - least, both = max(0, head) + max(0, -tail)
        guard both > most else { return fitted }
        fitted.head = max(0, head) * most / both
        if tail < 0 { fitted.tail = tail * most / both }
        return fitted
    }

    /// The part of a column that text can reach.
    func reach(in column: Span) -> Span {
        guard tail > 0, tail < column.width else { return column }
        return isRightToLeft ? Span(column.end - tail, column.end) : Span(column.start, column.start + tail)
    }

    /// The free parts of a line, less its indents and some more at either end, and without any that are then narrower than `least`.
    func applied(to parts: [Span], least: CGFloat, and more: LineSlots.Margins = .init()) -> [Span] {
        let near = max(0, head), far = max(0, -tail)
        let left = (isRightToLeft ? far : near) + more.left, right = (isRightToLeft ? near : far) + more.right
        var parts = parts.filter { $0.width >= least }
        while let first = parts.first {
            if first.width >= left + least { parts[0].start += left; break }
            parts.removeFirst()
        }
        while let last = parts.last {
            if last.width >= right + least { parts[parts.count - 1].end -= right; break }
            parts.removeLast()
        }
        return parts
    }
}

/// A line's place on the strip, and the parts of it that are free for text.
struct LineSlots: Equatable {
    struct Margins: Equatable {
        var left: CGFloat = 0
        var right: CGFloat = 0
    }

    var y: CGFloat
    /// The column it's in, counting along the strip.
    var column: Int
    /// The free parts, left to right.
    var spans: [Span]
    /// All of the line between its indents, as if nothing were in the way.
    var measure: Span
    /// How far punctuation could hang outside that before it met something, or nothing if it doesn't hang.
    var margins = Margins()
}
