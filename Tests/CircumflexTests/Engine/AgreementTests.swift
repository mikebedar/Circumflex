import Testing
import UIKit
@testable import Circumflex

/// Everything rests on this. Lines are planned with Core Text's measurements and set by TextKit, so if the two measured
/// differently, lines would break somewhere other than where the plan balanced them.
@Suite("TextKit sets what was planned")
struct AgreementTests {
    struct Specimen: CustomTestStringConvertible, Sendable {
        let name: String
        let text: @Sendable () -> NSAttributedString
        var testDescription: String { name }

        init(_ name: String, _ text: @escaping @Sendable () -> NSAttributedString) {
            self.name = name
            self.text = text
        }

        /// The same English text in a font.
        init(font name: String, _ size: CGFloat, _ alignment: NSTextAlignment = .natural) {
            self.init("\(name) \(size)\(alignment == .justified ? ", justified" : "")") {
                Sample.text(english, font: UIFont(name: name, size: size) ?? .systemFont(ofSize: size)) { $0.alignment = alignment }
            }
        }

        /// A sentence over and over, in the system font and whatever that falls back to.
        init(_ name: String, repeating sentence: String) {
            self.init(name) { Sample.text(String(repeating: sentence, count: 6), font: .systemFont(ofSize: 16)) }
        }
    }

    private static let english = Sample.paragraphs(1)
        + " “Quotes,” dashes, and 1,234.50 numbers; AVAST! To. Ye. fi fl ffi office—even so."

    static let specimens: [Specimen] = [
        Specimen(font: "Georgia", 14), Specimen(font: "Georgia", 14, .justified),
        Specimen(font: "System", 11), Specimen(font: "System", 17),
        Specimen(font: "System", 34, .justified), Specimen(font: "HoeflerText-Regular", 15.5), Specimen(font: "HelveticaNeue", 13),
        Specimen(font: "Zapfino", 12), Specimen(font: "Courier", 12), Specimen(font: "SnellRoundhand", 20, .justified),
        Specimen("Kerned") {
            let text = NSMutableAttributedString(attributedString: Sample.text(english))
            text.addAttribute(.kern, value: 1.3, range: NSRange(location: 20, length: 200))
            text.addAttribute(.tracking, value: -0.4, range: NSRange(location: 220, length: 100))
            return text
        },
        Specimen("Many fonts at once") {
            let text = NSMutableAttributedString(attributedString: Sample.text(english))
            for start in stride(from: 0, to: 380, by: 37) {
                let font = UIFont.systemFont(ofSize: 10 + CGFloat(start % 13), weight: start % 2 == 0 ? .bold : .light)
                text.addAttribute(.font, value: font, range: NSRange(location: start, length: 19))
            }
            return text
        },
        Specimen("Pictures in the text") {
            let text = NSMutableAttributedString()
            for number in 0..<14 {
                let size = CGSize(width: 22 + number, height: 14 + number)
                let square = UIGraphicsImageRenderer(size: size).image { $0.fill(CGRect(origin: .zero, size: size)) }
                let picture = NSTextAttachment(image: square)
                if number % 3 == 1 { picture.bounds = CGRect(x: 0, y: -6, width: 30, height: 30) }
                text.append(Sample.text("some words before "))
                text.append(NSAttributedString(attachment: picture))
                text.append(Sample.text(" and after it "))
            }
            return text
        },
        Specimen("Raised, lowered and spread out") {
            let text = NSMutableAttributedString(attributedString: Sample.text(english) {
                $0.lineHeightMultiple = 1.2
                $0.minimumLineHeight = 19
            })
            for start in stride(from: 0, to: 380, by: 41) {
                text.addAttribute(.baselineOffset, value: CGFloat(start % 17) - 6, range: NSRange(location: start, length: 9))
            }
            return text
        },
        Specimen("Arabic", repeating: "مرحبا بالعالم الجميل، هذا نص عربي طويل بما يكفي ليمتد على أكثر من سطر واحد. "),
        Specimen("Hebrew", repeating: "שלום עולם, זהו טקסט ארוך מספיק כדי להתפרס על פני יותר משורה אחת בעמוד. "),
        Specimen("Both directions", repeating: "The word שלום means peace, and مرحبا means hello, in 2 languages. "),
        Specimen("Thai", repeating: "ภาษาไทยเป็นภาษาที่ไม่มีการเว้นวรรคระหว่างคำทำให้การตัดคำเป็นเรื่องยาก "),
        Specimen("Japanese", repeating: "日本語の文章は、単語の間に空白を入れない。「引用」や句読点の処理が大切だ。カタカナとひらがなもある。"),
        Specimen("Korean", repeating: "한국어 문장은 띄어쓰기를 하며 단어 단위로 줄을 바꾸는 것이 자연스럽다. "),
        Specimen("Hindi", repeating: "हिन्दी में लिखा गया यह वाक्य कई पंक्तियों तक फैलने के लिए पर्याप्त लंबा है। "),
        Specimen("Emoji", repeating: "Family 👨‍👩‍👧‍👦 flag 🇬🇧 thumbs 👍🏽 and hearts ❤️ among words. "),
        Specimen("Soft hyphens", repeating: "in\u{AD}com\u{AD}pre\u{AD}hen\u{AD}si\u{AD}bil\u{AD}i\u{AD}ties and well-known mother-in-law www.example.com/path/to "),
        Specimen("Spaces of all kinds", repeating: "double  spaces   and\u{A0}hard\u{A0}ones and\u{2003}em ones and thin\u{2009}ones "),
        Specimen("Line separators", repeating: "A line that is broken\u{2028}by hand, more than once in a while. "),
        Specimen("Tabs", repeating: "Name\tNumber\tand a rather longer column\tend. "),
    ]

    @Test("Lines break where they were planned to, and are as tall, at any width",
          arguments: specimens, [TextWrapping.standard, .character])
    func breaks(specimen: Specimen, wrapping: TextWrapping) throws {
        let text = specimen.text(), string = text.string as NSString
        for width in stride(from: 90, to: 500, by: 10.37) {
            let frame = FlowFrame(id: "a", size: CGSize(width: width, height: 100_000), textFrame: PageItem.TextFrame(),
                                  obstacles: [])
            let paragraph = Paragraph(text, at: 0, wrapping: wrapping)
            paragraph.plan(from: 0, on: GalleyStrip(frames: [frame]), changes: [])
            let planned = try #require(paragraph.plan).fragments.map { string.substring(with: NSRange($0.range)) }
            let set = StoryComposer().compose(PageStory(id: "s", text: text, frames: ["a"], wrapping: wrapping),
                                              in: [frame]).lines
            #expect(set.map { string.substring(with: $0.range) } == planned, "\(width) wide")
            #expect(planned.joined() == text.string, "\(width) wide")
            #expect(set.allSatisfy { $0.rect.minX > -0.05 && $0.rect.maxX < width + 0.05 }, "\(width) wide")
            // Before iOS 27, TextKit gets the heights of lines with several sizes on them wrong. The plan doesn't.
            guard #available(iOS 27, *) else { continue }
            for line in set {
                #expect(abs(line.rect.height - line.fragment.typographicBounds.height) < 0.01, "\(width) wide, \(line.text)")
            }
        }
    }
}
