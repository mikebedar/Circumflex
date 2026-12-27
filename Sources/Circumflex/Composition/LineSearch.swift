import CoreGraphics

/// Finds the best way to break a paragraph into lines, or the part of one up to a line separator.
///
/// There are far too many ways to try them all. But how good the text can look from some place on doesn't depend on how it got
/// there, so it's enough to find the best way to each place that a line could start, a line at a time.
struct LineSearch {
    /// A place in the text where a line could start, and the best way of getting there.
    private struct Place {
        var line: LineStart
        var cost: CGFloat = 0
        /// How many lines in a row before it end in hyphens, up to two, and how loose the last line is. The cost of the next one
        /// depends on them, so the best way of getting here does too.
        var hyphens: Int8 = 0, looseness: Int8 = 0
        /// Whether the line that ends here was given a hyphen.
        var isHyphenated = false
        /// Where the line that ends here starts, and the row and the gap that it's in.
        var previous: Int32 = -1, lastRow: Int32 = -1, gap: Int32 = 0
        /// Another place at the same offset.
        var sibling: Int32 = -1
        /// The row it's on if it's on one, and where the text on that row starts. How tall it has to be depends on all of that.
        var row: Int32 = -1, head: Int32 = 0
        /// Where to look for the next row if it isn't.
        var y: CGFloat = 0

        /// Whether the text can't look better after another place than it can after this one.
        func isNoWorse(than other: Place) -> Bool {
            cost + (looseness == other.looseness ? 0 : LineCosts.contrast) <= other.cost && hyphens <= other.hyphens
                && row == other.row && head == other.head && abs(y - other.y) < 0.001
        }
    }

    /// Places that are all as many lines on as each other, without any that are no better than another.
    private struct Stage {
        private var places: [Int] = []
        /// The last one that was added at each offset into the text.
        private var latest: [Int32]
        private let start: Int

        init(_ text: Range<Int>) {
            start = text.lowerBound
            latest = Array(repeating: -1, count: text.count + 1)
        }

        mutating func add(_ place: Place, to all: inout [Place]) {
            let offset = place.line.offset - start
            var other = latest[offset]
            while other >= 0 {
                if all[Int(other)].isNoWorse(than: place) { return }
                if place.isNoWorse(than: all[Int(other)]) {
                    let sibling = all[Int(other)].sibling
                    all[Int(other)] = place
                    all[Int(other)].sibling = sibling
                    return
                }
                other = all[Int(other)].sibling
            }
            places.append(all.count)
            all.append(place)
            all[all.count - 1].sibling = latest[offset]
            latest[offset] = Int32(all.count - 1)
        }

        /// Hands over the places, or only the most promising if there are too many, and makes room for others.
        mutating func take(_ most: Int, of all: [Place], cost: (Place) -> CGFloat) -> [Int] {
            for place in places { latest[all[place].line.offset - start] = -1 }
            defer { places = [] }
            guard places.count > most,
                  let furthest = places.max(by: { all[$0].line.offset < all[$1].line.offset }) else { return places }
            var best = places.map { (cost(all[$0]), $0) }.sorted { $0 < $1 }.prefix(most).map(\.1)
            // From the place that's furthest on, filling the lines always gets to the end in time.
            if !best.contains(furthest) { best[most - 1] = furthest }
            return best.sorted()
        }
    }

    private let planner: LinePlanner
    private let metrics: ParagraphMetrics
    private let costs: LineCosts
    private let isBalancing: Bool
    private let start: LineStart, cursor: LinePlanner.Cursor
    /// The break that the text ends at.
    private let stop: Int
    /// How much room there's likely to be on each of the rows that the text can take and all that come after it.
    private let room: [CGFloat]
    /// How many rows the text can take, and which one it's got to.
    private let limit: Int
    private var number = 0
    /// How many times it may look at the strip. With an outline in the way that takes longer than everything else, and a very
    /// awkward one has no end of places to look at. It hardly ever comes to this. When it does, it makes do with the rows it
    /// knows.
    let looks: Int
    private var places: [Place] = []
    private var along: Stage, below: Stage
    /// The place that the best way so far ends at, and what it costs in all.
    private var last: Place?, least = CGFloat.infinity

    /// `rows` are the ones that the text takes if every line is filled, and `looks` is how many times it had to look at the strip
    /// for that.
    init(_ planner: LinePlanner, from line: LineStart, at cursor: LinePlanner.Cursor, filling rows: [Row], looks: Int) {
        self.planner = planner
        self.cursor = cursor
        start = line
        metrics = planner.metrics
        stop = planner.stop(after: line.offset)
        isBalancing = planner.wrapping.mode == .balanced
        costs = LineCosts(planner, balancing: isBalancing ? rows : nil, from: line)
        // It can be worth taking a line more than the text needs, to avoid something ugly.
        limit = rows.count + (isBalancing ? 0 : 1)
        self.looks = 400 + 4 * looks
        along = Stage(line.offset..<metrics.breaks[stop])
        below = along
        let widths = rows.map { $0.gaps.reduce(0) { $0 + $1.span.width } }
        var room: [CGFloat] = [0]
        for width in (isBalancing ? [] : widths.suffix(1)) + widths.reversed() { room.append(room[room.count - 1] + width) }
        self.room = room.reversed()
    }

    /// The best plan there is, or `nil` if it can't find any.
    ///
    /// It goes through the text twice. The first time it only follows up the three most promising places at the end of each line,
    /// which finds a good way. The second time it can drop any that's already worse than that, so it can afford to follow 32, or
    /// more if there are few lines. In a plain column that's all of them that matter.
    mutating func plan(on finder: inout RowFinder) -> ParagraphPlan? {
        var plan: ParagraphPlan?
        let looks = finder.looks + looks
        for most in [3, max(32, 600 / limit)] {
            last = nil
            look(on: &finder, within: looks, keeping: most)
            if let last { plan = self.plan(to: last, on: finder.rows) }
        }
        return plan
    }

    private mutating func look(on finder: inout RowFinder, within looks: Int, keeping most: Int) {
        places.removeAll(keepingCapacity: true)
        places.append(Place(line: start, looseness: -1, y: cursor.y))
        number = 0
        var list = [0]
        while number < limit, !list.isEmpty {
            list = openRows(for: list, on: &finder, within: looks)
            var gap = 0
            while !list.isEmpty {
                for index in list { setLines(from: index, in: gap, on: finder.rows) }
                list = along.take(most, of: places) { $0.cost }
                gap += 1
            }
            number += 1
            list = below.take(most, of: places, cost: prospect)
        }
    }

    /// What a place is likely to cost in the end.
    private func prospect(_ place: Place) -> CGFloat {
        let text = metrics.ends[stop] - place.line.position, room = room[number]
        // If there's no longer enough room for the rest of the text, it's as good as lost.
        guard text < room else { return place.cost + 1e12 }
        // The least it can cost to leave some room empty is if all lines are as empty as each other.
        return isBalancing ? place.cost + (room - text) * (room - text) / room : place.cost
    }

    /// Puts each of some places on the row that its line goes on. There can be several for one, because a line that has something
    /// tall on it needs more room.
    private mutating func openRows(for list: [Int], on finder: inout RowFinder, within looks: Int) -> [Int] {
        var open: [Int] = []
        open.reserveCapacity(list.count)
        for index in list {
            let start = places[index], cursor = LinePlanner.Cursor(y: start.y, slot: number == 0 ? cursor.slot : 0)
            var height: CGFloat? = metrics.leastHeight(at: start.line.offset), top: Int?
            while let tall = height {
                let request = Row.Request(cursor: cursor, height: tall, startsParagraph: start.line.offset == 0)
                if let answer = finder.row(request, for: start.line, within: looks) {
                    var place = start
                    // The first one is for a line that's no taller than it has to be, so there's no room anywhere above it.
                    let first = top ?? answer.passed ?? answer.row
                    if finder.rows[answer.row].y > finder.rows[first].y + 0.01 {
                        place.cost += costs.hole(from: finder.rows[first], to: finder.rows[answer.row], on: planner.strip)
                    }
                    top = first
                    (place.row, place.head) = (Int32(answer.row), Int32(start.line.offset))
                    open.append(places.count)
                    places.append(place)
                }
                height = metrics.rise(above: tall, from: start.line.offset, upTo: stop)?.height
            }
        }
        return open
    }

    // MARK: Lines

    /// Tries every way of ending a line that starts at a place, in one of the gaps of the row that it's on.
    private mutating func setLines(from index: Int, in number: Int, on rows: [Row]) {
        let start = places[index], row = rows[Int(start.row)]
        guard number < row.gaps.count else { return moveDown(start, from: row) }
        let gap = row.gaps[number], rise = metrics.rise(above: row.height, from: Int(start.head), upTo: stop)
        guard let ends = planner.ends(of: start.line, in: gap, before: rise) else {
            var place = start
            place.cost += costs.empty(gap)
            if place.cost < least { along.add(place, to: &places) }
            return
        }
        switch ends {
        case .only(let end):
            _ = add(end, to: start, at: index, in: number, of: row)
        case .any(let words, let hyphenating):
            // The shorter a line is the more it costs, so it's no use going on once it's too much. Only tabs can change that.
            for word in words.reversed() {
                guard add(.word(word), to: start, at: index, in: number, of: row) || metrics.hasTabs else { break }
            }
            let fullest = words.last.map { costs.line(start.line, to: .word($0), in: gap).cost } ?? .infinity
            guard let hyphenating, fullest > costs.hyphen else { return }
            for point in planner.hyphens(in: hyphenating, on: start.line, in: gap).reversed() {
                guard add(.hyphen(point), to: start, at: index, in: number, of: row) else { break }
            }
        }
    }

    /// Ends the line that starts at a place, and says whether that or a shorter one can cost less than the best way so far.
    private mutating func add(_ end: LineEnd, to start: Place, at index: Int, in number: Int, of row: Row) -> Bool {
        let gap = row.gaps[number]
        var place = Place(line: metrics.line(after: end), cost: start.cost, previous: Int32(index), lastRow: start.row,
                          gap: Int32(number), row: start.row, head: start.head)
        if case .word(stop) = end {
            guard !isBalancing || self.number == limit - 1, height(of: place, on: row) != nil else { return true }
            // If the paragraph goes on after it, it's a line like any other.
            place.cost += stop < metrics.stop(after: start.line.offset) ? costs.line(start.line, to: end, in: gap).cost
                : costs.lastLine(start.line, to: end, in: gap, afterHyphen: start.hyphens > 0)
            if isBalancing { place.cost += row.gaps[(number + 1)...].reduce(0) { $0 + costs.empty($1) } }
            if place.cost < least { (last, least) = (place, place.cost) }
            return true
        }
        let (cost, looseness) = costs.line(start.line, to: end, in: gap)
        place.cost += cost
        guard place.cost < least else { return place.cost < least + costs.leeway }
        place.looseness = Int8(looseness)
        if start.looseness >= 0 { place.cost += costs.contrast(looseness, after: Int(start.looseness)) }
        if metrics.endsInHyphen(end) {
            place.cost += costs.hyphen(end, after: Int(start.hyphens))
            place.hyphens = min(2, start.hyphens + 1)
            if case .hyphen = end { place.isHyphenated = true }
        }
        guard place.cost < least else { return true }
        if number < row.gaps.count - 1 { along.add(place, to: &places) } else { moveDown(place, from: row) }
        return true
    }

    /// Takes a place from the end of its row to where the next one is to be looked for.
    private mutating func moveDown(_ place: Place, from row: Row) {
        guard number < limit - 1, let height = height(of: place, on: row) else { return }
        var place = place
        place.y = planner.cursor(after: row.y, height: height).y
        (place.row, place.head) = (-1, 0)
        below.add(place, to: &places)
    }

    /// How tall the line is that a place is at the end of, or `nil` if that's not what was expected when its row was looked for.
    private func height(of place: Place, on row: Row) -> CGFloat? {
        guard !metrics.hasEvenLines else { return row.height }
        let head = Int(place.head), height = metrics.box(head..<place.line.offset).height
        return abs(max(height, metrics.leastHeight(at: head)) - row.height) < 0.01 ? height : nil
    }

    // MARK: The plan

    private func plan(to last: Place, on rows: [Row]) -> ParagraphPlan {
        var plan = ParagraphPlan(isComplete: true), place = last, line: [PlannedFragment] = [], lines: [[PlannedFragment]] = []
        while place.previous >= 0 {
            let start = places[Int(place.previous)], row = rows[Int(place.lastRow)], gap = row.gaps[Int(place.gap)]
            line.insert(planner.fragment(start.line, to: end(of: start.line, at: place), in: gap, of: row), at: 0)
            if start.lastRow != place.lastRow {
                lines.append(planner.line(of: line))
                line = []
            }
            place = start
        }
        plan.fragments = lines.reversed().flatMap { $0 }
        if let last = plan.fragments.last { plan.end = last.y + last.box.height }
        return plan
    }

    /// How a line ends that goes from its start to a place.
    private func end(of line: LineStart, at place: Place) -> LineEnd {
        let offset = place.line.offset, next = metrics.breaks.firstIndex(after: offset - 1)
        if place.isHyphenated {
            let points = metrics.hyphenPoints(inWord: next, on: line, byRule: planner.wrapping.hyphenates)
            if let point = points.first(where: { $0.offset == offset }) { return .hyphen(point) }
        }
        return next < metrics.breaks.count && metrics.breaks[next] == offset ? .word(next) : .character(offset)
    }
}
