import UIKit
@testable import Circumflex

/// Text for a story, described by what's in it, so that a failing test can say what the text was and anyone can make it again.
///
/// Printers call the text they're given to set copy. The same copy always makes the same text.
struct Copy: Hashable, Sendable, CustomStringConvertible {
    /// A kind of paragraph. Most of them are there because they're hard to set.
    enum Kind: String, CaseIterable, Sendable {
        case english, justified, centered, headline
        case empty, longWord, mixedSizes, attachments, decorated
        case arabic, hebrew, mixedDirections, chinese, japanese, korean, thai, hindi, emoji, combiningMarks
        case list, tabs, indents, rightIndents, tallLines, tightLines, spacedOut, lineSeparators, oddSpaces, softHyphens
    }

    struct Paragraph: Hashable, Sendable, CustomStringConvertible {
        var kind: Kind
        /// About how many words it has.
        var words: Int
        var seed: UInt64
        /// A wrapping of its own, in place of the story's.
        var wrapping: TextWrapping?

        init(_ kind: Kind, _ words: Int, seed: UInt64 = 1, wrapping: TextWrapping? = nil) {
            self.kind = kind
            self.words = words
            self.seed = seed
            self.wrapping = wrapping
        }

        var description: String {
            ".init(.\(kind), \(words), seed: \(seed)\(wrapping.map { ", wrapping: \($0.code)" } ?? ""))"
        }
    }

    var paragraphs: [Paragraph]

    init(_ paragraphs: [Paragraph]) { self.paragraphs = paragraphs }

    /// Paragraphs of plain English with `words` words between them.
    static func english(_ words: Int, seed: UInt64 = 1, paragraphs count: Int = 4) -> Copy {
        Copy((0..<count).map { Paragraph(.english, words / count, seed: seed &+ UInt64($0)) })
    }

    /// Nothing but words so short that one fits in any gap that's wide enough to use, set so that every line is as wide as its
    /// room. A longer word would send the text on to where there's room for it, and leave the rest of a gap empty.
    static func shortWords(_ count: Int, size: CGFloat = 14, seed: UInt64 = 6) -> NSAttributedString {
        var random = Seeded(seed)
        let words = (0..<count).map { _ in
            random.pick(["a", "as", "at", "by", "he", "if", "in", "is", "it", "no", "of", "on", "or", "so", "to", "up"])
        }
        return Sample.text(words.joined(separator: " "), font: UIFont(name: "Georgia", size: size)!) { $0.alignment = .justified }
    }

    var description: String { "Copy([\(paragraphs.map(\.description).joined(separator: ", "))])" }

    var text: NSAttributedString {
        let text = NSMutableAttributedString()
        for (index, paragraph) in paragraphs.enumerated() {
            let own = NSMutableAttributedString(attributedString: paragraph.text)
            if index < paragraphs.count - 1 {
                // The character that ends a paragraph is styled like the rest of it. If there is no rest, it can be aligned any way.
                let alignment = [NSTextAlignment.natural, .center, .right][Int(paragraph.seed % 3)]
                let style = own.length > 0 ? own.attributes(at: own.length - 1, effectiveRange: nil)
                    : Sample.text(" ") { $0.alignment = alignment }.attributes(at: 0, effectiveRange: nil)
                own.append(NSAttributedString(string: "\n", attributes: style.filter { $0.key != .attachment }))
            }
            if let wrapping = paragraph.wrapping {
                own.addAttribute(.textWrapping, value: wrapping, range: NSRange(location: 0, length: own.length))
            }
            text.append(own)
        }
        return text
    }
}

private extension Copy.Paragraph {
    static let words = """
        the of and to in is that for it as was with be by on not he his but at are this have from or had an they which one \
        you were all her she there would their we him been has when who will no more if out so up said what its about than \
        into them can only type galley column margin compositor picture wedge lead furniture quoin forme proof reader serif \
        gutter measure justify paragraph headline caption signature imposition letterpress ornament ligature baseline \
        ascender descender counter printer extraordinary typographical newspaper illustration comfortable temperature \
        responsibility characteristic
        """.split(separator: " ").map(String.init)

    /// What text in other scripts is made of. Chinese, Japanese and Thai have no spaces between their words.
    static let foreignWords: [Copy.Kind: [String]] = [
        .arabic: ["مرحبا", "بالعالم", "الجميل", "هذا", "نص", "عربي", "طويل", "بما", "يكفي", "ليمتد،", "على", "أكثر", "من",
                  "سطر.", "كتاب"],
        .hebrew: ["שלום", "עולם", "זה", "טקסט", "ארוך", "מספיק", "כדי", "לגלוש", "על", "פני", "כמה", "שורות,", "בעמוד."],
        .mixedDirections: ["English", "words", "with", "مرحبا بالعالم", "and", "שלום עולם", "numbers", "12,345", "(in",
                           "brackets)", "العربية"],
        .chinese: ["排版", "是", "一门", "艺术，", "也是", "手艺。", "文字", "绕过", "图片", "继续", "流动", "“引号”", "页面"],
        .japanese: ["組版", "は", "文字を", "並べる", "仕事です。", "カタカナ", "と", "ひらがな、", "漢字", "「括弧」", "ページ"],
        .korean: ["안녕하세요", "세계", "이것은", "조판", "시험을", "위한", "문장입니다.", "그림", "둘레로"],
        .thai: ["ภาษาไทย", "ไม่มี", "ช่องว่าง", "ระหว่าง", "คำ", "หน้า", "กระดาษ", "รูปภาพ", "ตัวอักษร"],
        .hindi: ["नमस्ते", "दुनिया", "यह", "हिन्दी", "पाठ", "काफ़ी", "लंबा", "है", "और", "पंक्तियों", "में", "बहता", "है।"],
        .emoji: ["😀", "👨‍👩‍👧‍👦", "🇳🇿", "👍🏽", "text", "with", "🏳️‍🌈", "❤️", "emoji", "1️⃣", "🧑🏿‍🚀"],
        .combiningMarks: ["e\u{301}te\u{301}", "n\u{303}a\u{308}o\u{302}",
                          "z\u{334}\u{321}\u{35A}a\u{337}\u{347}l\u{335}g\u{338}\u{31F}o\u{336}", "Vie\u{302}\u{323}t",
                          "a\u{30A}", "plain"],
    ]

    var text: NSAttributedString {
        var random = Seeded(seed ^ UInt64(words) &* 0x9E37)
        let style = NSMutableParagraphStyle(), font = Sample.georgia
        var attributes: [NSAttributedString.Key: Any] = [.font: font]
        func paragraph(_ string: String) -> NSMutableAttributedString {
            attributes[.paragraphStyle] = style
            return NSMutableAttributedString(string: string, attributes: attributes)
        }
        let plain = Self.sentences(words, &random)
        func swapped(_ pairs: KeyValuePairs<String, String>) -> String {
            pairs.reduce(plain) { $0.replacingOccurrences(of: $1.key, with: $1.value) }
        }
        switch kind {
        case .english: return paragraph(plain)
        case .justified:
            style.alignment = .justified
            style.firstLineHeadIndent = 14
            return paragraph(plain)
        case .centered:
            style.alignment = .center
            return paragraph(plain)
        case .headline:
            attributes[.font] = UIFont(name: "Georgia-Bold", size: 27)
            style.paragraphSpacing = 8
            return paragraph(plain)
        case .empty: return paragraph("")
        case .longWord:
            return paragraph("Short " + String(repeating: "Supercalifragilistic", count: max(1, words / 4)) + " end.")
        case .mixedSizes:
            let text = paragraph(plain)
            text.enumerateWords { range in
                if random.chance(0.2) {
                    text.addAttribute(.font, value: UIFont(name: "Georgia", size: random.pick([9, 20, 31, 44]))!, range: range)
                }
            }
            return text
        case .attachments:
            let text = paragraph("")
            for word in plain.split(separator: " ") {
                text.append(paragraph(word + " "))
                guard random.chance(0.15) else { continue }
                let attachment = NSTextAttachment()
                attachment.image = Artwork.photograph.image
                let y: CGFloat = random.pick([0, -4])
                attachment.bounds = CGRect(x: 0, y: y, width: random.pick([12, 30, 48]), height: random.pick([10, 24, 40]))
                let inline = NSMutableAttributedString(attachment: attachment)
                inline.addAttributes(attributes, range: NSRange(location: 0, length: inline.length))
                text.append(inline)
            }
            return text
        case .decorated:
            let text = paragraph(plain)
            text.enumerateWords { range in
                switch random.pick(Array(0..<12)) {
                case 0: text.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: range)
                case 1: text.addAttribute(.kern, value: 3, range: range)
                case 2: text.addAttribute(.baselineOffset, value: 5, range: range)
                case 3: text.addAttribute(.baselineOffset, value: -4, range: range)
                case 4: text.addAttribute(.backgroundColor, value: UIColor.yellow, range: range)
                case 5: text.addAttribute(.font, value: UIFont(name: "Georgia-Italic", size: 14)!, range: range)
                default: break
                }
            }
            return text
        case .arabic, .hebrew, .mixedDirections, .chinese, .japanese, .korean, .thai, .hindi, .emoji, .combiningMarks:
            let separator = [.chinese, .japanese, .thai].contains(kind) ? "" : " ", foreign = Self.foreignWords[kind]!
            return paragraph((0..<words).map { _ in random.pick(foreign) }.joined(separator: separator))
        case .list:
            style.headIndent = 18
            style.tabStops = [NSTextTab(textAlignment: .left, location: 18)]
            style.paragraphSpacingBefore = 4
            return paragraph("•\t" + plain)
        case .tabs:
            style.tabStops = [60, 130, 200].map { NSTextTab(textAlignment: .left, location: $0) }
            return paragraph(swapped([" of ": "\t", " and ": "\t"]))
        case .indents:
            style.firstLineHeadIndent = 30
            style.headIndent = 12
            style.tailIndent = -16
            return paragraph(plain)
        case .rightIndents:
            style.tailIndent = 130
            style.firstLineHeadIndent = 5
            return paragraph(plain)
        case .tallLines:
            style.lineHeightMultiple = 1.6
            return paragraph(plain)
        case .tightLines:
            style.maximumLineHeight = 13
            style.minimumLineHeight = 13
            return paragraph(plain)
        case .spacedOut:
            style.lineSpacing = 5
            style.paragraphSpacing = 11
            style.paragraphSpacingBefore = 9
            return paragraph(plain)
        case .lineSeparators: return paragraph(swapped([". ": ".\u{2028}", ", ": ",\u{2028}\u{2028}"]))
        case .oddSpaces: return paragraph(swapped([" the ": "   the\u{A0}", " to ": "\u{2003}to\u{200B}"]) + "      ")
        case .softHyphens: return paragraph(swapped(["tion": "\u{AD}tion", "er": "\u{AD}er"]))
        }
    }

    /// Words in no order that means anything, but with the lengths and the punctuation that English has.
    static func sentences(_ count: Int, _ random: inout Seeded) -> String {
        var sentences: [String] = [], left = count
        while left > 0 {
            var sentence = (0..<min(left, 5 + random.pick(Array(0..<12)))).map { _ in random.pick(words) }
            left -= sentence.count
            for index in sentence.indices.dropLast() where random.chance(0.1) {
                sentence[index] += random.pick([",", ",", ";", ":"])
            }
            if sentence.count > 6, random.chance(0.2) { sentence[2] = "“" + sentence[2]; sentence[4] += "”" }
            sentences.append(([sentence[0].capitalized] + sentence.dropFirst()).joined(separator: " ") + ".")
        }
        return sentences.joined(separator: " ")
    }
}

/// Random numbers that come out the same every time for the same seed.
struct Seeded: RandomNumberGenerator {
    private var state: UInt64

    init(_ seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var bits = state
        bits = (bits ^ (bits >> 30)) &* 0xBF58_476D_1CE4_E5B9
        bits = (bits ^ (bits >> 27)) &* 0x94D0_49BB_1331_11EB
        return bits ^ (bits >> 31)
    }

    mutating func pick<T>(_ choices: [T]) -> T { choices[Int(next() % UInt64(choices.count))] }
    mutating func chance(_ odds: Double) -> Bool { Double(next() % 10_000) < odds * 10_000 }
    /// A whole number in a range.
    mutating func number(_ range: ClosedRange<Int>) -> Int { range.lowerBound + Int(next() % UInt64(range.count)) }
}

private extension NSMutableAttributedString {
    func enumerateWords(_ body: (NSRange) -> Void) {
        let string = self.string as NSString
        var start = 0
        while start < string.length {
            let space = string.range(of: " ", range: NSRange(location: start, length: string.length - start))
            let end = space.location == NSNotFound ? string.length : space.location
            if end > start { body(NSRange(location: start, length: end - start)) }
            start = end + 1
        }
    }
}
