import CoreText
import Testing
import UIKit
@testable import Circumflex

/// Text can follow the lines of a text that's in front of it, from where the words on each start to where they end. The spaces a
/// line ends in are part of its box, and can't be seen.
@Suite("Where the words on a line are")
struct LineWordsTests {
    /// Room around a line for what sticks out of it.
    private static let margin: CGFloat = 60

    private static func lines(of text: NSAttributedString, width: CGFloat, _ wrapping: TextWrapping = .standard) -> [LineFlow] {
        let frame = FlowFrame(id: "a", size: CGSize(width: width, height: 100_000), textFrame: PageItem.TextFrame(),
                              obstacles: [])
        return StoryComposer().compose(PageStory(id: "s", text: text, frames: ["a"], wrapping: wrapping), in: [frame]).lines
    }

    /// Where the words on a line really are: where its ink is, and beyond that the space that the font leaves beside the first
    /// letter and the last, which Core Text knows. `nil` if there's no ink.
    private static func words(on line: LineFlow, of text: NSAttributedString) -> ClosedRange<CGFloat>? {
        let size = CGSize(width: line.rect.width + 2 * margin, height: line.rect.height + 2 * margin)
        let ink = Ink(size) { context in
            context.translateBy(x: margin - line.rect.minX, y: margin - line.rect.minY)
            line.draw(in: context)
        }
        guard let ink = ink.bounds()?.offsetBy(dx: line.rect.minX - margin, dy: 0) else { return nil }
        let string = text.string as NSString
        let blank = CharacterSet.whitespacesAndNewlines.union(.init(charactersIn: "\u{200B}"..."\u{200F}")).union(["\u{2060}"])
        var start = line.range.location, end = NSMaxRange(line.range)
        func isBlank(_ offset: Int) -> Bool { UnicodeScalar(string.character(at: offset)).map(blank.contains) ?? false }
        while start < end, isBlank(start) { start += 1 }
        while end > start, isBlank(end - 1) { end -= 1 }
        let shown = NSMutableAttributedString(attributedString: text.attributedSubstring(from: NSRange(start..<end)))
        if line.endsInHyphen || shown.string.hasSuffix("\u{AD}") {
            let style = shown.attributes(at: shown.length - 1, effectiveRange: nil)
            shown.append(NSAttributedString(string: "\u{2010}", attributes: style))
        }
        let set = CTLineCreateWithAttributedString(shown), drawn = CTLineGetBoundsWithOptions(set, .useGlyphPathBounds)
        // What moves the last letter away from the next one isn't part of it.
        let added = [NSAttributedString.Key.tracking, .kern].map {
            text.attribute($0, at: end - 1, effectiveRange: nil) as? CGFloat ?? 0
        }
        let width = CTLineGetTypographicBounds(set, nil, nil, nil) - added[0] - added[1]
        return (ink.minX - drawn.minX)...(max(ink.maxX + width - drawn.maxX, ink.minX - drawn.minX))
    }

    /// Before iOS 26, a line that runs from right to left has the spaces it ends in at the right of its box.
    private static let hasOldBoxes = if #available(iOS 26, *) { false } else { true }

    /// Checks every line of some text. `slack` is for what can't be known better than that.
    private static func check(_ text: NSAttributedString, width: CGFloat, wrapping: TextWrapping = .standard,
                              slack: CGFloat = 1.3, _ comment: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let manuscript = Manuscript(PageStory(id: "s", text: text, frames: []))
        for line in lines(of: text, width: width, wrapping) {
            // If it starts with a word that runs the other way, its box and how wide spaces usually are is all there is to go by.
            let isRightToLeft = manuscript.paragraphs[manuscript.paragraph(at: line.range.location)].isRightToLeft
            let mayBeWider = isRightToLeft && manuscript.runsBothWays(line.range) && (hasOldBoxes || line.text.hasPrefix(" "))
            let place = "\(comment), \(width) wide, “\(line.text)” at \(line.rect)"
            guard line.rect.width < 2 * width else {
                Issue.record("\(place) has a box that's far too wide", sourceLocation: sourceLocation)
                continue
            }
            switch (line.words, words(on: line, of: text)) {
            case (nil, nil): break
            case let (words?, real?):
                let most = mayBeWider ? max(real.upperBound, line.rect.maxX) : real.upperBound
                let isRight = abs(words.minX - real.lowerBound) < slack && words.maxX > real.upperBound - slack
                    && words.maxX < most + slack && words.minY == line.rect.minY && words.height == line.rect.height
                if !isRight { Issue.record("\(place) has words at \(words), and they're at \(real)", sourceLocation: sourceLocation) }
            case let (words, real):
                Issue.record("\(place) has words at \(String(describing: words)), and they're at \(String(describing: real))",
                             sourceLocation: sourceLocation)
            }
        }
    }

    private static let alignments: [NSTextAlignment] = [.natural, .left, .center, .right, .justified]

    /// A copy's text with another alignment.
    private static func text(_ copy: Copy, _ alignment: NSTextAlignment) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: copy.text)
        // These would show where there are no letters.
        for name in [NSAttributedString.Key.underlineStyle, .backgroundColor] {
            text.removeAttribute(name, range: NSRange(location: 0, length: text.length))
        }
        text.enumerateAttribute(.paragraphStyle, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            guard let style = (value as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle else { return }
            style.alignment = alignment
            text.addAttribute(.paragraphStyle, value: style, range: range)
        }
        return text
    }

    @Test("They go from the start of the first to the end of the last, whatever the text is and however it's aligned",
          arguments: Copy.Kind.allCases.filter { ![.attachments, .empty].contains($0) })
    func everyKind(kind: Copy.Kind) {
        for alignment in Self.alignments {
            let text = Self.text(Copy([.init(kind, 34, seed: 3), .init(kind, 5, seed: 4)]), alignment)
            for (width, wrapping) in [(150, .standard), (230, TextWrapping(.optimal, hyphenates: true, hangsPunctuation: true)),
                                      (190, .balanced)] as [(CGFloat, TextWrapping)] {
                // Core Text puts the end of a letter that's kerned halfway along what's added, and knows emoji only roughly.
                Self.check(text, width: width, wrapping: wrapping, slack: [.decorated, .emoji].contains(kind) ? 2 : 1.3,
                           "\(kind) aligned \(alignment.rawValue)")
            }
        }
    }

    static let odd: [(name: String, text: String, direction: NSWritingDirection)] = [
        ("Leading spaces", "   Three spaces before this one\nand none before this\n\u{2003}and a wide one", .natural),
        ("Leading spaces before Hebrew", "   שלום עולם and\n   זה טקסט ארוך מספיק כדי לגלוש", .leftToRight),
        ("Leading tabs", "\tA tab before this\n\t\tand two before this", .natural),
        ("Tabs at the end", "One\t\nand another two\t\t\nand a space \t \nand", .natural),
        ("Nothing but spaces", "One\n   \n\t\n\n\u{3000}\nother", .natural),
        ("Spaces without a width", """
            One\u{200B}
            and another two\u{200B}\u{200B}
            and one after a space \u{200B}
            and\u{200B}long\u{200B}words\u{200B}that\u{200B}can\u{200B}end\u{200B}anywhere\u{200B}
            """, .natural),
        ("Hebrew with spaces without a width", "שלום\u{200B}\nעולם\u{200B}זה\u{200B}טקסט\u{200B}ארוך\u{200B}\nמספיק \u{200B}", .natural),
        ("Hebrew that says it runs from the left", "שלום עולם זה טקסט ארוך מספיק כדי לגלוש על פני כמה שורות", .leftToRight),
        ("English that says it runs from the right", "Words that are said to run from the right, and don't.", .rightToLeft),
        ("English at the start of Hebrew", "עולם English זה טקסט Words ארוך מספיק 123 כדי לגלוש Several words על", .rightToLeft),
        ("Hebrew at the start of English", "The שלום words עולם and זה another טקסט ארוך or two", .leftToRight),
        ("Hebrew with tabs", "שלום\t\nעולם זה\tטקסט ארוך\t\nמספיק", .natural),
        ("Numbers after Hebrew in English", "The שלום 123 words עולם 4.50 and זה טקסט 12 or ארוך 3 and two", .leftToRight),
        ("Spaces before Hebrew and numbers in English", "  שלום 123 words\n \u{2003}עולם 4.50\n   12 זה טקסט or 3 ארוך and two", .leftToRight),
        ("Marks after Hebrew in English", "The שלום\u{200E} words עולם\u{200E} and זה טקסט\u{200E} another ארוך\u{200F} or two", .leftToRight),
        ("Marks before Hebrew in English", "The \u{200F}שלום words\n  \u{200F}עולם and\n\u{200F}זה טקסט another \u{200F}ארוך or two",
         .leftToRight),
        ("Marks after English in Hebrew", "עולם English\u{200F} זה טקסט Words\u{200F} ארוך מספיק 123\u{200E} כדי לגלוש Several\u{200F} על",
         .rightToLeft),
        ("Marks before English in Hebrew", "עולם \u{200E}English זה\n  \u{200E}Words ארוך מספיק\n\u{200E}Several כדי לגלוש \u{200E}two על",
         .rightToLeft),
        ("Leading spaces after marks", "\u{2060} one word and\n\u{200E} another two or\n\u{200D}  three", .natural),
        ("Leading spaces after marks and before Hebrew", "\u{2060} שלום עולם\n\u{200F} זה טקסט ארוך\n\u{200D}  מספיק", .natural),
        ("Marks after spaces", "Four words and one \u{2060}\nand another two \u{200E}\nor three  \u{200D}\n", .natural),
        ("Marks after spaces and Hebrew", "שלום עולם \u{2060}\nזה טקסט ארוך \u{200F}\nמספיק  \u{200D}\n", .natural),
        ("Joiners after Hebrew in English", "The שלום\u{200D} words עולם\u{2060} and זה טקסט\u{FEFF} another ארוך\u{200C} or two", .leftToRight),
    ]

    @Test("Spaces and tabs at either end of a line aren't part of them", arguments: odd.map(\.name))
    func oddLines(name: String) {
        let specimen = Self.odd.first { $0.name == name }!
        for alignment in Self.alignments {
            let text = Sample.text(specimen.text) { $0.alignment = alignment; $0.baseWritingDirection = specimen.direction }
            for width in stride(from: 90, through: 260, by: 17) as StrideThrough<CGFloat> {
                // Half of what's added to a space on a line that's justified ends up on the letter after it.
                let isStretched = alignment == .justified && name.hasPrefix("Leading spaces")
                Self.check(text, width: width, slack: isStretched ? 4 : 1.3, "\(name), aligned \(alignment.rawValue)")
            }
        }
    }
}
