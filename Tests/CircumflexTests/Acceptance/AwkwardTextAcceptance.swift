import Testing
import UIKit
@testable import Circumflex

@Suite("Awkward text")
struct AwkwardTextAcceptance {
    // MARK: Any text at all

    @Test("Text of every kind keeps to the rules in columns with a picture in the way, however it's wrapped",
          arguments: Copy.Kind.allCases, TextWrapping.Mode.allCases)
    func everyKind(kind: Copy.Kind, mode: TextWrapping.Mode) {
        let text = Copy([.init(kind, 70, seed: 5), .init(.english, 9), .init(kind, 25, seed: 6)]).text
        let star = PageItem.picture(id: "picture", image: Artwork.photograph.image,
                                    frame: CGRect(x: 120, y: 60, width: 170, height: 150), scaling: .stretch,
                                    clippingPath: .path(.star), runaround: Runaround(.clippingPath, outset: 6))
        for wrapping in [TextWrapping(mode), TextWrapping(mode, hyphenates: true, hangsPunctuation: true)] {
            proofread(.filled(with: text, width: 420, height: 330, PageItem.TextFrame(columns: 2), wrapping: wrapping,
                              under: [star]),
                      wrapping.code)
        }
    }

    @Test("Every newline ends a line, and there's none where there's no text", arguments: [
        ("", []), ("\n", ["\n"]), ("\n\n\n", ["\n", "\n", "\n"]), ("One\n", ["One\n"]), ("One\n\n", ["One\n", "\n"]),
        ("\nOne", ["\n", "One"]), ("One\r\nTwo\rThree\u{2029}Four", ["One\r\n", "Two\r", "Three\u{2029}", "Four"]),
        (" ", [" "]), ("   \n ", ["   \n", " "]),
    ] as [(String, [String])])
    func newlines(string: String, lines: [String]) {
        let flow = proofread(.filled(with: Sample.text(string), width: 200, height: 200))
        #expect(flow.stories[0].lines.map(\.text) == lines && !flow.stories[0].isOverset)
    }

    @Test("A story with nowhere to go is overset, all of it")
    func noFrames() {
        let text = Copy.english(50).text, whole = NSRange(location: 0, length: text.length)
        var page = PageLayout.filled(with: text, width: 200, height: 400)
        page.stories.append(PageStory(id: "nowhere", text: text, frames: []))
        page.stories.append(PageStory(id: "empty", text: NSAttributedString(), frames: []))
        #expect(proofread(page).stories.map(\.oversetRange) == [nil, whole, nil])
        page.remove("text")
        #expect(proofread(page).stories.map(\.oversetRange) == [whole, whole, nil])
        #expect(PageComposer().compose(PageLayout(size: .zero)).stories.isEmpty)
    }

    @Test("A box that's been dragged inside out is still the same box, whether there's text in it or a picture",
          arguments: [CGSize(width: -260, height: 200), CGSize(width: 260, height: -200), CGSize(width: -260, height: -200)])
    func insideOut(size: CGSize) {
        func page(_ change: (CGRect) -> CGRect) -> PageLayout {
            let origin = CGPoint(x: 300, y: 300), half = CGSize(width: size.width / 2, height: size.height / 2)
            return PageLayout(size: CGSize(width: 600, height: 600), items: [
                .text(id: "text", frame: change(CGRect(origin: origin, size: size)), rotation: .radians(0.3), columns: 2,
                      insets: Edges(top: 1, left: 8, bottom: 3, right: 0)),
                .picture(id: "picture", image: Artwork.disc.image,
                         frame: change(CGRect(origin: origin, size: half)), rotation: .radians(0.1), clippingPath: .path(.star)),
            ], stories: [PageStory(id: "story", text: Copy.english(200).text, frames: ["text"])])
        }
        let flow = proofread(page { $0 })
        #expect(flow.stories[0].lines.count > 12)
        #expect(flow.differences(from: PageComposer().compose(page { $0.standardized })).isEmpty)
    }

    @Test("A single word of thousands of letters fills one column after another", arguments: TextWrapping.Mode.allCases)
    func enormousWord(mode: TextWrapping.Mode) {
        let word = String(repeating: "Supercalifragilistic", count: 100)
        let page = PageLayout.filled(with: Sample.text(word), width: 400, height: 700, PageItem.TextFrame(columns: 3),
                                     wrapping: TextWrapping(mode))
        let story = proofread(page).stories[0]
        #expect(!story.isOverset && story.frames[0].columns.allSatisfy { !$0.lines.isEmpty })
        // The widest letter, a capital S, is 7.8 wide.
        #expect(story.lines.dropLast().allSatisfy { $0.rect.width > story.frames[0].columns[0].rect.width - 13 })
    }

    @Test("A very long story shows as much as there's room for, and the rest of it is overset")
    func veryLong() {
        let text = Copy.english(12_000, paragraphs: 150).text
        let story = proofread(.filled(with: text, width: 700, height: 900, PageItem.TextFrame(columns: 4))).stories[0]
        #expect(story.isOverset && story.lines.count > 4 * 50 && NSMaxRange(story.oversetRange!) == text.length)
    }

    // MARK: Line separators

    @Test("What follows a line separator is overset when there's no room for it, and never just gone",
          arguments: ["\u{2028}", "\u{0B}", "\u{0C}", "\u{85}"])
    func separatorAtTheFoot(separator: String) {
        let text = Sample.text(["One.", "Two.", "Three"].joined(separator: separator))
        let story = proofread(.filled(with: text, width: 200, height: 36)).stories[0]
        #expect(story.lines.map(\.text) == ["One.\(separator)", "Two.\(separator)"])
        #expect(story.oversetRange == NSRange(location: 10, length: 5))
    }

    @Test("An empty line takes up a line, at the foot of a column as anywhere else", arguments: [36, 52, 400])
    func emptyLine(height: CGFloat) {
        let flow = proofread(.filled(with: Sample.text("One.\u{2028}\u{2028}Two."), width: 200, height: height))
        #expect(flow.stories[0].lines.prefix(2).map(\.text) == ["One.\u{2028}", "\u{2028}"])
    }

    // MARK: Words that don't fit

    /// The danger is where the next letter almost fits, because then the plan and TextKit may not agree on whether it does.
    @Test("A word that's broken goes on on the very next line, however nearly one more letter fits",
          arguments: [-0.03, -0.02, -0.01, 0, 0.01])
    func brokenWord(short: CGFloat) {
        let word = "Typographically", text = Sample.text(word + " set")
        let manuscript = Manuscript(PageStory(text: text, frames: []))
        for letters in 2..<word.count {
            let width = manuscript.width(NSRange(location: 0, length: letters)) + short
            proofread(.filled(with: text, width: width, height: 400), "\(width) wide, which \(letters) letters nearly fill")
        }
    }

    /// Where words end that have no spaces between them is something TextKit works out from all the text there is, and what's left
    /// of a broken one it takes for words of its own. That's why these are longer than they'd need to be.
    @Test("What's left of a broken word fills its lines too, in scripts that have no spaces between words", arguments: [
        Copy([.init(.thai, 93, seed: 766)]).text.string, "မြန်မာဘာသာစာအုပ်", "ຫນັງສືພິມພາສາລາວ", "សៀវភៅភាសាខ្មែរ",
    ])
    func brokenWordWithoutSpaces(string: String) {
        let text = Sample.text(string)
        for width in stride(from: CGFloat(16), through: 60, by: 1) {
            proofread(.filled(with: text, width: width, height: 2400), "\(width) wide")
        }
    }

    // MARK: Words of different sizes

    /// Text with one word that's nearly three times as tall as the rest.
    private static func text(_ string: String, tall word: String, _ alignment: NSTextAlignment = .natural) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: Sample.text(string) { $0.alignment = alignment })
        text.addAttribute(.font, value: UIFont(name: "Georgia", size: 40)!, range: (string as NSString).range(of: word))
        return text
    }

    /// In character mode a line can end just before a space, which is where the plan and TextKit are most likely to disagree.
    @Test("A line goes below everything on the line above it, wherever that one ends")
    func tallWordAbove() {
        let text = Self.text("One TALL word on a line and several more after it.", tall: "TALL")
        let manuscript = Manuscript(PageStory(text: text, frames: []))
        for end in 8..<text.length {
            let width = manuscript.width(NSRange(location: 0, length: end)) + 0.5
            proofread(.filled(with: text, width: width, height: 400, wrapping: TextWrapping(.character)),
                      "as wide as the first \(end) characters")
        }
    }

    /// Beside a slope a taller line has less room. A tall word may need more than there is once its line is that tall, and then
    /// it goes on the next one. What's left is an ordinary line, with the room of an ordinary line.
    @Test("A line that a tall word didn't fit on after all follows the outline as closely as any other",
          arguments: [NSTextAlignment.left, .right, .center, .justified])
    func tallWordMovedOn(alignment: NSTextAlignment) {
        let text = Self.text("One two WIDE three four five six seven eight nine ten.", tall: "WIDE", alignment)
        let slope = ClippingPath.path(.polygon([.zero, CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)]))
        let picture = PageItem.picture(id: "slope", image: Artwork.photograph.image,
                                       frame: CGRect(x: 0, y: 0, width: 100, height: 100), scaling: .stretch, clippingPath: slope,
                                       runaround: Runaround(.clippingPath, outset: 0))
        for width in stride(from: CGFloat(160), through: 240, by: 4) {
            proofread(.filled(with: text, width: width, height: 400, under: [picture]), "\(width) wide")
        }
    }

    @Test("Text never goes twice in the same gap, though the gap before it was too narrow for its first letter")
    func gapPassedOver() {
        let text = Self.text("WWW and then some more.", tall: "WWW")
        let gap = Manuscript(PageStory(text: text, frames: [])).width(NSRange(location: 0, length: 3)) + 0.5
        let bars = [30, 40 + gap].map {
            PageItem.text(frame: CGRect(x: $0, y: -10, width: 10, height: 420), runaround: Runaround(.box, outset: 0))
        }
        proofread(.filled(with: text, width: 200 + gap, height: 400, wrapping: TextWrapping(.character), under: bars))
    }

    // MARK: Indents

    /// A positive tail indent is measured from the start of the line, so one written for a wide column may be outside a narrow
    /// one.
    @Test("Indents written for a wide column neither take text out of a narrow one nor leave it without room",
          arguments: [NSTextAlignment.left, .right, .justified, .center], [(0, 0, 130), (60, 40, -40), (10, 50, 5)])
    func narrowColumns(alignment: NSTextAlignment, indents: (first: CGFloat, rest: CGFloat, tail: CGFloat)) {
        let text = Sample.text(Sample.paragraphs(1)) {
            ($0.firstLineHeadIndent, $0.headIndent, $0.tailIndent) = indents
            $0.alignment = alignment
        }
        for width in [20, 60, 100, 140] as [CGFloat] {
            let flow = proofread(.filled(with: text, width: width, height: 6000), "\(width) wide")
            #expect(!flow.stories[0].isOverset)
        }
    }

    // MARK: Hairs

    @Test("Nothing disappears when a word is as wide as its column, give or take a hair", arguments: TextWrapping.Mode.allCases)
    func asWideAsItsColumn(mode: TextWrapping.Mode) {
        let wrappings = [TextWrapping(mode), TextWrapping(mode, hyphenates: true), TextWrapping(mode, hangsPunctuation: true),
                         TextWrapping(mode, hyphenates: true, hangsPunctuation: true)]
        for (string, word) in [("typographical and", "typographical"), ("“typographical,” and", "“typographical,”"),
                               ("No typographical and", "typographical")] {
            let text = Sample.text(string)
            let width = Manuscript(PageStory(text: text, frames: [])).width((string as NSString).range(of: word))
            for wrapping in wrappings {
                let hidden = (-50...50).filter { hair in
                    let page = PageLayout.filled(with: text, width: width + CGFloat(hair) / 1000, height: 200, wrapping: wrapping)
                    return PageComposer().compose(page).stories[0].isOverset
                }
                #expect(hidden.isEmpty, """
                    “\(string)” isn't all there in columns \(hidden) thousandths of a point wider than “\(word)”, \(wrapping.code)
                    """)
            }
        }
    }
}
