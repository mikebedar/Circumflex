import Testing
import UIKit
@testable import Circumflex

@Suite("Wrapping modes")
struct WrappingAcceptance {
    private static let ways = TextWrapping.Mode.allCases.flatMap { mode in
        [TextWrapping(mode), TextWrapping(mode, hyphenates: true, hangsPunctuation: true)]
    }

    private static func lines(_ text: NSAttributedString, width: CGFloat, _ wrapping: TextWrapping) -> [LineFlow] {
        proofread(.filled(with: text, width: width, height: 4000, wrapping: wrapping), "\(width) wide, \(wrapping.mode)")
            .stories[0].lines
    }

    // MARK: Whose wrapping it is

    @Test("A paragraph with a wrapping of its own is set that way, and the others are set the way their story is",
          arguments: ways)
    func perParagraph(own: TextWrapping) {
        let paragraphs = (0..<3).map { Copy.Paragraph(.english, 45, seed: $0) }, width: CGFloat = 170
        for story in Self.ways {
            func breaks(_ copy: Copy, _ wrapping: TextWrapping) -> [Int] {
                Self.lines(copy.text, width: width, wrapping).map { NSMaxRange($0.range) }
            }
            var mixed = paragraphs
            mixed[1].wrapping = own
            // Each of the first two ends with a newline.
            let start = Copy(Array(paragraphs[..<1])).text.length + 1, end = Copy(Array(paragraphs[..<2])).text.length + 1
            let middle = breaks(Copy(paragraphs), own).filter { $0 > start && $0 <= end }
            let rest = breaks(Copy(paragraphs), story).filter { $0 <= start || $0 > end }
            #expect(breaks(Copy(mixed), story) == (middle + rest).sorted(), "in a story that's set as \(story)")
        }
    }

    // MARK: Balanced

    private static let headlines = (0..<12 as Range<UInt64>).flatMap { seed in [150, 210, 290, 400].map { (seed, CGFloat($0)) } }

    /// The best that can be done is found by trying every way there is to break the text into as many lines.
    @Test("Balanced lines are about as even as they could possibly be, and there are no more of them")
    func balanced() {
        var even: CGFloat = 0, uneven: CGFloat = 0, possible: CGFloat = 0, compared = 0
        for (seed, width) in Self.headlines {
            let text = Copy([.init(.headline, 5 + Int(seed), seed: seed)]).text
            let manuscript = Manuscript(PageStory(text: text, frames: []))
            let standard = Self.lines(text, width: width, .standard), balanced = Self.lines(text, width: width, .balanced)
            #expect(balanced.count == standard.count, "seed \(seed), \(width) wide")
            func spread(_ widths: [CGFloat]) -> CGFloat {
                let average = widths.reduce(0, +) / CGFloat(widths.count)
                return (widths.reduce(0) { $0 + ($1 - average) * ($1 - average) } / CGFloat(widths.count)).squareRoot()
            }
            // There may be no way at all, if a word is wider than the column.
            guard standard.count > 1,
                  let best = manuscript.ways(toBreakInto: standard.count, width: width).map(spread).min() else { continue }
            let widths = balanced.map { manuscript.width($0.range) }, mine = spread(widths)
            #expect(mine < best + 0.05 * width,
                    "seed \(seed), \(width) wide: the lines are \(widths), which is \(mine) apart, and \(best) is possible")
            even += mine
            uneven += spread(standard.map { manuscript.width($0.range) })
            possible += best
            compared += 1
        }
        #expect(compared > 25 && even < 0.65 * uneven && even < 1.1 * possible,
                "\(even) against \(uneven), and \(possible) at best, in \(compared) headlines")
    }

    /// A comma hardly shows at the end of a line, so lines are compared without it.
    @Test("Balanced lines are as even as they could possibly be in a wide column too, wherever there are commas")
    func commas() {
        var compared = 0
        for seed in 0..<40 {
            let plain = Copy([.init(.headline, 6 + seed % 9, seed: UInt64(seed))]).text
            let style = plain.attributes(at: 0, effectiveRange: nil)
            let words = plain.string.split { !$0.isLetter }.enumerated().map { ($0 * 5 + seed) % 3 == 0 ? $1 + "," : String($1) }
            func width(_ words: ArraySlice<String>, withoutComma: Bool = false) -> CGFloat {
                let line = words.joined(separator: " "), isShorter = withoutComma && line.hasSuffix(",")
                return NSAttributedString(string: isShorter ? String(line.dropLast()) : line, attributes: style).size().width
            }
            func spread(_ lines: [ArraySlice<String>]) -> CGFloat {
                let widths = lines.map { width($0, withoutComma: true) }, average = widths.reduce(0, +) / CGFloat(widths.count)
                return (widths.reduce(0) { $0 + ($1 - average) * ($1 - average) } / CGFloat(widths.count)).squareRoot()
            }
            func ways(from start: Int, _ count: Int, in column: CGFloat) -> [[ArraySlice<String>]] {
                guard count > 1 else { return width(words[start...]) < column ? [[words[start...]]] : [] }
                return (start + 1..<max(start + 1, words.count - count + 2)).filter { width(words[start..<$0]) < column }
                    .flatMap { end in ways(from: end, count - 1, in: column).map { [words[start..<end]] + $0 } }
            }
            let text = NSAttributedString(string: words.joined(separator: " "), attributes: style)
            for column in [300, 450, 600, 750] as [CGFloat] {
                let lines = Self.lines(text, width: column, .balanced)
                guard lines.count > 1, let best = ways(from: 0, lines.count, in: column).map(spread).min() else { continue }
                var start = 0
                let mine = spread(lines.map { line in
                    defer { start += line.text.split(separator: " ").count }
                    return words[start..<start + line.text.split(separator: " ").count]
                })
                #expect(mine < best + 0.5, "\(lines.map(\.text)), \(column) wide, is \(mine) apart, and \(best) is possible")
                compared += 1
            }
        }
        #expect(compared > 60, "\(compared)")
    }

    @Test("A long paragraph can be balanced too, so that its last line is as long as the rest",
          arguments: [NSTextAlignment.left, .center])
    func balancedParagraph(alignment: NSTextAlignment) {
        for seed in 0..<6 as Range<UInt64> {
            let text = Copy([.init(alignment == .center ? .centered : .english, 90, seed: seed)]).text
            let manuscript = Manuscript(PageStory(text: text, frames: []))
            let standard = Self.lines(text, width: 260, .standard), balanced = Self.lines(text, width: 260, .balanced)
            let widths = balanced.map { manuscript.width($0.range) }
            #expect(balanced.count == standard.count)
            #expect(widths.last! > widths.dropLast().min()! - 5, "seed \(seed): \(widths.map { $0.rounded() })")
        }
    }

    // MARK: Optimal

    /// The line above can always spare a word when lines are ragged. In justified text that isn't worth it if it leaves gaps more
    /// than three times as wide as usual.
    @Test("The last line of an optimal paragraph isn't a single word if that can be helped",
          arguments: [Copy.Kind.english, .justified])
    func strandedWord(kind: Copy.Kind) {
        var before = 0
        for seed in 0..<40 as Range<UInt64> {
            let text = Copy([.init(kind, 40 + Int(seed), seed: seed)]).text
            let manuscript = Manuscript(PageStory(text: text, frames: []))
            func isStranded(_ lines: [LineFlow]) -> Bool {
                lines.count > 1 && !lines[lines.count - 1].text.trimmingCharacters(in: .whitespaces).contains(" ")
            }
            before += isStranded(Self.lines(text, width: 220, .standard)) ? 1 : 0
            let lines = Self.lines(text, width: 220, .optimal)
            guard isStranded(lines) else { continue }
            let above = lines[lines.count - 2], words = above.text.split(separator: " ")
            let left = words.dropLast().joined(separator: " ").utf16.count
            let room = 220 - manuscript.width(NSRange(location: above.range.location, length: left))
            let gap = room / CGFloat(max(1, words.count - 2))
            #expect(kind == .justified && gap > 2 * Sample.text(" ").size().width,
                    "seed \(seed) ends in “\(above.text)” and “\(lines.last!.text)”")
        }
        #expect(before > 3, "standard lines hardly ever leave a word stranded here, so this shows nothing")
    }

    /// How loose a justified line is, is how much wider than usual its spaces are.
    @Test("No justified line of an optimal paragraph is much looser than its neighbors")
    func looseness() {
        var contrast: [TextWrapping.Mode: CGFloat] = [:], loosest: [TextWrapping.Mode: CGFloat] = [:]
        for seed in 0..<12 as Range<UInt64> {
            let text = Copy([.init(.justified, 110, seed: seed)]).text, manuscript = Manuscript(PageStory(text: text, frames: []))
            for mode in [TextWrapping.Mode.standard, .optimal] {
                let looseness = Self.lines(text, width: 190, TextWrapping(mode)).dropLast().map { line in
                    let room = 190 - (line.range.location == 0 ? 14 : 0) - manuscript.width(line.range)
                    return room / CGFloat(max(1, line.text.split(separator: " ").count - 1))
                }
                contrast[mode, default: 0] += zip(looseness, looseness.dropFirst()).reduce(0) { $0 + pow($1.0 - $1.1, 2) }
                loosest[mode, default: 0] += looseness.max()!
            }
        }
        #expect(contrast[.optimal]! < 0.75 * contrast[.standard]!, "\(contrast)")
        #expect(loosest[.optimal]! < loosest[.standard]!, "\(loosest)")
    }

    // MARK: Too much text

    /// There's no best way to break text that doesn't all fit, so then every line is filled. On these pages the first place for
    /// some line is a thousandth of a point higher when it's looked for again, and that mustn't end the column.
    @Test("Text that's too long still fills every column, however its lines are chosen",
          arguments: [TextWrapping.Mode.balanced, .optimal], [6, 12, 20] as [UInt64])
    func tooLong(mode: TextWrapping.Mode, seed: UInt64) {
        let pear = PageItem.Picture(Artwork.pearOnWhite.image, scaling: .fill, clippingPath: .nonWhiteAreas())
        let page = PageLayout(size: PageScript.pageSize, items: [
            .text(id: "text", frame: CGRect(x: 10, y: 498, width: 349, height: 401), rotation: .radians(0.2), columns: 3),
            PageItem(id: "picture", frame: CGRect(x: 182.5, y: 566.75, width: 105.25, height: 216), rotation: .radians(-2.52),
                     runaround: Runaround(.clippingPath, outset: 0, ignoresHoles: false, minimumTextWidth: 60),
                     content: .picture(pear)),
        ], stories: [PageStory(id: "story", text: Copy([.init(.english, 140, seed: seed)]).text, frames: ["text"],
                               wrapping: TextWrapping(mode, hangsPunctuation: true))])
        let flow = proofread(page, "\(mode) \(seed)").stories[0], lines = flow.frames[0].columns.map(\.lines.count)
        #expect(flow.isOverset && !lines.contains(0), "there are \(lines) lines in the columns")
    }

    // MARK: By the character

    @Test("In character mode every line is filled to the last character that fits")
    func byTheCharacter() {
        let text = Copy.english(60, paragraphs: 1).text, manuscript = Manuscript(PageStory(text: text, frames: []))
        let lines = Self.lines(text, width: 133, .character)
        #expect(zip(lines, lines.dropFirst()).contains { $0.text.last?.isLetter == true && $1.text.first?.isLetter == true },
                "no word is broken")
        for line in lines.dropLast() {
            let oneMore = NSRange(location: line.range.location, length: line.range.length + 1)
            #expect(manuscript.width(oneMore) > 132.9 && !line.text.hasPrefix(" "), "“\(line.text)”")
        }
    }

    // MARK: Hyphenation

    @Test("Hyphenated lines are fuller, and words are only divided where a dictionary would",
          arguments: [TextWrapping.Mode.standard, .balanced, .optimal], [Copy.Kind.english, .justified])
    func hyphenation(mode: TextWrapping.Mode, kind: Copy.Kind) {
        var plain = 0, hyphenated = 0, hyphens = 0
        for seed in 0..<8 as Range<UInt64> {
            let text = Copy([.init(kind, 120, seed: seed)]).text, string = text.string as NSString
            let lines = Self.lines(text, width: 105, TextWrapping(mode, hyphenates: true))
            plain += Self.lines(text, width: 105, TextWrapping(mode)).count
            hyphenated += lines.count
            for line in lines where line.endsInHyphen {
                hyphens += 1
                let end = NSMaxRange(line.range), range = string.rangeOfWord(around: end), letters = end - range.location
                let word = string.substring(with: range)
                let place = CFStringGetHyphenationLocationBeforeIndex(
                    word as CFString, letters + 1, CFRange(location: 0, length: range.length), 0,
                    Locale(identifier: "en_US") as CFLocale, nil)
                #expect(place == letters, "“\(word)” is divided after \(letters) letters")
            }
        }
        #expect(hyphens > 20 && hyphenated < plain, "\(hyphens) hyphens, and \(hyphenated) lines where there were \(plain)")
    }

    @Test("A word is divided at its soft hyphen whether or not words are to be hyphenated, and the hyphen shows",
          arguments: [TextWrapping.Mode.standard, .balanced, .optimal])
    func softHyphen(mode: TextWrapping.Mode) {
        // The word is 86 wide, and each part of it about half that.
        for wrapping in [TextWrapping(mode), TextWrapping(mode, hangsPunctuation: true), TextWrapping(mode, hyphenates: true),
                         TextWrapping(mode, hyphenates: true, hangsPunctuation: true)] {
            for width in stride(from: 62, through: 85, by: 1.5) as StrideThrough<CGFloat> {
                let comment = "\(width) wide, \(wrapping.code)"
                let flow = proofread(.filled(with: Sample.text("Of charact\u{AD}eristic"), width: width, height: 90,
                                             wrapping: wrapping), comment)
                guard !wrapping.hyphenates else { continue }
                let line = flow.stories[0].lines.first { $0.text.contains("charact") }!
                #expect(line.text.hasSuffix("charact\u{AD}") && line.endsInHyphen, "\(comment): “\(line.text)”")
            }
        }
    }

    /// TextKit only offers to hyphenate where it would have done so itself. It doesn't when the letters of a word fit and only
    /// the comma or the quote after them doesn't. And of a word that was hyphenated on the line above, it only knows the rest.
    struct Hyphens: CustomTestStringConvertible {
        let testDescription: String
        let page: PageLayout

        static let all: [Hyphens] = [
            Hyphens("only the comma after the word doesn't fit", Sample.text("Measure ornament, all said") {
                $0.alignment = .justified
                $0.firstLineHeadIndent = 14
            }, width: 131.33, hangs: true),
            Hyphens("only the quote after the word doesn't fit", Sample.text("ascender” that had"), width: 344,
                    under: [bar(60, 0)]),
            Hyphens("a word hyphenated twice", Sample.text("responsibility, it"), width: 52.77, under: [bar(29, 20)]),
            Hyphens("a single letter between two hyphens",
                    Sample.text("ligature are", font: UIFont(name: "Georgia-Bold", size: 27)!), width: 44, hangs: true),
            Hyphens("a column of a letter or two", Sample.text("Temperature"), width: 12.67),
        ]

        private init(_ description: String, _ text: NSAttributedString, width: CGFloat, hangs: Bool = false,
                     under items: [PageItem] = []) {
            testDescription = description
            page = .filled(with: text, width: width, height: 400,
                           wrapping: TextWrapping(hyphenates: true, hangsPunctuation: hangs), under: items)
        }

        private static func bar(_ x: CGFloat, _ y: CGFloat) -> PageItem {
            .text(id: "bar", frame: CGRect(x: x, y: y, width: 13, height: 90), runaround: Runaround(.box, outset: 0))
        }
    }

    @Test("Lines still end where they were planned to when TextKit wouldn't have put a hyphen there", arguments: Hyphens.all)
    func hyphenPlaces(_ hyphens: Hyphens) { proofread(hyphens.page) }

    // MARK: Punctuation

    /// A column of text that starts 20 points in from the edge of the page, so that there's room for what hangs out of it.
    private struct Proof {
        let page: PageLayout
        let column: CGRect
        let lines: [LineFlow]
        private let ink: Ink

        init(_ text: NSAttributedString, width: CGFloat, _ wrapping: TextWrapping, under items: [PageItem] = []) {
            var page = PageLayout.filled(with: text, width: width, height: 200, wrapping: wrapping, under: items)
            page["text"]?.frame.origin.x = 20
            page.size.width = width + 40
            let flow = proofread(page)
            (column, lines, ink) = (page["text"]!.frame, flow.stories[0].lines, Ink.text(of: page, flow))
            self.page = page
        }

        /// Where the ink is on one of the lines, between two places across the page.
        func inked(_ line: Int, _ across: ClosedRange<CGFloat>) -> CGRect? {
            guard lines.indices.contains(line) else { return nil }
            let rect = lines[line].rect
            return ink.bounds(in: CGRect(x: across.lowerBound, y: rect.minY, width: across.width, height: rect.height))
        }
    }

    @Test("Punctuation hangs outside the column at both ends of a line, so that the letters line up", arguments: [true, false])
    func hanging(hangs: Bool) throws {
        let wrapping = TextWrapping(hangsPunctuation: hangs)
        for (plain, marked) in [("Hill", "“Hill"), ("Hill", "‘Hill")] {
            let proof = Proof(Sample.text(plain + "\n" + marked), width: 100, wrapping), edge = proof.column.minX
            let left = try #require(proof.inked(0, 0...140)).minX, letters = try #require(proof.inked(1, edge...140))
            #expect((proof.inked(1, 0...(edge - 0.5)) != nil) == hangs, "\(marked)")
            if hangs {
                #expect(abs(letters.minX - left) <= 0.5, "\(marked): the letters start at \(letters.minX), and \(left) without it")
            }
        }
        for mark in [".", ",", "”", "’", "-", ".”"] {
            let proof = Proof(Sample.text("Hill\nHill" + mark) { $0.alignment = .right }, width: 100, wrapping)
            let edge = proof.column.maxX
            let right = try #require(proof.inked(0, 0...140)).maxX, letters = try #require(proof.inked(1, 0...edge))
            #expect((proof.inked(1, (edge + 0.5)...140) != nil) == hangs, "\(mark)")
            if hangs {
                #expect(abs(letters.maxX - right) <= 0.5, "\(mark): the letters end at \(letters.maxX), and \(right) without it")
            }
        }
    }

    @Test("Punctuation doesn't hang where a line ends at a picture, and never over one that's just outside the column",
          arguments: [0, 6] as [CGFloat])
    func hangingBesideAPicture(outset: CGFloat) {
        let words = "“So it is,” he said, “if it is so,” and so it was, or so they say. “It is.” "
        let text = Sample.text(String(repeating: words, count: 9)) { $0.alignment = .justified }
        func picture(_ id: String, _ x: CGFloat, _ y: CGFloat) -> PageItem {
            .picture(id: id, image: Artwork.photograph.image, frame: CGRect(x: x, y: y, width: 40, height: 60), scaling: .stretch,
                     runaround: Runaround(.box, outset: Edges(outset)))
        }
        // One right in the middle, and one at each side that comes no nearer than the edge of the column. The column is from 20
        // to 220.
        let pictures = [picture("middle", 100, 20), picture("left", -20 - outset, 60), picture("right", 220 + outset, 60)]
        let proof = Proof(text, width: 200, TextWrapping(hangsPunctuation: true), under: pictures)
        for (number, line) in proof.lines.enumerated() {
            for area in pictures.map({ $0.frame.insetBy(dx: -outset, dy: -outset) })
            where line.rect.minY < area.maxY - 0.1 && line.rect.maxY > area.minY + 0.1 {
                #expect(proof.inked(number, (area.minX + 1)...(area.maxX - 1)) == nil, "“\(line.text)” is over \(area)")
            }
        }
        for outside in [0...19, 221...240] as [ClosedRange<CGFloat>] {
            #expect(proof.lines.indices.contains { proof.inked($0, outside) != nil }, "nothing hangs in \(outside)")
        }
        // The two outside make no difference to the column, but the text has to notice when they go and when they come back.
        var without = proof.page
        without.items.removeAll { ["left", "right"].contains($0.id) }
        let composer = PageComposer()
        for page in [proof.page, without, proof.page] {
            #expect(composer.compose(page).differences(from: PageComposer().compose(page)) == [])
        }
    }

    // MARK: Loose lines

    @Test("On a very loose line only the spaces are wider, unless its letters are to be spread too", arguments: [false, true])
    func looseLine(spreadsLetters: Bool) throws {
        let words = "typographical illustration ", long = String(repeating: "n", count: 40)
        let loose = Proof(Sample.text(words + long) { $0.alignment = .justified }, width: 300,
                          TextWrapping(spreadsLetters: spreadsLetters))
        let usual = Proof(Sample.text("typographical\nillustration"), width: 300, .standard)
        #expect(loose.lines.first?.text == words)
        let halves = [try #require(loose.inked(0, 0...170)), try #require(loose.inked(0, 170...340))]
        #expect(abs(halves[0].minX - loose.column.minX) < 1.5 && abs(halves[1].maxX - loose.column.maxX) < 1.5)
        for (line, half) in halves.enumerated() {
            let wider = half.width - (try #require(usual.inked(line, 0...340))).width
            #expect(spreadsLetters ? wider > 8 : abs(wider) <= 0.5, "\(wider) wider")
        }
    }
}

private extension NSString {
    /// The letters on both sides of a place in a word.
    func rangeOfWord(around offset: Int) -> NSRange {
        var start = offset, end = offset
        func isLetter(_ index: Int) -> Bool { UnicodeScalar(character(at: index)).map(CharacterSet.letters.contains) ?? false }
        while start > 0, isLetter(start - 1) { start -= 1 }
        while end < length, isLetter(end) { end += 1 }
        return NSRange(location: start, length: end - start)
    }
}
