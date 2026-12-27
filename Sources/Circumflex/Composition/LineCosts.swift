import CoreGraphics

/// How bad a way of breaking a paragraph looks. It's the sum of what's wrong with its lines, and the least is best.
struct LineCosts {
    private let planner: LinePlanner
    private let metrics: ParagraphMetrics
    private let em: CGFloat
    private let isJustified: Bool
    /// Whether lines are to be as full as each other, and not as full as they can be.
    private let isBalancing: Bool
    /// When they are, what it adds to have punctuation in the middle of a line that could have been at the end, for each point.
    ///
    /// Lines are judged by how long they look, and what's at the end hardly shows. But the more there is of that, the shorter
    /// they all look together. That says nothing about how even they are, and yet it would add this much to the sum. So a line
    /// that has none there has to pay the same.
    private let punctuation: CGFloat

    /// What it costs to put a hyphen in a word.
    let hyphen: CGFloat
    /// What it costs to have a second line in a row end in a hyphen, and any more after that.
    private let secondHyphen: CGFloat, thirdHyphen: CGFloat

    /// `rows` are the ones that the lines are to be balanced on, if they are, and `line` is where the first of them starts.
    init(_ planner: LinePlanner, balancing rows: [Row]? = nil, from line: LineStart? = nil) {
        self.planner = planner
        metrics = planner.metrics
        em = metrics.em
        isJustified = metrics.isJustified
        isBalancing = rows != nil
        if let rows, let line {
            let room = rows.lazy.flatMap(\.gaps).reduce(0) { $0 + $1.span.width }
            let text = metrics.ends[planner.stop(after: line.offset)] - line.position
            punctuation = 2 * max(0, 1 - text / max(1, room))
            let measure = rows.lazy.compactMap(\.gaps.first?.measure.width).max() ?? 0
            // A hyphen is as bad as a line that's a fifth too short.
            hyphen = measure / 25
            secondHyphen = measure / 25
            thirdHyphen = measure * 10
        } else {
            punctuation = 0
            hyphen = isJustified ? 35 : 100
            secondHyphen = 100
            thirdHyphen = Self.cost(ofLooseness: 6)
        }
    }

    /// What a line costs that doesn't end a paragraph, and how loose it is on a scale from 0 to 3.
    func line(_ line: LineStart, to end: LineEnd, in gap: Row.Gap) -> (cost: CGFloat, looseness: Int) {
        // Punctuation at either end hardly shows, so lines are judged without it if it's how long they look that matters.
        let hang = isBalancing ? metrics.hang(atStartOf: line) + metrics.hang(atEnd: end, of: line)
            : planner.hang(atStartOf: line, in: gap) + planner.hang(atEnd: end, of: line, in: gap)
        let empty = max(0, min(gap.span.width - metrics.width(of: line, to: end) + hang, gap.span.width))
        if isBalancing { return (cost(ofLeaving: empty, in: gap) + punctuation * max(0, metrics.mostHang - hang), 0) }
        let alone = isSingleWord(line, to: end) ? loneWord(leaving: empty / gap.span.width, in: gap) : 0
        guard isJustified else { return (cost(ofLeaving: empty, in: gap) + alone, 0) }
        let give = metrics.give(of: line, to: end), looseness = looseness(of: empty, give: give)
        return (cost(ofLeaving: empty, in: gap, give: give) + alone,
                looseness < 0.5 ? 0 : looseness < 1 ? 1 : looseness < 2 ? 2 : 3)
    }

    /// What it adds to have a single word by itself on a line, if it leaves some share of its room empty.
    ///
    /// When text is ragged that only shows if the word is short. When it's justified, any that has a whole line to itself looks
    /// like the end of a paragraph, and nothing is as bad as that. Beside a picture it's about as bad as a few lines with holes
    /// in them, and if the line goes on across the picture it does no harm.
    private func loneWord(leaving share: CGFloat, in gap: Row.Gap) -> CGFloat {
        guard isJustified else { return 1000 * share * share }
        guard gap.isAlone else { return 0 }
        return (gap.isWhole ? 1e8 : 3e6 * gap.span.width / gap.measure.width) * share * share
    }

    /// What the last line of a paragraph costs, or the last before a separator, if it isn't the only one.
    func lastLine(_ line: LineStart, to end: LineEnd, in gap: Row.Gap, afterHyphen: Bool) -> CGFloat {
        if isBalancing { return self.line(line, to: end, in: gap).cost }
        let stranded = isSingleWord(line, to: end) ? strandedWord(metrics.width(of: line, to: end)) : 0
        return stranded + (afterHyphen ? secondHyphen / 2 : 0)
    }

    /// What it costs to leave a single word on the last line, or part of one. The shorter it is, the worse it looks.
    private func strandedWord(_ width: CGFloat) -> CGFloat {
        guard isJustified else { return Self.cost(ofRaggedness: 5) }
        return Self.cost(ofLooseness: 3.8 - 0.8 * min(1, width / (6 * em)))
    }

    /// Whether there's no more than a word on a line, or part of one.
    private func isSingleWord(_ line: LineStart, to end: LineEnd) -> Bool {
        switch end {
        case .word(let index): index == line.next
        case .hyphen(let point): point.word == line.next
        case .character: true
        }
    }

    /// What it costs to leave a gap empty.
    func empty(_ gap: Row.Gap) -> CGFloat { cost(ofLeaving: gap.span.width, in: gap) + leeway }

    /// How much less a line can cost than one that starts at the same place and is longer.
    var leeway: CGFloat { isBalancing ? punctuation * metrics.mostHang : 0 }

    /// What it costs to go past a row because nothing fits it, and to a lower one: as much as leaving all of the space between
    /// them empty.
    func hole(from row: Row, to lower: Row, on strip: GalleyStrip) -> CGFloat {
        let foot = lower.column == row.column ? lower.y : strip.columns[row.column].bottom
        let lines = (foot - row.y) / max(1, row.height), share = min(1, lines)
        return max(1, lines) * row.gaps.reduce(0) { cost, gap in
            // It mustn't be any better than putting a single word there.
            let lone = isJustified && !isBalancing ? loneWord(leaving: share, in: gap) : 0
            return cost + self.cost(ofLeaving: gap.span.width * share, in: gap) + lone
        }
    }

    /// What it adds for a line to end in a hyphen when `count` lines in a row before it did.
    func hyphen(_ end: LineEnd, after count: Int) -> CGFloat {
        let again = count == 0 ? 0 : count == 1 ? secondHyphen : thirdHyphen
        if case .hyphen = end { return hyphen + again }
        return again
    }

    /// What it costs to have one line much looser than the one before.
    func contrast(_ looseness: Int, after previous: Int) -> CGFloat { abs(looseness - previous) > 1 ? Self.contrast : 0 }

    static let contrast: CGFloat = 100

    // MARK: Empty space

    /// What it costs to leave some of a gap empty, or to fill it by making wider spaces when there's that much give in them.
    ///
    /// The shorter a piece of a line is, the less it counts, or the text around it would be spoiled for the sake of a narrow
    /// place beside a picture where nothing fits well.
    private func cost(ofLeaving empty: CGFloat, in gap: Row.Gap, give: CGFloat = 0) -> CGFloat {
        if isBalancing { return empty * empty / gap.span.width }
        let share = gap.span.width / gap.measure.width
        if isJustified { return share * Self.cost(ofLooseness: looseness(of: empty, give: give)) }
        return share * Self.cost(ofRaggedness: empty / (2 * em))
    }

    /// How loose a line is. At 1, spaces are about half as wide again as they should be, and at 4 they're half an em wider.
    private func looseness(of empty: CGFloat, give: CGFloat) -> CGFloat { 4 * empty / max(give, em / 2) }

    /// These are the proportions that TeX uses. A line that's a little loose costs next to nothing, and one that's twice as
    /// loose costs far more than two of them. But once there are holes in a line, all that matters is how much of it they take
    /// up.
    private static func cost(ofLooseness looseness: CGFloat) -> CGFloat {
        let most: CGFloat = 4, bounded = min(looseness, most), badness = 1 + 10 * bounded * bounded * bounded
        return badness * badness * max(1, looseness / most)
    }

    /// The edge of ragged text is as even as it can be when the squares of what's missing from its lines add up to the least.
    private static func cost(ofRaggedness raggedness: CGFloat) -> CGFloat { 1 + 40 * raggedness * raggedness }
}
