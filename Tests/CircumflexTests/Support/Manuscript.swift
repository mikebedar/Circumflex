import CoreText
import UIKit
@testable import Circumflex

/// A story's text as the proofreader knows it before it's set: its paragraphs, where a line may end, and how wide and tall any
/// part of it is. All of it comes from the text and from Core Text.
final class Manuscript {
    struct Paragraph {
        let range: NSRange
        let style: NSParagraphStyle
        let wrapping: TextWrapping
        let hyphenates: Bool
        let isRightToLeft: Bool
        /// Every place in the story where a line may end without breaking a word, in order. The last is the paragraph's end.
        /// Besides those that Unicode allows, there's one before every tab, because a tab that doesn't fit goes on to the next
        /// line.
        let breaks: [Int]
        /// The same without those at soft hyphens. A word may be divided there, but needn't be.
        let wordEnds: [Int]
        /// Whether any of it is in a script that TextKit justifies in its own way.
        let isJustifiedByTextKit: Bool
        /// The size of its largest font.
        let size: CGFloat
        fileprivate let typesetter: CTTypesetter

        /// Whether it has a tab stop that text ends at, is centered on or has its decimal point at. From right to left, text ends
        /// at a left one.
        var isHeldByTabs: Bool {
            style.tabStops.contains {
                $0.alignment == .center || $0.alignment == (isRightToLeft ? .left : .right) || $0.options[.columnTerminators] != nil
            }
        }
    }

    let text: NSAttributedString
    let paragraphs: [Paragraph]
    /// Whether it's read from right to left, and so fills columns from the right. That goes by the first paragraph that has
    /// anything to tell by.
    let isRightToLeft: Bool
    private let string: NSString
    /// Where each character starts, as people count them: a letter with its accents and vowels is one, and so is an emoji. In
    /// Burmese that sometimes makes two of what's one to Core Text, and a line can't be broken in the middle of that.
    private let characters: IndexSet
    private var widths: [NSRange: CGFloat] = [:]
    private var heights: [NSRange: CGFloat] = [:]
    private var words: [Int: [(second: Int, last: Int, width: CGFloat)]] = [:]

    init(_ story: PageStory) {
        text = story.text
        let string = story.text.string as NSString
        self.string = string
        characters = IndexSet(text.string.indices.map { $0.utf16Offset(in: story.text.string) }.filter {
            string.rangeOfComposedCharacterSequence(at: $0).location == $0
        })
        var paragraphs: [Paragraph] = []
        string.enumerateSubstrings(in: NSRange(location: 0, length: string.length),
                                   options: [.byParagraphs, .substringNotRequired]) { _, _, range, _ in
            paragraphs.append(Paragraph(story, range))
        }
        self.paragraphs = paragraphs
        isRightToLeft = paragraphs.first {
            $0.style.baseWritingDirection != .natural || $0.isRightToLeft || !string.substring(with: $0.range).runsEitherWay
        }?.isRightToLeft ?? false
    }

    /// Which paragraph a place in the story is in.
    func paragraph(at offset: Int) -> Int {
        var low = 0, high = paragraphs.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if paragraphs[middle].range.location <= offset { low = middle } else { high = middle - 1 }
        }
        return low
    }

    /// Where the word that starts at `offset` ends, with the spaces after it.
    func wordEnd(from offset: Int) -> Int {
        paragraphs[paragraph(at: offset)].wordEnds.first { $0 > offset } ?? text.length
    }

    func characterEnd(from offset: Int) -> Int { characters.integerGreaterThan(offset) ?? string.length }

    /// Where the character that ends at `offset` starts.
    private func characterStart(before offset: Int) -> Int { characters.integerLessThan(offset) ?? 0 }

    /// Whether `offset` is between two characters, and not part of the way through one.
    func isBetweenCharacters(_ offset: Int) -> Bool { offset == string.length || characters.contains(offset) }

    /// Whether there's nothing to see in a range but one picture.
    func isPicture(_ range: NSRange) -> Bool { substring(inked(range)) == "\u{FFFC}" }

    func substring(_ range: NSRange) -> String { string.substring(with: range) }

    func contains(_ character: String, in range: NSRange) -> Bool {
        string.range(of: character, range: range).location != NSNotFound
    }

    /// How wide part of a paragraph is on a line of its own, not counting the spaces it ends in.
    func width(_ range: NSRange) -> CGFloat {
        if let known = widths[range] { return known }
        let paragraph = paragraphs[paragraph(at: range.location)]
        var width: CGFloat = 0, start = range.location, stretches: [NSRange] = []
        // Core Text knows nothing of attachments, so they're measured by themselves.
        text.enumerateAttribute(.attachment, in: range) { value, attached, _ in
            guard let attachment = value as? NSTextAttachment else { return }
            stretches.append(NSRange(location: start, length: attached.location - start))
            width += attachment.size.width
            start = NSMaxRange(attached)
        }
        stretches.append(NSRange(location: start, length: NSMaxRange(range) - start))
        for stretch in stretches where stretch.length > 0 {
            let place = CFRange(location: stretch.location - paragraph.range.location, length: stretch.length)
            let line = CTTypesetterCreateLine(paragraph.typesetter, place)
            width += CTLineGetTypographicBounds(line, nil, nil, nil)
            // Unlike other spaces, one that holds two words together keeps its place at the end of a line, and so does a tab.
            let end = substring(range).trimmingCharacters(in: .newlines).last
            if stretch == stretches.last, end != "\u{A0}", end != "\t" {
                width -= CTLineGetTrailingWhitespaceWidth(line)
            }
        }
        // A soft hyphen only shows at the end of a line.
        if range.length > 0, string.character(at: NSMaxRange(range) - 1) == 0xAD { width += hyphenWidth(at: NSMaxRange(range)) }
        widths[range] = max(0, width)
        return max(0, width)
    }

    /// How wide the hyphen is when a word is broken at `offset`. It's a real hyphen, not the one on the keyboard, and it's set
    /// like the letter before it and as close to that as the font has it.
    func hyphenWidth(at offset: Int) -> CGFloat {
        let end = offset > 1 && string.character(at: offset - 1) == 0xAD ? offset - 1 : offset
        guard end > 0 else { return 0 }
        let style = text.attributes(at: end - 1, effectiveRange: nil).filter { [.font, .kern, .tracking].contains($0.key) }
        let letter = string.substring(with: NSRange(characterStart(before: end)..<end))
        let widths = [letter + "\u{2010}", letter].map { string in
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: style))
            return CTLineGetTypographicBounds(line, nil, nil, nil)
        }
        return widths[0] - widths[1]
    }

    /// How much space there is between the letters at `offset` because they're spread apart.
    func tracking(at offset: Int) -> CGFloat { space(.tracking, at: offset) }
    func kerning(at offset: Int) -> CGFloat { space(.kern, at: offset) }

    private func space(_ key: NSAttributedString.Key, at offset: Int) -> CGFloat {
        guard offset >= 0, offset < text.length else { return 0 }
        return max(0, text.attribute(key, at: offset, effectiveRange: nil) as? CGFloat ?? 0)
    }

    /// How wide what a line shows is, with the hyphen it ends in.
    func width(of line: LineFlow) -> CGFloat {
        let isCounted = endsInSoftHyphen(line)
        guard line.endsInHyphen != isCounted else { return width(line.range) }
        return width(line.range) + (isCounted ? -1 : 1) * hyphenWidth(at: NSMaxRange(line.range))
    }

    /// How wide the spaces are that part of a paragraph ends in.
    func widthOfSpaces(endingIn range: NSRange) -> CGFloat { CTLineGetTrailingWhitespaceWidth(line(range)) }

    /// Whether any of a line runs the other way from the rest of its paragraph.
    func runsBothWays(_ range: NSRange) -> Bool {
        let isRightToLeft = paragraphs[paragraph(at: range.location)].isRightToLeft
        return (CTLineGetGlyphRuns(line(range)) as! [CTRun]).contains {
            CTRunGetStatus($0).contains(.rightToLeft) != isRightToLeft
        }
    }

    private func line(_ range: NSRange) -> CTLine {
        let paragraph = paragraphs[paragraph(at: range.location)]
        let place = CFRange(location: range.location - paragraph.range.location, length: range.length)
        return CTTypesetterCreateLine(paragraph.typesetter, place)
    }

    func endsInSoftHyphen(_ line: LineFlow) -> Bool { substring(line.range).hasSuffix("\u{AD}") }

    /// How wide the lines are for every way there is to break all of the text into a number of lines that are no wider than
    /// `width`.
    func ways(toBreakInto count: Int, width: CGFloat, from start: Int = 0) -> [[CGFloat]] {
        let breaks = paragraphs[0].breaks.filter { $0 > start }
        return breaks.flatMap { end -> [[CGFloat]] in
            let line = self.width(NSRange(location: start, length: end - start))
            guard line <= width, (count == 1) == (end == text.length) else { return [] }
            return count == 1 ? [[line]] : ways(toBreakInto: count - 1, width: width, from: end).map { [line] + $0 }
        }
    }

    /// The words that are all in one part of a paragraph, each from its second letter to the start of its last, and how wide that
    /// is by itself. The space before a word may be drawn as part of its first letter, and the punctuation after it may be at the
    /// other end of it, in text that runs both ways. Words of one or two letters are left out. After a mark that sets a word
    /// apart from the text around it, Core Text puts the second letter halfway along the first, so then it's from the third.
    func words(in range: NSRange) -> [(second: Int, last: Int, width: CGFloat)] {
        let number = paragraph(at: range.location)
        let words = words[number] ?? measuredWords(of: paragraphs[number])
        self.words[number] = words
        return words.filter { $0.second > range.location && $0.last < NSMaxRange(range) }
    }

    private func measuredWords(of paragraph: Paragraph) -> [(second: Int, last: Int, width: CGFloat)] {
        var words: [(second: Int, last: Int, width: CGFloat)] = []
        let head = paragraph.range.location, foot = NSMaxRange(paragraph.range)
        var start = head
        func next(_ characters: CharacterSet) -> Int? {
            let found = string.rangeOfCharacter(from: characters, range: NSRange(location: start, length: foot - start))
            return found.length > 0 ? found.location : nil
        }
        while let first = next(.alphanumerics) {
            start = first
            let end = next(CharacterSet.alphanumerics.inverted) ?? foot
            let isSetApart = first > head && (0x2066...0x2068).contains(string.character(at: first - 1))
            let second = characterEnd(from: isSetApart ? characterEnd(from: first) : first)
            let last = characterStart(before: end)
            if last > second {
                let line = CTTypesetterCreateLine(paragraph.typesetter, CFRange(location: first - head, length: end - first))
                let places = [second, last].map { CTLineGetOffsetForStringIndex(line, $0 - head, nil) }
                words.append((second, last, abs(places[1] - places[0])))
            }
            start = end
        }
        return words
    }

    /// Whether any of a range is in a script that TextKit justifies in its own way: one that has no spaces between its words, or
    /// Arabic, whose letters are joined by strokes that can be made longer.
    func isJustifiedByTextKit(_ range: NSRange) -> Bool {
        paragraphs[paragraph(at: range.location)].isJustifiedByTextKit && Self.isJustifiedByTextKit(substring(range))
    }

    fileprivate static func isJustifiedByTextKit(_ text: String) -> Bool {
        let scripts: [ClosedRange<UInt16>] = [
            0x0600...0x06FF, 0x0750...0x077F, 0x0870...0x08FF, 0x0E00...0x0EFF, 0x1000...0x109F, 0x1780...0x17FF, 0x2E80...0xD7FF,
            0xF900...0xFAFF, 0xFB50...0xFDFF, 0xFE70...0xFEFF, 0xFF00...0xFFEF,
        ]
        return text.utf16.contains { unit in scripts.contains { $0.contains(unit) } }
    }

    /// How tall a line of this text is, by the rule that TextKit uses: the tallest ascent and the deepest descent of the fonts
    /// that were asked for and of the attachments, times the line height multiple, held between the limits, and then the largest
    /// leading. The spaces it ends in count, but not what ends the line, unless there's nothing else.
    func height(_ range: NSRange) -> CGFloat {
        if let known = heights[range] { return known }
        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0, length = range.length
        while length > 1, let scalar = UnicodeScalar(string.character(at: range.location + length - 1)),
              CharacterSet.newlines.contains(scalar) { length -= 1 }
        text.enumerateAttributes(in: NSRange(location: range.location, length: length)) { attributes, _, _ in
            let font = attributes[.font] as? UIFont ?? UIFont(name: "Helvetica", size: 12)!
            let raised = attributes[.baselineOffset] as? CGFloat ?? 0
            ascent = max(ascent, font.ascender + raised)
            descent = max(descent, -font.descender - raised)
            leading = max(leading, font.leading)
            if let attachment = attributes[.attachment] as? NSTextAttachment {
                ascent = max(ascent, attachment.bounds.minY + attachment.size.height)
                descent = max(descent, -attachment.bounds.minY)
            }
        }
        let style = paragraphs[paragraph(at: range.location)].style
        var height = ascent + descent
        if style.lineHeightMultiple > 0 { height *= style.lineHeightMultiple }
        height = max(height, style.minimumLineHeight)
        if style.maximumLineHeight > 0 { height = min(height, style.maximumLineHeight) }
        heights[range] = height + leading
        return height + leading
    }

    /// The part of `range` that shows: all of it but the spaces at its end.
    func inked(_ range: NSRange) -> NSRange {
        var end = NSMaxRange(range)
        while end > range.location, let scalar = UnicodeScalar(string.character(at: end - 1)),
              CharacterSet.whitespacesAndNewlines.contains(scalar) { end -= 1 }
        return NSRange(location: range.location, length: end - range.location)
    }
}

private extension Manuscript.Paragraph {
    init(_ story: PageStory, _ range: NSRange) {
        self.range = range
        let text = story.text.attributedSubstring(from: range)
        style = text.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle ?? .default
        wrapping = text.attribute(.textWrapping, at: 0, effectiveRange: nil) as? TextWrapping ?? story.wrapping
        hyphenates = wrapping.hyphenates || style.hyphenationFactor > 0 || style.usesDefaultHyphenation

        let string = text.string as CFString, whole = CFRange(location: 0, length: text.length)
        let tokenizer = CFStringTokenizerCreate(nil, string, whole, kCFStringTokenizerUnitLineBreak, nil)
        var breaks: [Int] = []
        while !CFStringTokenizerAdvanceToNextToken(tokenizer).isEmpty {
            let word = CFStringTokenizerGetCurrentTokenRange(tokenizer)
            breaks.append(range.location + word.location + word.length)
        }
        if breaks.last != NSMaxRange(range) { breaks.append(NSMaxRange(range)) }
        let characters = text.string as NSString
        let tabs = (0..<text.length).filter { $0 > 0 && characters.character(at: $0) == 0x09 }.map { range.location + $0 }
        self.breaks = tabs.isEmpty ? breaks : Set(breaks + tabs).sorted()
        wordEnds = self.breaks.filter {
            $0 == NSMaxRange(range) || characters.character(at: $0 - range.location - 1) != 0xAD
        }
        isJustifiedByTextKit = Manuscript.isJustifiedByTextKit(text.string)
        let all = NSRange(location: 0, length: text.length)
        var size: CGFloat = 0
        text.enumerateAttribute(.font, in: all) { font, _, _ in size = max(size, (font as? UIFont)?.pointSize ?? 12) }
        self.size = size
        typesetter = CTTypesetterCreateWithAttributedString(text)
        isRightToLeft = style.baseWritingDirection == .natural ? text.string.runsFromTheRight
            : style.baseWritingDirection == .rightToLeft
    }
}

private extension String {
    /// Which way Core Text says that a paragraph runs, by Unicode's rules P2 and P3: it sets it from the left or from the right
    /// of a very wide column.
    var runsFromTheRight: Bool {
        let wide = CGPath(rect: CGRect(x: 0, y: 0, width: 1_000_000, height: 10_000), transform: nil)
        let text = CTFramesetterCreateWithAttributedString(NSAttributedString(string: self))
        var origin = CGPoint.zero
        CTFrameGetLineOrigins(CTFramesetterCreateFrame(text, CFRange(), wide, nil), CFRange(location: 0, length: 1), &origin)
        return origin.x > 0
    }

    /// Whether there's nothing in a paragraph to tell which way it runs, so that it goes by a Hebrew letter put after it. Before
    /// that comes the end of anything that was set apart from the rest and never finished.
    var runsEitherWay: Bool {
        !runsFromTheRight && (trimmingCharacters(in: .newlines) + "\u{2069}\u{2069}\u{5D0}").runsFromTheRight
    }
}

private extension NSTextAttachment {
    var size: CGSize { bounds.isEmpty ? image?.size ?? .zero : bounds.size }
}
