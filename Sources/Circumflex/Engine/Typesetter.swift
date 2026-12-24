import UIKit

/// Has TextKit set a paragraph's lines, each as wide as it was planned and ending where it was planned to.
///
/// TextKit asks its container how wide every line is, and the layout manager's delegate where a line may break. This is both,
/// and it answers from the paragraph's plan. Where TextKit thinks a line is doesn't matter: lines are matched to the plan by
/// the text they start with.
///
/// Every time a paragraph is set it's in a document of its own, made for the occasion. With a whole story in one document,
/// TextKit goes through other paragraphs to see how far down this one is, and what it makes of them on the way can turn up
/// later as if they had been set.
final class Typesetter: NSTextContainer {
    private let paragraph: Paragraph
    private let strip: GalleyStrip
    /// The paragraph's text as TextKit gets it.
    private let text: NSAttributedString
    /// Where the line that TextKit is setting was planned to go.
    private var fragment: PlannedFragment?

    /// Sets a paragraph's lines, and hands them to it.
    static func set(_ paragraph: Paragraph, on strip: GalleyStrip) {
        var lines: [SetLine] = []
        // If TextKit ends a line somewhere else, the ones after it are planned again, and the spaces it was given are wrong.
        for _ in 1...3 {
            let plan = paragraph.plan
            lines = Self.lines(of: paragraph, on: strip)
            if paragraph.plan == plan { break }
        }
        paragraph.take(lines, on: strip)
    }

    private static func lines(of paragraph: Paragraph, on strip: GalleyStrip) -> [SetLine] {
        let typesetter = Typesetter(paragraph, on: strip), storage = NSTextContentStorage(), manager = NSTextLayoutManager()
        storage.delegate = typesetter
        storage.addTextLayoutManager(manager)
        manager.delegate = typesetter
        manager.textContainer = typesetter
        storage.attributedString = typesetter.text

        var lines: [SetLine] = []
        manager.enumerateTextLayoutFragments(from: storage.documentRange.location, options: [.ensuresLayout]) { layout in
            for line in layout.textLineFragments where line.characterRange.length > 0 {
                let range = line.characterRange.location..<NSMaxRange(line.characterRange)
                guard let place = paragraph.fragment(startingAt: range.lowerBound) else { break }
                let bounds = line.typographicBounds, room = LineMeasure(place).width
                // Before iOS 26, TextKit places a line with nothing on it as if it were as wide as its container.
                let start = bounds.minX > room + 1 ? bounds.minX / typesetter.size.width * room : bounds.minX
                let inset = layout.layoutFragmentFrame.minX + start, width = min(bounds.width, room - inset)
                lines.append(SetLine(range: range, text: paragraph.string.substring(with: line.characterRange), inset: inset,
                                     width: width, words: words(on: line, range, width: width, of: paragraph), fragment: line,
                                     layout: layout))
            }
            return false
        }
        return lines
    }

    /// Where on a line its words are, without the spaces and tabs it starts and ends with. `nil` if there's nothing else on it.
    ///
    /// TextKit only says where each character starts. On a line that runs both ways, that needn't be where the words start or
    /// end, so there the spaces are measured, and taken off the line. If it runs from right to left and starts with a word that
    /// doesn't, that may be taken to start a little too far to the right.
    private static func words(on line: NSTextLineFragment, _ range: Range<Int>, width: CGFloat, of paragraph: Paragraph) -> Span? {
        let metrics = paragraph.metrics, shown = metrics.shown(in: range), runsBothWays = metrics.runsBothWays(in: range)
        guard !shown.isEmpty else { return nil }
        let before = range.lowerBound..<shown.lowerBound, after = shown.upperBound..<range.upperBound
        func place(_ offset: Int) -> CGFloat { line.locationForCharacter(at: offset).x }
        // Where something without a width is, it doesn't know.
        func firstSpace(in spaces: Range<Int>) -> Int? { spaces.first { !metrics.isInvisible(at: $0) } }
        var left: CGFloat = 0, right = width
        if paragraph.isRightToLeft {
            left = line.glyphOrigin.x
            // A tab at the end of the line is where the glyphs start, and the box has the right width but is in the wrong place.
            if metrics.hasTab(in: after), let tab = firstSpace(in: after) { (left, right) = (place(tab), place(tab) + width) }
            if !metrics.isReversed(at: shown.lowerBound) {
                right = place(shown.lowerBound)
            } else if !metrics.hasTab(in: before), let space = firstSpace(in: before) {
                right = place(space) - metrics.widthOfSpaces(before)
            }
        } else {
            if let last = before.last {
                // After an invisible mark, a word that runs the other way starts at its far side.
                let isAstray = runsBothWays && metrics.isInvisible(at: last)
                left = !isAstray ? place(shown.lowerBound) : metrics.hasTab(in: before) ? 0 : metrics.widthOfSpaces(before)
            }
            if let space = firstSpace(in: after) {
                if !runsBothWays {
                    right = place(space)
                } else if !metrics.hasTab(in: after) {
                    right = place(range.upperBound) - metrics.widthOfSpaces(after)
                }
            }
        }
        return Span(left, max(left, right))
    }

    /// The paragraph's text, with tab stops where they are on lines after the first, and with more space between the words of
    /// the lines that need it.
    private static func text(of paragraph: Paragraph) -> NSAttributedString {
        let fixed = paragraph.metrics.attachments.fixed(in: paragraph.text)
        guard let fragments = paragraph.plan?.fragments, let first = fragments.first?.range else { return fixed }
        let loose = fragments.filter { $0.wordSpace > 0 }, style = paragraph.style, string = paragraph.string
        let rest = NSRange(location: first.upperBound, length: string.length - first.upperBound)
        let hasOtherStops = style.headIndent != style.firstLineHeadIndent && string.range(of: "\t", range: rest).length > 0
        guard hasOtherStops || !loose.isEmpty else { return fixed }

        let text = NSMutableAttributedString(attributedString: fixed)
        // TextKit measures tab stops from where a line starts, and goes by the style that the line starts with.
        if hasOtherStops, let set = text.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle,
           let other = set.mutableCopy() as? NSMutableParagraphStyle {
            other.tabStops = TabRuler.stops(of: style, indent: style.headIndent, isRightToLeft: paragraph.isRightToLeft)
            text.addAttribute(.paragraphStyle, value: other, range: rest)
        }
        for fragment in loose {
            for offset in paragraph.metrics.wordSpaces(in: fragment.range) {
                // Text that's tracked isn't kerned as well.
                let isTracked = text.attribute(.tracking, at: offset, effectiveRange: nil) != nil
                let key: NSAttributedString.Key = isTracked ? .tracking : .kern
                let own = (text.attribute(key, at: offset, effectiveRange: nil) as? NSNumber)?.doubleValue ?? 0
                text.addAttribute(key, value: own + fragment.wordSpace, range: NSRange(location: offset, length: 1))
            }
        }
        return text
    }

    private init(_ paragraph: Paragraph, on strip: GalleyStrip) {
        self.paragraph = paragraph
        self.strip = strip
        text = Self.text(of: paragraph)
        super.init(size: CGSize(width: 10_000_000, height: 10_000_000))
        lineFragmentPadding = 0
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isSimpleRectangularTextContainer: Bool { false }

    override func lineFragmentRect(forProposedRect proposed: CGRect, at offset: Int, writingDirection: NSWritingDirection,
                                   remaining: UnsafeMutablePointer<CGRect>?) -> CGRect {
        remaining?.pointee = .zero
        if let fragment, offset > fragment.range.lowerBound, !paragraph.isPlanned(toBreakAt: offset) {
            paragraph.endLine(startingAt: fragment.range.lowerBound, at: offset, on: strip)
        }
        fragment = paragraph.fragment(startingAt: offset)
        // Text that there's no room for gets all the room it wants, and those lines are then left out. If it were told there's
        // no room, TextKit would say that the line before holds the rest of the paragraph.
        let width = fragment.map { LineMeasure($0).width } ?? size.width
        return CGRect(x: 0, y: proposed.minY, width: width, height: proposed.height)
    }
}

extension Typesetter: NSTextLayoutManagerDelegate {
    func textLayoutManager(_ manager: NSTextLayoutManager, shouldBreakLineBefore location: any NSTextLocation,
                           hyphenating: Bool) -> Bool {
        guard let fragment else { return true }
        let offset = manager.offset(from: manager.documentRange.location, to: location), end = fragment.range.upperBound
        if hyphenating { return offset == end && fragment.endsInHyphen }
        // Refused every break it could use, TextKit splits a word, which is how to have words broken anywhere. Otherwise an
        // earlier break is let through, in case TextKit finds the line wider than the plan did.
        return paragraph.wrapping.mode == .character || fragment.isRestOfWord ? offset == end : offset <= end
    }
}

extension Typesetter: NSTextContentStorageDelegate {
    /// The paragraph just as it was planned, whatever TextKit would have made of its attributes.
    func textContentStorage(_ storage: NSTextContentStorage, textParagraphWith range: NSRange) -> NSTextParagraph? {
        range == NSRange(location: 0, length: text.length) ? NSTextParagraph(attributedString: text) : nil
    }
}
