import Testing
import UIKit
@testable import Circumflex

/// What hangs outside a column is judged from where the ink is, with the punctuation showing and without it.
@Suite("Hanging punctuation")
struct HangingPunctuationTests {
    enum Language: String, CaseIterable {
        case english, hebrew

        /// The marks in it are all small ones, which hang outside altogether.
        var text: String {
            let sentences = switch self {
            case .english: "“So it is,” he said, “when it is,” and it was, so they say. “It is.” ‘But,’ she said, ‘no. It is.’ "
            case .hebrew: "“שלום,” אמר הוא, “זה נכון,” וכך היה, או כך הם אומרים. “זה נכון.” ‘לא,’ אמרה היא, ‘זה היה.’ "
            }
            return String(repeating: sentences, count: 5).trimmingCharacters(in: .whitespaces)
        }
    }

    /// A paragraph in a column with a margin on either side of it.
    private struct Proof {
        static let column = CGRect(x: 30, y: 0, width: 163, height: 700)
        let lines: [LineFlow]
        /// The ink of everything, and of nothing but the letters.
        let all: Ink, letters: Ink

        init(_ language: Language, _ alignment: NSTextAlignment, _ wrapping: TextWrapping) {
            let text = NSMutableAttributedString(attributedString: Sample.text(language.text) { $0.alignment = alignment })
            func page() -> PageLayout {
                PageLayout(size: CGSize(width: 223, height: 700), items: [.text(id: "a", frame: Self.column)],
                           stories: [PageStory(id: "a", text: text, frames: ["a"], wrapping: wrapping)])
            }
            let flow = PageComposer().compose(page())
            (lines, all) = (flow.stories[0].lines, Ink.text(of: page(), flow))
            for (offset, character) in text.string.utf16.enumerated()
            where UnicodeScalar(character).map(CharacterSet.punctuationCharacters.contains) ?? false {
                text.addAttribute(.foregroundColor, value: UIColor.clear, range: NSRange(location: offset, length: 1))
            }
            letters = Ink.text(of: page(), PageComposer().compose(page()))
        }

        /// How far the ink on a line is inside the column on the left and on the right.
        func margins(of line: LineFlow, in ink: Ink) -> (left: CGFloat, right: CGFloat)? {
            let area = CGRect(x: 0, y: line.rect.minY + 1, width: 223, height: line.rect.height - 2)
            return ink.bounds(in: area).map { ($0.minX - Self.column.minX, Self.column.maxX - $0.maxX) }
        }
    }

    @Test("Punctuation hangs outside, nothing else does, and the letters line up with the edge", arguments: Language.allCases,
          [NSTextAlignment.left, .center, .right, .justified])
    func edges(language: Language, alignment: NSTextAlignment) throws {
        for mode in [TextWrapping.Mode.standard, .balanced, .optimal] {
            let proof = Proof(language, alignment, TextWrapping(mode, hangsPunctuation: true))
            let plain = Proof(language, alignment, TextWrapping(mode))
            #expect(proof.lines.count > 12)
            var outside = (left: 0, right: 0)
            for (number, line) in proof.lines.enumerated() {
                let all = try #require(proof.margins(of: line, in: proof.all))
                let letters = try #require(proof.margins(of: line, in: proof.letters)), isLast = number == proof.lines.count - 1
                if all.left < -1.5 { outside.left += 1 }
                if all.right < -1.5 { outside.right += 1 }
                #expect(letters.left > -1 && letters.right > -1, "\(mode): the letters of “\(line.text)” are outside")
                // Letters have a little space around them, and no two have the same.
                let isJustified = alignment == .justified && !isLast
                if isJustified || alignment == .left || alignment == .justified && language == .english {
                    #expect(letters.left < 2, "\(mode): “\(line.text)” starts \(letters.left) inside the edge")
                }
                if isJustified || alignment == .right || alignment == .justified && language == .hebrew {
                    #expect(letters.right < 2, "\(mode): “\(line.text)” ends \(letters.right) inside the edge")
                }
                if alignment == .center {
                    #expect(abs(letters.left - letters.right) < 2.5, "\(mode): “\(line.text)” isn't centered: \(letters)")
                }
            }
            if alignment == .left || alignment == .justified { #expect(outside.left > 0, "\(mode)") }
            if alignment == .right || alignment == .justified { #expect(outside.right > 0, "\(mode)") }
            for line in plain.lines {
                let margins = try #require(plain.margins(of: line, in: plain.all))
                #expect(margins.left > -1 && margins.right > -1, "\(mode): “\(line.text)” isn't meant to hang")
            }
        }
    }

    @Test("Larger marks hang in part, and one that's all there is on a line doesn't", arguments: [
        ("Hill—", 0.35 as CGFloat), ("Hill;", 0.5), ("Hill:", 0.5), ("Hill.", 1), ("Hill?", 0), ("Hill)", 0), (".", 0), ("”", 0),
    ])
    func share(string: String, share: CGFloat) throws {
        let text = Sample.text(string) { $0.alignment = .right }, mark = Sample.text(String(string.suffix(1))).size().width
        let page = PageLayout(size: CGSize(width: 100, height: 40),
                              items: [.text(id: "a", frame: CGRect(x: 0, y: 0, width: 80, height: 40))],
                              stories: [PageStory(id: "a", text: text, frames: ["a"],
                                                  wrapping: TextWrapping(hangsPunctuation: true))])
        let line = try #require(PageComposer().compose(page).stories[0].lines.first)
        #expect(abs(line.rect.maxX - 80 - share * mark) < 0.1, "\(line.rect.maxX - 80) of \(mark) hangs")
    }
}
