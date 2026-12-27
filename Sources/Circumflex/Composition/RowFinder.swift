import CoreGraphics

/// A line on the strip, and the parts of it that are free, in the order they're read.
struct Row {
    struct Gap {
        let span: Span
        /// Which of the free parts it is.
        let slot: Int
        /// All of the line, as it would be with nothing in the way.
        let measure: Span
        /// How far punctuation could hang outside either end: not at all if there's something in the way there.
        let startMargin: CGFloat, endMargin: CGFloat
        /// Whether nothing comes after it.
        let isLast: Bool

        /// Whether nothing's in the way on its line.
        var isWhole: Bool { span.width > measure.width - 0.01 }

        /// Whether it's the only part of its line that's free.
        var isAlone: Bool { slot == 0 && isLast }

        var whole: Gap {
            Gap(span: measure, slot: 0, measure: measure, startMargin: .infinity, endMargin: .infinity, isLast: true)
        }

        /// Whether anything that fits in another gap fits in this one.
        func holds(all other: Gap) -> Bool {
            span.start <= other.span.start && span.end >= other.span.end
                && startMargin >= other.startMargin && endMargin >= other.endMargin && (isLast || !other.isLast)
        }
    }

    /// What was asked for: a line at or below a place, for text of some height that may start a paragraph.
    struct Request: Hashable {
        var cursor: LinePlanner.Cursor
        var height: CGFloat
        var startsParagraph: Bool
    }

    let y: CGFloat
    /// The height that was asked for.
    let height: CGFloat
    let column: Int
    let gaps: [Gap]
}

/// Finds the rows that lines go on, and remembers what it saw for as long as it takes to plan a paragraph.
///
/// With an outline in the way, seeing what's free at some height is most of the work of a plan, and a search for the best way to
/// break a paragraph asks about the same part of the strip again and again. So it only goes down there once.
struct RowFinder {
    /// Where a line goes, as indices of `rows`.
    struct Answer {
        let row: Int
        /// The first row that had any room at all, if the line didn't fit there.
        var passed: Int?
    }

    /// Lines that have the same places free.
    private struct Kind: Hashable {
        let height: CGFloat, startsParagraph: Bool
    }

    /// What it knows of the way down the strip for lines of one kind.
    fileprivate struct Descent {
        /// The parts it has been down, in order and apart from each other. Each ends at a step, or never if nothing more is free.
        var parts: [Span] = []
        /// The rows it came to that had any room, as indices, from the top down. What doesn't fit on one of them doesn't fit
        /// anywhere above the next.
        var steps: [Int] = []
        /// Where there's room again before a step that comes a long way after the last.
        var openings: [Int: CGFloat] = [:]
        /// Exactly where a line goes that fits on a step, by where in the text it starts.
        var places: [Int: [Int: Int]] = [:]
    }

    private let planner: LinePlanner
    private(set) var rows: [Row] = []
    private var firsts: [Row.Request: Int] = [:], latest: (request: Row.Request, first: Int)?
    private var descents: [Kind: Descent] = [:]
    /// How many times it has seen what's free at some height.
    private(set) var looks = 0
    /// How far down the strip it has looked.
    private(set) var reach: CGFloat

    init(_ planner: LinePlanner, from y: CGFloat) {
        self.planner = planner
        reach = y
    }

    /// The first row with room for the text that a line starts with. `nil` if there's none, or if it would have to look somewhere
    /// new when it has already looked `limit` times.
    mutating func row(_ request: Row.Request, for line: LineStart, within limit: Int = .max) -> Answer? {
        var request = request
        let kind = Kind(height: request.height, startsParagraph: request.startsParagraph), room = planner.roomNeeded(by: line)
        if request.cursor.slot > 0 {
            // The line has text on it already. If what's left of it is too narrow, this goes on the one below.
            if let rest = rest(of: request.cursor, kind), planner.fits(line, needing: room, in: rows[rest]) {
                return Answer(row: rest)
            }
            request.cursor = planner.cursor(after: request.cursor.y, height: request.height)
        }
        // Most places that a search has reached at some point are on the same row.
        if latest?.request != request {
            guard let first = firsts[request] ?? first(from: request.cursor.y, kind, within: limit) else { return nil }
            firsts[request] = first
            latest = (request, first)
        }
        guard let first = latest?.first else { return nil }
        if planner.fits(line, needing: room, in: rows[first]) { return Answer(row: first) }

        // It goes down the steps that are known, and on from there.
        let top = rows[first].y
        var y = top
        while y < .infinity {
            if let part = part(around: y, kind) {
                let step = steps(below: y, kind).first {
                    rows[$0].y <= part.end && planner.fits(line, needing: room, in: rows[$0])
                }
                if let step { return Answer(row: place(for: line, needing: room, on: step, below: top, kind), passed: first) }
                y = part.end
            } else {
                guard looks < limit else { return nil }
                let place = goDown(from: y, kind) { $0.planner.fits(line, needing: room, in: $1) }
                if let place { return Answer(row: place, passed: first) }
            }
        }
        return nil
    }

    // MARK: On the way down

    /// The first row at or below a place that has anything free.
    private mutating func first(from y: CGFloat, _ kind: Kind, within limit: Int) -> Int? {
        guard looks < limit else { return nil }
        if let slots = slots(from: y, downTo: y, kind) { return add(row(in: slots, kind)) }
        // If there's nothing free before the next part that it has been down, there may be further down that one.
        if part(around: y, kind) == nil, let row = goDown(from: y, kind, isEnough: { _, _ in true }) { return row }
        guard let step = steps(below: y, kind).first else { return nil }
        return slots(from: max(y, opening(before: step, kind)), kind).map { add(row(in: $0, kind)) }
    }

    /// Goes down a new part of the strip, to the first row that's good enough or to where it has been before.
    private mutating func goDown(from y: CGFloat, _ kind: Kind, isEnough: (RowFinder, Row) -> Bool) -> Int? {
        let next = descents[kind]?.parts.first { $0.start > y }?.start ?? .infinity
        var steps: [Int] = [], isFound = false
        let slots = slots(from: y, downTo: next, kind) { finder, slots in
            let row = finder.row(in: slots, kind), isGood = isEnough(finder, row)
            // It steps down until there's enough room, and then goes back up to the exact place. Others will take the same steps.
            if !isFound { steps.append(finder.add(row)) }
            isFound = isFound || isGood
            return isGood
        }
        var descent = descents[kind] ?? Descent()
        let end = isFound ? rows[steps[steps.count - 1]].y : next
        descent.add(steps, from: y, to: end, on: rows)
        let place = slots.map { add(row(in: $0, kind)) }
        if let place, let step = steps.last, steps.count == 1 { descent.openings[step] = rows[place].y }
        descents[kind] = descent
        return place
    }

    /// Exactly where a line goes that fits on a step, but not on the one before it or on the row at `top`.
    private mutating func place(for line: LineStart, needing room: LinePlanner.Room, on step: Int, below top: CGFloat,
                                _ kind: Kind) -> Int {
        if let known = descents[kind]?.places[step]?[line.offset], rows[known].y >= top { return known }
        let slots = slots(from: max(top, opening(before: step, kind)), kind) { finder, slots in
            finder.planner.fits(line, needing: room, in: finder.row(in: slots, kind))
        }
        let place = slots.map { add(row(in: $0, kind)) } ?? step
        descents[kind]?.places[step, default: [:]][line.offset] = place
        return place
    }

    /// Where to begin looking for the exact place of a line that fits on a step but not on the one before.
    ///
    /// There may be nothing free between the two for a long way, and going down there takes many looks. So that's only done once,
    /// to see where it opens again.
    private mutating func opening(before step: Int, _ kind: Kind) -> CGFloat {
        if let known = descents[kind]?.openings[step] { return known }
        let y = rows[step].y
        guard let above = descents[kind]?.steps.last(where: { rows[$0].y < y }).map({ rows[$0] }) else { return y }
        guard y - above.y > kind.height else { return above.y }
        let slots = slots(from: above.y, downTo: y, kind) { finder, slots in
            finder.row(in: slots, kind).gaps.contains { gap in !above.gaps.contains { $0.holds(all: gap) } }
        }
        let opening = slots?.y ?? above.y
        descents[kind]?.openings[step] = opening
        return opening
    }

    private func part(around y: CGFloat, _ kind: Kind) -> Span? { descents[kind]?.parts.first { $0.start <= y && y < $0.end } }

    private func steps(below y: CGFloat, _ kind: Kind) -> ArraySlice<Int> {
        guard let steps = descents[kind]?.steps else { return [] }
        return steps[(steps.firstIndex { rows[$0].y > y } ?? steps.count)...]
    }

    // MARK: Looking at the strip

    private mutating func slots(from y: CGFloat, downTo lowest: CGFloat = .infinity, _ kind: Kind,
                                isEnough: (inout RowFinder, LineSlots) -> Bool = { _, _ in true }) -> LineSlots? {
        let planner = planner, metrics = planner.metrics, style = metrics.style
        let indents = LineIndents(head: kind.startsParagraph ? style.firstLineHeadIndent : style.headIndent,
                                  tail: style.tailIndent, isRightToLeft: metrics.isRightToLeft)
        let slots = planner.strip.slots(atOrBelow: y, downTo: min(lowest, planner.lowest), height: kind.height, indents: indents,
                                        hangs: planner.wrapping.hangsPunctuation) { slots in
            looks += 1
            reach = max(reach, slots.y + kind.height)
            return isEnough(&self, slots)
        }
        if slots == nil { reach = max(reach, lowest + kind.height) }
        return slots
    }

    /// The part of a line that's after the text it has on it.
    private mutating func rest(of cursor: LinePlanner.Cursor, _ kind: Kind) -> Int? {
        guard let slots = slots(from: cursor.y, downTo: cursor.y, kind) else { return nil }
        let row = row(in: slots, kind)
        return add(Row(y: row.y, height: row.height, column: row.column, gaps: row.gaps.filter { $0.slot >= cursor.slot }))
    }

    private mutating func add(_ row: Row) -> Int {
        rows.append(row)
        return rows.count - 1
    }

    private func row(in slots: LineSlots, _ kind: Kind) -> Row {
        let isRightToLeft = planner.metrics.isRightToLeft, space = planner.metrics.em / 4
        var spans: [Span] = isRightToLeft ? slots.spans.reversed() : slots.spans
        // The words on either side of something very narrow would run together, so they're kept as far apart as a space would.
        for index in spans.indices.dropFirst() {
            if isRightToLeft {
                spans[index].end = min(spans[index].end, spans[index - 1].start - space)
            } else {
                spans[index].start = max(spans[index].start, spans[index - 1].end + space)
            }
        }
        let last = spans.lastIndex { $0.width > 0 }
        let gaps = spans.enumerated().filter { $0.element.width > 0 }.map { slot, span in
            let left = span.start == slots.measure.start ? slots.margins.left : 0
            let right = span.end == slots.measure.end ? slots.margins.right : 0
            return Row.Gap(span: span, slot: slot, measure: slots.measure, startMargin: isRightToLeft ? right : left,
                           endMargin: isRightToLeft ? left : right, isLast: slot == last)
        }
        return Row(y: slots.y, height: kind.height, column: slots.column, gaps: gaps)
    }
}

private extension RowFinder.Descent {
    /// Adds the steps it took from one place down to another, and joins that to what it knew above and below.
    mutating func add(_ new: [Int], from start: CGFloat, to end: CGFloat, on rows: [Row]) {
        var part = Span(start, end)
        for other in parts where other.start <= part.end && other.end >= part.start {
            part = Span(min(part.start, other.start), max(part.end, other.end))
        }
        parts.removeAll { $0.start <= part.end && $0.end >= part.start }
        parts.insert(part, at: parts.firstIndex { $0.start > part.start } ?? parts.count)
        let index = steps.firstIndex { rows[$0].y >= start } ?? steps.count
        steps.insert(contentsOf: new.filter { step in !steps.contains { rows[$0].y == rows[step].y } }, at: index)
        steps.sort { rows[$0].y < rows[$1].y }
    }
}
