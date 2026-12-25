import Testing
import UIKit
@testable import Circumflex

/// Left to itself, TextKit fills a loose line by spreading its letters apart, and in narrow columns and beside pictures there are
/// a lot of those.
@Suite("Justified lines")
struct JustifiedLineTests {
    typealias Specimen = AgreementTests.Specimen

    private static let english = Sample.paragraphs(1)
        + " “Type was once set by hand,” they said, with extraordinarily thin strips of lead."

    private static func justified(_ string: String = english, font: UIFont = Sample.georgia, isRightToLeft: Bool = false,
                                  adding more: [NSAttributedString.Key: Any] = [:]) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: Sample.text(string, font: font) {
            $0.alignment = .justified
            $0.baseWritingDirection = isRightToLeft ? .rightToLeft : .leftToRight
        })
        text.addAttributes(more, range: NSRange(location: 0, length: text.length))
        return text
    }

    private static let hebrew = String(repeating: "שלום עולם, זהו טקסט ארוך מספיק כדי להתפרס על פני יותר משורה אחת בעמוד. ", count: 4)

    static let specimens = [
        Specimen("Plain") { justified() },
        Specimen("System font") { justified(font: .systemFont(ofSize: 13)) },
        // They have a table of their own that says how to justify them.
        Specimen("Hoefler Text") { justified(font: UIFont(name: "HoeflerText-Regular", size: 14)!) },
        Specimen("Hoefler Text Italic") { justified(font: UIFont(name: "HoeflerText-Italic", size: 14)!) },
        Specimen("Kerned") { justified(adding: [.kern: 0.8]) },
        Specimen("Tracked") { justified(adding: [.tracking: 0.8]) },
        Specimen("Tracked tighter") { justified(adding: [.tracking: -0.4]) },
        Specimen("Underlined") { justified(adding: [.underlineStyle: NSUnderlineStyle.single.rawValue]) },
        Specimen("Tabs") { justified(english.replacingOccurrences(of: ", ", with: ",\t")) },
        Specimen("Hard spaces") { justified(english.replacingOccurrences(of: " a ", with: " a\u{A0}")) },
        Specimen("Two spaces at once") { justified(english.replacingOccurrences(of: ", ", with: ",  ")) },
        Specimen("Several sizes") {
            let text = NSMutableAttributedString(attributedString: justified())
            for start in stride(from: 0, to: 380, by: 37) {
                let font = UIFont.systemFont(ofSize: 10 + CGFloat(start % 9), weight: start % 2 == 0 ? .bold : .light)
                text.addAttribute(.font, value: font, range: NSRange(location: start, length: 19))
            }
            return text
        },
        Specimen("Hebrew") { justified(hebrew, font: .systemFont(ofSize: 13), isRightToLeft: true) },
    ]

    private func lines(of text: NSAttributedString, width: CGFloat, _ wrapping: TextWrapping) -> [LineFlow] {
        let frame = FlowFrame(id: "a", size: CGSize(width: width, height: 100_000), textFrame: PageItem.TextFrame(),
                              obstacles: [])
        return StoryComposer().compose(PageStory(id: "s", text: text, frames: ["a"], wrapping: wrapping), in: [frame]).lines
    }

    /// How far it is on a line from the second letter of each word to its last. The first is left out because half of what's
    /// added to a space ends up on it.
    private func lengths(of words: [NSRange], _ x: (Int) -> CGFloat) -> [CGFloat] {
        words.map { abs(x(NSMaxRange($0) - 1) - x($0.location + 1)) }
    }

    @Test("Loose lines are filled by the spaces between their words", arguments: specimens, [false, true])
    func spaces(specimen: Specimen, hangs: Bool) {
        let text = specimen.text()
        for width in stride(from: 70, to: 330, by: 9.7) {
            for line in lines(of: text, width: width, TextWrapping(.standard, hangsPunctuation: hangs)).dropLast() {
                // Only what comes after the last tab on a line can move.
                let end = line.text.components(separatedBy: "\t").last?.trimmingCharacters(in: .whitespaces) ?? ""
                guard end.contains(where: { $0 == " " || $0 == "\u{A0}" }) else { continue }
                if !hangs { #expect(abs(line.rect.width - width) < 0.1, "\(width) wide, \(line.text)") }

                var words: [NSRange] = []
                let whole = NSRange(location: 0, length: line.range.length)
                (line.text as NSString).enumerateSubstrings(in: whole, options: .byWords) { _, word, _, _ in
                    if word.length > 2 { words.append(word) }
                }
                let start = line.fragment.characterRange.location
                let alone = CTLineCreateWithAttributedString(text.attributedSubstring(from: line.range))
                let set = lengths(of: words) { line.fragment.locationForCharacter(at: start + $0).x }
                let natural = lengths(of: words) { CTLineGetOffsetForStringIndex(alone, $0, nil) }
                for (set, natural) in zip(set, natural) { #expect(abs(set - natural) < 0.3, "\(width) wide, \(line.text)") }
            }
        }
    }

    @Test("A word that has a line to itself is left as it is", arguments: [
        (["Extraordinarily", "incomprehensible", "typographical"], 130, false),
        (["אוניברסיטאות", "פסיכולוגיים", "אינטרנציונלי"], 90, true),
        (["المستشفيات", "الاستراتيجية", "الجيولوجيا"], 90, true),
    ])
    func singleWords(words: [String], room: CGFloat, isRightToLeft: Bool) throws {
        let text = Self.justified(words.joined(separator: " "), isRightToLeft: isRightToLeft)
        let set = lines(of: text, width: room, .standard)
        try #require(set.map { $0.text.trimmingCharacters(in: .whitespaces) } == words)
        for line in set {
            let natural = CTLineCreateWithAttributedString(text.attributedSubstring(from: line.range))
            let width = CTLineGetTypographicBounds(natural, nil, nil, nil) - CTLineGetTrailingWhitespaceWidth(natural)
            #expect(abs(line.rect.width - width) < 0.1 && width < room - 5)
            #expect(abs(isRightToLeft ? line.rect.maxX - room : line.rect.minX) < 0.1)
        }
    }

    @Test("Justified Arabic is left to TextKit, which draws out the joins between its letters")
    func arabic() {
        let story = String(repeating: "مرحبا بالعالم الجميل، هذا نص عربي طويل بما يكفي ليمتد على أكثر من سطر واحد. ", count: 4)
        let text = Self.justified(story, font: .systemFont(ofSize: 13), isRightToLeft: true)
        var compared = 0
        for width in stride(from: 70, to: 330, by: 9.7) {
            let own = textKitLines(of: text, width: width)
            for (line, own) in zip(lines(of: text, width: width, .standard), own).dropLast() where line.range == own.characterRange {
                guard line.text.trimmingCharacters(in: .whitespaces).contains(" ") else { continue }
                #expect(abs(line.rect.width - width) < 0.1, "\(width) wide, \(line.text)")
                let places = [line.fragment, own].map { set in
                    (0..<line.range.length).map { set.locationForCharacter(at: set.characterRange.location + $0).x }
                }
                #expect(zip(places[0], places[1]).allSatisfy { abs($0 - $1) < 0.3 }, "\(width) wide, \(line.text)")
                compared += 1
            }
        }
        #expect(compared > 100)
    }

    /// The lines that TextKit makes of a paragraph with nothing to tell it how.
    private func textKitLines(of text: NSAttributedString, width: CGFloat) -> [NSTextLineFragment] {
        let storage = NSTextContentStorage(), manager = NSTextLayoutManager()
        storage.addTextLayoutManager(manager)
        manager.textContainer = NSTextContainer(size: CGSize(width: width, height: 0))
        manager.textContainer?.lineFragmentPadding = 0
        storage.attributedString = text
        var lines: [NSTextLineFragment] = []
        manager.enumerateTextLayoutFragments(from: nil, options: .ensuresLayout) { lines += $0.textLineFragments; return true }
        return lines
    }

    @Test("When its letters may be spread, a word fills the line it has to itself")
    func spreadLetters() throws {
        let text = Self.justified("Extraordinarily incomprehensible typographical")
        let set = lines(of: text, width: 130, TextWrapping(.standard, spreadsLetters: true))
        try #require(set.count == 3)
        #expect(set.dropLast().allSatisfy { abs($0.rect.width - 130) < 0.1 })
        #expect(set[2].rect.width < 120)
    }

    @Test("In scripts without spaces between words, all the characters of a line share what it takes to fill it", arguments: [
        "从前，铅字是一个一个用手排的，再用木楔和细铅条锁进版框里。排字工人站在屋子的另一头，也能看出一栏字齐不齐，中间有没有一条条白色的河流淌下来。",
        "ภาษาไทยเป็นภาษาที่ไม่มีการเว้นวรรคระหว่างคำทำให้การตัดคำเป็นเรื่องยากและต้องใช้พจนานุกรมช่วยเสมอ",
    ])
    func unspaced(string: String) {
        for width in stride(from: 90, to: 330, by: 9.7) {
            for line in lines(of: Self.justified(string, font: .systemFont(ofSize: 13)), width: width, .standard).dropLast() {
                #expect(abs(line.rect.width - width) < 0.1, "\(width) wide, \(line.text)")
            }
        }
    }
}
