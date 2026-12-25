import CoreText
import Testing
import UIKit
@testable import Circumflex

@Suite("Hyphenation")
struct HyphenationTests {
    /// Long words in languages that divide them by different rules.
    static let words = [
        ("en-US", ["typographical", "responsibilities", "extraordinary", "photographer"]),
        ("en-GB", ["typographical", "responsibilities"]),
        ("de", ["Silbentrennungsregeln", "Donaudampfschiff", "Rechtschreibung"]),
        ("fr", ["typographique", "extraordinairement"]),
        ("es", ["responsabilidad", "extraordinario"]),
        ("it", ["responsabilità", "tipografico"]),
        ("nl", ["verantwoordelijkheid", "lettertypen"]),
    ]

    /// Where Core Foundation would divide a word, if there are at least two letters before it and three after.
    private static func places(in word: String, _ language: String) -> [Int] {
        let length = word.utf16.count, locale = Locale(identifier: language) as CFLocale
        return (2...(length - 3)).filter {
            CFStringGetHyphenationLocationBeforeIndex(word as CFString, $0 + 1, CFRange(location: 0, length: length), 0, locale,
                                                      nil) == $0
        }
    }

    @Test("A word is divided in every place that its own language has, as soon as there's room for the part before and a hyphen",
          arguments: words)
    func places(language: String, words: [String]) throws {
        for word in words {
            let places = Self.places(in: word, language)
            try #require(!places.isEmpty, "\(word)")
            for name in ["Georgia", "HelveticaNeue", "HoeflerText-Regular"] {
                let font = UIFont(name: name, size: 15)!
                let text = NSMutableAttributedString(attributedString: Sample.text(word, font: font))
                text.addAttribute(.languageIdentifier, value: language, range: NSRange(location: 0, length: text.length))
                func width(_ string: some StringProtocol) -> CGFloat {
                    Sample.text(String(string), font: font).size().width
                }
                // How wide each part of the word is with a hyphen, and the whole word without one.
                let widths = places.map { width(word.prefix($0) + "\u{2010}") } + [width(word)]
                for (index, place) in places.enumerated() {
                    // There's room for this part of the word, and hardly any more than that, or almost enough for the next.
                    // When a hyphen is kerned, TextKit may want room for it as if it weren't.
                    let enough = max(widths[index], width(word.prefix(place)) + width("\u{2010}"))
                    for room in [enough + 0.1, widths[index + 1] - 0.1] {
                        let page = PageLayout(size: CGSize(width: room, height: 200),
                                              items: [.text(id: "a", frame: CGRect(x: 0, y: 0, width: room, height: 200))],
                                              stories: [PageStory(id: "a", text: text, frames: ["a"],
                                                                  wrapping: TextWrapping(hyphenates: true))])
                        let line = try #require(PageComposer().compose(page).stories[0].lines.first)
                        #expect(line.range.length == place && line.endsInHyphen, "\(line.text) in \(name), \(room) wide")
                        #expect(line.rect.maxX < room + 0.05, "\(line.text) in \(name)")
                    }
                }
            }
        }
    }

    /// If TextKit doesn't think of a place, or takes another hyphen to be wider, it ends the line somewhere else.
    ///
    /// In some fonts, letters that are kerned are further apart when there's a ligature somewhere near.
    @Test("TextKit has the same places, and needs as much room for each, in every font there is",
          arguments: [0, 1.1] as [CGFloat])
    func agreement(kern: CGFloat) {
        for name in UIFont.familyNames.sorted().flatMap(UIFont.fontNames(forFamilyName:)) {
            let text = NSMutableAttributedString(attributedString: Sample.text(
                "a typographer’s responsibilities, fluffy", font: UIFont(name: name, size: 15.5)!))
            if kern > 0 { text.addAttribute(.kern, value: kern, range: NSRange(location: 0, length: text.length)) }
            let metrics = Paragraph(text, at: 0, wrapping: TextWrapping(hyphenates: true)).metrics, line = metrics.line(from: 0)
            let points = [1, 2].flatMap { metrics.hyphenPoints(inWord: $0, on: line, byRule: true) }
            #expect(points.count > 5, "\(name)")
            for point in points {
                func end(_ more: CGFloat) -> Int {
                    PlainTextKit.firstEnd(of: metrics.text, width: metrics.width(of: line, to: .hyphen(point)) + more)
                }
                #expect(end(point.slack + 0.02) == point.offset, "\(name), \(point.offset): there's too little room")
                // Kerned letters may need less than they're given, and before iOS 26 those of a few fonts do too. That only makes
                // a line end sooner than it had to.
                if #available(iOS 26, *), kern == 0 {
                    #expect(end(-0.2) < point.offset, "\(name), \(point.offset): there's more room than it takes")
                }
            }
        }
    }

    @Test("In ragged text a word is only divided if its line would be very short without",
          arguments: [NSTextAlignment.left, .right])
    func sparingly(alignment: NSTextAlignment) {
        var hyphens = 0
        for seed in 0..<40 {
            let copy = RandomCopy(seed: seed, .init(words: 60...90, width: 200...320, hasPictures: false, hasMixedSizes: false,
                                                    hasSpacing: false, alignments: [alignment]))
            let planner = copy.planner(TextWrapping(hyphenates: true)), metrics = planner.metrics
            let column = planner.strip.columns[0].rect.width
            for fragment in planner.plan(at: .init(y: 0)).fragments where fragment.endsInHyphen {
                hyphens += 1
                let start = metrics.line(from: fragment.range.lowerBound)
                let word = metrics.breaks.firstIndex(after: fragment.range.upperBound)
                // It's also worth a hyphen not to have a single word on a line.
                guard word > start.next + 1 else { continue }
                let room = column - (start.offset == 0 ? metrics.style.firstLineHeadIndent : 0)
                #expect(room - metrics.width(of: start, to: .word(word - 1)) > 2.5 * metrics.em, "\(copy), \(fragment.range)")
            }
        }
        #expect(hyphens > 20, "\(hyphens) hyphens")
    }

    /// In a very narrow column there may be no other way, or none that isn't worse.
    @Test("A third line in a row isn't given a hyphen", arguments: [TextWrapping.Mode.standard, .balanced, .optimal],
          [NSTextAlignment.left, .justified])
    func ladders(mode: TextWrapping.Mode, alignment: NSTextAlignment) {
        var pairs = 0
        for seed in 0..<60 {
            let copy = RandomCopy(seed: seed, .init(words: 40...90, width: 150...320, hasPictures: false, hasMixedSizes: false,
                                                    alignments: [alignment]))
            let planner = copy.planner(TextWrapping(mode, hyphenates: true)), metrics = planner.metrics
            guard planner.strip.columns[0].rect.width > 14 * metrics.em else { continue }
            var row = 0
            for fragment in planner.plan(at: .init(y: 0)).fragments {
                let hasHyphen = metrics.text.string.utf16.prefix(fragment.range.upperBound).last == 0x2D
                row = fragment.endsInHyphen || hasHyphen ? row + 1 : 0
                pairs += row == 2 ? 1 : 0
                #expect(row < 3 || !fragment.endsInHyphen, "\(copy), \(fragment.range)")
            }
        }
        // The other modes can often avoid having two.
        #expect(pairs > 0 || mode != .standard, "There are never even two in a row, so this shows nothing")
    }
}
