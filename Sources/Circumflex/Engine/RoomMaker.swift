import CoreGraphics

/// Sets a story, and opens it for what comes up in the middle of it (``Runaround/Behavior/makeRoom``).
///
/// First its ``StoryComposer`` sets it as if none of that were there, and if there isn't any, that's all. Otherwise this goes
/// through the lines once more from the top. Each goes right below the one before it, just as it was. Where something is in its
/// way, the words from there on are set again beside that, as far as one of the lines ended, so that all below it can stay as
/// they were too.
///
/// Neither the planner nor TextKit knows of this. They get the words beside something as they'd get any others.
final class RoomMaker {
    private let composer = StoryComposer()
    private var story: PageStory?
    private var frames: [FlowFrame] = []
    private var flow: StoryFlow?
    /// The paragraphs whose lines have gone somewhere else, by the ones that the composer has.
    private var opened: [ObjectIdentifier: (original: Paragraph, copy: Paragraph)] = [:]

    func compose(_ story: PageStory, in frames: [FlowFrame]) -> StoryFlow {
        guard frames.contains(where: \.isOpened) else {
            (self.story, flow, opened) = (nil, nil, [:])
            return composer.compose(story, in: frames)
        }
        if let flow, story == self.story, frames == self.frames { return flow }
        _ = composer.compose(story, in: frames.map(\.closed))
        let strip = GalleyStrip(frames: frames, isRightToLeft: composer.isRightToLeft)
        let flow = composer.flow(of: paragraphs(on: strip))
        (self.story, self.frames, self.flow) = (story, frames, flow)
        return flow
    }

    /// The story's paragraphs with everything on the strip, as far as there's room for them.
    private func paragraphs(on strip: GalleyStrip) -> [Paragraph] {
        let changes = strip.changes(from: composer.strip)
        var opening = Opening(composer.paragraphs, from: composer.strip, to: strip), paragraphs: [Paragraph] = []
        var opened: [ObjectIdentifier: (original: Paragraph, copy: Paragraph)] = [:]
        for (number, paragraph) in composer.paragraphs.enumerated() {
            var head: CGFloat = 0
            if let previous = paragraphs.last {
                guard let plan = previous.plan, plan.isComplete else { break }
                head = opening.head(of: number, after: plan.end)
            }
            if paragraph.isPlanned(from: head, despite: changes) { paragraphs.append(paragraph); continue }
            let copy = self.opened[ObjectIdentifier(paragraph)]?.copy ?? Paragraph(paragraph)
            let plan = opening.plan(number, from: head)
            copy.take(plan, from: max(head, opening.foot), on: strip, like: paragraph)
            if copy.lines == nil { Typesetter.set(copy, on: strip) }
            opened[ObjectIdentifier(paragraph)] = (paragraph, copy)
            paragraphs.append(copy)
        }
        self.opened = opened
        return paragraphs
    }
}

private extension FlowFrame {
    /// Whether there's anything in front of it that its text opens for.
    var isOpened: Bool { obstacles.contains(where: \.opensText) }
    /// The same frame without that.
    var closed: FlowFrame {
        FlowFrame(id: id, size: size, textFrame: textFrame, obstacles: obstacles.filter { !$0.opensText })
    }
}

/// One way down a story that opens for something.
private struct Opening {
    /// Somewhere in the text. The end of a paragraph is the start of the next one.
    struct Place: Comparable {
        var paragraph: Int, offset: Int

        static func < (one: Place, other: Place) -> Bool { (one.paragraph, one.offset) < (other.paragraph, other.offset) }
    }

    /// The room beside something.
    struct Room {
        let column: Int, foot: CGFloat
        /// Whether it's on the left of that.
        let isOnLeft: Bool
        /// How much shorter the lines in it are than they could be.
        var slack: CGFloat = 0
    }

    /// The paragraphs as they were set with nothing in the way, and the strip that they were set on.
    private let paragraphs: [Paragraph], closed: GalleyStrip
    /// The strip with everything on it.
    private let strip: GalleyStrip
    /// Up to where the text goes beside something, and the room it has there.
    private var beside: (end: Place, room: Room)?
    /// The foot of what the text was opened for last. The next line that's as it was goes below that.
    private(set) var foot: CGFloat = 0

    /// The height that lines may overlap by and still count as one below the other.
    private static let hair = GalleyStrip.tolerance

    init(_ paragraphs: [Paragraph], from closed: GalleyStrip, to strip: GalleyStrip) {
        (self.paragraphs, self.closed, self.strip) = (paragraphs, closed, strip)
    }

    /// Where a paragraph starts if the one before it ends at some height.
    func head(of number: Int, after end: CGFloat) -> CGFloat {
        strip.y(end, movedBy: paragraphs[number].space(after: paragraphs[number - 1]))
    }

    /// Where the lines of a paragraph go, or `nil` if it has to be planned as if it had never been set.
    mutating func plan(_ number: Int, from head: CGFloat) -> ParagraphPlan? {
        let paragraph = paragraphs[number], length = paragraph.metrics.length, planner = LinePlanner(paragraph, on: strip)
        var rows = RowFinder(planner, from: head), oldRows = RowFinder(LinePlanner(paragraph, on: closed), from: head)
        var plan = ParagraphPlan(end: head), lines = (paragraph.plan?.lines ?? [])[...], offset = 0, y = head
        /// Whether everything has been where it was so far. Then the next line is too, if there's still room for it.
        var isInPlace = paragraph.isPlanned(from: head, despite: [])
        while offset < length {
            if let beside, beside.end <= Place(paragraph: number, offset: offset) {
                foot = max(foot, beside.room.foot)
                self.beside = nil
            }
            if y < foot { (y, isInPlace) = (foot, false) }
            if let beside {
                let end = beside.end.paragraph == number ? beside.end.offset : length
                var room = beside.room, planner = self.planner(for: paragraph, upTo: end, in: room)
                var part = planner.plan(from: offset, at: .init(y: y))
                if !part.isComplete {
                    // TextKit has ended a line sooner than it was asked to, so it takes more room than it should. Then the lines
                    // are as long as they can be, and the last one goes below the foot if it has to.
                    room.slack = 0
                    planner = self.planner(for: paragraph, upTo: end, in: room)
                    planner.lowest = .infinity
                    part = planner.plan(from: offset, at: .init(y: y))
                }
                plan.add(part)
                guard part.isComplete, let last = part.fragments.last else { return plan }
                (offset, y, isInPlace) = (end, planner.cursor(after: last.y, height: last.box.height).y, false)
                continue
            }
            lines = lines.drop { $0.start < offset }
            if let line = lines.first, line.start == offset,
               let row = row(for: line, of: paragraph, from: isInPlace ? line.y : y, &rows) {
                isInPlace = isInPlace && row.y == line.y
                if let old = self.row(for: line, of: paragraph, from: line.y, &oldRows), old.y == line.y,
                   row.holds(line, from: old, isRightToLeft: paragraph.isRightToLeft) {
                    plan.add(line, from: old, to: row)
                    (offset, y) = (line.end, planner.cursor(after: row.y, height: line.height).y)
                    continue
                }
                if makeRoom(for: line, of: number, from: y, on: row) {
                    // The room was measured from there. With shorter lines, a search from higher up could end on another row.
                    y = row.y
                    continue
                }
            }
            // It's in a column of another width, or beside something else, or there's nothing to go by.
            if offset == 0 { return nil }
            let rest = planner.plan(from: offset, at: .init(y: y))
            plan.add(rest)
            plan.isComplete = rest.isComplete
            return plan
        }
        plan.isComplete = true
        return plan
    }

    // MARK: Lines that stay as they are

    /// The first row at or below `y` that has room for the text that a line starts with.
    private func row(for line: ArraySlice<PlannedFragment>, of paragraph: Paragraph, from y: CGFloat,
                     _ rows: inout RowFinder) -> Row? {
        let request = Row.Request(cursor: .init(y: y), height: height(of: line, of: paragraph), startsParagraph: line.start == 0)
        return rows.row(request, for: paragraph.metrics.line(from: line.start)).map { rows.rows[$0.row] }
    }

    /// How tall a row has to be for a line.
    private func height(of line: ArraySlice<PlannedFragment>, of paragraph: Paragraph) -> CGFloat {
        let isBroken = paragraph.wrapping.mode == .character
        return max(line.height, paragraph.metrics.leastHeight(at: line.start, byCharacter: isBroken))
    }

    // MARK: Words that go beside something

    /// Opens the text for what's in the way on the row where a line would go, if it can go no higher than `y`. `false` if there's
    /// nothing there that it opens for, or if the rest of the paragraph has to be set around that.
    private mutating func makeRoom(for line: ArraySlice<PlannedFragment>, of number: Int, from y: CGFloat, on row: Row) -> Bool {
        let column = strip.columns[row.column], height = height(of: line, of: paragraphs[number])
        /// What a line would be beside if it started here.
        func neighbors(at y: CGFloat) -> [Obstacle] {
            column.obstacles.filter {
                $0.opensText && !$0.blocked(from: y + Self.hair, to: y + height - Self.hair, in: column.rect).isEmpty
            }
        }
        func foot(of things: [Obstacle]) -> CGFloat? { things.compactMap { $0.foot(in: column.rect) }.max() }
        let things = neighbors(at: column.frameY(row.y))
        guard let first = things.first, var end = foot(of: things) else { return false }
        // Where there's no room for a line between two of them, it opens for both at once.
        while let next = foot(of: neighbors(at: end)), next > end + Self.hair { end = next }
        let foot = min(column.top + end - column.rect.minY, column.bottom)

        let start = Place(paragraph: number, offset: line.start), all = Place(paragraph: paragraphs.count, offset: 0)
        var room = Room(column: row.column, foot: foot, isOnLeft: first.openSide(in: column.rect) == .left)
        let last = run(from: start, to: all, at: row.y, in: room)
        if last == all {
            beside = (all, room)
            return true
        }
        let ends = lineEnds(after: start, upTo: last).suffix(3)
        guard let end = ends.last(where: { run(from: start, to: $0, at: row.y, in: room) == $0 }) else {
            // Where there isn't room for one line's words, nothing goes beside it. That would leave a gap beside something that's
            // no taller than a line, though, so the paragraph is set around that if there's any room to speak of.
            let most = height + paragraphs[number].style.lineSpacing + Self.hair
            let isLow = foot - y < most && !things.contains { $0.isTaller(than: most, in: column.rect) }
            if isLow, last >= Place(paragraph: number, offset: (line.start + line.end) / 2) { return false }
            self.foot = foot
            return true
        }
        // A paragraph can end anywhere beside it, but in the middle of one there mustn't be a gap below. The shorter the lines are,
        // the more of them the words take, until they go all the way down and the last one is full.
        if end.offset > 0 {
            var least: CGFloat = 0, most = column.rect.width / 3
            for _ in 0..<7 {
                room.slack = (least + most) / 2
                if run(from: start, to: end, at: row.y, in: room) == end { least = room.slack } else { most = room.slack }
            }
            room.slack = least
        }
        beside = (end, room)
        return true
    }

    /// How far the text from one place to another gets beside something if it starts right at `y`, no line starts below the foot of
    /// that, and there's no gap between any two of them. Beside something round there can be room for a few words at the top and
    /// for a few at the foot, and those wouldn't belong together.
    private func run(from start: Place, to end: Place, at y: CGFloat, in room: Room) -> Place {
        var place = start, y = y
        while place < end {
            let paragraph = paragraphs[place.paragraph], length = paragraph.metrics.length
            let planner = planner(for: paragraph, upTo: place.paragraph == end.paragraph ? end.offset : length, in: room)
            let part = planner.plan(from: place.offset, at: .init(y: y))
            for line in part.lines {
                if line.y > y + (place == start ? 1 : line.height) { return place }
                place.offset = line.end
                y = planner.cursor(after: line.y, height: line.height).y
            }
            guard part.isComplete else { break }
            if place.offset == length {
                place = Place(paragraph: place.paragraph + 1, offset: 0)
                if place.paragraph < paragraphs.count { y = head(of: place.paragraph, after: part.end) }
            }
        }
        return place
    }

    /// Plans a paragraph beside something, up to one of the places where a line can end.
    private func planner(for paragraph: Paragraph, upTo end: Int, in room: Room) -> LinePlanner {
        // What's left of a line is where it is on any line of such a paragraph. Justified text stays at the edge of the column.
        let metrics = paragraph.metrics, shareOnLeft = metrics.isJustified ? room.isOnLeft ? 0 : 1 : metrics.shareOnLeft
        let slack = LineSlots.Margins(left: room.slack * shareOnLeft, right: room.slack * (1 - shareOnLeft))
        var planner = LinePlanner(paragraph, on: strip.shorteningLines(by: slack, in: room.column))
        planner.end = metrics.breaks.firstIndex(after: end - 1)
        planner.lowest = room.foot - Self.hair
        return planner
    }

    /// Where the lines between two places ended, as long as that wasn't in the middle of a word.
    private func lineEnds(after start: Place, upTo last: Place) -> [Place] {
        (start.paragraph...min(last.paragraph, paragraphs.count - 1)).flatMap { number -> [Place] in
            let metrics = paragraphs[number].metrics
            return (paragraphs[number].plan?.lines ?? []).compactMap { line in
                guard metrics.breaks[metrics.breaks.firstIndex(after: line.end - 1)] == line.end else { return nil }
                let isLast = line.end == metrics.length
                let end = Place(paragraph: isLast ? number + 1 : number, offset: isLast ? 0 : line.end)
                return end > start && end <= last ? end : nil
            }
        }
    }
}

private extension LinePlanner {
    init(_ paragraph: Paragraph, on strip: GalleyStrip) {
        self.init(metrics: paragraph.metrics, wrapping: paragraph.wrapping, strip: strip)
    }
}

private extension ParagraphPlan {
    mutating func add(_ part: ParagraphPlan) {
        fragments += part.fragments
        if !part.fragments.isEmpty { end = part.end }
        reach = max(reach, part.reach)
    }

    /// Adds a line just as it was on another row.
    mutating func add(_ line: ArraySlice<PlannedFragment>, from old: Row, to row: Row) {
        let way = (row.gaps.first?.measure.start ?? 0) - (old.gaps.first?.measure.start ?? 0)
        fragments += line.map {
            var fragment = $0
            fragment.span = Span(fragment.span.start + way, fragment.span.end + way)
            (fragment.column, fragment.y) = (row.column, row.y)
            return fragment
        }
        end = row.y + line.height
        reach = max(reach, end)
    }
}

/// The fragments of a line.
private extension ArraySlice<PlannedFragment> {
    var start: Int { self[startIndex].range.lowerBound }
    var end: Int { self[endIndex - 1].range.upperBound }
    var y: CGFloat { self[startIndex].y }
    var height: CGFloat { self[startIndex].box.height }
}

private extension Row {
    /// Whether a line would be the same on this row as on another.
    func holds(_ line: ArraySlice<PlannedFragment>, from old: Row, isRightToLeft: Bool) -> Bool {
        guard let whole = gaps.first?.measure, let oldWhole = old.gaps.first?.measure, gaps.count == old.gaps.count else {
            return false
        }
        func isClose(_ one: CGFloat, _ another: CGFloat) -> Bool { abs(one - another) < GalleyStrip.tolerance }
        return isClose(whole.width, oldWhole.width) && zip(gaps, old.gaps).allSatisfy { gap, old in
            guard isClose(gap.span.start - whole.start, old.span.start - oldWhole.start),
                  isClose(gap.span.end - whole.start, old.span.end - oldWhole.start) else { return false }
            guard let text = line.first(where: { $0.slot == old.slot })?.span else { return true }
            // What hangs outside mustn't meet anything here either.
            let left = old.span.start - text.start, right = text.end - old.span.end
            return min(isRightToLeft ? right : left, old.startMargin) < gap.startMargin + GalleyStrip.tolerance
                && min(isRightToLeft ? left : right, old.endMargin) < gap.endMargin + GalleyStrip.tolerance
        }
    }
}
