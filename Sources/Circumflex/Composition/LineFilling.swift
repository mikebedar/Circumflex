import CoreGraphics

/// Fills one line after another with as much as each has room for, up to the end of the paragraph or a line separator.
struct LineFilling {
    private let planner: LinePlanner
    private let metrics: ParagraphMetrics
    private let costs: LineCosts
    private let stop: Int
    private var line: LineStart
    private var cursor: LinePlanner.Cursor
    /// How many lines in a row have ended in hyphens.
    private var hyphens = 0
    private(set) var rows: [Row] = []

    init(_ planner: LinePlanner, from start: LineStart, at cursor: LinePlanner.Cursor) {
        self.planner = planner
        self.cursor = cursor
        metrics = planner.metrics
        costs = LineCosts(planner)
        stop = metrics.stop(after: start.offset)
        line = start
    }

    mutating func fill(on finder: inout RowFinder) -> ParagraphPlan {
        var plan = ParagraphPlan(end: cursor.y)
        while line.offset < metrics.breaks[stop] {
            guard let filled = nextLine(on: &finder) else { return plan }
            plan.fragments += planner.line(of: filled.fragments)
            plan.end = filled.row.y + filled.height
            rows.append(filled.row)
            cursor = planner.cursor(after: filled.row.y, height: filled.height)
            (line, hyphens) = (filled.next, filled.hyphens)
        }
        plan.isComplete = true
        return plan
    }

    /// A row with as much text on it as there's room for.
    private struct Filled {
        let row: Row
        var fragments: [PlannedFragment] = []
        var height: CGFloat = 0
        /// What's left for the next line, and how many in a row have ended in hyphens by then.
        var next: LineStart, hyphens: Int
    }

    /// How tall a line is depends on what's on it, and how much room it has depends on that. So first it only gets what's no
    /// taller than its first word, or its first character if words can be broken anywhere. If something taller comes next, that
    /// goes on it if there's still room on a row that's as tall.
    private func nextLine(on finder: inout RowFinder) -> Filled? {
        let byCharacter = planner.wrapping.mode == .character
        var fullest: Filled?, height = metrics.leastHeight(at: line.offset, byCharacter: byCharacter)
        while true {
            let request = Row.Request(cursor: cursor, height: height, startsParagraph: line.offset == 0)
            guard let answer = finder.row(request, for: line) else { return fullest }
            let row = finder.rows[answer.row]
            let rise = metrics.rise(above: height, from: line.offset, upTo: stop, byCharacter: byCharacter)
            // Where a taller line only has room further down, the text that has room here comes first.
            if let fullest, row.y > fullest.row.y + 0.01 { return fullest }
            let filled = fill(row, before: rise)
            if fullest == nil || filled.height > height - 0.01 { fullest = filled }
            guard let rise, filled.next.next == rise.index else { return fullest }
            height = rise.height
        }
    }

    /// Fills the gaps in a row, up to anything that would make the line too tall for it.
    private func fill(_ row: Row, before rise: Rise?) -> Filled {
        var filled = Filled(row: row, next: line, hyphens: hyphens)
        for gap in row.gaps where filled.next.offset < metrics.breaks[stop] {
            guard let ends = planner.ends(of: filled.next, in: gap, before: rise) else { continue }
            let end = furthest(of: ends, on: filled.next, in: gap, after: filled.hyphens)
            filled.fragments.append(planner.fragment(filled.next, to: end, in: gap, of: row))
            filled.hyphens = metrics.endsInHyphen(end) ? filled.hyphens + 1 : 0
            filled.next = metrics.line(after: end)
        }
        filled.height = metrics.box(line.offset..<filled.next.offset).height
        return filled
    }

    /// The last of the ways that a line can end. A word is only hyphenated if the line looks better for it, and not if the two
    /// lines before end in hyphens, unless nothing else fits.
    private func furthest(of ends: LineEnds, on line: LineStart, in gap: Row.Gap, after hyphens: Int) -> LineEnd {
        guard case .any(let words, let hyphenating) = ends else {
            guard case .only(let end) = ends else { return .word(line.next) }
            return end
        }
        let word = LineEnd.word(words.last ?? line.next)
        let cost = words.isEmpty ? .infinity : costs.line(line, to: word, in: gap).cost
        guard let hyphenating, words.isEmpty || hyphens < 2 && cost > costs.hyphen,
              let point = planner.hyphens(in: hyphenating, on: line, in: gap).last.map(LineEnd.hyphen),
              costs.line(line, to: point, in: gap).cost + costs.hyphen < cost else { return word }
        return point
    }
}
