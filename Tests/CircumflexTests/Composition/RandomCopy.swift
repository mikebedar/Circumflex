import UIKit
@testable import Circumflex

/// A paragraph and somewhere to put it, made up from a seed. The same seed always makes the same ones.
struct RandomCopy: CustomStringConvertible {
    let seed: Int
    let text: NSAttributedString
    /// The text frame, and the pictures in front of it.
    let frame: PageItem
    let pictures: [PageItem]
    var description: String { "seed \(seed)" }

    /// What's different about the paragraphs.
    struct Kind {
        var words = 3...70
        var width: ClosedRange<CGFloat> = 60...420
        var height: ClosedRange<CGFloat> = 900...900
        var hasPictures = true
        /// What the pictures are cut out by, if they're not just boxes. Text may have to stay inside one.
        var outlines: [UnitPath] = []
        var hasMixedSizes = true
        /// Whether some of it has its letters moved apart, or together.
        var hasSpacing = true
        var alignments: [NSTextAlignment] = [.left, .justified, .center, .right, .natural]
        var isHebrew = false
    }

    static let vocabulary = """
        a I of to in it is as we be on or by so the and but for not you all any can had her was one our out day get has him \
        his how man new now old see two way who boy did its let put say she too use that with have this will your from they \
        know want \
        been good much some time very when come here just like long make many more only over such take than them well were \
        compositor typography paragraph hyphenation justified incomprehensibilities extraordinary well-known “Quotes,” \
        dashes—even office fluffy AVAST! (parenthetical) 1,234.50 semicolon; question? magazine photography clipping pictures \
        columns balanced headline typesetter character language beautiful necessary keepsakes, silhouette portraits everything
        """.split(separator: " ").map(String.init)
    static let hebrew = """
        של את זה הוא לא עם על כל גם או אם כי מה יש אין רק עוד אבל היה הזמן ספר דפוס אותיות שורה עמוד תמונה טקסט מילים \
        “ציטוט,” ארוכה קצרה מודפסת מעוצבת היסטוריה טיפוגרפיה אוניברסיטאות פסיכולוגיים אינטרנציונלי בית־ספר 1,234.50 \
        שאלה? נקודה.
        """.split(separator: " ").map(String.init)
    static let fonts = ["Georgia", "HelveticaNeue", "Baskerville", "TimesNewRomanPSMT", "Avenir-Book", "HoeflerText-Regular",
                        "Palatino-Roman", "Courier"]

    init(seed: Int, _ kind: Kind = Kind()) {
        self.seed = seed
        var chance = Chance(seed)
        let vocabulary = kind.isHebrew ? Self.hebrew : Self.vocabulary
        let size = chance.number(9...26), font = UIFont(name: chance.pick(Self.fonts), size: size)!
        let words = (0..<chance.count(kind.words)).map { _ in chance.pick(vocabulary) }
        let text = NSMutableAttributedString(attributedString: Sample.text(words.joined(separator: " ") + ".", font: font) {
            $0.alignment = chance.pick(kind.alignments)
            $0.firstLineHeadIndent = chance.happens(0.3) ? 12 : 0
            $0.lineSpacing = chance.happens(0.3) ? 3 : 0
        })
        if kind.hasMixedSizes, chance.happens(0.25) {
            for _ in 0..<chance.count(1...5) {
                let start = chance.count(0...(text.length - 2)), length = min(text.length - start, chance.count(1...20))
                text.addAttribute(.font, value: font.withSize(size * chance.number(0.6...1.8)),
                                  range: NSRange(location: start, length: length))
            }
        }
        if kind.hasSpacing, chance.happens(0.3) {
            let start = chance.happens(0.5) ? 0 : chance.count(0...(text.length - 2))
            text.addAttribute(chance.pick([.tracking, .kern]), value: chance.number(-0.5...1.5),
                              range: NSRange(location: start, length: chance.count(1...(text.length - start))))
        }
        self.text = text

        let box = CGRect(x: 0, y: 0, width: chance.number(kind.width), height: chance.number(kind.height))
        frame = PageItem.text(id: "a", frame: box, columns: chance.count(1...2), gutter: 10)
        var pictures: [PageItem] = []
        if kind.hasPictures, chance.happens(0.6) || !kind.outlines.isEmpty {
            for number in 0..<chance.count(1...(kind.outlines.isEmpty ? 4 : 2)) {
                var frame = CGRect(x: chance.number(-20...box.width), y: chance.number(-20...250),
                                   width: chance.number(10...150), height: chance.number(10...150))
                var picture = PageItem.Picture(UIImage())
                var runaround = Runaround(.box, outset: 0, minimumTextWidth: chance.number(0...40))
                if !kind.outlines.isEmpty {
                    frame.size = CGSize(width: chance.number(60...300), height: chance.number(60...300))
                    picture = PageItem.Picture(Artwork.photograph.image, scaling: .stretch,
                                               clippingPath: .path(chance.pick(kind.outlines)))
                    runaround.shape = .clippingPath
                    runaround.outset = Edges(chance.number(0...10))
                    runaround.ignoresHoles = chance.happens(0.5)
                    runaround.isInverted = number == 0 && chance.happens(0.2)
                }
                pictures.append(PageItem(id: "\(number)", frame: frame, runaround: runaround, content: .picture(picture)))
            }
        }
        self.pictures = pictures
    }

    var strip: GalleyStrip { strip(with: pictures) }

    /// Where the text goes, with these pictures in front of it.
    func strip(with pictures: [PageItem]) -> GalleyStrip {
        let contours = ContourCache(), obstacles = pictures.compactMap { Obstacle($0, over: frame, contours: contours) }
        return GalleyStrip(frames: [FlowFrame(id: "a", size: frame.frame.size, textFrame: frame.textFrame!,
                                              obstacles: obstacles)])
    }

    func planner(_ wrapping: TextWrapping) -> LinePlanner {
        let paragraph = Paragraph(text, at: 0, wrapping: wrapping)
        return LinePlanner(metrics: paragraph.metrics, wrapping: paragraph.wrapping, strip: strip)
    }

    func page(_ wrapping: TextWrapping) -> PageLayout {
        PageLayout(size: frame.frame.size, items: [frame] + pictures,
                   stories: [PageStory(id: "a", text: text, frames: ["a"], wrapping: wrapping)])
    }
}

/// Numbers that look random and are the same every time.
struct Chance: RandomNumberGenerator {
    private var state: UInt64

    init(_ seed: Int) { state = UInt64(truncatingIfNeeded: seed) &* 0x9E37_79B9_7F4A_7C15 &+ 0xBF58_476D_1CE4_E5B9 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var bits = state
        bits = (bits ^ (bits >> 30)) &* 0xBF58_476D_1CE4_E5B9
        bits = (bits ^ (bits >> 27)) &* 0x94D0_49BB_1331_11EB
        return bits ^ (bits >> 31)
    }

    mutating func count(_ range: ClosedRange<Int>) -> Int { Int.random(in: range, using: &self) }
    mutating func number(_ range: ClosedRange<CGFloat>) -> CGFloat { CGFloat.random(in: range, using: &self) }
    mutating func happens(_ share: Double) -> Bool { Double.random(in: 0..<1, using: &self) < share }
    mutating func pick<T>(_ list: [T]) -> T { list[count(0...(list.count - 1))] }
}
