import UIKit

/// Where all the text on a page went.
public struct PageFlow {
    public let stories: [StoryFlow]
    /// The outline of the lines in each frame that has ``Runaround/Shape/lines`` for its shape, which is what text goes around
    /// in place of that. It goes around the box of a frame that isn't here.
    var outlines: [PageItem.ID: Runaround.Shape] = [:]

    /// What's in a text frame, or `nil` if no story flows through it.
    public subscript(frame id: PageItem.ID) -> FrameFlow? {
        for story in stories { if let frame = story.frames.first(where: { $0.id == id }) { return frame } }
        return nil
    }

    public subscript(story id: PageStory.ID) -> StoryFlow? { stories.first { $0.id == id } }

    /// An item as text goes around it: with the outline of its lines for a shape, if that's what it is.
    func followed(_ item: PageItem) -> PageItem {
        var item = item
        if item.runaround?.shape == .lines, let outline = outlines[item.id] { item.runaround?.shape = outline }
        return item
    }
}

/// Where a story's text went, frame by frame.
public struct StoryFlow: Identifiable {
    public let id: PageStory.ID
    /// The frames in the story's chain that are on the page, in order, including any that no text reached.
    public let frames: [FrameFlow]
    /// The part of the text that there was no room for, or `nil` if it all fits.
    public let oversetRange: NSRange?
    /// The text that was set, as it's written.
    let text: NSAttributedString

    public var isOverset: Bool { oversetRange != nil }
    /// The text that there was no room for, to go on with somewhere else, or `nil` if it all fits. It's part of the text that was
    /// set, which may not be what the story says by the time you hear of it. If it starts in the middle of a paragraph, its first
    /// line isn't indented like the first line of one, and it runs the same way as the rest of that paragraph.
    public var oversetText: NSAttributedString? { oversetRange.map(text.continued) }
    /// The story's lines in reading order.
    public var lines: [LineFlow] { frames.flatMap(\.lines) }
}

private extension NSAttributedString {
    /// A part of it that goes on from what's before. A paragraph that starts before that looks as it would if it were still whole.
    func continued(in range: NSRange) -> NSAttributedString {
        let part = attributedSubstring(from: range), string = string as NSString
        let paragraph = string.paragraphRange(for: NSRange(location: range.location, length: 0))
        guard paragraph.location < range.location else { return part }
        let style = attribute(.paragraphStyle, at: paragraph.location, effectiveRange: nil) as? NSParagraphStyle ?? .default
        let rest = NSRange(location: range.location, length: min(paragraph.upperBound, range.upperBound) - range.location)
        // Which way a paragraph runs is up to its first words, unless its style says so.
        let isRightToLeft = ParagraphMetrics.isRightToLeft(string.substring(with: paragraph), style: style)
        let isTurned = ParagraphMetrics.isRightToLeft(string.substring(with: rest), style: style) != isRightToLeft
        guard isTurned || style.firstLineHeadIndent != style.headIndent,
              let next = style.mutableCopy() as? NSMutableParagraphStyle else { return part }
        next.firstLineHeadIndent = style.headIndent
        if isTurned { next.baseWritingDirection = isRightToLeft ? .rightToLeft : .leftToRight }
        let continued = NSMutableAttributedString(attributedString: part)
        continued.addAttribute(.paragraphStyle, value: next, range: NSRange(location: 0, length: rest.length))
        return continued
    }
}

/// The text in one frame. Everything is in the frame's own coordinates, with the origin at its top left.
public struct FrameFlow: Identifiable {
    public let id: PageItem.ID
    /// In the order they're read: from the right in a story whose text runs from right to left.
    public let columns: [ColumnFlow]

    public var lines: [LineFlow] { columns.flatMap(\.lines) }

    /// The part of the story that's in the frame, or `nil` if none of it is.
    public var range: NSRange? {
        guard let first = lines.first, let last = lines.last else { return nil }
        return NSUnionRange(first.range, last.range)
    }

    /// The text in the frame, as it's written in the story.
    public var text: String { lines.map(\.text).joined() }

    /// The text in the frame as it should be read aloud.
    @MainActor var spokenText: String { lines.map(\.spokenText).joined() }

    /// Draws the frame's text into a context whose origin is at the frame's top left, with y running down.
    public func draw(in context: CGContext) {
        UIGraphicsPushContext(context)
        for line in lines { line.draw(in: context) }
        UIGraphicsPopContext()
    }
}

/// The text in one column of a frame.
public struct ColumnFlow {
    public let rect: CGRect
    public let lines: [LineFlow]
}

/// A line of text, or the part of one that's on one side of an obstacle.
public struct LineFlow {
    /// The line's box: from where its text starts to where it ends, and as tall as the line. The spaces it ends in are part of
    /// it, as far as they fit in the column. If it runs from right to left, those are at its left, but before iOS 26 at its
    /// right, and if it ends in a tab TextKit has the box in the wrong place.
    ///
    /// Of a line that has slid aside, it's the box where it went, and narrower if there was too little room for it.
    public internal(set) var rect: CGRect
    /// The y of the baseline.
    public internal(set) var baseline: CGFloat
    /// The text in it, as a range of the story's text.
    public let range: NSRange
    /// The text in it, with the spaces or the separator it ends in, but not a hyphen that was put in to break a word.
    public let text: String
    /// Whether it ends part of the way through a word, with a hyphen that isn't in the text.
    public let endsInHyphen: Bool
    /// The part of its box that its words are in, without the spaces it starts and ends with. `nil` if there's nothing else on
    /// it.
    var words: CGRect?
    /// How large its letters are, across and upright, compared to how they were set. It's only ever less, where a line has slid
    /// aside and ran out of room.
    var squeeze = Self.asSet

    let fragment: NSTextLineFragment
    /// What TextKit made the line a part of. The line draws nothing once that has gone.
    let layout: NSTextLayoutFragment

    private static let asSet = CGSize(width: 1, height: 1)

    func draw(in context: CGContext) {
        guard squeeze != Self.asSet else {
            return fragment.draw(at: CGPoint(x: rect.minX, y: baseline - fragment.glyphOrigin.y), in: context)
        }
        context.saveGState()
        context.translateBy(x: rect.minX, y: baseline)
        context.scaleBy(x: squeeze.width, y: squeeze.height)
        fragment.draw(at: CGPoint(x: 0, y: -fragment.glyphOrigin.y), in: context)
        context.restoreGState()
    }

    /// The text without the hyphens that only say where a word can be broken, and with what a picture or a Genmoji is called in
    /// the place of the character that stands for it.
    @MainActor fileprivate var spokenText: String {
        func isSilent(_ character: Unicode.Scalar) -> Bool { character == "\u{AD}" || character == "\u{FFFC}" }
        guard text.unicodeScalars.contains(where: isSilent) else { return text }
        let spoken = NSMutableString(string: text)
        for offset in (0..<spoken.length).reversed() where Unicode.Scalar(spoken.character(at: offset)).map(isSilent) ?? false {
            let place = fragment.characterRange.location + offset
            let attributes = fragment.attributedString.attributes(at: place, effectiveRange: nil)
            let picture = (attributes[.attachment] as? NSTextAttachment)?.asMade
            let genmoji = attributes[.adaptiveImageGlyph] as? NSAdaptiveImageGlyph
            let name = picture?.accessibilityLabel ?? picture?.image?.accessibilityLabel ?? genmoji?.contentDescription
            spoken.replaceCharacters(in: NSRange(location: offset, length: 1), with: name ?? "")
        }
        return spoken as String
    }
}
