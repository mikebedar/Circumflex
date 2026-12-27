import SwiftUI
import Testing
@testable import Circumflex

/// The words of a text, one by one: where each of them is, and that it can be drawn without the others.
@Suite("The words of a text") struct WordFlowTests {
    private static let alignments: [NSTextAlignment] = [.natural, .center, .right, .justified]
    private static let settings: [(width: CGFloat, wrapping: TextWrapping)] = [
        (150, .standard), (190, .balanced), (230, TextWrapping(.optimal, hyphenates: true, hangsPunctuation: true)),
    ]

    private static func lines(_ text: NSAttributedString, width: CGFloat, _ wrapping: TextWrapping = .standard) -> [LineFlow] {
        let frame = FlowFrame(id: "a", size: CGSize(width: width, height: 100_000), textFrame: PageItem.TextFrame(), obstacles: [])
        return StoryComposer().compose(PageStory(id: "s", text: text, frames: ["a"], wrapping: wrapping), in: [frame]).lines
    }

    /// The same text with another alignment.
    private static func aligned(_ text: NSAttributedString, _ alignment: NSTextAlignment) -> NSMutableAttributedString {
        let text = NSMutableAttributedString(attributedString: text), all = NSRange(location: 0, length: text.length)
        text.enumerateAttribute(.paragraphStyle, in: all) { value, range, _ in
            guard let style = (value as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle else { return }
            style.alignment = alignment
            text.addAttribute(.paragraphStyle, value: style, range: range)
        }
        return text
    }

    /// The ink of something that's drawn where a line is.
    private static func ink(around line: LineFlow, margin: CGFloat = 30, _ draw: (CGContext) -> Void) -> Ink {
        let size = CGSize(width: line.rect.width + 2 * margin, height: line.rect.height + 2 * margin)
        return Ink(size) { context in
            context.translateBy(x: margin - line.rect.minX, y: margin - line.rect.minY)
            UIGraphicsPushContext(context)
            draw(context)
            UIGraphicsPopContext()
        }
    }

    /// Something that's cut out of a line to be drawn by itself.
    private struct Cut {
        /// The two parts of a broken word have the same number.
        let index: Int
        let line: Int
        let range: NSRange
        let parts: [CGRect]
    }

    private static func words(on lines: [LineFlow]) -> [Cut] {
        WordFinder().words(on: lines).map { Cut(index: $0.index, line: $0.line, range: $0.range, parts: $0.parts) }
    }

    /// All the letters that can be cut apart.
    private static func letters(on lines: [LineFlow]) -> [Cut] {
        let finder = WordFinder()
        return lines.enumerated().flatMap { number, line in
            let snippets = finder.snippets(of: line).filter { !$0.isHyphen }
            return snippets.flatMap { finder.contents(of: line).separate($0.letters) }.map { letters in
                Cut(index: line.range.location + letters.lowerBound, line: number,
                    range: NSRange(location: line.range.location + letters.lowerBound, length: letters.count),
                    parts: finder.snippet(letters, of: line).parts)
            }
        }
    }

    /// The most that a pixel differs between what's cut out of a line and the same line with nothing else on it that has a color.
    /// Where there's no space between two words their letters can touch, so the last hair of one doesn't count.
    private static func difference(_ text: NSAttributedString, width: CGFloat, _ wrapping: TextWrapping = .standard,
                                   _ cut: ([LineFlow]) -> [Cut] = words) -> (amount: Float, place: String) {
        // What shows where there are no letters would show without a color as well.
        let text = NSMutableAttributedString(attributedString: text), all = NSRange(location: 0, length: text.length)
        for name in [NSAttributedString.Key.underlineStyle, .backgroundColor] { text.removeAttribute(name, range: all) }
        let lines = lines(text, width: width, wrapping), cuts = cut(lines)
        // Several get their color at a time, but none that are on the same line. Nor does what comes right after the line,
        // because a hyphen that was added has the color of that.
        let turns = 2 + (Dictionary(grouping: cuts, by: \.line).values.map { $0.last!.index - $0[0].index }.max() ?? 0)
        var worst: (Float, String) = (0, "")
        for turn in 0..<turns {
            let mine = cuts.filter { $0.index % turns == turn }, colored = NSMutableAttributedString(attributedString: text)
            colored.addAttribute(.foregroundColor, value: UIColor.clear, range: all)
            for cut in mine { colored.addAttribute(.foregroundColor, value: UIColor.black, range: cut.range) }
            let same = Self.lines(colored, width: width, wrapping)
            guard same.map(\.range) == lines.map(\.range) else { return (1, "With colors the lines break somewhere else") }
            for cut in mine {
                let line = lines[cut.line]
                func ink(_ draw: (CGContext) -> Void) -> Ink {
                    Self.ink(around: line) { context in
                        draw(context)
                        for x in cut.parts.flatMap({ [$0.minX, $0.maxX] }) {
                            context.clear(CGRect(x: x - 1, y: line.rect.minY - 100, width: 2, height: line.rect.height + 200))
                        }
                    }
                }
                let difference = ink { line.draw(cut.parts, in: $0) }.difference(from: ink { same[cut.line].draw(in: $0) })
                if difference.amount > worst.0 {
                    let own = (text.string as NSString).substring(with: cut.range)
                    worst = (difference.amount, "“\(own)” in “\(line.text)” at \(difference.place)")
                }
            }
        }
        return worst
    }

    /// The most that a pixel differs between a line and all of its words.
    private static func seam(_ text: NSAttributedString, width: CGFloat, _ wrapping: TextWrapping = .standard,
                             margin: CGFloat = 30) -> (amount: Float, place: String) {
        let lines = lines(text, width: width, wrapping), words = Dictionary(grouping: WordFinder().words(on: lines), by: \.line)
        var worst: (Float, String) = (0, "")
        for (index, line) in lines.enumerated() where line.words != nil {
            let whole = ink(around: line, margin: margin) { line.draw(in: $0) }
            let apart = ink(around: line, margin: margin) { context in
                for word in words[index] ?? [] { line.draw(word.parts, in: context) }
            }
            let difference = whole.difference(from: apart)
            if difference.amount > worst.0 { worst = (difference.amount, "“\(line.text)” at \(difference.place)") }
        }
        return worst
    }

    /// What a color can't hide, and what a color puts in another font.
    private static let uncolored: Set<Copy.Kind> = [.emoji, .attachments, .japanese]

    @Test("Drawn by itself, a word is all there, and nothing else is",
          arguments: Copy.Kind.allCases.filter { !uncolored.contains($0) })
    func alone(kind: Copy.Kind) {
        let text = Copy([.init(kind, 22, seed: 3), .init(kind, 4, seed: 4)]).text
        for alignment in Self.alignments {
            for (width, wrapping) in Self.settings {
                let worst = Self.difference(Self.aligned(text, alignment), width: width, wrapping)
                #expect(worst.amount < 0.05, "Aligned \(alignment.rawValue), \(width) wide: \(worst.place)")
            }
        }
    }

    @Test("So is a letter, and those that can't be cut apart stay together",
          arguments: Copy.Kind.allCases.filter { !uncolored.contains($0) })
    func letters(kind: Copy.Kind) {
        let text = Self.aligned(Copy([.init(kind, 22, seed: 5)]).text, .justified)
        for (width, wrapping) in Self.settings {
            let worst = Self.difference(text, width: width, wrapping, Self.letters)
            #expect(worst.amount < 0.05, "\(width) wide: \(worst.place)")
        }
    }

    @Test("Drawn one by one, the words of a line look the same as the line", arguments: Copy.Kind.allCases)
    func together(kind: Copy.Kind) {
        let text = Copy([.init(kind, 22, seed: 3), .init(kind, 4, seed: 4)]).text
        for alignment in Self.alignments {
            for (width, wrapping) in Self.settings {
                let worst = Self.seam(Self.aligned(text, alignment), width: width, wrapping)
                #expect(worst.amount < 0.3, "Aligned \(alignment.rawValue), \(width) wide: \(worst.place)")
            }
        }
    }

    @Test("Both go for text that it's hard to find words in as well", arguments: LineWordsTests.odd.map(\.name))
    func odd(name: String) {
        let specimen = LineWordsTests.odd.first { $0.name == name }!
        for alignment in Self.alignments {
            let text = Sample.text(specimen.text) { $0.alignment = alignment; $0.baseWritingDirection = specimen.direction }
            for width in stride(from: 90, through: 260, by: 34) as StrideThrough<CGFloat> {
                let alone = Self.difference(text, width: width), together = Self.seam(text, width: width)
                #expect(alone.amount < 0.05, "Aligned \(alignment.rawValue), \(width) wide: \(alone.place)")
                #expect(together.amount < 0.3, "Aligned \(alignment.rawValue), \(width) wide: \(together.place)")
            }
        }
    }

    /// Text that there's something of to see far above its lines, or a long way from its words.
    enum Outlier: CaseIterable {
        case initial, tabsBefore, tabsAfter, tabsAfterHebrew, background

        var text: NSAttributedString {
            let string = switch self {
            case .initial: "Once upon a time there were four little rabbits, and their names were Flopsy and Mopsy"
            case .tabsBefore, .background: "\t\tOnce upon\n\ta time\tthere\n\t\twere four"
            case .tabsAfter: "Once upon\t\t\na time\t\t\nthere were\t\nfour"
            case .tabsAfterHebrew: "שלום\t\nעולם זה\tטקסט\t\nארוך\t\nמספיק"
            }
            let text = NSMutableAttributedString(attributedString: Sample.text(string, font: .systemFont(ofSize: 17)) {
                $0.baseWritingDirection = self == .tabsAfterHebrew ? .rightToLeft : .leftToRight
                $0.tabStops = [100, 200].map { NSTextTab(textAlignment: .natural, location: $0) }
                if self == .initial { ($0.minimumLineHeight, $0.maximumLineHeight) = (21, 21) }
            })
            let all = NSRange(location: 0, length: text.length)
            switch self {
            case .initial: text.addAttribute(.font, value: UIFont.systemFont(ofSize: 72), range: NSRange(location: 0, length: 1))
            case .background: text.addAttribute(.backgroundColor, value: UIColor.black, range: all)
            default: text.addAttribute(.underlineStyle, value: NSUnderlineStyle.thick.rawValue, range: all)
            }
            return text
        }
    }

    @Test("What's far above a line or a long way from its words belongs to one of them all the same", arguments: Outlier.allCases)
    func outliers(kind: Outlier) {
        for alignment in Self.alignments where kind != .tabsAfterHebrew || alignment == .natural {
            let worst = Self.seam(Self.aligned(kind.text, alignment), width: 300, margin: 80)
            #expect(worst.amount < 0.3, "Aligned \(alignment.rawValue): \(worst.place)")
        }
    }

    @Test("A word that there's nothing of to see has a place as well", arguments: [
        "One \u{2060} two", "One \u{200E} two \u{200F}", "\u{2060} one", "One \u{200B}\u{2060}", "שלום \u{2060} עולם",
    ])
    func invisible(string: String) {
        let lines = Self.lines(Sample.text(string), width: 300), words = WordFinder().words(on: lines)
        #expect(words.count > 1)
        for word in words {
            #expect(word.rect.minY == lines[0].rect.minY && word.rect.height == lines[0].rect.height, "\(word.rect)")
            #expect(word.rect.minX > lines[0].rect.minX - 1 && word.rect.maxX < lines[0].rect.maxX + 1, "\(word.rect)")
        }
    }

    /// The words of a text, with the parts of each one put together.
    private static func whole(_ words: [WordFlow]) -> [String] {
        Dictionary(grouping: words, by: \.index).sorted { $0.key < $1.key }.map { $0.value.map(\.text).joined() }
    }

    @Test("Every word is there once, in order, wherever the lines break", arguments: [40, 130, 400])
    func inOrder(width: CGFloat) {
        let string = Sample.paragraphs(2) + "\nIt’s “here,” he said (again) — 50\u{A0}% of it.\n\n  And  the\tend\u{2028}of it "
        let words = WordFinder().words(on: Self.lines(Sample.text(string), width: width))
        #expect(Self.whole(words) == string.split { " \n\t\u{2028}".contains($0) }.map(String.init))
        #expect(Self.whole(words).contains("50\u{A0}%"))
        #expect(zip(words, words.dropFirst()).allSatisfy { NSMaxRange($0.range) <= $1.range.location })
        #expect(words.allSatisfy { (string as NSString).substring(with: $0.range) == $0.text })
    }

    @Test("A word that's broken at the end of a line counts as one")
    func broken() {
        let string = "The typographer’s extraordinarily complicated responsibilities notwithstanding, hyphenation "
            + "disproportionately simplifies Supercalifragilisticexpialidocious justification"
        let text = Sample.text(string, font: .systemFont(ofSize: 20)) { $0.hyphenationFactor = 1 }
        let lines = Self.lines(text, width: 150)
        let words = WordFinder().words(on: lines), whole = Self.whole(words)
        #expect(lines.contains { $0.endsInHyphen } && words.count > whole.count && whole == string.components(separatedBy: " "))
    }

    @Test("Words in scripts that don't put spaces between them are what stays together", arguments: [
        ("ภาษาไทยไม่มีช่องว่างระหว่างคำ", ["ภาษา", "ไทย", "ไม่มี", "ช่อง", "ว่าง", "ระหว่าง", "คำ"]),
        ("組版は文字を「並べる」仕事です。", ["組", "版", "は", "文", "字", "を", "「並", "べ", "る」", "仕", "事", "で", "す。"]),
        ("用 iPhone 排版，很好", ["用", "iPhone", "排", "版，", "很", "好"]),
    ])
    func unspaced(string: String, expected: [String]) {
        for width in [60, 100, 1000] as [CGFloat] {
            let words = WordFinder().words(on: Self.lines(Sample.text(string), width: width))
            #expect(words.map(\.text) == expected && words.map(\.index) == Array(expected.indices), "\(width) wide")
        }
    }

    @Test("What's found out about a line is kept for as long as somebody asks about it")
    func kept() {
        let lines = Self.lines(Sample.text(Sample.paragraphs(40), font: .systemFont(ofSize: 15)), width: 300)
        let finder = WordFinder(), clock = ContinuousClock()
        let first = clock.measure { _ = finder.words(on: lines) }
        finder.forgetUnused()
        let again = clock.measure { _ = finder.words(on: lines) }
        finder.forgetUnused()
        finder.forgetUnused()
        let forgotten = clock.measure { _ = finder.words(on: lines) }
        #expect(again < first && again < forgotten)
    }
}
