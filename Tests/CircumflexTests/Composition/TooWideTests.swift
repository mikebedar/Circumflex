import Testing
import UIKit
@testable import Circumflex

@Suite("Text that's wider than its column")
struct TooWideTests {
    @Test("None of it goes missing from a column that any one of its letters fits in", arguments: LinePlannerTests.ways)
    func letters(wrapping: TextWrapping) {
        let string = "See https://www.example.com/articles/2026/12/typography for WWW, and then read on."
        let widest = string.map { String($0).size(withAttributes: [.font: Sample.georgia]).width }.max() ?? 0
        for (tracking, alignment) in [(0.3, NSTextAlignment.natural), (0.3, .justified), (2, .natural), (2, .justified)] {
            let text = NSMutableAttributedString(attributedString: Sample.text(string) { $0.alignment = alignment })
            text.addAttribute(.tracking, value: tracking, range: NSRange(location: 0, length: text.length))
            for width in stride(from: widest + 0.1, to: 150, by: 4.7) {
                let page = PageLayout.filled(with: text, width: width, height: 5000, wrapping: wrapping)
                #expect(!PageComposer().compose(page).stories[0].isOverset, "\(width) wide, tracked by \(tracking)")
            }
        }
    }

    /// A sequence of genes is like that. The rules of a language would find thousands of places for hyphens in it.
    @Test("A word that never ends is broken where it has to be, without hyphens, and that takes no time to speak of",
          .timeLimit(.minutes(1)), arguments: TextWrapping.Mode.allCases)
    func endless(mode: TextWrapping.Mode) {
        var chance = Chance(1)
        let syllables = (0..<8000).map { _ in chance.pick(["ba", "de", "li", "mo", "ne", "ri", "ta", "vo"]) }
        let string = "It reads " + syllables.joined() + ", and so on."
        for alignment in [NSTextAlignment.natural, .justified] {
            let text = Sample.text(string) { $0.alignment = alignment }
            let page = PageLayout.filled(with: text, width: 220, height: 100_000,
                                         wrapping: TextWrapping(mode, hyphenates: true, hangsPunctuation: true))
            let story = PageComposer().compose(page).stories[0]
            #expect(!story.isOverset)
            #expect(story.lines.map(\.text).joined() == string)
            #expect(story.lines.allSatisfy { !$0.endsInHyphen })
        }
    }

    @Test("A picture has a line to itself, clear of everything on the page, and sticks out where that ends",
          arguments: TextWrapping.Mode.allCases, [false, true])
    func picture(mode: TextWrapping.Mode, isHebrew: Bool) throws {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 40)).image { _ in }
        let words = isHebrew ? "שלום עולם זה ספר על אותיות ומילים שנכתב בידי אדם אחד"
            : "Words to go before it, and to go after it as well"
        for alignment in [NSTextAlignment.natural, .justified, .center, .right, .left] {
            let text = NSMutableAttributedString(attributedString: Sample.text(words + " ") { $0.alignment = alignment })
            text.append(NSAttributedString(attachment: NSTextAttachment(image: image)))
            text.append(Sample.text(" " + words))
            let page = PageLayout.filled(with: text, width: 300, height: 600, wrapping: TextWrapping(mode), under: [
                .picture(id: "p", image: UIImage(), frame: CGRect(x: 120, y: 10, width: 60, height: 90),
                         runaround: Runaround(.box, outset: 0)),
            ])
            let story = PageComposer().compose(page).stories[0], lines = story.lines
            #expect(!story.isOverset)
            let index = try #require(lines.firstIndex { $0.text.contains("\u{FFFC}") }), line = lines[index]
            #expect(line.text.trimmingCharacters(in: .whitespaces) == "\u{FFFC}")
            #expect(line.rect.minY > 100 - 0.05 && line.rect.height >= 40)
            #expect(abs(line.rect.minX - (isHebrew ? -20 : 0)) < 0.05 && abs(line.rect.width - 320) < 0.05, "\(line.rect)")
            #expect(try #require(lines.dropFirst(index + 1).first).rect.minY > line.rect.maxY - 0.05)
        }
    }
}
