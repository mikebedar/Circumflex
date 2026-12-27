import UIKit
@testable import Circumflex

/// Reads a page the way a printer's reader reads a proof: goes through every line that was set and says everything that's
/// wrong with it.
///
/// It knows the rules of the page from the documentation. Whatever it needs it works out from the page and the text by itself,
/// and it never asks the engine, so a mistake can't pass because it was made twice.
///
/// What it can't know is where a line was before it slid aside, or before the text was opened for something. So it has the page set
/// without whatever that was for, goes through that by the same rules as any other page, and then sees to it that every line went
/// from there as it should.
final class Proofreader {
    struct Problem: CustomStringConvertible {
        enum Kind: String, CaseIterable {
            /// The flow has the wrong stories, frames or columns for the page.
            case wrongFrames
            /// Text that's neither on a line nor overset, or that's overset and on a line.
            case lostText
            /// Text that's on two lines, or on one that comes before the text it follows.
            case repeatedText
            /// A line that shows text other than its own.
            case wrongText
            case outsideColumn
            /// Lines that run into each other.
            case overlap
            /// Parts of one line that don't share a baseline or a height, or are in the wrong order.
            case unevenLine
            /// A line whose box is too small for what's on it.
            case tooSmall
            /// Text nearer than the outset to something in front of it, or in a gap that's too narrow to use.
            case tooClose
            case brokenWord
            /// Room that was passed over with nothing to explain it.
            case hole
            /// A line that ends though the next word would have fitted on it.
            case shortLine
            /// A line that doesn't start, end or center where its room does.
            case misplaced
            /// A word whose letters are further apart than they should be.
            case stretchedWord
            /// Text left over though there's room for it.
            case overset
            /// Lines that aren't as they were, though the text was only opened somewhere else.
            case setAgain
        }

        let kind: Kind
        let description: String
    }

    /// A column of a chain, with what's in front of it.
    private struct Column {
        let name: String
        let rect: CGRect
        let least: [KeepOut]
        let most: [KeepOut]
        /// From where to where there's something that its text opens for.
        let openings: [ClosedRange<CGFloat>]

        init(name: String, rect: CGRect, least: [KeepOut], most: [KeepOut]) {
            (self.name, self.rect, self.least, self.most) = (name, rect, least, most)
            openings = most.filter(\.item.opensText).compactMap { $0.extent(in: rect) }
        }

        var across: ClosedRange<CGFloat> { rect.minX...max(rect.minX, rect.maxX) }
    }

    /// The parts of one line, in reading order.
    private struct Row {
        let column: Int
        var parts: [LineFlow]
        let paragraph: Int
        /// Whether it's the first line of its paragraph.
        let isFirst: Bool

        var end: Int { parts.last.map { NSMaxRange($0.range) } ?? 0 }

        /// Whether it's the same line as another, wherever in its column that is.
        func isAlike(_ other: Row, in column: CGRect, _ otherColumn: CGRect, within rounding: CGFloat) -> Bool {
            parts.count == other.parts.count && zip(parts, other.parts).allSatisfy {
                $0.range == $1.range && $0.text == $1.text && abs($0.rect.width - $1.rect.width) < rounding
                    && abs($0.rect.minX - column.minX - $1.rect.minX + otherColumn.minX) < rounding
                    && abs($0.rect.height - $1.rect.height) < rounding
                    && abs($0.baseline - $0.rect.minY - $1.baseline + $1.rect.minY) < rounding
            }
        }
    }

    /// Lines may be out by this much through rounding.
    private let rounding: CGFloat = 0.05
    private var manuscripts: [PageStory.ID: (story: PageStory, manuscript: Manuscript)] = [:]
    private var outlines: [PageItem.ID: (item: PageItem, block: Block?, least: KeepOut.Outline, most: KeepOut.Outline)] = [:]
    private var blocks: [PageItem.ID: Block] = [:]
    private var columns: [Column] = []
    private var manuscript = Manuscript(PageStory(text: NSAttributedString(), frames: []))
    private var problems: [Problem] = []

    func problems(in flow: PageFlow, on page: PageLayout) -> [Problem] {
        problems = []
        var stories: [PageStory] = [], taken: Set<PageItem.ID> = []
        for story in page.stories where !stories.contains(where: { $0.id == story.id }) { stories.append(story) }
        guard flow.stories.map(\.id) == stories.map(\.id) else {
            report(.wrongFrames, "the page has stories \(stories.map(\.id)) and the flow has \(flow.stories.map(\.id))")
            return problems
        }
        blocks = blocks(in: flow, on: page)
        let still = page.withoutSliding, isSliding = still != page
        let rest = isSliding ? PageComposer().compose(still.following(flow)) : flow
        let closed = still.withoutOpenings, isOpened = closed != still
        let before = isOpened ? PageComposer().compose(closed.following(flow)) : rest
        for (number, story) in stories.enumerated() {
            let frames = story.frames.filter { page[$0]?.textFrame != nil && taken.insert($0).inserted }
            let set = before.stories[number], opened = rest.stories[number]
            guard set.frames.map(\.id) == frames, opened.frames.map(\.id) == frames else {
                report(.wrongFrames, "story “\(story.id)” is in frames \(frames) and the flow has \(opened.frames.map(\.id))")
                continue
            }
            guard let rows = read(set, of: story, on: closed) else { continue }
            if isOpened { checkOpening(from: rows, to: opened, on: still) }
            if isSliding { checkSliding(from: opened, to: flow.stories[number], on: page) }
        }
        return problems
    }

    private func manuscript(of story: PageStory) -> Manuscript {
        if let known = manuscripts[story.id], known.story.text == story.text, known.story.wrapping == story.wrapping {
            return known.manuscript
        }
        let manuscript = Manuscript(story)
        manuscripts[story.id] = (story, manuscript)
        return manuscript
    }

    // MARK: Text that's followed

    /// The lines in every frame that has them followed. A picture has none, so it's the box of that that's followed.
    func blocks(in flow: PageFlow, on page: PageLayout) -> [PageItem.ID: Block] {
        let followed = page.items.indices.filter { page.items[$0].runaround?.shape == .lines && page.items[$0].textFrame != nil }
        guard !followed.isEmpty else { return [:] }
        let owners = page.items.map { item in flow.stories.firstIndex { $0.frames.contains { $0.id == item.id } } }
        let areas = page.items.map { item in
            CGRect(origin: .zero, size: item.frame.standardized.size).applying(item.toPage)
        }
        // Text can only follow lines that have been set. So the story in a frame comes before those behind the frame.
        func waiting(for frame: Int) -> [Int] {
            let item = page.items[frame], outset = item.runaround?.outset ?? 0
            let most = max(outset.left, outset.right, outset.top, outset.bottom) + 1 + (item.slidesLines ? Self.farthest : 0)
            let box = CGRect(origin: .zero, size: item.frame.standardized.size).insetBy(dx: -most, dy: -most)
            return (0..<frame).filter { areas[$0].intersects(box.applying(item.toPage)) }.compactMap { owners[$0] }
        }
        var before = [Set<Int>](repeating: [], count: flow.stories.count)
        for frame in followed { for story in waiting(for: frame) { if let owner = owners[frame] { before[story].insert(owner) } } }
        for _ in before { for story in before.indices { for other in before[story] { before[story].formUnion(before[other]) } } }

        return Dictionary(uniqueKeysWithValues: followed.map { frame in
            let id = page.items[frame].id, owner = owners[frame]
            let story = owner.flatMap { owner in page.stories.first { $0.id == flow.stories[owner].id } }
            // If that story has to wait for one of those as well, or is one of them, it can't be done.
            let isMaybeBox = owner.map { owner in waiting(for: frame).contains { $0 == owner || before[owner].contains($0) } }
            return (id, Block(flow[frame: id]?.lines ?? [], of: story.map(manuscript(of:)), isMaybeBox: isMaybeBox ?? false))
        })
    }

    private func report(_ kind: Problem.Kind, _ description: String) {
        problems.append(Problem(kind: kind, description: "\(kind.rawValue): \(description)"))
    }

    // MARK: A story

    private func read(_ set: StoryFlow, of story: PageStory, on page: PageLayout) -> [Row]? {
        manuscript = manuscript(of: story)
        guard let rows = rows(of: set, on: page) else { return nil }
        for (index, row) in rows.enumerated() {
            check(row)
            checkFullness(of: row, before: index + 1 < rows.count ? rows[index + 1] : nil)
        }
        checkFilling(rows, overset: set.oversetRange)
        return rows
    }

    /// The lines of a story, now that it's known which columns there are and what's in front of them.
    private func rows(of set: StoryFlow, on page: PageLayout) -> [Row]? {
        columns = []
        var lines: [(column: Int, line: LineFlow)] = []
        for frame in set.frames {
            guard let index = page.items.firstIndex(where: { $0.id == frame.id }),
                  let textFrame = page.items[index].textFrame else { continue }
            let item = page.items[index], front = page.items[(index + 1)...] + item.edge
            let across = Self.columnRects(textFrame, in: item.frame.standardized.size)
            let rects = manuscript.isRightToLeft ? across.reversed() : across
            guard frame.columns.count == rects.count, zip(frame.columns, rects).allSatisfy({ $0.rect.isClose(to: $1) }) else {
                report(.wrongFrames, "“\(frame.id)” should have columns \(rects) and has \(frame.columns.map(\.rect))")
                return nil
            }
            let shapes = front.filter { $0.runaround != nil }.map { ($0, outlines(of: $0)) }
            let least = shapes.compactMap { KeepOut($0, over: item, bound: .least, outlines: $1) }
            let most = shapes.compactMap { KeepOut($0, over: item, bound: .most, outlines: $1) }
            for (number, column) in frame.columns.enumerated() {
                lines += column.lines.map { (columns.count, $0) }
                let name = "column \(number + 1) of “\(frame.id)”"
                columns.append(Column(name: name, rect: rects[number], least: least, most: most))
            }
        }
        checkText(lines.map(\.line), overset: set.oversetRange)

        let length = manuscript.text.length
        var rows: [Row] = []
        for (column, line) in lines where line.range.length > 0 && line.range.location >= 0 && NSMaxRange(line.range) <= length {
            guard line.rect.isFinite, line.baseline.isFinite else {
                report(.outsideColumn, "\(name(line)) is nowhere: \(line.rect)")
                continue
            }
            let paragraph = manuscript.paragraph(at: line.range.location)
            if let row = rows.last, row.column == column, row.paragraph == paragraph,
               abs(row.parts[0].rect.minY - line.rect.minY) < rounding {
                rows[rows.count - 1].parts.append(line)
            } else {
                let isFirst = line.range.location == manuscript.paragraphs[paragraph].range.location
                rows.append(Row(column: column, parts: [line], paragraph: paragraph, isFirst: isFirst))
            }
        }
        return rows
    }

    /// It takes a while to work out an outline, so it's kept for when the item has only been moved or turned, and the lines in it
    /// are the same if it's those that are followed.
    private func outlines(of item: PageItem) -> (least: KeepOut.Outline, most: KeepOut.Outline) {
        var still = item
        still.frame.origin = .zero
        still.radians = 0
        let block = blocks[item.id]
        if let known = outlines[item.id], known.item == still, known.block == block { return (known.least, known.most) }
        let (least, most) = (KeepOut.Outline(of: still, block, bound: .least), KeepOut.Outline(of: still, block, bound: .most))
        outlines[item.id] = (still, block, least, most)
        return (least, most)
    }

    /// From left to right, worked out from what the documentation says about columns, gutters and insets. The columns of a frame
    /// with a shape are cut out of it, which is up to the shape.
    static func columnRects(_ frame: PageItem.TextFrame, in size: CGSize) -> [CGRect] {
        let width = max(0, size.width - frame.insets.left - frame.insets.right)
        let height = max(0, size.height - frame.insets.top - frame.insets.bottom)
        let each = max(0, (width - CGFloat(frame.columns - 1) * frame.gutter) / CGFloat(frame.columns))
        return (0..<frame.columns).map {
            CGRect(x: frame.insets.left + CGFloat($0) * (each + frame.gutter), y: frame.insets.top, width: each, height: height)
        }
    }

    // MARK: Text that opens

    /// Goes through a story that was opened for something, by the lines it had before.
    ///
    /// Those are to be the same everywhere but beside that. Only if it's no taller than one of them may the rest of a paragraph be
    /// set again, or where a line has come to something else that's in its way or to a column of another width.
    private func checkOpening(from before: [Row], to opened: StoryFlow, on page: PageLayout) {
        guard let rows = rows(of: opened, on: page) else { return }
        checkText(rows.flatMap(\.parts), overset: opened.oversetRange)
        let old = Dictionary(before.map { ($0.parts[0].range.location, $0) }) { first, _ in first }
        /// Where a line ended before, if that wasn't in the middle of a word.
        let ends = Set(before.map(\.end).filter { end in
            let paragraph = manuscript.paragraphs[manuscript.paragraph(at: end - 1)]
            return end == NSMaxRange(paragraph.range) || paragraph.breaks.contains(end)
        })
        func isNear(_ row: Row, _ isIncluded: (KeepOut) -> Bool) -> Bool {
            isBeside(row.parts[0].rect.minY...row.parts[0].rect.maxY, in: columns[row.column], isIncluded)
        }
        /// Whether some words that went beside something don't go as far as any of the lines did.
        func isTooShort(_ words: Range<Int>) -> Bool {
            !words.isEmpty && !ends.contains { $0 > words.lowerBound && $0 <= words.upperBound }
        }
        var feet: [Int: CGFloat] = [:], isUntouched = true, isFree = false
        /// The words that are going beside something, where that ends, as closely as it can be told, and whether it's no taller
        /// than a line. Those that come after a gap don't belong with those before it.
        var run: (start: Int, gap: Int?, column: Int, foot: ClosedRange<CGFloat>, isLow: Bool)?
        for (index, row) in rows.enumerated() {
            let column = columns[row.column], first = row.parts[0], start = first.range.location, y = first.rect.minY
            let was = old[start], hasMoved = was.map { $0.column != row.column || $0.parts[0].rect.minY != y } ?? true
            /// Whether it's so close to the foot that it can count as one of them or as the next. That can go for more than one line
            /// if there's no telling how far down a scatter of small things comes.
            var isAtFoot = false
            func endRun() {
                guard let last = run, last.column != row.column || last.foot.lowerBound <= y + rounding else { return }
                // What reaches into a line by more than a hundredth of a point is beside it.
                isAtFoot = last.column == row.column && last.foot.upperBound > y + 0.01
                isFree = isFree || last.isLow && (isTooShort(last.start..<(last.gap ?? start))
                    || isAtFoot && isTooShort(last.start..<(last.gap ?? row.end)))
                if !isAtFoot { run = nil }
            }
            if index > 0, let above = rows[index - 1].parts.first?.rect, y > above.maxY + above.height, run?.gap == nil {
                run?.gap = start
            }
            endRun()
            // If the paragraph before this one was set again, it doesn't matter where that ends.
            if row.isFirst, isFree {
                run?.start = start
                run?.gap = nil
            }
            if run == nil, !isAtFoot, isNear(row, \.item.opensText) {
                let least = foot(of: row, column.least), height = max(first.rect.height, was?.parts[0].rect.height ?? 0)
                let isLow = least - y < height + manuscript.paragraphs[row.paragraph].style.lineSpacing + rounding
                run = (start, nil, row.column, least...max(least, foot(of: row, column.most)), isLow)
                isUntouched = false
                endRun()
            }
            check(row, isSpread: run != nil || isAtFoot)
            if let run { feet[index + 1] = run.foot.upperBound }
            if isUntouched, hasMoved {
                // Nothing before it has moved, so if it has, then there's something where it was.
                if !(was.map { isNear($0, \.item.opensText) } ?? false) {
                    report(.setAgain, "\(name(first)) isn't where it was, and there's nothing there that it would open for")
                }
                isUntouched = false
            }
            if row.isFirst, !isAtFoot { isFree = false }
            if run != nil, !isAtFoot { continue }
            // Somewhere else there may be more room for it or less, even if that makes no difference to this line.
            if hasMoved {
                isFree = isFree || isNear(row) { !$0.item.opensText } || was.map { was in
                    isNear(was) { !$0.item.opensText } || abs(columns[was.column].rect.width - column.rect.width) > rounding
                } ?? false
            }
            if let was, row.isAlike(was, in: column.rect, columns[was.column].rect, within: rounding) { continue }
            // It can't be told whether one at the foot was to go beside it or below, and only one of them has to be full.
            if isAtFoot { continue }
            if isFree {
                checkFullness(of: row, before: index + 1 < rows.count ? rows[index + 1] : nil)
            } else {
                report(.setAgain, "\(name(first)) isn't as it was, and there's nothing beside it")
            }
        }
        checkFilling(rows, overset: opened.oversetRange, below: feet)
    }

    /// Whether any of some things could be in the way of a line between two heights.
    private func isBeside(_ band: ClosedRange<CGFloat>, in column: Column, _ isIncluded: (KeepOut) -> Bool) -> Bool {
        column.most.contains {
            isIncluded($0) && !$0.blocked(band, across: column.across, head: column.rect.minY, foot: column.rect.maxY).isEmpty
        }
    }

    /// Where the text goes on below what a line is beside. If there's no room for a line before the next thing, that's below both.
    private func foot(of row: Row, _ things: [KeepOut]) -> CGFloat {
        let rect = row.parts[0].rect, column = columns[row.column]
        func foot(beside band: ClosedRange<CGFloat>) -> CGFloat? {
            things.filter {
                $0.item.opensText
                    && !$0.blocked(band, across: column.across, head: column.rect.minY, foot: column.rect.maxY).isEmpty
            }.compactMap { $0.extent(in: column.rect)?.upperBound }.max()
        }
        var end = foot(beside: rect.minY...rect.maxY) ?? rect.minY
        let height = manuscript.height(manuscript.paragraphs[row.paragraph].range)
        while let next = foot(beside: end...(end + height)), next > end + rounding { end = next }
        return end
    }

    // MARK: Lines that slide aside

    /// As far above and below something as lines can still move because of it. They come along within three times their height,
    /// which counts as 34 at the most.
    private static let farthest: CGFloat = 3 * 34

    /// Goes through a story whose lines slid aside, by where they were set.
    private func checkSliding(from set: StoryFlow, to slid: StoryFlow, on page: PageLayout) {
        guard set.frames.map(\.id) == slid.frames.map(\.id), set.oversetRange == slid.oversetRange,
              set.frames.flatMap(\.columns).map(\.rect) == slid.frames.flatMap(\.columns).map(\.rect) else {
            return report(.wrongFrames, "“\(set.id)” is in other columns because of something its lines only slide aside for")
        }
        var columns = columns[...]
        for (frame, after) in zip(set.frames, slid.frames) {
            guard let index = page.items.firstIndex(where: { $0.id == frame.id }) else { continue }
            let things = page.items[(index + 1)...].filter(\.slidesLines).map { ($0, outlines(of: $0)) }
            let least = things.compactMap { KeepOut($0, over: page.items[index], bound: .least, outlines: $1) }
            let most = things.compactMap { KeepOut($0, over: page.items[index], bound: .most, outlines: $1) }
            for (lines, places) in zip(frame.columns.map(\.lines), after.columns.map(\.lines)) {
                guard let column = columns.popFirst() else { return }
                checkSliding(from: lines, to: places, in: column, least: least, most: most)
            }
        }
    }

    /// A line may go to one side and get smaller, down to half its size, and that's all. `least` and `most` are what it does that
    /// for.
    private func checkSliding(from lines: [LineFlow], to places: [LineFlow], in column: Column, least: [KeepOut], most: [KeepOut]) {
        guard lines.map(\.range) == places.map(\.range), lines.map(\.text) == places.map(\.text) else {
            return report(.wrongText, "lines in \(column.name) break elsewhere because of something they only slide aside for")
        }
        // One that gets smaller has those near it do the same, within two and a half times their height.
        let tallest = lines.map(\.rect.height).max() ?? 0, reach = Self.farthest / 3 * 2.5 + Self.farthest + tallest
        for (line, place) in zip(lines, places) {
            guard let words = line.words, words.width > 0, let now = place.words else {
                if line.rect != place.rect { report(.misplaced, "\(name(line)) has nothing on it and moved") }
                continue
            }
            let went = "\(name(line)) slid from \(words) to \(now)", scale = now.width / words.width
            if line.rect.minY != place.rect.minY || line.rect.height != place.rect.height { report(.unevenLine, went) }
            if scale < 0.4999 || scale > 1.0001 || abs(place.rect.width - line.rect.width * scale) > rounding {
                report(.tooSmall, "\(went), so it's \(scale) times as large")
            }
            if now.minX < min(words.minX, column.rect.minX) - rounding || now.maxX > max(words.maxX, column.rect.maxX) + rounding {
                report(.outsideColumn, "\(went), out of \(column.name)")
            }
            let near = (words.minY - reach)...(words.maxY + reach)
            if place.rect != line.rect, !most.contains(where: { !$0.area(in: near, across: column.across).isEmpty }) {
                report(.misplaced, "\(went), and there's nothing near it")
            }
            // Pushed from one side, a line that's flush with the other edge of the column stays flush with it.
            let sides = Set(most.filter { !$0.area(in: near, across: column.across).isEmpty }.map(\.runaround.side))
            if sides == [.left] && abs(words.minX - column.rect.minX) < rounding && abs(now.minX - words.minX) > 2 * rounding
                || sides == [.right] && abs(words.maxX - column.rect.maxX) < rounding && abs(now.maxX - words.maxX) > 2 * rounding {
                report(.misplaced, "\(went), away from the edge of \(column.name) that it was flush with")
            }
            let band = (words.minY...words.maxY).inset(by: rounding)
            func isBehind(_ spans: [ClosedRange<CGFloat>], _ words: CGRect) -> Bool {
                spans.contains { $0.lowerBound < words.maxX - 0.3 && $0.upperBound > words.minX + 0.3 }
            }
            let closed = column.least.flatMap {
                $0.blocked(band, across: column.across, head: column.rect.minY, foot: column.rect.maxY)
            }
            if isBehind(closed, now), !isBehind(closed, words) {
                report(.tooClose, "\(went), which is in the way of what it was set around")
            }
            // At half its size a line stays where it is, even if that's behind something.
            guard scale > 0.501 else { continue }
            for thing in least {
                let area = thing.area(in: band, across: column.across), side = thing.runaround.side
                if isBehind(area, now) { report(.tooClose, "\(went), which is in the way of “\(thing.item.id)”") }
                guard let first = area.first, let last = area.last, closed.isEmpty else { continue }
                if side == .right && now.minX < last.upperBound - 0.3 || side == .left && now.maxX > first.lowerBound + 0.3 {
                    report(.misplaced, "\(went), to the wrong side of “\(thing.item.id)”")
                }
            }
        }
        for ((one, other), (before, after)) in zip(zip(lines, lines.dropFirst()), zip(places, places.dropFirst()))
        where one.rect.minY == other.rect.minY && !one.rect.insetBy(dx: rounding, dy: 0).intersects(other.rect) {
            guard let a = before.words, let b = after.words else { continue }
            if min(a.maxX, b.maxX) - max(a.minX, b.minX) > rounding {
                report(.overlap, "\(name(one)) and \(name(other)) slid into each other, to \(a) and \(b)")
            }
        }
    }

    private func checkText(_ lines: [LineFlow], overset: NSRange?) {
        var next = 0
        let length = manuscript.text.length
        for line in lines {
            let range = line.range
            guard range.location >= 0, range.length > 0, NSMaxRange(range) <= length else {
                report(.wrongText, "a line claims characters \(range) of \(length)")
                continue
            }
            if range.location > next {
                report(.lostText, "\(quote(next, range.location)) isn't on any line before \(quote(range))")
            }
            if range.location < next { report(.repeatedText, "\(quote(range)) comes after text as far as character \(next)") }
            next = max(next, NSMaxRange(range))
            let own = manuscript.substring(range)
            if line.text != own, !(line.endsInHyphen && line.text.dropLast() == own) {
                report(.wrongText, "a line shows “\(line.text)” for \(quote(range))")
            }
        }
        let rest = next < length ? NSRange(location: next, length: length - next) : nil
        if overset != rest {
            let said = overset.map { "\($0)" } ?? "nothing"
            report(.lostText, "the last line ends at \(next) of \(length), and what's overset is \(said)")
        }
    }

    // MARK: A line

    /// `isSpread` is for one that may be further away from what's beside it than it has to be.
    private func check(_ row: Row, isSpread: Bool = false) {
        let paragraph = manuscript.paragraphs[row.paragraph], column = columns[row.column], first = row.parts[0]
        for (part, after) in zip(row.parts, row.parts.dropFirst()) {
            if abs(part.baseline - after.baseline) > rounding || abs(part.rect.height - after.rect.height) > rounding {
                report(.unevenLine, "\(name(part)) and \(name(after)) are on one line, but at \(part.rect) with a baseline of "
                       + "\(part.baseline) and \(after.rect) with one of \(after.baseline)")
            }
            let (left, right) = paragraph.isRightToLeft ? (after, part) : (part, after)
            if isAstray(part, in: paragraph) || isAstray(after, in: paragraph) { continue }
            if left.rect.minX > right.rect.minX {
                report(.unevenLine, "\(name(part)) and \(name(after)) are the wrong way around")
            }
            if left.rect.maxX > right.rect.minX + rounding, left.rect.width > 0, right.rect.width > 0 {
                report(.overlap, "\(name(part)) and \(name(after)) run into each other: \(part.rect) and \(after.rect)")
            }
        }
        let band = first.rect.minY...first.rect.maxY
        let measure = Measure(paragraph, isFirst: row.isFirst, in: column.across)
        let least = gaps(in: column, band, measure, .least), most = gaps(in: column, band, measure, .most)
        // A line goes where there's room for something as tall as its first word, even if that turns out to have to be broken.
        let word = manuscript.height(firstPiece(from: first.range.location, in: paragraph))
        let narrowest = gaps(in: column, band.lowerBound...(band.lowerBound + max(band.width, word)), measure, .most)
        for part in row.parts {
            checkBox(part, of: paragraph, in: column, measure)
            checkBreak(at: NSMaxRange(part.range), of: part, in: paragraph, column, room: most.first { $0.overlaps(part) })
            if !isSpread || paragraph.style.alignment != .justified {
                checkPosition(part, of: paragraph, measure, least, narrowest)
            }
            checkWords(on: part, of: paragraph)
        }
    }

    private func checkFullness(of row: Row, before next: Row?) {
        let paragraph = manuscript.paragraphs[row.paragraph], column = columns[row.column], first = row.parts[0]
        guard paragraph.wrapping.mode == .standard || paragraph.wrapping.mode == .character else { return }
        let band = first.rect.minY...first.rect.maxY, measure = Measure(paragraph, isFirst: row.isFirst, in: column.across)
        let least = gaps(in: column, band, measure, .least), most = gaps(in: column, band, measure, .most)

        // Every line takes as much as fits it. So the next word fits neither at the end of a part of a line nor in a gap that was
        // passed over. If it's a tall one, it only fits if a line that's tall enough for it would have the same room.
        let end = next.flatMap { $0.paragraph == row.paragraph ? $0.parts[0] : nil }
        func isTallEnough(for text: NSRange) -> Bool {
            let whole = NSRange(location: first.range.location, length: max(0, NSMaxRange(text) - first.range.location))
            let height = manuscript.height(whole), taller = band.lowerBound...(band.lowerBound + height)
            return height <= band.width + rounding
                || taller.upperBound <= column.rect.maxY - rounding && gaps(in: column, taller, measure, .most) == most
        }
        for (index, part) in row.parts.enumerated() {
            guard let after = index + 1 < row.parts.count ? row.parts[index + 1] : end,
                  NSMaxRange(part.range) == after.range.location,
                  !endsInForcedBreak(part), let gap = most.first(where: { $0.overlaps(part) }) else { continue }
            let more = firstPiece(from: after.range.location, in: paragraph)
            let both = NSRange(location: part.range.location, length: NSMaxRange(more) - part.range.location)
            let room = paragraph.isRightToLeft ? part.rect.maxX - gap.lowerBound : gap.upperBound - part.rect.minX
            if manuscript.width(both) + 0.5 < room, !manuscript.contains("\t", in: both), isTallEnough(for: more) {
                report(.shortLine, "\(name(part)) has room for \(quote(more)) too: that takes \(manuscript.width(both)) of \(room)")
            }
        }
        func isPassedOver(_ gap: ClosedRange<CGFloat>) -> Bool {
            // Where something is hardly in the way, if at all, it may not have parted this gap from the one the text is in.
            let whole = least.first { $0.contains(gap.middle) } ?? gap
            return !row.parts.contains { whole.overlaps($0) }
        }
        if row.parts.contains(where: { isAstray($0, in: paragraph) }) { return }
        for gap in paragraph.isRightToLeft ? most.reversed() : most where isPassedOver(gap) {
            let before = row.parts.last { paragraph.isRightToLeft ? $0.rect.midX > gap.middle : $0.rect.midX < gap.middle }
            if let before, endsInForcedBreak(before) || NSMaxRange(before.range) == NSMaxRange(paragraph.range) { continue }
            let beyond = row.parts.first { paragraph.isRightToLeft ? $0.rect.midX < gap.middle : $0.rect.midX > gap.middle }
            guard let after = beyond ?? end else { continue }
            let piece = firstPiece(from: after.range.location, in: paragraph)
            if manuscript.width(piece) + 0.5 < gap.width, isTallEnough(for: piece) {
                report(.hole, "\(quote(piece)) would fit in the gap from \(gap.lowerBound) to \(gap.upperBound) at "
                       + "\(band.lowerBound) in \(column.name), which is empty")
            }
        }
    }

    /// Before iOS 26, TextKit puts the spaces that a line ends in at the right of its box even if they're at the left of the
    /// line. And if its letters are spread apart, the space after the last one is in the box even outside the column. What's
    /// drawn is in the same place on every system.
    private static let hasOldBoxes = if #available(iOS 26, *) { false } else { true }

    /// Whether TextKit has the box of a line in the wrong place sideways. It does if the line runs from right to left and ends in
    /// a tab, or if there's nothing on it but a tab and that isn't aligned with the left. There's nothing to see there.
    private func isAstray(_ line: LineFlow, in paragraph: Manuscript.Paragraph) -> Bool {
        let text = manuscript.substring(line.range).trimmingCharacters(in: .newlines), alignment = paragraph.style.alignment
        let isBlank = text.contains("\t") && text.allSatisfy { $0 == "\t" || $0 == " " }
        return paragraph.isRightToLeft ? isBlank || text.hasSuffix("\t") : isBlank && (alignment == .right || alignment == .center)
    }

    private func checkBox(_ line: LineFlow, of paragraph: Manuscript.Paragraph, in column: Column, _ measure: Measure) {
        let rect = line.rect, text = manuscript.inked(line.range), style = paragraph.style
        let hang = hang(of: line, in: paragraph, measure), isAstray = isAstray(line, in: paragraph)
        let (start, end) = (hang.start + rounding, hang.end + rounding)
        let last = Self.hasOldBoxes ? manuscript.tracking(at: NSMaxRange(text) - 1) : 0
        let (left, right) = paragraph.isRightToLeft ? (end + last, start) : (start, end)
        let isOutside = !isAstray && (rect.minX < column.rect.minX - left || rect.maxX > column.rect.maxX + right)
        if isOutside || rect.width < 0 || rect.height < 0
            || rect.minY < column.rect.minY - rounding || rect.maxY > column.rect.maxY + rounding {
            report(.outsideColumn, "\(name(line)) is at \(rect), outside \(column.name) at \(column.rect)")
        }
        let height = manuscript.height(line.range)
        if rect.height < height - rounding {
            report(.tooSmall, "\(name(line)) is \(rect.height) tall and its text needs \(height)")
        }
        // TextKit leaves out the space after the last letter if they're spread apart, which is the first one from right to left.
        let slack = 0.5 + max(manuscript.tracking(at: text.location), manuscript.tracking(at: NSMaxRange(text) - 1))
        if !manuscript.contains("\t", in: line.range), rect.width < manuscript.width(of: line) - slack {
            report(.tooSmall, "\(name(line)) is \(rect.width) wide and its text needs \(manuscript.width(of: line))")
        }
        if style.maximumLineHeight == 0, style.lineHeightMultiple == 0 || style.lineHeightMultiple >= 1,
           line.baseline < rect.minY || line.baseline > rect.maxY {
            report(.unevenLine, "\(name(line)) has its baseline at \(line.baseline), outside \(rect)")
        }

        if isAstray { return }
        let band = rect.minY...rect.maxY, inner = band.inset(by: rounding)
        let from = max(rect.minX, column.rect.minX) + 0.3, to = min(rect.maxX, column.rect.maxX) - 0.3
        var near: [KeepOut] = []
        let open = gaps(in: column, band, Measure(reach: column.across), .least)
        if !open.contains(where: { $0.lowerBound <= from && $0.upperBound >= to }) {
            near = column.least.filter {
                $0.blocked(inner, across: column.across, head: column.rect.minY, foot: column.rect.maxY)
                    .contains { $0.lowerBound < to && $0.upperBound > from }
            }
            if near.isEmpty { report(.tooClose, "\(name(line)) at \(rect) is in a gap that's too narrow to use") }
        }
        // What hangs outside the column has to keep away from what's out there, though that makes no difference to the column. A
        // picture that's too wide for it can't. What the text next to it opens for doesn't count.
        for (from, to) in [(rect.minX, column.rect.minX), (column.rect.maxX, rect.maxX)]
        where to > from + rounding && !manuscript.isPicture(line.range) {
            near += column.least.filter { !$0.item.opensText && !$0.area(in: inner, across: from...to).isEmpty }
        }
        if !near.isEmpty {
            let names = near.map { "“\($0.item.id)”" }.joined(separator: " and ")
            report(.tooClose, "\(name(line)) at \(rect) is in the way of \(names)")
        }
    }

    private func checkBreak(at end: Int, of line: LineFlow, in paragraph: Manuscript.Paragraph, _ column: Column,
                            room: ClosedRange<CGFloat>?) {
        /// Whether what's between two of the places where a line could end, on either side of this one, would fit in the column.
        /// A word may be broken if it's wider than that.
        func fitsWhole(between breaks: [Int]) -> NSRange? {
            let start = max(line.range.location, breaks.last { $0 < end } ?? paragraph.range.location)
            let word = NSRange(location: start, length: (breaks.first { $0 > end } ?? end) - start)
            let measure = [true, false].map { Measure(paragraph, isFirst: $0, in: column.across).width }.min()!
            return manuscript.width(word) < measure - 0.5 ? word : nil
        }
        if end == NSMaxRange(paragraph.range) || paragraph.breaks.contains(end) {
            let isSoft = manuscript.endsInSoftHyphen(line)
            if line.endsInHyphen, !isSoft { report(.brokenWord, "\(name(line)) ends in a hyphen between two words") }
            // When a line can end anywhere, a word that's divided doesn't show it. Nor does one that has to be broken somewhere,
            // if there's no room for the hyphen.
            guard isSoft, !line.endsInHyphen, paragraph.wrapping.mode != .character, end != NSMaxRange(paragraph.range),
                  fitsWhole(between: paragraph.wordEnds) != nil
                    || manuscript.width(line.range) < (room?.width ?? 0) - 0.5 else { return }
            report(.brokenWord, "\(name(line)) is divided at a soft hyphen, and doesn't show one")
            return
        }
        if !manuscript.isBetweenCharacters(end) { report(.brokenWord, "\(name(line)) ends in the middle of a character"); return }
        if line.endsInHyphen {
            if !paragraph.hyphenates { report(.brokenWord, "\(name(line)) ends in a hyphen that nobody asked for") }
            return
        }
        if paragraph.wrapping.mode != .character, let word = fitsWhole(between: paragraph.breaks) {
            report(.brokenWord, "\(name(line)) breaks \(quote(word)), which would fit in \(column.name)")
        }
    }

    private func checkPosition(_ line: LineFlow, of paragraph: Manuscript.Paragraph, _ measure: Measure,
                               _ least: [ClosedRange<CGFloat>], _ most: [ClosedRange<CGFloat>]) {
        guard !isAstray(line, in: paragraph), var outer = least.max(by: { $0.shared(with: line) < $1.shared(with: line) }),
              let inner = most.first(where: { $0.overlaps(line) }) else { return }
        // Punctuation only hangs at the edge of the column, and not where something else ends the line.
        let hang = hang(of: line, in: paragraph, measure)
        let (left, right) = paragraph.isRightToLeft ? (hang.end, hang.start) : (hang.start, hang.end)
        let isAtLeft = outer.lowerBound <= measure.reach.lowerBound + measure.left
        let isAtRight = outer.upperBound >= measure.reach.upperBound - measure.right
        outer = (outer.lowerBound - (isAtLeft ? left : 0))...(outer.upperBound + (isAtRight ? right : 0))
        // Where letters are spread apart, TextKit leaves the space after the last one out of the line's box. It takes that off
        // the right, even if the last one is at the left.
        let slack = 0.15 + (paragraph.isRightToLeft ? manuscript.tracking(at: NSMaxRange(manuscript.inked(line.range)) - 1) : 0)
        let start = line.rect.minX >= outer.lowerBound - slack && line.rect.minX <= inner.lowerBound + slack
        let end = line.rect.maxX <= outer.upperBound + slack && line.rect.maxX >= inner.upperBound - slack
        let width = manuscript.width(of: line)
        let endsAtLeft = paragraph.isRightToLeft && !Self.hasOldBoxes
        let middle = endsAtLeft ? line.rect.maxX - width / 2 : line.rect.minX + width / 2
        let isRight = switch paragraph.style.alignment {
        case .left: start
        case .right: end
        // A tab at the end of a line counts, so there's no telling where the middle of what shows should be.
        case .center where manuscript.contains("\t", in: line.range): true
        case .center:
            // The spaces at the end of a line are in its box, but it's what shows that's centered.
            (outer.lowerBound + inner.upperBound) / 2 - slack <= middle
                && middle <= (inner.lowerBound + outer.upperBound) / 2 + slack
        case .justified where isStretched(line, in: paragraph): start && end
        default: paragraph.isRightToLeft ? end : start
        }
        if !isRight {
            report(.misplaced, "\(name(line)) runs from \(line.rect.minX) to \(line.rect.maxX), and its room from "
                   + "\(inner.lowerBound) to \(inner.upperBound)")
        }
    }

    /// Whether a line of a justified paragraph has to reach both ends of its room. All but the last do, if there's a space
    /// between two words to make wider. When there's a tab, only what follows it is stretched, and not even that where it may end
    /// at a tab stop or be centered on one. In some scripts it's up to TextKit.
    private func isStretched(_ line: LineFlow, in paragraph: Manuscript.Paragraph) -> Bool {
        let text = manuscript.substring(line.range)
        guard NSMaxRange(line.range) != NSMaxRange(paragraph.range), !endsInForcedBreak(line),
              !manuscript.isJustifiedByTextKit(line.range), !text.contains("\t") || !paragraph.isHeldByTabs else { return false }
        return text[(text.lastIndex(of: "\t") ?? text.startIndex)...].trimmingCharacters(in: .whitespaces).contains {
            $0 == " " || $0 == "\u{A0}"
        }
    }

    /// However loose a line is, its words are as wide as they'd be anywhere else.
    private func checkWords(on line: LineFlow, of paragraph: Manuscript.Paragraph) {
        guard !paragraph.wrapping.spreadsLetters, !manuscript.isJustifiedByTextKit(line.range) else { return }
        for word in manuscript.words(in: line.range) {
            let first = line.fragment.locationForCharacter(at: word.second - paragraph.range.location).x
            let width = abs(line.fragment.locationForCharacter(at: word.last - paragraph.range.location).x - first)
            // TextKit puts what's left of the space after the last letter of a justified line between the others.
            if abs(width - word.width) > 0.1 + manuscript.tracking(at: word.last) {
                let letters = quote(word.second, word.last)
                report(.stretchedWord, "\(letters) in \(name(line)) is \(width) wide and should be \(word.width)")
            }
        }
    }

    /// How far a line may reach past the start and the end of a column: by the punctuation it starts and ends with, and its
    /// hyphen. A picture that's too wide for it has a line to itself, and sticks out at the end.
    private func hang(of line: LineFlow, in paragraph: Manuscript.Paragraph, _ measure: Measure) -> (start: CGFloat, end: CGFloat) {
        if manuscript.isPicture(line.range) { return (0, max(0, manuscript.width(line.range) - measure.width)) }
        guard paragraph.wrapping.hangsPunctuation else { return (0, 0) }
        var hang = punctuation(around: line.range)
        if line.endsInHyphen {
            let end = NSMaxRange(line.range)
            hang.end = manuscript.hyphenWidth(at: end) + manuscript.tracking(at: end - 1)
        }
        return hang
    }

    /// How far the punctuation at the start and at the end of some text can hang outside a column. Where letters are spread
    /// apart, the space between it and the text belongs to it.
    ///
    /// A mark that's a word by itself stays in. But one that never hangs as a whole, like a dash, still can by up to half.
    private func punctuation(around range: NSRange) -> (start: CGFloat, end: CGFloat) {
        let ink = manuscript.inked(range), text = manuscript.substring(ink) as NSString
        func isMark(_ index: Int, of marks: CharacterSet = .punctuationCharacters) -> Bool {
            UnicodeScalar(text.character(at: index)).map(marks.contains) ?? false
        }
        func width(_ a: Int, _ b: Int) -> CGFloat {
            manuscript.width(NSRange(location: ink.location + min(a, b), length: abs(a - b) + 1))
        }
        /// `places` are all those in the text, from the edge of the column inwards.
        func hang(_ places: some BidirectionalCollection<Int>) -> CGFloat {
            let marks = places.prefix { isMark($0) }, next = places.dropFirst(marks.count).first
            guard let edge = marks.first, let inner = marks.last else { return 0 }
            if let next, text.character(at: next) != 0x20 {
                return width(edge, inner) + manuscript.tracking(at: ink.location + min(inner, next))
            }
            let small = CharacterSet(charactersIn: ".,'\"‘’‚‛“”„‟-‐‑")
            guard let large = marks.first(where: { !isMark($0, of: small) }) else { return 0 }
            return width(edge, large) - width(large, large) / 2
        }
        return (hang(0..<text.length), hang((0..<text.length).reversed()))
    }

    // MARK: Filling

    /// What a line needs before it can go anywhere.
    private struct Need {
        let paragraph: Manuscript.Paragraph
        let isFirst: Bool
        /// How wide its first word is, and its first character, which is all that has to fit if the word is wider than the
        /// column.
        let word: CGFloat
        let character: CGFloat
        /// Whether that's a picture. Then a column with nothing in the way has room for it however wide it is.
        let isPicture: Bool
        /// How much of the word can hang outside the column.
        let hang: CGFloat
        /// How tall it is, with nothing on it but that word and the space after it if that's all that has to be there.
        let height: CGFloat
    }

    /// Each line goes in the first place after the one before it that has room for it, and text is only overset when there's no
    /// such place.
    ///
    /// `feet` are the places, by the rows after them, that the text may start below even if there's room above.
    private func checkFilling(_ rows: [Row], overset: NSRange?, below feet: [Int: CGFloat] = [:]) {
        for (index, row) in rows.enumerated() {
            let line = row.parts[0], y = line.rect.minY
            var start = start(after: index > 0 ? rows[index - 1] : nil, in: row.paragraph)
            if let foot = feet[index] { start.y = max(start.y, row.column == start.column ? min(foot, y) : foot) }
            if index > 0, row.column == start.column, y < start.y - rounding {
                report(.overlap, "\(name(line)) is at \(y), and what's above it and the space between them end at \(start.y)")
            }
            guard row.column > start.column || y > start.y + rounding else { continue }
            let need = need(from: line.range.location, to: NSMaxRange(row.parts.last!.range), in: row.paragraph)
            if let missed = firstRoom(for: need, after: start, before: (row.column, y)) {
                report(.hole, "\(name(line)) is at \(y) in \(columns[row.column].name), and there was room for it at "
                       + "\(missed.y) in \(columns[missed.column].name)")
            }
        }
        guard let overset, overset.location < manuscript.text.length, overset.location >= 0 else { return }
        let paragraph = manuscript.paragraph(at: overset.location), whole = manuscript.paragraphs[paragraph].range
        let need = need(from: overset.location, to: NSMaxRange(whole), in: paragraph)
        var start = start(after: rows.last, in: paragraph)
        if let foot = feet[rows.count] { start.y = max(start.y, foot) }
        if let missed = firstRoom(for: need, after: start, before: nil) {
            report(.overset, "\(quote(overset)) is overset, and there's room for it at \(missed.y) in "
                   + columns[missed.column].name)
        }
    }

    /// The highest that a line of a paragraph can be if it comes after another, or if it's the first.
    private func start(after row: Row?, in paragraph: Int) -> (column: Int, y: CGFloat) {
        guard let row else { return (0, columns.first?.rect.minY ?? 0) }
        let above = manuscript.paragraphs[row.paragraph].style, below = manuscript.paragraphs[paragraph].style
        let space = paragraph == row.paragraph ? 0 : above.paragraphSpacing + below.paragraphSpacingBefore
        return (row.column, row.parts.map(\.rect.maxY).max()! + above.lineSpacing + space)
    }

    private func need(from offset: Int, to end: Int, in number: Int) -> Need {
        let paragraph = manuscript.paragraphs[number]
        let word = firstPiece(from: offset, in: paragraph)
        // Where lines are filled as they come, a word that's too tall for a place is left for the next line. Otherwise lines end
        // where it looks best, and one with something tall on it goes where there's room for all of it.
        let isFilled = paragraph.wrapping.mode == .standard || paragraph.wrapping.mode == .character
        let character = NSRange(location: offset, length: manuscript.characterEnd(from: offset) - offset)
        let marks = paragraph.wrapping.hangsPunctuation ? punctuation(around: word) : (0, 0)
        return Need(paragraph: paragraph, isFirst: offset == paragraph.range.location, word: manuscript.width(word),
                    character: manuscript.width(character), isPicture: manuscript.isPicture(character), hang: marks.0 + marks.1,
                    height: manuscript.height(isFilled ? word : NSRange(location: offset, length: end - offset)))
    }

    /// The first place where a line certainly had room, or `nil` if there isn't one.
    ///
    /// A line goes to the first place below the one before it where its first word fits. The only ones it may pass over are those
    /// where it would no longer fit a point further down, and those from the head to the foot of something that the text opens for.
    /// Words that go there may keep further away from that than they have to, and there may be no room for all that should.
    private func firstRoom(for need: Need, after start: (column: Int, y: CGFloat),
                           before end: (column: Int, y: CGFloat)?) -> (column: Int, y: CGFloat)? {
        guard !columns.isEmpty, need.height > 0 else { return nil }
        for number in start.column...max(start.column, end?.column ?? columns.count - 1) {
            let column = columns[number], measure = Measure(need.paragraph, isFirst: need.isFirst, in: column.across)
            guard measure.width > 0.01 else { continue }
            let isBroken = need.word - need.hang > measure.width
            let word = isBroken && !need.paragraph.hyphenates ? need.character : min(need.word, measure.width)
            func fits(at y: CGFloat) -> Bool {
                let band = y...(y + need.height)
                guard !column.openings.contains(where: { $0.overlaps(band) }) else { return false }
                return gaps(in: column, band, measure, .most).contains { gap in
                    gap.width >= word + 0.5
                        || gap.width >= measure.width - 0.01 && (need.isPicture || word <= measure.width - 0.02)
                }
            }
            let head = number == start.column ? max(start.y, column.rect.minY) : column.rect.minY
            let lowest = column.rect.maxY - need.height - rounding
            let foot = number == end?.column ? min(lowest, end!.y - 2 * rounding) : lowest
            for y in stride(from: head, through: foot, by: 1) where fits(at: y) {
                let steps = stride(from: CGFloat(0), through: 1, by: 0.25)
                let top = y - (steps.prefix { $0 == 0 || y - $0 >= head && fits(at: y - $0) }.last ?? 0)
                if top + 1 <= foot, steps.allSatisfy({ fits(at: top + $0) }) { return (number, top) }
            }
            // It can't have passed over the place just above the one it went to.
            if foot >= head, foot < lowest, fits(at: foot) { return (number, foot) }
        }
        return nil
    }

    // MARK: Room

    /// Where a line can go when there's nothing in the way.
    private struct Measure {
        /// As much of the column as it can reach. A positive tail indent says how far that is from where lines start.
        var reach: ClosedRange<CGFloat>
        /// How far in from either end of its room the text stays.
        var left: CGFloat = 0
        var right: CGFloat = 0
        /// How far apart the words on the two sides of something very narrow may have to be, so that they don't run together.
        /// It's about as much as a space.
        var space: CGFloat = 0
        var isRightToLeft = false
        var width: CGFloat { max(0, reach.width - left - right) }

        init(reach: ClosedRange<CGFloat>) { self.reach = reach }

        init(_ paragraph: Manuscript.Paragraph, isFirst: Bool, in column: ClosedRange<CGFloat>) {
            let style = paragraph.style, least = min(24, column.width)
            var head = max(0, isFirst ? style.firstLineHeadIndent : style.headIndent), tail = max(0, -style.tailIndent)
            reach = column
            if style.tailIndent > 0, style.tailIndent < column.width {
                let length = max(least, style.tailIndent)
                reach = paragraph.isRightToLeft ? (column.upperBound - length)...column.upperBound
                    : column.lowerBound...(column.lowerBound + length)
            }
            // They leave 24 points for the text, or all of a column that's narrower than that. If they're too large for it, both
            // are made smaller.
            let share = min(1, (reach.width - least) / max(head + tail, 0.01))
            (head, tail) = (head * share, tail * share)
            (left, right) = paragraph.isRightToLeft ? (tail, head) : (head, tail)
            (space, isRightToLeft) = (paragraph.size / 4, paragraph.isRightToLeft)
        }
    }

    /// The parts of a line that text can use, left to right.
    private func gaps(in column: Column, _ band: ClosedRange<CGFloat>, _ measure: Measure,
                      _ bound: KeepOut.Bound) -> [ClosedRange<CGFloat>] {
        let (left, right) = (column.across.lowerBound, column.across.upperBound)
        let across = min(left, measure.reach.lowerBound)...max(right, measure.reach.upperBound)
        var blocked: [ClosedRange<CGFloat>] = [], narrowest: [CGFloat] = []
        for keepOut in bound == .least ? column.least : column.most {
            let spans = keepOut.blocked(bound == .least ? band.inset(by: rounding) : band, across: across, head: column.rect.minY,
                                        foot: column.rect.maxY)
            if !spans.isEmpty { blocked += spans; narrowest.append(keepOut.runaround.minimumTextWidth) }
        }
        let usable = max(0.01, blocked.isEmpty ? 0 : bound == .least ? narrowest.min()! - 0.5 : narrowest.max()! + 0.5)
        var gaps = blocked.merged().gaps(in: measure.reach).filter { $0.width >= usable }
        // Indents are counted from where the text could start and end. Whether a gap that's only too narrow once it's been
        // indented is left empty isn't written down.
        let least = bound == .least ? 0.01 : usable
        while let first = gaps.first, measure.left > 0 {
            if first.width >= measure.left + least { gaps[0] = (first.lowerBound + measure.left)...first.upperBound; break }
            gaps.removeFirst()
        }
        while let last = gaps.last, measure.right > 0 {
            if last.width >= measure.right + least {
                gaps[gaps.count - 1] = last.lowerBound...(last.upperBound - measure.right)
                break
            }
            gaps.removeLast()
        }
        guard bound == .most, let narrowest = narrowest.min() else { return gaps }
        // The space is counted from the end of the gap before, if that's wide enough to use. It could be as wide as the least
        // that's in the way leaves it.
        let widest = self.gaps(in: column, band, measure, .least), enough = max(0.01, narrowest - 0.5)
        return gaps.compactMap { gap in
            var (start, end) = (gap.lowerBound, gap.upperBound)
            if measure.isRightToLeft {
                if let before = widest.first(where: { $0.upperBound - max($0.lowerBound, end) >= enough }) {
                    end = min(end, max(end, before.lowerBound) - measure.space)
                }
            } else if let before = widest.last(where: { min($0.upperBound, start) - $0.lowerBound >= enough }) {
                start = max(start, min(start, before.upperBound) + measure.space)
            }
            return start < end ? start...end : nil
        }
    }

    /// The least that can go on a line by itself: a word, or a character if words can be broken anywhere.
    private func firstPiece(from offset: Int, in paragraph: Manuscript.Paragraph) -> NSRange {
        guard paragraph.wrapping.mode != .character else {
            return NSRange(location: offset, length: manuscript.characterEnd(from: offset) - offset)
        }
        var end = manuscript.wordEnd(from: offset)
        // A bullet or a number stays with the text that its tab leads to.
        while offset == paragraph.range.location, end < NSMaxRange(paragraph.range),
              manuscript.contains("\t", in: NSRange(location: end - 1, length: 2)) { end = manuscript.wordEnd(from: end) }
        return NSRange(location: offset, length: end - offset)
    }

    private func endsInForcedBreak(_ line: LineFlow) -> Bool {
        ["\u{2028}", "\u{0B}", "\u{0C}", "\u{85}"].contains { manuscript.substring(line.range).hasSuffix($0) }
    }

    private func quote(_ start: Int, _ end: Int) -> String { quote(NSRange(location: start, length: max(0, end - start))) }

    private func quote(_ range: NSRange) -> String {
        let text = manuscript.substring(range).replacingOccurrences(of: "\n", with: "¶")
        return "“\(text.count > 24 ? text.prefix(11) + "…" + text.suffix(11) : text)” (\(range.location)–\(NSMaxRange(range)))"
    }

    private func name(_ line: LineFlow) -> String { quote(line.range) }
}

extension PageItem {
    /// The outline of a text frame's shape, as something in front of it that keeps its text in. The text stays as far from it as
    /// the frame's insets say.
    var edge: [PageItem] {
        guard let textFrame, textFrame.shape != .rectangle else { return [] }
        let runaround = Runaround(.contour(.path(textFrame.shape)), outset: textFrame.insets, isInverted: true,
                                  ignoresHoles: false)
        return [PageItem(id: "the shape of \(id)", frame: frame, rotation: rotation, runaround: runaround, content: content)]
    }
}

private extension ClosedRange<CGFloat> {
    func inset(by distance: CGFloat) -> ClosedRange<CGFloat> {
        width > 2 * distance ? (lowerBound + distance)...(upperBound - distance) : middle...middle
    }

    /// How much of a line is in this stretch.
    func shared(with line: LineFlow) -> CGFloat { Swift.min(upperBound, line.rect.maxX) - Swift.max(lowerBound, line.rect.minX) }

    /// Whether a line is in this gap. One with nothing on it has no width, and can be a hair past the end of its room.
    func overlaps(_ line: LineFlow) -> Bool { shared(with: line) > (line.rect.width == 0 ? -0.1 : 0) }
}

private extension CGRect {
    var isFinite: Bool { [minX, minY, width, height].allSatisfy(\.isFinite) }
    func isClose(to other: CGRect) -> Bool {
        abs(minX - other.minX) < 0.01 && abs(minY - other.minY) < 0.01 && abs(width - other.width) < 0.01
            && abs(height - other.height) < 0.01
    }
}
