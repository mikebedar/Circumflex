import CoreGraphics

/// Where a paragraph's text goes: which part of it is on each line, and where the line is.
struct ParagraphPlan: Equatable {
    var fragments: [PlannedFragment] = []
    /// The foot of the last line, on the strip.
    var end: CGFloat = 0
    /// Whether all of the paragraph found room. When it didn't, the text after the last fragment is overset.
    var isComplete = false
    /// How far down the strip anything was looked at. If nothing changes above here, neither does the plan.
    var reach: CGFloat = 0
}

/// A line, or the part of one that's to one side of an obstacle.
struct PlannedFragment: Equatable {
    /// The text in it, as offsets into the paragraph, with the spaces it ends in.
    var range: Range<Int>
    /// The room it has, in the coordinates of the frame. Hanging punctuation takes this outside the column.
    var span: Span
    /// Which of the free parts of its line that is, counting in the direction of reading and including those left empty.
    var slot = 0
    /// The column it's in, counting along the strip.
    var column: Int
    /// The head of its line, on the strip.
    var y: CGFloat
    /// The height of its line and the baseline within it, which fragments on the same line share.
    var box: LineBox
    var endsInHyphen = false
    /// How much is added to each space between its words before TextKit justifies it. Without that, TextKit would spread the
    /// letters of a line that's this loose.
    var wordSpace: CGFloat = 0
    /// Whether there's nothing in it but the rest of a word that's broken, in a script without spaces. TextKit has its own idea
    /// of where such a word ends.
    var isRestOfWord = false
    /// Whether more of the same line follows, on the other side of an obstacle.
    var isContinued = false
}

/// Decides where a paragraph's lines break, and which parts of the strip they go in.
///
/// What it plans is what happens: TextKit is made to break each line where the plan says. TextKit has one say in it. When
/// all the text that's left would fit in a fragment, it never asks where to break, so a plan must not end one early.
struct LinePlanner {
    let metrics: ParagraphMetrics
    let wrapping: TextWrapping
    let strip: GalleyStrip
    /// The break that the text is planned up to, if that isn't the end of the paragraph.
    var end: Int?
    /// The lowest that a line can start.
    var lowest = CGFloat.infinity

    /// Where to start: at or below `y`, and not in the first `slot` free parts of a line that's exactly at `y`.
    struct Cursor: Hashable {
        var y: CGFloat
        var slot = 0
    }

    func plan(from start: Int = 0, at cursor: Cursor) -> ParagraphPlan {
        let isSearching = wrapping.mode == .balanced || wrapping.mode == .optimal
        let plan = plan(from: start, at: cursor, isSearching: isSearching)
        guard isSearching, !plan.isComplete else { return plan }
        // Text that doesn't all fit fills its lines, so that as much of it shows as can.
        var filled = self.plan(from: start, at: cursor, isSearching: false)
        filled.reach = max(filled.reach, plan.reach)
        return filled
    }

    /// Sets the text up to each line separator by itself, because what's after one starts on a new line whatever came before.
    private func plan(from start: Int, at cursor: Cursor, isSearching: Bool) -> ParagraphPlan {
        var finder = RowFinder(self, from: cursor.y), plan = ParagraphPlan(end: cursor.y, reach: cursor.y)
        var line = metrics.line(from: start), cursor = cursor
        let end = end.map { metrics.breaks[$0] } ?? metrics.length
        while line.offset < end {
            let before = finder.looks
            var filling = LineFilling(self, from: line, at: cursor), part = filling.fill(on: &finder)
            if isSearching, part.isComplete, part.fragments.count > 1 {
                var search = LineSearch(self, from: line, at: cursor, filling: filling.rows, looks: finder.looks - before)
                part = search.plan(on: &finder) ?? part
            }
            plan.fragments += part.fragments
            plan.end = part.end
            plan.reach = finder.reach
            guard part.isComplete, let last = part.fragments.last else { return plan }
            cursor = self.cursor(after: last.y, height: last.box.height)
            line = metrics.line(fromBreak: stop(after: line.offset))
        }
        plan.isComplete = true
        return plan
    }

    /// The break that a line from an offset can't go past.
    func stop(after offset: Int) -> Int { min(metrics.stop(after: offset), end ?? .max) }
}

/// The ways that a line can end in a gap.
enum LineEnds {
    /// There's no choice.
    case only(LineEnd)
    /// At any of some breaks, given by their indices, or with a hyphen in the word after them.
    case any(Range<Int>, hyphenating: Int?)
}

extension LinePlanner {
    /// How much less room a line is taken to have than TextKit gives it, and more text is taken to need, so that rounding can't
    /// make a difference to what fits.
    private static let hair: CGFloat = 0.01

    /// Where to look for the line after one. It's always further down, whatever the style says, so there's an end to them.
    func cursor(after y: CGFloat, height: CGFloat) -> Cursor { Cursor(y: y + max(1, height + metrics.style.lineSpacing)) }

    // MARK: What fits

    /// How wide a gap has to be for the text that a line starts with.
    struct Room {
        /// It fits in nothing narrower than this, unless it has to be broken because no line in the column could hold it.
        let least: CGFloat
        /// It fits in anything wider.
        let enough: CGFloat
    }

    func roomNeeded(by line: LineStart) -> Room {
        let first = firstEnd(of: line), enough = metrics.room(for: line, to: .word(first))
        guard wrapping.mode != .character else { return Room(least: 0, enough: enough) }
        let hangs = wrapping.hangsPunctuation
        var least = enough - (hangs ? metrics.hang(atEnd: .word(first), of: line) : 0)
        for point in metrics.hyphenPoints(inWord: first, on: line, byRule: wrapping.hyphenates) {
            least = min(least, metrics.room(for: line, to: .hyphen(point)) - (hangs ? point.hyphen : 0))
        }
        return Room(least: least - (hangs ? metrics.hang(atStartOf: line) : 0) - 0.1, enough: enough)
    }

    /// Whether a row has room for the text that a line starts with.
    func fits(_ line: LineStart, needing room: Room, in row: Row) -> Bool {
        row.gaps.contains { gap in
            if room.enough < gap.span.width { return true }
            if room.least > gap.span.width, fits(line, to: firstEnd(of: line), in: gap.whole) { return false }
            return ends(of: line, in: gap) != nil
        }
    }

    /// The first break that a line should get to, as an index.
    private func firstEnd(of line: LineStart) -> Int { line.offset == 0 ? metrics.firstEnd(from: 0) : line.next }

    /// How much of the punctuation that a line starts with hangs outside its gap. If there isn't room for all of it, none does.
    func hang(atStartOf line: LineStart, in gap: Row.Gap) -> CGFloat {
        guard wrapping.hangsPunctuation, gap.startMargin > 0 else { return 0 }
        let hang = metrics.hang(atStartOf: line)
        return hang <= gap.startMargin ? hang : 0
    }

    /// The same for what a line ends with.
    func hang(atEnd end: LineEnd, of line: LineStart, in gap: Row.Gap) -> CGFloat {
        guard wrapping.hangsPunctuation, gap.endMargin > 0 else { return 0 }
        let hang = metrics.hang(atEnd: end, of: line)
        return hang <= gap.endMargin ? hang : 0
    }

    /// Whether a gap has room for a line as far as a break.
    private func fits(_ line: LineStart, to index: Int, in gap: Row.Gap) -> Bool {
        let end = LineEnd.word(index)
        return metrics.room(for: line, to: end) - hang(atEnd: end, of: line, in: gap) <= width(for: line, in: gap) - Self.hair
    }

    /// The width that TextKit gets for a line in a gap, which depends on what it starts with if that can hang outside.
    private func width(for line: LineStart, in gap: Row.Gap) -> CGFloat {
        LineMeasure.width(in: Span(gap.span.start, gap.span.end + hang(atStartOf: line, in: gap)))
    }

    /// Where a line ends in a gap if it can end anywhere, or `nil` if there's no room for even one character.
    ///
    /// A picture that's wider than its column still has to go somewhere. It gets a line to itself, where nothing's in the way
    /// from one side to the other, and sticks out at the end.
    private func characterEnd(of line: LineStart, in gap: Row.Gap) -> LineEnd? {
        metrics.characterEnd(of: line, width: width(for: line, in: gap) - Self.hair)
            ?? (gap.isWhole ? metrics.pictureEnd(of: line) : nil)
    }

    /// The ways that a line can end in a gap, or `nil` if there's no room in it for any of its text.
    func ends(of line: LineStart, in gap: Row.Gap) -> LineEnds? {
        let stop = stop(after: line.offset)
        if wrapping.mode == .character {
            return characterEnd(of: line, in: gap).map { .only(metrics.offset(of: $0) > metrics.breaks[stop] ? .word(stop) : $0) }
        }
        let width = width(for: line, in: gap) - Self.hair
        let next = metrics.firstBreak(beyond: width, on: line, upTo: stop) { hang(atEnd: .word($0), of: line, in: gap) }
        if next > stop { return .only(.word(stop)) }
        let first = firstEnd(of: line)
        // It's hard to read a word that has a picture in the middle, so only the last gap on a line can end in a hyphen.
        let hyphenating = next >= first && gap.isLast ? next : nil
        if next > first || hyphenating.map({ !hyphens(in: $0, on: line, in: gap).isEmpty }) ?? false {
            return .any(first..<next, hyphenating: hyphenating)
        }
        // A word that no line in this column could hold is broken where it has to be.
        guard !fits(line, to: first, in: gap.whole) else { return nil }
        if next > line.next { return .only(.word(next - 1)) }
        guard let end = characterEnd(of: line, in: gap) else { return nil }
        if case .character(let offset) = end, let better = metrics.hardSpaceEnd(of: line, upTo: offset) { return .only(better) }
        return .only(end)
    }

    /// The same, for a line that mustn't get as far as something that would make it too tall for the row it's on.
    func ends(of line: LineStart, in gap: Row.Gap, before rise: Rise?) -> LineEnds? {
        guard let ends = ends(of: line, in: gap) else { return nil }
        guard let rise else { return ends }
        if wrapping.mode == .character {
            guard line.offset < rise.offset, case .only(let end) = ends else { return nil }
            return metrics.offset(of: end) > rise.offset ? .only(.character(rise.offset)) : ends
        }
        guard firstEnd(of: line) < rise.index else { return nil }
        switch ends {
        case .only(.word(let index)) where index >= rise.index: return .any(firstEnd(of: line)..<rise.index, hyphenating: nil)
        case .any(let words, let hyphenating) where hyphenating ?? words.upperBound >= rise.index:
            return .any(words.lowerBound..<min(rise.index, words.upperBound), hyphenating: nil)
        default: return ends
        }
    }

    /// The places where a line can end with a hyphen in a word that it doesn't have room for all of.
    ///
    /// TextKit only thinks of them when it runs out of room before the end of the word's letters. If it's a comma that doesn't
    /// fit, the whole word goes on the next line.
    func hyphens(in word: Int, on line: LineStart, in gap: Row.Gap) -> [HyphenPoint] {
        let width = width(for: line, in: gap)
        return metrics.hyphenPoints(inWord: word, on: line, byRule: wrapping.hyphenates).filter { point in
            let room = width + hang(of: point, on: line, in: gap)
            return metrics.room(for: line, to: .hyphen(point)) <= room - Self.hair
                && metrics.width(of: line, toLettersOf: point) >= room + Self.hair
        }
    }

    /// How much of a hyphen hangs outside the column. None of it does if that would make room for the rest of the word.
    private func hang(of point: HyphenPoint, on line: LineStart, in gap: Row.Gap) -> CGFloat {
        let hang = hang(atEnd: .hyphen(point), of: line, in: gap), room = width(for: line, in: gap) + hang
        return metrics.width(of: line, toLettersOf: point) >= room + Self.hair ? hang : 0
    }

    // MARK: Fragments

    /// The part of a line that's in a gap, with the room TextKit is to give it there.
    func fragment(_ line: LineStart, to end: LineEnd, in gap: Row.Gap, of row: Row) -> PlannedFragment {
        let width = metrics.width(of: line, to: end), stop = metrics.stop(after: line.offset), isLast: Bool, more: CGFloat
        let range = line.offset..<metrics.offset(of: end), isRestOfWord = metrics.isRestOfWord(line, to: end)
        var after = hang(atEnd: end, of: line, in: gap)
        // TextKit takes as much text as it can get, so there has to be too little room for any more than this.
        switch end {
        case .word(let index):
            isLast = index == stop
            more = isLast ? .infinity : isRestOfWord ? metrics.width(of: line, past: range.upperBound)
                : metrics.width(of: line, to: .word(stop))
        case .hyphen(let point):
            isLast = false
            more = metrics.width(of: line, toLettersOf: point)
            after = hang(of: point, on: line, in: gap)
        case .character(let offset):
            isLast = false
            more = metrics.width(of: line, past: offset)
        }
        let before = hang(atStartOf: line, in: gap)
        let whole = gap.span.width + before + after, most = more - 5 * Self.hair
        var least = metrics.room(for: line, to: end), wordSpace: CGFloat = 0
        // A tab by itself that's wider than its column ends where that does.
        if metrics.isBlank(range) { least = min(least, whole) }
        // What ends at a tab stop stays there.
        var room = metrics.isHeldByTab(range) ? least : max(least, min(whole, most))
        // TextKit makes the spaces this much wider, and a bit more, before it starts to spread the letters.
        let give = metrics.shareForTextKit * metrics.give(of: line, to: end), isLoose = whole - width > give || whole > most
        if metrics.isJustified, room > least, !isLast, isLoose, !wrapping.spreadsLetters, !metrics.hasUnspacedScript(in: range) {
            let spaces = metrics.wordSpaces(in: range).count
            if spaces == 0 {
                // A word by itself stays as wide as it is.
                room = least
            } else if !metrics.hasArabicScript(in: range) {
                // TextKit adds the last bit, and gets it exactly right. In Arabic it lengthens the joins between letters instead.
                room = max(least, whole)
                wordSpace = max(0, room - width - min(give, (more - width) / 2)) / CGFloat(spaces)
            }
        }
        // What's too wide sticks out where the line ends.
        let share = room > whole ? (metrics.isRightToLeft ? 1 : 0) : metrics.shareOnLeft
        let start = gap.span.start - (metrics.isRightToLeft ? after : before) + (whole - room) * share
        var fragment = PlannedFragment(range: range, span: Span(start, start + room), slot: gap.slot, column: row.column,
                                       y: row.y, box: LineBox(height: 0, baseline: 0))
        if case .hyphen = end { fragment.endsInHyphen = true }
        fragment.isRestOfWord = isRestOfWord
        fragment.wordSpace = wordSpace
        return fragment
    }

    /// Makes one line of the fragments that are on it.
    func line(of fragments: [PlannedFragment]) -> [PlannedFragment] {
        guard let start = fragments.first?.range.lowerBound, let end = fragments.last?.range.upperBound else { return [] }
        let box = metrics.box(start..<end)
        return fragments.enumerated().map { number, fragment in
            var fragment = fragment
            fragment.box = box
            fragment.isContinued = number < fragments.count - 1
            return fragment
        }
    }
}
