import Testing
import UIKit
@testable import Circumflex

/// Core Text measures, and TextKit sets. What the one says has to be true of the other.
@Suite("Measuring paragraphs")
struct ParagraphMetricsTests {
    private static let hair: CGFloat = 0.02

    /// Sets the text in columns that are a hair wider, and a hair narrower, than each part of its first line was measured to be.
    /// In one it has to fit, and in the other it can't.
    private static func compare(_ text: NSAttributedString, _ comment: String = "") {
        let metrics = Paragraph(text, at: 0, wrapping: .standard).metrics, line = metrics.line(from: 0)
        for (index, end) in metrics.breaks[...metrics.stop(after: 0)].enumerated().dropLast().prefix(40) {
            let width = metrics.width(of: line, to: .word(index))
            let words = "\(comment)“\(metrics.text.string.prefix(end))” is \(width) wide"
            #expect(PlainTextKit.firstEnd(of: metrics.text, width: width + hair) >= end, "\(words), and TextKit needs more")
            // There's always one character on a line, whether or not it fits.
            guard end > 2 else { continue }
            #expect(PlainTextKit.firstEnd(of: metrics.text, width: width - hair) < end, "\(words), and TextKit needs less")
        }
    }

    /// Left to itself, TextKit doesn't fill the lines of justified text, so it can't be asked like this how much fits.
    @Test("A line is as wide as TextKit makes it, whatever's on it",
          arguments: AgreementTests.specimens.filter { !$0.name.hasSuffix("justified") })
    func lines(specimen: AgreementTests.Specimen) { Self.compare(specimen.text()) }

    @Test("A line is as wide as TextKit makes it in fonts of every kind")
    func fonts() {
        let names = UIFont.familyNames.sorted().flatMap(UIFont.fontNames(forFamilyName:))
        for name in stride(from: 0, to: names.count, by: 7).map({ names[$0] }) {
            Self.compare(Sample.text("To AVAST! fluffy “office” Ye, 1,234.50 well-known", font: UIFont(name: name, size: 15.5)!),
                         "\(name): ")
        }
    }

    @Test("Letters that are moved apart or together take up as much of a line as they do for TextKit, wherever that starts")
    func tracking() {
        for seed in 0..<60 {
            var chance = Chance(seed)
            let text = NSMutableAttributedString(attributedString: Sample.text("To set a line of type by hand, I need a stick."))
            for _ in 0..<chance.count(1...3) {
                let start = chance.count(0...20), length = chance.count(1...(text.length - start))
                text.addAttribute(.tracking, value: chance.number(-0.5...2), range: NSRange(location: start, length: length))
            }
            Self.compare(text, "seed \(seed): ")
        }
    }

    @Test("Korean is only broken between words if its style says so", arguments: [false, true])
    func korean(keepsWords: Bool) {
        let string = "안녕하세요 세계 이것은 조판 시험을 위한 문장입니다 그림 둘레로 글자가 흐르는지 확인합니다 여러 줄에 걸쳐서 이어집니다"
        let text = Sample.text(string, font: .systemFont(ofSize: 17)) {
            $0.lineBreakStrategy = keepsWords ? .hangulWordPriority : []
        }
        // In the narrowest of these, words have to be broken all the same.
        for width in stride(from: 40, to: 300, by: 7.3) as StrideTo<CGFloat> {
            let lines = PageComposer().compose(.filled(with: text, width: width, height: 2000)).stories[0].lines
            let plain = PlainTextKit.lines(of: text, width: width)
            #expect(lines.map(\.range) == plain.map(\.line.characterRange), "\(width) wide")
        }
    }

    @Test("A paragraph runs the way that the first letter outside an isolate does, if its style doesn't say", arguments: [
        ("Plain English", false), ("היא שפת תכנות", true), ("Swift היא שפת תכנות", false), ("“היא” שפת Swift", true),
        ("123 היא שפת", true), ("123", false), ("", false), ("• שלום", true), ("😀 שלום", true), ("\u{FFFC} שלום", true),
        // Marks that can't be seen count as letters.
        ("\u{200F}Swift", true), ("\u{061C}Swift", true), ("\u{200E}שלום", false), ("\u{202B}Swift\u{202C}", false),
        ("\u{2068}Swift\u{2069} היא שפת", true), ("\u{2067}שלום\u{2069} Swift", false),
        ("\u{2068}a\u{2067}ב\u{2069}c\u{2069} שלום", true), ("\u{2067}שלום\u{2069}", false),
        ("\u{2067}שלום Swift", false), ("\u{2069}שלום", true),
    ])
    func direction(string: String, isRightToLeft: Bool) {
        let style = NSMutableParagraphStyle()
        #expect(ParagraphMetrics.isRightToLeft(string, style: style) == isRightToLeft)
        style.baseWritingDirection = .leftToRight
        #expect(!ParagraphMetrics.isRightToLeft(string, style: style))
        style.baseWritingDirection = .rightToLeft
        #expect(ParagraphMetrics.isRightToLeft(string, style: style))
    }

    @Test("Each part of a word with soft hyphens is as wide as TextKit makes it, with its hyphen",
          arguments: ["Georgia", "HelveticaNeue", "HoeflerText-Regular", "Baskerville", "Avenir-Book"], [0, 1.2] as [CGFloat])
    func softHyphens(font: String, tracking: CGFloat) {
        let text = NSMutableAttributedString(attributedString: Sample.text(
            "an in\u{AD}com\u{AD}pre\u{AD}hen\u{AD}si\u{AD}ble tra\u{AD}vel\u{AD}ler", font: UIFont(name: font, size: 17)!))
        text.addAttribute(.tracking, value: tracking, range: NSRange(location: 0, length: text.length))
        let metrics = Paragraph(text, at: 0, wrapping: .standard).metrics, line = metrics.line(from: 0)
        let points = [1, 2].flatMap { metrics.hyphenPoints(inWord: $0, on: line, byRule: false) }
        #expect(points.count == 7)
        for point in points {
            let width = metrics.width(of: line, to: .hyphen(point))
            #expect(PlainTextKit.firstEnd(of: metrics.text, width: width + Self.hair) == point.offset, "\(point.offset)")
            #expect(PlainTextKit.firstEnd(of: metrics.text, width: width - Self.hair) < point.offset, "\(point.offset)")
        }
    }
}
