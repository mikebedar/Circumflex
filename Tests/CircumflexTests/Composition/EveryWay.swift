import CoreGraphics
@testable import Circumflex

/// Breaks a paragraph into lines in every way there is, one after another, and keeps the best by the same costs as a search.
///
/// It uses no shortcuts, so it takes hours for anything longer than a dozen words or so.
struct EveryWay {
    private let planner: LinePlanner
    private let metrics: ParagraphMetrics
    private let costs: LineCosts
    private let isBalancing: Bool
    private let limit: Int
    private(set) var count = 0
    private(set) var cost = CGFloat.infinity
    /// The lines of the best way, and of any that are as good.
    private(set) var best: [[PlannedFragment]] = []

    /// A way of getting some of the way through a paragraph.
    private struct Way {
        var line: LineStart
        var cost: CGFloat = 0
        var hyphens = 0
        var looseness: Int?
        var fragments: [PlannedFragment] = []
    }

    init(_ planner: LinePlanner, from start: Int = 0, at cursor: LinePlanner.Cursor = .init(y: 0)) {
        self.planner = planner
        metrics = planner.metrics
        let line = planner.metrics.line(from: start)
        var filling = LineFilling(planner, from: line, at: cursor), finder = RowFinder(planner, from: cursor.y)
        _ = filling.fill(on: &finder)
        isBalancing = planner.wrapping.mode == .balanced
        costs = LineCosts(planner, balancing: isBalancing ? filling.rows.map(\.gaps[0].measure.width).max() : nil)
        limit = filling.rows.count + (isBalancing ? 0 : 1)
        goOn(Way(line: line), at: cursor, rows: 0)
    }

    /// Tries every row that the next line can go on, which depends on how tall it turns out to be.
    private mutating func goOn(_ way: Way, at cursor: LinePlanner.Cursor, rows: Int) {
        guard rows < limit else { return }
        var heights: [CGFloat] = []
        for end in metrics.breaks[way.line.next]...metrics.length {
            let height = metrics.box(way.line.offset..<end).height
            if !heights.contains(where: { abs($0 - height) < 0.01 }) { heights.append(height) }
        }
        func look(for height: CGFloat) -> (row: Row, first: Row)? {
            // A new finder has nothing to go by but the strip.
            var finder = RowFinder(planner, from: cursor.y)
            let request = Row.Request(cursor: cursor, height: height, startsParagraph: way.line.offset == 0)
            return finder.row(request, for: way.line).map { (finder.rows[$0.row], finder.rows[$0.passed ?? $0.row]) }
        }
        guard let first = look(for: metrics.leastHeight(at: way.line.offset))?.first else { return }
        for height in heights {
            guard let row = look(for: height)?.row else { continue }
            var way = way
            if row.y > first.y + 0.01 { way.cost += costs.hole(from: first, to: row, on: planner.strip) }
            fill(row, from: 0, way, head: way.fragments.count, rows: rows)
        }
    }

    private mutating func fill(_ row: Row, from number: Int, _ way: Way, head: Int, rows: Int) {
        guard number < row.gaps.count else {
            guard let height = height(of: way.fragments[head...], on: row) else { return }
            var way = way
            way.fragments[head...] = planner.line(of: Array(way.fragments[head...]))[...]
            return goOn(way, at: planner.cursor(after: row.y, height: height), rows: rows + 1)
        }
        let gap = row.gaps[number]
        let start = way.fragments.count > head ? way.fragments[head].range.lowerBound : way.line.offset
        let rise = metrics.breaks.firstIndex { $0 > start && metrics.box(start..<$0).height > row.height + 0.01 }.map { tall in
            Rise(offset: max(start, tall > 0 ? metrics.breaks[tall - 1] : 0), index: tall,
                 height: metrics.box(start..<metrics.breaks[tall]).height)
        }
        guard let ends = planner.ends(of: way.line, in: gap, before: rise) else {
            var way = way
            way.cost += costs.empty(gap)
            return fill(row, from: number + 1, way, head: head, rows: rows)
        }
        var all: [LineEnd]
        switch ends {
        case .only(let end): all = [end]
        case .any(let words, let hyphenating):
            all = words.map { .word($0) }
            let fullest = words.last.map { costs.line(way.line, to: .word($0), in: gap).cost } ?? .infinity
            if let hyphenating, fullest > costs.hyphen {
                all += planner.hyphens(in: hyphenating, on: way.line, in: gap).map { .hyphen($0) }
            }
        }
        for end in all {
            var next = Way(line: metrics.line(after: end), cost: way.cost, fragments: way.fragments)
            next.fragments.append(planner.fragment(way.line, to: end, in: gap, of: row))
            if metrics.offset(of: end) == metrics.length {
                count += 1
                guard !isBalancing || rows == limit - 1 else { continue }
                guard height(of: next.fragments[head...], on: row) != nil else { continue }
                next.cost += costs.lastLine(way.line, to: end, in: gap, afterHyphen: way.hyphens > 0)
                if isBalancing { for gap in row.gaps[(number + 1)...] { next.cost += costs.empty(gap) } }
                guard next.cost < cost + 1e-6 else { continue }
                if next.cost < cost - 1e-6 { best = [] }
                cost = min(cost, next.cost)
                next.fragments[head...] = planner.line(of: Array(next.fragments[head...]))[...]
                best.append(next.fragments)
                continue
            }
            let (cost, looseness) = costs.line(way.line, to: end, in: gap)
            next.cost += cost
            next.looseness = looseness
            if let previous = way.looseness { next.cost += costs.contrast(looseness, after: previous) }
            if metrics.endsInHyphen(end) {
                next.cost += costs.hyphen(end, after: way.hyphens)
                next.hyphens = way.hyphens + 1
            }
            fill(row, from: number + 1, next, head: head, rows: rows)
        }
    }

    /// How tall a line is, or `nil` if the row it's on was meant for one that's taller or not as tall.
    private func height(of line: ArraySlice<PlannedFragment>, on row: Row) -> CGFloat? {
        let start = line.first!.range.lowerBound, height = metrics.box(start..<line.last!.range.upperBound).height
        let word = metrics.box(start..<metrics.breaks.first { $0 > start }!).height
        return abs(max(height, word) - row.height) < 0.01 ? height : nil
    }
}
