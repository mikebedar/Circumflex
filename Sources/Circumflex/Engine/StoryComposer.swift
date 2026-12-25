import UIKit

/// Sets one story, and sets it again when something moves.
///
/// It goes through the story a paragraph at a time, and does no more for each than it has to: plan where its lines go if
/// anything near it is different, and have TextKit set them if they then break differently.
final class StoryComposer {
    private var story: PageStory?
    private var frames: [FlowFrame] = []
    private var strip = GalleyStrip(frames: [])
    private var paragraphs: [Paragraph] = []
    /// Whether columns are filled from the right.
    private var isRightToLeft = false
    private var flow: StoryFlow?

    func compose(_ story: PageStory, in frames: [FlowFrame]) -> StoryFlow {
        if let flow, story == self.story, frames == self.frames { return flow }
        if !story.isSet(like: self.story) { replaceText(with: story) }
        let strip = GalleyStrip(frames: frames, isRightToLeft: isRightToLeft), changes = strip.changes(from: self.strip)
        self.strip = strip
        self.story = story
        self.frames = frames
        setParagraphs(changes: changes)
        let flow = gather()
        self.flow = flow
        return flow
    }

    /// Swaps the paragraphs that are different and keeps the rest, with all that's known about them.
    private func replaceText(with story: PageStory) {
        let text = story.text, string = text.string as NSString, old = paragraphs
        var above = 0, below = 0, start = 0, end = string.length
        while above < old.count, start < end {
            let range = string.paragraphRange(for: NSRange(location: start, length: 0))
            guard old[above].isSet(like: text.attributedSubstring(from: range), wrapping: story.wrapping) else { break }
            above += 1
            start = NSMaxRange(range)
        }
        while below < old.count - above, start < end {
            let range = string.paragraphRange(for: NSRange(location: end - 1, length: 0)), kept = old[old.count - 1 - below]
            guard kept.isSet(like: text.attributedSubstring(from: range), wrapping: story.wrapping) else { break }
            kept.location = range.location
            below += 1
            end = range.location
        }
        var new: [Paragraph] = []
        while start < end {
            let range = string.paragraphRange(for: NSRange(location: start, length: 0))
            new.append(Paragraph(text.attributedSubstring(from: range), at: start, wrapping: story.wrapping))
            start = NSMaxRange(range)
        }
        paragraphs.replaceSubrange(above..<(old.count - below), with: new)
        isRightToLeft = paragraphs.first(where: \.saysWhichWayItRuns)?.isRightToLeft ?? false
    }

    /// Plans every paragraph in turn, each starting where the one before it ended, and typesets those that need it.
    private func setParagraphs(changes: [GalleyStrip.Change]) {
        var head: CGFloat = 0, hasRoom = true, previous: Paragraph?
        for paragraph in paragraphs {
            guard hasRoom else { paragraph.leaveOut(); continue }
            if let previous, let end = previous.plan?.end {
                let space = previous.style.lineSpacing + previous.style.paragraphSpacing + paragraph.style.paragraphSpacingBefore
                head = strip.y(end, movedBy: space)
            }
            paragraph.plan(from: head, on: strip, changes: changes)
            if paragraph.lines == nil { Typesetter.set(paragraph, on: strip) }
            hasRoom = paragraph.plan?.isComplete ?? false
            previous = paragraph
        }
    }

    /// Sorts the lines into columns and frames.
    private func gather() -> StoryFlow {
        var columns: [[LineFlow]] = Array(repeating: [], count: strip.columns.count), end = 0
        for paragraph in paragraphs {
            guard let plan = paragraph.plan, let lines = paragraph.lines else { break }
            for (place, line) in zip(plan.fragments, lines) {
                let y = strip.columns[place.column].frameY(place.y), x = place.span.start + line.inset
                columns[place.column].append(LineFlow(
                    rect: CGRect(x: x, y: y, width: line.width, height: place.box.height), baseline: y + place.box.baseline,
                    range: NSRange(location: paragraph.location + line.range.lowerBound, length: line.range.count),
                    text: line.text, endsInHyphen: place.endsInHyphen,
                    words: line.words.map { CGRect(x: x + $0.start, y: y, width: $0.width, height: place.box.height) },
                    fragment: line.fragment, layout: line.layout))
                end = paragraph.location + line.range.upperBound
            }
        }
        let flows = frames.enumerated().map { number, frame in
            FrameFlow(id: frame.id, columns: frame.columnRects(isRightToLeft: isRightToLeft).enumerated().map { index, rect in
                let onStrip = strip.columns.firstIndex { $0.frame == number && $0.index == index }
                return ColumnFlow(rect: rect, lines: onStrip.map { columns[$0] } ?? [])
            })
        }
        let text = story?.text ?? NSAttributedString(), rest = NSRange(location: end, length: text.length - end)
        return StoryFlow(id: story?.id ?? "", frames: flows, oversetRange: rest.length > 0 ? rest : nil, text: text)
    }
}
