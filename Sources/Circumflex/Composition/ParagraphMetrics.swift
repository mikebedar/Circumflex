import CoreText
import UIKit

/// A paragraph measured once, so that deciding where its lines break needs hardly any more typesetting.
///
/// Offsets are UTF-16 offsets into the paragraph, as they are in TextKit.
final class ParagraphMetrics {
    /// The paragraph as it's set, with the character that ends it.
    let text: NSAttributedString
    let length: Int
    /// The style the paragraph was written with. The text has one that's been changed to suit TextKit.
    let style: NSParagraphStyle
    let isRightToLeft: Bool

    /// Every offset where a line can end without a hyphen being added, in order. The last is the end of the paragraph.
    let breaks: [Int]
    /// How many of the first breaks are only for want of a better one. A bullet or a number stays with the text that its tab
    /// leads to, so that it isn't left behind on the far side of a picture.
    let held: Int

    private let string: NSString
    private let characters: [UInt16]
    private let measurable: NSAttributedString
    private let typesetter: CTTypesetter
    let attachments: Attachments
    private let heights: LineHeights
    /// Where tabs take text on the first line, and on all the others.
    private let rulers: (first: TabRuler, rest: TabRuler)
    private let tabs: [Int]
    /// The breaks that no line can go past, as indices of `breaks`: those after a line separator, and the last one.
    private let stops: [Int]
    /// How far along each offset is, if the paragraph were set on a single line.
    private let positions: [CGFloat]
    /// Where a line that ends at each break ends, less the spaces it finishes with, and where one that starts there starts.
    /// The width of a line is the difference, unless there are tabs on it.
    let ends: [CGFloat], starts: [CGFloat]
    /// The parts of the text that run the other way from the paragraph.
    private let reversed: [Range<Int>]
    private let spacing: LetterSpacing
    private let softHyphens: [Int]
    private var hyphens: [Int: [HyphenPoint]] = [:]
    /// The lines that start in the middle of a word, by where that is.
    private var broken: [Int: LineStart] = [:]
    /// How wide a hyphen is by itself in the part of the text that was asked about last.
    private var loneHyphen: (range: NSRange, width: CGFloat)?
    private var hyphenation: (language: String?, rules: Hyphenation?)?
    /// The last line with tabs that was measured. What there is to know about a line isn't all asked at once.
    private var latestTabbed: (range: Range<Int>, line: TabbedLine)?

    /// `width` is how wide a line is offered to pictures in the text that make themselves fit one.
    init(_ text: NSAttributedString, style: NSParagraphStyle, offering width: CGFloat = Attachments.plenty) {
        self.text = text
        self.style = style
        let string = text.string as NSString, length = string.length
        self.string = string
        self.length = length
        var characters = [UInt16](repeating: 0, count: length)
        string.getCharacters(&characters)
        self.characters = characters
        // The style that's in the text says which way it runs, if that's been worked out already.
        let set = length > 0 ? text.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle : nil
        let isRightToLeft = Self.isRightToLeft(text.string, style: set ?? style)
        self.isRightToLeft = isRightToLeft
        tabs = characters.indices.filter { characters[$0] == .tab }
        softHyphens = characters.indices.filter { characters[$0] == .softHyphen }
        rulers = (TabRuler(style, indent: style.firstLineHeadIndent, isRightToLeft: isRightToLeft),
                  TabRuler(style, indent: style.headIndent, isRightToLeft: isRightToLeft))

        let attachments = Attachments(in: text, offering: width)
        self.attachments = attachments
        heights = LineHeights(text, style: style, attachments: attachments)
        measurable = attachments.measurable(text)
        let typesetter = CTTypesetterCreateWithAttributedString(measurable)
        self.typesetter = typesetter
        var advances = [CGFloat](repeating: 0, count: length), runsBothWays = isRightToLeft, reversed: [Range<Int>] = []
        for run in CTLineGetGlyphRuns(CTTypesetterCreateLine(typesetter, CFRange())) as? [CTRun] ?? [] {
            let count = CTRunGetGlyphCount(run), range = CTRunGetStringRange(run)
            var widths = [CGSize](repeating: .zero, count: count), indices = [CFIndex](repeating: 0, count: count)
            CTRunGetAdvances(run, CFRange(), &widths)
            CTRunGetStringIndices(run, CFRange(), &indices)
            for glyph in 0..<count { advances[indices[glyph]] += widths[glyph].width }
            if CTRunGetStatus(run).contains(.rightToLeft) != isRightToLeft {
                reversed.append(range.location..<(range.location + range.length))
                runsBothWays = true
            }
        }
        self.reversed = reversed
        var positions = [CGFloat](repeating: 0, count: length + 1)
        for offset in 0..<length { positions[offset + 1] = positions[offset] + advances[offset] }
        self.positions = positions

        let keepsKorean = style.lineBreakStrategy.contains(.hangulWordPriority)
        let breaks = Self.breaks(in: string, characters, tabs: tabs, isJustified: style.alignment == .justified,
                                 keepingKoreanWords: keepsKorean)
        self.breaks = breaks
        stops = breaks.indices.filter { breaks[$0] == length || characters[breaks[$0] - 1] == .lineSeparator }
        var held = 0
        if let first = breaks.first, first < length, characters[first] == .tab { held = 1 }
        while held < breaks.count - 1, characters[breaks[held] - 1] == .tab { held += 1 }
        self.held = held

        let spacing = LetterSpacing(text)
        self.spacing = spacing
        if runsBothWays {
            // Arabic fonts can kern letters across the space between two words, so a word at the end of a line isn't as wide as
            // it is in the middle of one. Each pair of words is measured together and apart, to see what a break there does.
            var ends: [CGFloat] = [], starts: [CGFloat] = [], start: CGFloat = 0, offset = 0
            var word = breaks.first.map { Self.measure(0..<$0, on: typesetter).trimmed } ?? 0
            for (index, end) in breaks.enumerated() {
                ends.append(start + word + spacing.room(after: Self.inkEnd(of: 0..<end, characters)))
                guard index + 1 < breaks.count else { starts.append(start + word); break }
                let pair = Self.measure(offset..<breaks[index + 1], on: typesetter).trimmed
                word = Self.measure(end..<breaks[index + 1], on: typesetter).trimmed
                start += pair - word
                offset = end
                starts.append(start)
            }
            (self.ends, self.starts) = (ends, starts)
        } else {
            ends = breaks.map { end in
                let ink = Self.inkEnd(of: 0..<end, characters)
                return positions[ink] - spacing.space(after: ink) + spacing.room(after: ink)
            }
            starts = breaks.map { positions[$0] }
        }
    }

    // MARK: Widths

    /// How wide some of the text is on a line of its own, without the spaces it ends in.
    func width(_ range: Range<Int>) -> CGFloat { tabbed(range)?.width ?? measure(range).trimmed }

    /// How wide the spaces at one end of a line are, if there's no tab among them.
    func widthOfSpaces(_ range: Range<Int>) -> CGFloat { measure(range).full }

    /// A line that starts at an offset, ready to be measured as far as anywhere further on.
    func line(from offset: Int) -> LineStart {
        let next = breaks.firstIndex(after: offset)
        if offset == 0 { return LineStart(offset: 0, next: next, position: 0) }
        if next > 0, breaks[next - 1] == offset { return line(fromBreak: next - 1) }
        guard next < breaks.count else { return LineStart(offset: offset, next: next, position: 0) }
        if let line = broken[offset] { return line }
        let line = LineStart(offset: offset, next: next, position: ends[next] - length(offset..<breaks[next]))
        broken[offset] = line
        return line
    }

    func line(fromBreak index: Int) -> LineStart { LineStart(offset: breaks[index], next: index + 1, position: starts[index]) }

    /// The line that starts with a word, which is what's between one break and the next. It's counted by the break that ends it.
    func line(fromWord index: Int) -> LineStart {
        index > 0 ? line(fromBreak: index - 1) : LineStart(offset: 0, next: 0, position: 0)
    }

    /// The line that comes after one.
    func line(after end: LineEnd) -> LineStart {
        switch end {
        case .word(let index): line(fromBreak: index)
        case .hyphen(let point): line(from: point.offset)
        case .character(let offset): line(from: offset)
        }
    }

    /// How wide a line is, without the spaces it ends in but with any hyphen it needs.
    func width(of line: LineStart, to end: LineEnd) -> CGFloat {
        if let tabbed = tabbed(line.offset..<offset(of: end)) { return tabbed.width }
        return switch end {
        case .word(let index): max(0, ends[index] - line.position)
        case .hyphen(let point): max(0, point.end - line.position)
        case .character(let offset): measure(line.offset..<offset).trimmed
        }
    }

    /// How much room TextKit wants before it sets a line. That's nearly always how wide the line is. If it ends in a hyphen
    /// that's added, in a few fonts it isn't put there until there's room for it as it would be if it weren't kerned.
    func room(for line: LineStart, to end: LineEnd) -> CGFloat {
        if case .hyphen(let point) = end { return width(of: line, to: end) + point.slack }
        return tabbed(line.offset..<offset(of: end))?.room ?? width(of: line, to: end)
    }

    /// Whether the text after the last tab on a line ends at a tab stop or is centered on one. If it got any wider it would
    /// move, so a line like that is never stretched.
    func isHeldByTab(_ range: Range<Int>) -> Bool { tabbed(range)?.isHeld ?? false }

    /// How wide a line would be with all the letters of the word that it ends in the middle of.
    func width(of line: LineStart, toLettersOf point: HyphenPoint) -> CGFloat { point.letters - line.position }

    func offset(of end: LineEnd) -> Int {
        switch end {
        case .word(let index): breaks[index]
        case .hyphen(let point): point.offset
        case .character(let offset): offset
        }
    }

    /// The first break that a line can't get to if it's to be no wider than `width`, or the one after `stop` if it can get that
    /// far. What hangs at the end of a line, given a break, isn't counted.
    func firstBreak(beyond width: CGFloat, on line: LineStart, upTo stop: Int, hang: (Int) -> CGFloat) -> Int {
        func isBeyond(_ index: Int) -> Bool { room(for: line, to: .word(index)) - hang(index) > width }
        var low = line.next, high = stop + 1
        if !hasTab(in: line.offset..<breaks[stop]) {
            while low < high {
                let middle = (low + high) / 2
                if ends[middle] - line.position > width { high = middle } else { low = middle + 1 }
            }
            while low > line.next, isBeyond(low - 1) { low -= 1 }
        }
        while low <= stop, !isBeyond(low) { low += 1 }
        return low
    }

    /// Where a line ends if words can be broken anywhere, or `nil` if not even one character fits.
    ///
    /// When it has no break to use, TextKit does this by itself, and asks Core Text the same question.
    func characterEnd(of line: LineStart, width: CGFloat) -> LineEnd? {
        let first = NSMaxRange(character(at: line.offset))
        var end = line.offset + CTTypesetterSuggestClusterBreak(typesetter, line.offset, Double(width))
        // It parts some vowels from their consonants, and takes letters to be as wide at the end of a line as they are in the
        // middle of one. This goes back to where neither's a problem.
        while end > first {
            let start = end < length ? character(at: end).location : end
            if start == end, self.width(line.offset..<end) <= width { break }
            end = start < end ? start : character(at: end - 1).location
        }
        // It always says at least one character, even if that's too wide. A tab goes at the start of a line however wide it is.
        guard end > first || characters[line.offset] == .tab
                || Self.measure(line.offset..<first, on: typesetter).trimmed <= width else { return nil }
        return self.end(of: line, at: max(end, first))
    }

    /// Where a line ends that has nothing on it but the picture it starts with, or `nil` if it doesn't start with one.
    func pictureEnd(of line: LineStart) -> LineEnd? {
        attachments.bounds[line.offset] == nil ? nil : end(of: line, at: line.offset + 1)
    }

    private func end(of line: LineStart, at offset: Int) -> LineEnd {
        // The spaces after a word are on its line, whether or not they fit.
        let next = breaks.firstIndex(after: offset - 1)
        return Self.inkEnd(of: line.offset..<breaks[next], characters) <= offset ? .word(next) : .character(offset)
    }

    /// The end of the last hard space on a line that's to be broken somewhere in its first word, if it has any.
    ///
    /// Words that are held together and don't fit on any line are better broken between them than in the middle of one. TextKit
    /// sees to that too.
    func hardSpaceEnd(of line: LineStart, upTo end: Int) -> LineEnd? {
        var end = end
        while end < length, characters[end] == .hardSpace { end += 1 }
        while end > line.offset, characters[end - 1] != .hardSpace { end -= 1 }
        return end > line.offset ? self.end(of: line, at: end) : nil
    }

    /// How much room a line has to have before Core Text takes it past an offset, if it can break anywhere.
    func width(of line: LineStart, past end: Int) -> CGFloat {
        var next = end + 1
        while next < length, positions[next] <= positions[end] { next += 1 }
        return tabbed(line.offset..<next)?.width
            ?? positions[next] - positions[line.offset] - spacing.space(after: next) + spacing.room(after: next)
    }

    func hasTab(in range: Range<Int>) -> Bool {
        guard !tabs.isEmpty else { return false }
        let next = tabs.firstIndex(after: range.lowerBound - 1)
        return next < tabs.count && tabs[next] < range.upperBound
    }

    /// A line with tabs on it.
    private struct TabbedLine {
        /// How far it goes, without the spaces it ends in.
        var width: CGFloat
        /// How much room TextKit wants for it.
        var room: CGFloat
        /// Whether what's after its last tab is where it is because of how wide it is.
        var isHeld: Bool
    }

    /// `nil` if there are no tabs on it.
    private func tabbed(_ range: Range<Int>) -> TabbedLine? {
        guard hasTab(in: range) else { return nil }
        if let latestTabbed, latestTabbed.range == range { return latestTabbed.line }
        let ruler = range.lowerBound == 0 ? rulers.first : rulers.rest
        var x: CGFloat = 0, start = range.lowerBound, next = tabs.firstIndex(after: start - 1)
        var line = TabbedLine(width: 0, room: 0, isHeld: false)
        while next < tabs.count, tabs[next] < range.upperBound {
            x += measure(start..<tabs[next]).full
            start = tabs[next] + 1
            next += 1
            let part = start..<(next < tabs.count ? min(tabs[next], range.upperBound) : range.upperBound), width = measure(part)
            let place = ruler.place(after: x, width: width.full) { decimals in
                func isDecimal(_ offset: Int) -> Bool { UnicodeScalar(characters[offset]).map(decimals.contains) ?? false }
                guard let middle = part.first(where: isDecimal) else { return nil }
                let half = (positions[middle + 1] - positions[middle]) / 2
                let hasSpaces = characters[start..<middle].contains(where: \.isWordSpace)
                guard let run = reversed.first(where: { $0.contains(middle) })?.clamped(to: part) else {
                    return (measure(start..<middle).full + half, hasSpaces)
                }
                // What runs the other way, like a number in Hebrew text, has its end nearest.
                return (measure(start..<run.upperBound).full - measure(run.lowerBound..<middle).full - half, hasSpaces)
            }
            line = TabbedLine(width: place.start + width.trimmed, room: place.start + width.trimmed, isHeld: place.share > 0)
            // TextKit looks for the end of the line before it knows which spaces will be there.
            if line.isHeld { line.room = max(x + width.full, line.room + (1 - place.share) * (width.full - width.trimmed)) }
            x = place.start
        }
        latestTabbed = (range, line)
        return line
    }

    /// The width of some text without tabs, with the spaces it ends in and without them.
    private func measure(_ range: Range<Int>) -> (full: CGFloat, trimmed: CGFloat) {
        let width = Self.measure(range, on: typesetter)
        return (width.full, width.trimmed + spacing.room(after: Self.inkEnd(of: range, characters)))
    }

    /// The width of some text with a hyphen added to it. The space after that always counts.
    private func measureWithHyphen(_ range: Range<Int>) -> CGFloat {
        measureByItself(range, with: "\u{2010}") + spacing.space(after: range.upperBound)
    }

    /// The width of part of a word. If that's longer than any line, it needn't be exact.
    private func length(_ range: Range<Int>) -> CGFloat {
        let end = Self.inkEnd(of: range, characters)
        return end - range.lowerBound > 1000 ? positions[end] - positions[range.lowerBound] : measure(range).trimmed
    }

    /// The width of some text if the letters next to it make no difference to it.
    private func measureByItself(_ range: Range<Int>, with ending: String = "") -> CGFloat {
        let part = NSMutableAttributedString(attributedString: measurable.attributedSubstring(from: NSRange(range)))
        part.mutableString.append(ending)
        return Self.measure(CTLineCreateWithAttributedString(part)).trimmed
    }

    private static func measure(_ range: Range<Int>, on typesetter: CTTypesetter) -> (full: CGFloat, trimmed: CGFloat) {
        guard !range.isEmpty else { return (0, 0) }
        return measure(CTTypesetterCreateLine(typesetter, CFRange(location: range.lowerBound, length: range.count)))
    }

    private static func measure(_ line: CTLine) -> (full: CGFloat, trimmed: CGFloat) {
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)
        return (width, width - CTLineGetTrailingWhitespaceWidth(line))
    }

    // MARK: Breaks

    /// The index of the break that a line from an offset can't go past.
    func stop(after offset: Int) -> Int {
        var low = 0, high = stops.count - 1
        while low < high {
            let middle = (low + high) / 2
            if breaks[stops[middle]] > offset { high = middle } else { low = middle + 1 }
        }
        return stops[low]
    }

    /// The places where a hyphen can go in the word that ends at a break, in order: at its soft hyphens if it has any, and
    /// failing that where the rules of its language allow it. If the line starts in the middle of the word, what's on it is
    /// treated as a word by itself, because that's how TextKit sees it.
    ///
    /// There are none on a line that has a tab before the word. TextKit forgets the tab stops of a line that it adds a hyphen to.
    func hyphenPoints(inWord word: Int, on line: LineStart, byRule: Bool) -> [HyphenPoint] {
        guard byRule || !softHyphens.isEmpty else { return [] }
        let first = word == line.next ? line : self.line(fromWord: word), start = first.offset
        guard !hasTab(in: line.offset..<start) else { return [] }
        let key = byRule ? start : -1 - start
        if let points = hyphens[key] { return points }
        let end = Self.inkEnd(of: start..<breaks[word], characters)
        // Something endless, like a sequence of genes, can have any number of these. A line has no use for more.
        var places = softHyphens[softHyphens.firstIndex(after: start - 1)...].prefix(40)
            .filter { $0 + 1 < end && characters[$0 + 1] != .softHyphen }.map { (offset: $0 + 1, wordEnd: end) }
        // Nothing longer than 100 letters is a word in any language. The end of it isn't one either.
        let isWord = end - (word > 0 ? breaks[word - 1] : 0) <= 100
        if places.isEmpty, byRule, isWord { places = hyphenation(at: start)?.points(in: start..<end) ?? [] }
        var letters: (end: Int, width: CGFloat) = (start, 0)
        let points = places.map { offset, wordEnd in
            if letters.end != wordEnd { letters = (wordEnd, length(start..<wordEnd)) }
            let part = start..<offset, whole = measureWithHyphen(part), bare = measure(part).trimmed
            // With the space on both sides of it that spreading the letters puts there.
            let hyphen = hyphenWidth(before: offset) + 2 * spacing.space(after: offset)
            var least = bare + hyphen
            if abs(least - whole) > 0.01 { least = max(bare, measureByItself(part) + hyphen) }
            return HyphenPoint(offset: offset, word: word, end: first.position + whole, hyphen: whole - bare,
                               slack: max(0, least - whole), letters: first.position + letters.width)
        }
        hyphens[key] = points
        return points
    }

    private func hyphenWidth(before offset: Int) -> CGFloat {
        if let loneHyphen, loneHyphen.range.contains(offset - 1) { return loneHyphen.width }
        var range = NSRange()
        let attributes = measurable.attributes(at: offset - 1, effectiveRange: &range)
        let hyphen = CTLineCreateWithAttributedString(NSAttributedString(string: "\u{2010}", attributes: attributes))
        let width = Self.measure(hyphen).trimmed
        loneHyphen = (range, width)
        return width
    }

    private func hyphenation(at offset: Int) -> Hyphenation? {
        let language = text.attribute(.languageIdentifier, at: offset, effectiveRange: nil) as? String
        if let hyphenation, hyphenation.language == language { return hyphenation.rules }
        let rules = Hyphenation(of: string, language: language ?? Locale.preferredLanguages.first ?? "en")
        hyphenation = (language, rules)
        return rules
    }

    private static func breaks(in string: NSString, _ characters: [UInt16], tabs: [Int], isJustified: Bool,
                               keepingKoreanWords keepsKorean: Bool) -> [Int] {
        var breaks: [Int] = [], tab = 0
        let whole = CFRange(location: 0, length: characters.count)
        let tokenizer = CFStringTokenizerCreate(nil, string, whole, kCFStringTokenizerUnitLineBreak, nil)
        while !CFStringTokenizerAdvanceToNextToken(tokenizer).isEmpty {
            let token = CFStringTokenizerGetCurrentTokenRange(tokenizer), end = token.location + token.length
            // TextKit can break before a tab as well as after it. Where it can't break after it, it only breaks before it if the
            // tab itself doesn't fit. Otherwise it ends the line a word early, and spreads the letters of a justified one.
            // It can't break after one if a minus sign or a space comes next, for example, or on some systems if a Hebrew word
            // came before it.
            var text = 0
            if isJustified { text = characters[token.location..<end].lastIndex { $0 != .tab && !$0.isNewline } ?? 0 }
            while tab < tabs.count, tabs[tab] < end {
                if tabs[tab] > max(text, breaks.last ?? 0) { breaks.append(tabs[tab]) }
                tab += 1
            }
            if end < characters.count {
                // A break after a soft hyphen isn't one of these, because the hyphen shows.
                if characters[end - 1] == .softHyphen { continue }
                if keepsKorean, characters[end - 1].isHangul, characters[end].isHangul { continue }
            }
            if end > breaks.last ?? 0 { breaks.append(end) }
        }
        if characters.count > breaks.last ?? 0 { breaks.append(characters.count) }
        return breaks
    }

    // MARK: Lines

    /// How much of the punctuation that a line starts with hangs outside the column, if it can.
    func hang(atStartOf line: LineStart) -> CGFloat {
        let index = line.next
        return line.offset == (index > 0 ? breaks[index - 1] : 0) ? hangs.starts[index] : 0
    }

    /// The same for what a line ends with.
    func hang(atEnd end: LineEnd, of line: LineStart) -> CGFloat {
        switch end {
        case .word(let index): line.offset < hangs.ends[index].start ? hangs.ends[index].width : 0
        case .hyphen(let point): point.hyphen
        case .character: 0
        }
    }

    /// The most that can hang outside the column on both sides of a line together, apart from hyphens that are added.
    private(set) lazy var mostHang = (hangs.starts.max() ?? 0) + (hangs.ends.lazy.map(\.width).max() ?? 0)

    /// For each break, the hang of a line that starts with the word before it, and of one that ends with that word and where
    /// in the text that starts. If all of a word or a line would hang, none of it does. A mark of which only a part hangs, like
    /// a dash, does so by itself too.
    private lazy var hangs: (starts: [CGFloat], ends: [(start: Int, width: CGFloat)]) = {
        func hang(_ offsets: some Sequence<Int>) -> (last: Int, width: CGFloat) {
            var hang: (last: Int, width: CGFloat) = (0, 0)
            for offset in offsets {
                let share = HangingPunctuation.share(of: characters[offset])
                // Text that runs the other way doesn't start or end at the edge.
                guard share > 0, !reversed.contains(where: { $0.contains(offset) }) else { return hang }
                hang = (offset, hang.width + share * (positions[offset + 1] - positions[offset]))
                if share < 1 { return hang }
            }
            return (0, 0)
        }
        var starts: [CGFloat] = [], ends: [(start: Int, width: CGFloat)] = [], start = 0
        for end in breaks {
            let word = start..<Self.inkEnd(of: start..<end, characters), last = hang(word.reversed())
            starts.append(hang(word).width)
            ends.append((last.last, last.width))
            start = end
        }
        return (starts, ends)
    }()

    /// How far a line can be stretched to fill its room before it looks wrong. After this, TextKit spreads its letters apart.
    ///
    /// Each space can be widened by half the size of its font. In scripts that don't put spaces between words, all the letters
    /// move apart a little instead.
    func give(of line: LineStart, to end: LineEnd) -> CGFloat {
        let range = line.offset..<offset(of: end), before: CGFloat = switch end {
        case .word(let index): gives.ends[index]
        case .hyphen(let point): gives.starts[point.word]
        case .character(let offset): gives.starts[breaks.firstIndex(after: offset - 1)]
        }
        guard hasTab(in: range) else { return before - gives.starts[line.next] }
        // Only what follows the last tab is stretched.
        let last = tabs[tabs.firstIndex(after: range.upperBound - 1) - 1]
        return isHeldByTab(range) ? 0 : before - gives.starts[breaks.firstIndex(after: last)]
    }

    /// How much of that there is before each word, and before the spaces that follow it.
    private lazy var gives: (starts: [CGFloat], ends: [CGFloat]) = {
        var total: CGFloat = 0, starts: [CGFloat] = [], ends: [CGFloat] = [], start = 0
        var size: CGFloat = 12, sized = 0
        for end in breaks {
            starts.append(total)
            let ink = Self.inkEnd(of: start..<end, characters)
            var before = total
            for offset in start..<end {
                if offset == ink { before = total }
                if offset >= sized {
                    var range = NSRange()
                    size = (text.attribute(.font, at: offset, effectiveRange: &range) as? UIFont)?.pointSize ?? 12
                    sized = NSMaxRange(range)
                }
                total += characters[offset].isSpace ? size / 2 : characters[offset].isInUnspacedScript ? size / 4 : 0
            }
            ends.append(ink == end ? total : before)
            start = end
        }
        return (starts, ends)
    }()

    /// How much of its give a line can use before TextKit starts to spread its letters, with something to spare. In a font that
    /// has rules of its own for justifying, like Hoefler Text, that's sooner.
    private(set) lazy var shareForTextKit: CGFloat = {
        var share: CGFloat = 0.7
        text.enumerateAttribute(.font, in: NSRange(location: 0, length: length)) { font, _, stop in
            guard let font = font as? UIFont, CTFontCopyTable(font, CTFontTableTag(kCTFontTableJust), []) != nil else { return }
            share = 0.3
            stop.pointee = true
        }
        return share
    }()

    var isJustified: Bool { style.alignment == .justified }

    /// How much of the room that a line doesn't fill is on the left of it.
    var shareOnLeft: CGFloat {
        switch style.alignment {
        case .left: 0
        case .right: 1
        case .center: 0.5
        default: isRightToLeft ? 1 : 0
        }
    }

    /// Where the spaces are that get wider when a line is justified: between its words, and after its last tab if it has one.
    func wordSpaces(in range: Range<Int>) -> [Int] {
        let end = Self.inkEnd(of: range, characters)
        let start = range.last { characters[$0] == .tab }.map { $0 + 1 } ?? range.lowerBound
        return start < end ? (start..<end).filter { characters[$0].isWordSpace } : []
    }

    /// Whether there's nothing to see on a line, only tabs and spaces.
    func isBlank(_ range: Range<Int>) -> Bool { shown(in: range).isEmpty }

    /// The part of a line that there's something to see on: all of it but the tabs, spaces and invisible marks at either end.
    func shown(in range: Range<Int>) -> Range<Int> {
        func isBlank(_ offset: Int) -> Bool { characters[offset].isSpace || characters[offset] == .tab || isInvisible(at: offset) }
        guard let first = range.first(where: { !isBlank($0) }), let last = range.last(where: { !isBlank($0) }) else {
            return range.lowerBound..<range.lowerBound
        }
        return first..<(last + 1)
    }

    /// Whether a character takes up no room, like what ends a line, a mark that says which way text runs, or a space that's only
    /// there so that a line can end.
    func isInvisible(at offset: Int) -> Bool { characters[offset].isInvisible }

    /// Whether a character runs the other way from the paragraph.
    func isReversed(at offset: Int) -> Bool { reversed.contains { $0.contains(offset) } }

    /// Whether anything on a line runs the other way from the paragraph.
    func runsBothWays(in range: Range<Int>) -> Bool { reversed.contains { $0.overlaps(range) } }

    /// Whether any of a line is in a script that doesn't put spaces between words, so that all its characters move apart instead.
    func hasUnspacedScript(in range: Range<Int>) -> Bool { range.contains { characters[$0].isInUnspacedScript } }

    /// Whether a line has nothing on it but the rest of a word that's broken, or part of that, in one of those scripts.
    func isRestOfWord(_ line: LineStart, to end: LineEnd) -> Bool {
        let start = line.next > 0 ? breaks[line.next - 1] : 0, end = offset(of: end)
        return line.offset > start && end <= breaks[line.next] && hasUnspacedScript(in: line.offset..<end)
    }

    /// Whether any of a line is in Arabic script, whose letters are joined by strokes that can be made longer.
    func hasArabicScript(in range: Range<Int>) -> Bool { range.contains { characters[$0].isInArabicScript } }

    /// The size of the paragraph's text, on average.
    private(set) lazy var em: CGFloat = {
        var total: CGFloat = 0
        text.enumerateAttribute(.font, in: NSRange(location: 0, length: length)) { font, range, _ in
            total += ((font as? UIFont)?.pointSize ?? 12) * CGFloat(range.length)
        }
        return max(1, total / CGFloat(max(1, length)))
    }()

    /// Whether a line ends in a hyphen, of its own or an added one.
    func endsInHyphen(_ end: LineEnd) -> Bool {
        switch end {
        case .word(let index):
            let ink = Self.inkEnd(of: 0..<breaks[index], characters)
            return ink > 0 && characters[ink - 1].isHyphen
        case .hyphen: return true
        case .character: return false
        }
    }

    var hasTabs: Bool { !tabs.isEmpty }

    /// Whether any of its words can be hyphenated.
    func canHyphenate(_ wrapping: TextWrapping) -> Bool { wrapping.hyphenates || !softHyphens.isEmpty }

    /// How tall the row has to be at least that a line from an offset goes on: enough for all of its first word, even if only
    /// part of that turns out to be on it. If words can be broken anywhere, its first character is enough.
    func leastHeight(at offset: Int, byCharacter: Bool = false) -> CGFloat {
        box(offset..<(byCharacter ? NSMaxRange(character(at: offset)) : breaks[firstEnd(from: offset)])).height
    }

    /// The first break that a line from an offset should get to, as an index.
    func firstEnd(from offset: Int) -> Int { offset == 0 ? held : breaks.firstIndex(after: offset) }

    /// Whether every line of the paragraph is as tall as every other.
    var hasEvenLines: Bool { heights.areAlike }

    /// Where a line from an offset gets taller than `height`. `nil` if it's no taller all the way to `stop`.
    func rise(above height: CGFloat, from start: Int, upTo stop: Int, byCharacter: Bool = false) -> Rise? {
        guard let offset = heights.rise(above: height, from: start, to: visibleEnd(of: start..<breaks[stop])) else { return nil }
        let index = breaks.firstIndex(after: offset), character = character(at: offset)
        return Rise(offset: max(start, character.location), index: index,
                    height: box(start..<(byCharacter ? NSMaxRange(character) : breaks[index])).height)
    }

    /// All of what people would call one character, however many it takes to write it.
    private func character(at offset: Int) -> NSRange {
        var character = string.rangeOfComposedCharacterSequence(at: offset)
        if character.location > 0, characters[character.location].isVowelAm {
            character.formUnion(string.rangeOfComposedCharacterSequence(at: character.location - 1))
        }
        let end = NSMaxRange(character)
        if end < length, characters[end].isVowelAm {
            character.formUnion(string.rangeOfComposedCharacterSequence(at: end))
        }
        return character
    }

    /// How tall a line is that holds a range of the text, and where its baseline is.
    func box(_ range: Range<Int>) -> LineBox { heights.box(range.lowerBound..<visibleEnd(of: range)) }

    /// What ends a line isn't on it, unless there's nothing else.
    private func visibleEnd(of range: Range<Int>) -> Int {
        var end = range.upperBound
        while end > range.lowerBound + 1, characters[end - 1].isNewline { end -= 1 }
        return end
    }

    private static func inkEnd(of range: Range<Int>, _ characters: [UInt16]) -> Int {
        var end = range.upperBound
        while end > range.lowerBound, characters[end - 1].isSpace { end -= 1 }
        return end
    }

    /// Whether a paragraph runs from right to left. If its style doesn't say, that's up to its first letter or mark that has a
    /// direction, as Unicode has it.
    static func isRightToLeft(_ string: String, style: NSParagraphStyle) -> Bool {
        if style.baseWritingDirection != .natural { return style.baseWritingDirection == .rightToLeft }
        let text = NSAttributedString(string: string), length = text.length
        guard length > 0 else { return false }
        var levels = [UInt8](repeating: 0, count: length), directions = levels
        _ = CFAttributedStringGetBidiLevelsAndResolvedDirections(
            text, CFRange(location: 0, length: length), Int8(NSWritingDirection.natural.rawValue), &levels, &directions)
        return Int(directions[0]) == NSWritingDirection.rightToLeft.rawValue
    }
}

/// How a line ends.
enum LineEnd {
    /// At a break, by its index.
    case word(Int)
    /// In the middle of a word, with a hyphen.
    case hyphen(HyphenPoint)
    /// Between any two characters.
    case character(Int)
}

/// Where a line starts.
struct LineStart {
    var offset: Int
    /// The first break after it, as an index.
    var next: Int
    /// How far along the paragraph it is, if that were all on one line.
    var position: CGFloat
}

/// Where a line comes to something that's taller than what it has on it so far.
struct Rise {
    let offset: Int
    /// The first break after that, as an index.
    let index: Int
    /// How tall the line is if it goes on to there, or by one character if words can be broken anywhere.
    let height: CGFloat
}

/// A place in a word where a line can end if a hyphen is added.
struct HyphenPoint {
    let offset: Int
    /// The break that the word ends at, as an index.
    let word: Int
    /// How far along the paragraph a line that ends here ends, with its hyphen, and how much of that is the hyphen.
    let end: CGFloat, hyphen: CGFloat
    /// How much more room than that TextKit may want before it puts the hyphen there.
    let slack: CGFloat
    /// How far along the letters of the word end.
    let letters: CGFloat
}

extension UInt16 {
    fileprivate static let tab: UInt16 = 0x09
    fileprivate static let softHyphen: UInt16 = 0xAD
    fileprivate static let hardSpace: UInt16 = 0xA0
    fileprivate static let lineSeparator: UInt16 = 0x2028

    /// Whether it's a space that isn't measured at the end of a line. A tab is.
    var isSpace: Bool {
        switch self {
        case 0x20, 0x0A...0x0D, 0x85, 0xA0, 0x1680, 0x2000...0x200B, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000: true
        default: false
        }
    }

    /// Whether it gets wider when its line is justified. A space of some fixed width doesn't.
    var isWordSpace: Bool { self == 0x20 || self == Self.hardSpace }

    var isNewline: Bool { (0x0A...0x0D).contains(self) || self == 0x85 || self == 0x2028 || self == 0x2029 }

    var isInvisible: Bool { isNewline || UnicodeScalar(self)?.properties.isDefaultIgnorableCodePoint ?? false }

    var isHyphen: Bool { self == 0x2D || self == 0x2010 || self == 0x2011 || self == 0x05BE }

    /// Whether it belongs to a script that doesn't put spaces between words: Chinese, Japanese, Thai and their neighbors.
    var isInUnspacedScript: Bool {
        switch self {
        case 0x0E00...0x0EFF, 0x1000...0x109F, 0x1780...0x17FF, 0x3001...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF,
             0xD840...0xD88F, 0xF900...0xFAFF, 0xFF01...0xFF60: true
        default: false
        }
    }

    /// Whether it's a vowel of Thai or Lao that's written over the letter before it as well as after it. At the start of a line
    /// it has a dotted circle in place of the letter.
    var isVowelAm: Bool { self == 0x0E33 || self == 0x0EB3 }

    /// Whether it's part of Korean writing. Lines can break between any two syllables of that, or only between words.
    var isHangul: Bool {
        switch self {
        case 0x1100...0x11FF, 0x3131...0x318E, 0xA960...0xA97F, 0xAC00...0xD7FF, 0xFFA0...0xFFDC: true
        default: false
        }
    }

    var isInArabicScript: Bool {
        switch self {
        case 0x0600...0x06FF, 0x0750...0x077F, 0x08A0...0x08FF, 0xFB50...0xFDFF, 0xFE70...0xFEFF: true
        default: false
        }
    }
}

extension RandomAccessCollection where Element: Comparable, Index == Int {
    /// In a collection that's in order, the index of the first element that's greater than a value.
    func firstIndex(after value: Element) -> Int {
        var low = startIndex, high = endIndex
        while low < high {
            let middle = (low + high) / 2
            if self[middle] > value { high = middle } else { low = middle + 1 }
        }
        return low
    }
}
