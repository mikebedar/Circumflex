import CoreText
import UIKit

/// Finds the words on lines, and where each of their letters is.
///
/// TextKit only says where a caret goes. Where text runs both ways, or where spaces are stretched, that isn't where a word starts
/// or ends. So Core Text sets the line once more, from the same text and to the same width, and that says where every letter is.
///
/// A line that hasn't been set again is the same object as before, so what's found out about it is kept.
final class WordFinder {
    /// A word on a line, or the part of one that's on it.
    struct Word {
        /// Where it is in the line's text.
        let range: Range<Int>
        /// Whether it's the rest of a word that was begun on the line before.
        let isRest: Bool
    }

    /// Some letters that are next to each other.
    struct Part {
        /// How much room they take, from where the line starts.
        var room: Span
        /// The same, but as far as the middle of the room around them. All the words on a line take all of it between them.
        var share: Span
    }

    /// A letter, or something that's written above or below one.
    fileprivate struct Glyph {
        /// Where it is in the line's text. A hyphen that was added comes after all of that.
        let offset: Int
        /// How much room it takes, and where there's something of it to see.
        var room: Span, ink: Span
        /// Whether it's in text that runs from right to left.
        let isReversed: Bool
        /// Whether it's written in one stroke with those next to it.
        let isJoined: Bool
    }

    /// What there is on a line.
    struct Contents {
        let words: [Word]
        /// What goes for the place of a hyphen that was added at the end of the line.
        fileprivate(set) var hyphen: Range<Int>?
        /// The letters of its words, from left to right, and where to cut before each of them and after the last.
        fileprivate var glyphs: [Glyph] = [], cuts: [CGFloat] = []
        /// How far above and below the baseline there's something to see.
        fileprivate(set) var reach: (above: CGFloat, below: CGFloat) = (0, 0)
        fileprivate var height: CGFloat = 0
        fileprivate let fragment: NSTextLineFragment
        fileprivate var lastUse: Int
    }

    private struct Paragraph {
        let layout: NSTextLayoutFragment
        let text: NSAttributedString
        let typesetter: CTTypesetter
        /// Where words end without a space after them, in scripts that don't put any between words.
        let joints: Set<Int>
        var lastUse: Int
    }

    private var lines: [ObjectIdentifier: Contents] = [:]
    private var paragraphs: [ObjectIdentifier: Paragraph] = [:]
    private var uses = 0

    /// What there is on a line, with its words in the order they're read.
    func contents(of line: LineFlow) -> Contents {
        let id = ObjectIdentifier(line.fragment)
        if let known = lines[id] {
            lines[id]?.lastUse = uses
            return known
        }
        let contents = find(line)
        lines[id] = contents
        return contents
    }

    /// Forgets the lines that nobody has asked about since the last time.
    func forgetUnused() {
        lines = lines.filter { $0.value.lastUse == uses }
        paragraphs = paragraphs.filter { $0.value.lastUse == uses }
        uses += 1
    }

    private func find(_ line: LineFlow) -> Contents {
        guard let box = line.words else { return Contents(words: [], fragment: line.fragment, lastUse: uses) }
        let paragraph = paragraph(of: line), string = paragraph.text.string as NSString, all = Range(line.fragment.characterRange)!
        var words: [Word] = [], start: Int?
        for offset in all.lowerBound...all.upperBound {
            let isEnd = offset == all.upperBound || string.character(at: offset).separatesWords
            if let first = start, isEnd || paragraph.joints.contains(offset) {
                let isRest = first == all.lowerBound && first > 0 && !string.character(at: first - 1).separatesWords
                    && !paragraph.joints.contains(first)
                words.append(Word(range: (first - all.lowerBound)..<(offset - all.lowerBound), isRest: isRest))
                start = nil
            }
            if !isEnd, start == nil { start = offset }
        }
        var contents = Contents(words: words, fragment: line.fragment, lastUse: uses)
        guard let end = words.last?.range.upperBound else { return contents }

        let set = set(line, upTo: all.lowerBound + end, of: paragraph)
        if set.isHyphenated { contents.hyphen = end..<(end + 2) }
        var glyphs = Self.glyphs(on: set, of: string, from: all.lowerBound, upTo: all.lowerBound + end) { offset in
            offset >= end || words.contains { $0.range.contains(offset) }
        }
        guard let right = glyphs.map(\.room.end).max() else { return contents }
        // Letters are placed as in the box that's known. That starts with the first thing there is to see.
        let seen = glyphs.filter { $0.offset >= end || !string.character(at: all.lowerBound + $0.offset).isInvisible }
        let left = (seen.isEmpty ? glyphs : seen).map(\.room.start).min()!
        let slide = (box.minX - line.rect.minX) / line.squeeze.width - left
        for index in glyphs.indices { glyphs[index].move(by: slide) }
        // What's drawn past either end of the words, like a line under a tab, goes with the first one or the last.
        let reach = line.fragment.attributedString.reach(in: line.fragment.characterRange)
        let beyond = max(reach.beside, box.height * 1.5)
        contents.reach = (reach.above, reach.below)
        // What comes before a cut can stick out further than what's right before it.
        var ends: [CGFloat] = [], starts: [CGFloat] = []
        for glyph in glyphs { ends.append(max(ends.last ?? -.infinity, glyph.ink.end)) }
        for glyph in glyphs.reversed() { starts.append(min(starts.last ?? .infinity, glyph.ink.start)) }
        contents.cuts = [min(left + slide, 0) - beyond] + zip(ends, starts.reversed().dropFirst()).map { ($0 + $1) / 2 }
            + [max(right + slide, line.rect.width / line.squeeze.width) + beyond]
        (contents.glyphs, contents.height) = (glyphs, box.height)
        return contents
    }

    /// A line as Core Text sets it.
    private struct SetLine {
        var line: CTLine
        /// Where the text it was made from starts in the paragraph.
        var start = 0
        /// Where TextKit has the character at an offset, if that isn't where it is on this line.
        var place: ((Int) -> CGFloat)?
        /// Whether it ends in a hyphen that was added.
        var isHyphenated = false
    }

    /// A line without the spaces it ends in.
    private func set(_ line: LineFlow, upTo end: Int, of paragraph: Paragraph) -> SetLine {
        let string = paragraph.text.string as NSString
        let range = CFRange(location: line.fragment.characterRange.location, length: end - line.fragment.characterRange.location)
        var set = SetLine(line: CTTypesetterCreateLine(paragraph.typesetter, range))
        set.isHyphenated = line.endsInHyphen || string.character(at: end - 1) == 0xAD
        if set.isHyphenated {
            let runs = CTLineGetGlyphRuns(set.line) as? [CTRun] ?? []
            let last = runs.max { CTRunGetStringRange($0).location < CTRunGetStringRange($1).location }
            func isReversed(_ run: CTRun) -> Bool { CTRunGetStatus(run).contains(.rightToLeft) }
            // Where text runs both ways, a line goes by the rest of its paragraph: a bracket runs the way its other half does.
            if !runs.contains(where: isReversed) { set.start = range.location }
            let text = NSMutableAttributedString(attributedString: paragraph.text)
            if set.start > 0 { text.deleteCharacters(in: NSRange(location: 0, length: set.start)) }
            // The hyphen runs the way the letters before it do.
            let hyphen = last.map(isReversed) == true ? "\u{2010}\u{200F}" : "\u{2010}\u{200E}", place = end - set.start
            let attributes = text.attributes(at: place - 1, effectiveRange: nil)
            text.insert(NSAttributedString(string: hyphen, attributes: attributes), at: place)
            set.line = CTTypesetterCreateLine(CTTypesetterCreateWithAttributedString(text),
                                              CFRange(location: range.location - set.start, length: range.length + 2))
        }
        let style = paragraph.text.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        if style?.alignment == .justified, let box = line.words {
            let isRightToLeft = style?.baseWritingDirection == .rightToLeft
            let width = (isRightToLeft ? line.rect.maxX - box.minX : box.maxX - line.rect.minX) / line.squeeze.width
            if width > CTLineGetTypographicBounds(set.line, nil, nil, nil) + 0.01,
               let justified = CTLineCreateJustifiedLine(set.line, 1, width) { set.line = justified }
            // If there's Arabic on such a line and it ends in a hyphen, TextKit moves its other letters closer together.
            if set.isHyphenated, (range.location..<end).contains(where: { string.character(at: $0).isInArabicScript }) {
                set.place = { line.fragment.locationForCharacter(at: $0).x }
            }
        }
        return set
    }

    /// The letters of a line's words from left to right.
    private static func glyphs(on set: SetLine, of string: NSString, from first: Int, upTo end: Int,
                               isInWord: (Int) -> Bool) -> [Glyph] {
        var letters: [Glyph] = [], distance: CGFloat = 0
        for run in CTLineGetGlyphRuns(set.line) as? [CTRun] ?? [] {
            let count = CTRunGetGlyphCount(run), glyphs = glyphs(of: run, count)
            let isReversed = CTRunGetStatus(run).contains(.rightToLeft)
            for glyph in 0..<count {
                let offset = glyphs.offsets[glyph] + set.start
                guard isInWord(offset - first) else { continue }
                let room = glyphs.rooms[glyph], isJoined = offset < end && string.character(at: offset).isInArabicScript
                var letter = Glyph(offset: offset - first, room: room, ink: glyphs.inks[glyph] ?? room, isReversed: isReversed,
                                   isJoined: isJoined)
                if let place = set.place {
                    // A hyphen that was added goes along with the letter before it.
                    if offset < end {
                        distance = place(offset) - CTLineGetOffsetForStringIndex(set.line, glyphs.offsets[glyph], nil)
                    }
                    letter.move(by: distance)
                }
                letters.append(letter)
            }
        }
        return letters
    }

    /// Where the characters of a run are. Letters can stick out of the room they take, and there's nothing to see of some.
    private static func glyphs(of run: CTRun, _ count: Int) -> (offsets: [Int], rooms: [Span], inks: [Span?]) {
        var glyphs = [CGGlyph](repeating: 0, count: count), offsets = [CFIndex](repeating: 0, count: count)
        var places = [CGPoint](repeating: .zero, count: count), widths = [CGSize](repeating: .zero, count: count)
        CTRunGetGlyphs(run, CFRange(), &glyphs)
        CTRunGetStringIndices(run, CFRange(), &offsets)
        CTRunGetPositions(run, CFRange(), &places)
        CTRunGetAdvances(run, CFRange(), &widths)
        var boxes = [CGRect](repeating: .zero, count: count)
        let attributes = CTRunGetAttributes(run) as NSDictionary
        // A picture's glyph isn't what's drawn.
        if attributes[kCTRunDelegateAttributeName] == nil, let font = attributes[kCTFontAttributeName] {
            CTFontGetBoundingRectsForGlyphs(font as! CTFont, .default, glyphs, &boxes, count)
        }
        return (offsets, zip(places, widths).map { Span($0.x, $0.x + $1.width) }, zip(places, boxes).map { place, box in
            box.width > 0 ? Span(place.x + box.minX, place.x + box.maxX) : nil
        })
    }

    private func paragraph(of line: LineFlow) -> Paragraph {
        let id = ObjectIdentifier(line.layout)
        if let known = paragraphs[id] {
            paragraphs[id]?.lastUse = uses
            return known
        }
        let written = line.fragment.attributedString, text = Attachments(in: written).measurable(written)
        let paragraph = Paragraph(layout: line.layout, text: text, typesetter: CTTypesetterCreateWithAttributedString(text),
                                  joints: Self.joints(in: text.string as NSString), lastUse: uses)
        paragraphs[id] = paragraph
        return paragraph
    }

    /// Where the lines of scripts without spaces can break: mostly between any two characters in Chinese and Japanese, and between
    /// words in Thai.
    private static func joints(in string: NSString) -> Set<Int> {
        guard (0..<string.length).contains(where: { string.character(at: $0).isInUnspacedScript }) else { return [] }
        var joints: Set<Int> = []
        let whole = CFRange(location: 0, length: string.length)
        let tokenizer = CFStringTokenizerCreate(nil, string, whole, kCFStringTokenizerUnitLineBreak, nil)
        while !CFStringTokenizerAdvanceToNextToken(tokenizer).isEmpty {
            let token = CFStringTokenizerGetCurrentTokenRange(tokenizer), end = token.location + token.length
            guard end < string.length else { break }
            if string.character(at: end - 1).isInUnspacedScript || string.character(at: end).isInUnspacedScript {
                joints.insert(end)
            }
        }
        return joints
    }
}

extension WordFinder.Contents {
    /// Where some letters are. There's more than one part if others come between, which happens where text runs both ways.
    func parts(of letters: Range<Int>) -> [WordFinder.Part] {
        var parts: [WordFinder.Part] = [], last: Int?
        for (index, glyph) in glyphs.enumerated() where letters.contains(glyph.offset) {
            if let last, last == index - 1 {
                let room = parts[parts.count - 1].room
                parts[parts.count - 1].room = Span(min(room.start, glyph.room.start), max(room.end, glyph.room.end))
                parts[parts.count - 1].share.end = cuts[index + 1]
            } else {
                parts.append(WordFinder.Part(room: glyph.room, share: Span(cuts[index], cuts[index + 1])))
            }
            last = index
        }
        return parts
    }

    /// Where some letters would be that there's nothing of on the line: right after what's before them.
    func place(of letters: Range<Int>) -> CGFloat {
        if let last = glyphs.filter({ $0.offset < letters.lowerBound }).max(by: { $0.offset < $1.offset }) {
            return last.isReversed ? last.room.start : last.room.end
        }
        return glyphs.min { $0.offset < $1.offset }.map { $0.isReversed ? $0.room.end : $0.room.start } ?? 0
    }

    /// Where there's something of some letters to see, and whether they run from right to left. `nil` if the line has nothing for
    /// them.
    func ink(of letters: Range<Int>) -> (ink: Span, isReversed: Bool)? {
        let own = glyphs.filter { letters.contains($0.offset) }
        guard let first = own.first else { return nil }
        return (Span(own.map(\.ink.start).min()!, own.map(\.ink.end).max()!), first.isReversed)
    }

    /// Some letters one by one. Those that are joined, or are above or below another one, stay together.
    func separate(_ letters: Range<Int>) -> [Range<Int>] {
        var starts: Set<Int> = [], first = 0, end = -CGFloat.infinity, isJoined = false
        for glyph in glyphs where letters.contains(glyph.offset) {
            if glyph.ink.start < end - height / 40 || isJoined && glyph.isJoined {
                starts.remove(first)
                first = min(first, glyph.offset)
            } else {
                first = glyph.offset
            }
            starts.insert(first)
            (end, isJoined) = (max(end, glyph.ink.end), glyph.isJoined)
        }
        let cuts = [letters.lowerBound] + starts.sorted().dropFirst() + [letters.upperBound]
        return zip(cuts, cuts.dropFirst()).map { $0..<$1 }
    }

    /// Some letters, cut where text starts to run the other way.
    func runs(in letters: Range<Int>) -> [Range<Int>] {
        guard let first = glyphs.first, glyphs.contains(where: { $0.isReversed != first.isReversed }) else { return [letters] }
        let own = glyphs.filter { letters.contains($0.offset) }.sorted { $0.offset < $1.offset }
        let turns = zip(own, own.dropFirst()).filter { $0.isReversed != $1.isReversed }.map(\.1.offset)
        return zip([letters.lowerBound] + turns, turns + [letters.upperBound]).map { $0..<$1 }
    }
}

private extension WordFinder.Glyph {
    mutating func move(by distance: CGFloat) {
        room = Span(room.start + distance, room.end + distance)
        ink = Span(ink.start + distance, ink.end + distance)
    }
}

private extension unichar {
    /// Whether a word ends here. A no-break space holds two together.
    var separatesWords: Bool { self == 0x09 || isSpace && ![0xA0, 0x2007, 0x202F].contains(self) }
}
