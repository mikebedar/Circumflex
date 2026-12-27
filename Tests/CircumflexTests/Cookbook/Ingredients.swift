import Circumflex
import SwiftUI

/// The recipes of `Docs/Cookbook.md`, and what they're made with. All of it has one name around it, so that a recipe can say
/// `story` or `pear` here, as it does in the document.
@MainActor enum Cookbook {
    static let ink = Color(red: 0.13, green: 0.11, blue: 0.10)
    static let faint = Color(red: 0.42, green: 0.38, blue: 0.36)
    static let paper = Color(red: 0.985, green: 0.965, blue: 0.93)
    static let clay = Color(red: 0.69, green: 0.30, blue: 0.13)
    static let ochre = Color(red: 0.87, green: 0.64, blue: 0.29)
    static let sand = Color(red: 0.945, green: 0.89, blue: 0.80)
    static let sea = Color(red: 0.24, green: 0.39, blue: 0.40)
    static let night = Color(red: 0.13, green: 0.22, blue: 0.23)

    static let title = Font.custom("Baskerville", size: 26)
    static let caption = Font.custom("Baskerville-Italic", size: 13)

    /// Text in Baskerville, upright or italic.
    static func text(_ words: String, size: CGFloat = 13, leading: CGFloat? = nil, italic: Bool = false,
                     alignment: NSTextAlignment = .natural, color: Color = ink, indent: CGFloat = 0,
                     spacing: CGFloat = 0) -> AttributedString {
        let whole = NSMutableAttributedString(), paragraphs = words.split(separator: "\n", omittingEmptySubsequences: false)
        for (index, paragraph) in paragraphs.enumerated() {
            let style = NSMutableParagraphStyle()
            style.alignment = alignment
            style.firstLineHeadIndent = index == 0 ? 0 : indent
            style.minimumLineHeight = leading ?? size * 1.3
            style.maximumLineHeight = style.minimumLineHeight
            style.paragraphSpacing = spacing
            whole.append(NSAttributedString(string: paragraph + (index == paragraphs.count - 1 ? "" : "\n"), attributes: [
                .font: UIFont(name: italic ? "Baskerville-Italic" : "Baskerville", size: size)!,
                .foregroundColor: UIColor(color), .paragraphStyle: style,
            ]))
        }
        return AttributedString(whole)
    }
}

// MARK: - Text

extension Cookbook {
    /// From "Walden", by Henry David Thoreau, 1854.
    static let story = text(walden, leading: 17, alignment: .justified, indent: 13)
    static let opening = text("Time is but" + stream, leading: 17, alignment: .justified)
    static let inItalics = text("Time is but" + stream, leading: 17, italic: true, alignment: .justified, color: clay)
    static let withoutItsFirstLetter = text("ime is but" + stream, leading: 17, alignment: .justified)
    static let chapter = text("Where I Lived, and What I Lived For", size: 26, leading: 32)

    static let quotation = text("Our life is frittered away by detail.", size: 30, leading: 35, italic: true, alignment: .center,
                                color: clay)

    /// The beginning of a poem by Emily Dickinson, published in 1890.
    static let poem = text(sunrise, size: 14, leading: 21)
    static let largePoem = text(sunrise, size: 19, leading: 29)
    private static let sunrise = """
        I’ll tell you how the sun rose,—
        A ribbon at a time.
        The steeples swam in amethyst,
        The news like squirrels ran.

        The hills untied their bonnets,
        The bobolinks begun.
        Then I said softly to myself,
        “That must have been the sun!”
        """

    static let headline = text("The Montgolfier Brothers Send a Sheep, a Duck and a Rooster into the Sky", size: 24, leading: 28,
                               spacing: 10)

    /// Text without a font or anything else of its own.
    static let plain = """
        Text without a font of its own takes the one around it. If somebody likes the text on their phone a good deal larger, \
        this gets larger with it.
        """

    /// What an app might answer, first as much of it as there is after a moment, then all of it.
    static let answers = [
        "Pears ripen from the inside out.",
        """
        Pears ripen from the inside out. Press the neck, just below the stem. If it gives a little, the pear is ready.
        """,
    ].map { text($0, size: 18, leading: 27) }

    /// What an app might say about a run, briefly or not.
    static let recaps = [
        "Your longest run since May.",
        "Your longest run since May. You took the hills slowly, and made up for it along the river.",
        """
        Your longest run since May. You took the hills slowly, and made up for it along the river. The last two miles were the \
        fastest of all, and even then your heart never hurried. That’s what all those quiet Sundays were for. Tomorrow is a \
        good day to rest, or to go for a walk if the rain has stopped by then.
        """,
    ].map { text($0, alignment: .center, color: paper) }

    /// The digits of π, all on one line.
    static let digits = text("""
        3.14159265358979323846264338327950288419716939937510582097494459230781640628620899862803482534211706798214808651328230\
        6647093844609550582231725359408128481117450284102701938521105559644622948954930381964428810975665933446128475648233786\
        7831652712019091456485669234603486104543266482133936072602491412737245870066063155881748815209209628292540917153643678\
        9259036001133053054882046652138414695194151160943305727036575959195309218611738193261179310511854807446237996274956735\
        1885752724891227938183011949129833673362440656643086021394946395224737190702179860943702770539217176293176752384674818\
        4676694051320005681271452635608277857713427577896091736371787214684409012249534301465495853710507922796892589235420199\
        5611212902196086403441815981362977477130996051870721134999999837297804995105973173281609631859502445945534690830264252
        """, size: 12, leading: 14, alignment: .center)

    /// What's at the market. The more there is of something, the larger it's written.
    static let harvest: AttributedString = {
        let baskets: [(name: String, count: CGFloat)] = [
            ("figs", 60), ("pears", 100), ("peas", 40), ("limes", 45), ("plums", 85), ("kale", 25), ("sloes", 30),
            ("apples", 95), ("mint", 25), ("quinces", 60), ("beans", 35), ("leeks", 50), ("grapes", 80), ("walnuts", 45),
            ("dill", 25), ("cherries", 70), ("onions", 40), ("chard", 30), ("pumpkins", 95), ("beets", 55), ("medlars", 35),
            ("corn", 65), ("damsons", 45), ("sage", 25), ("melons", 90), ("almonds", 35), ("cress", 30), ("carrots", 60),
            ("peaches", 85), ("garlic", 40), ("rosehips", 30), ("thyme", 25), ("apricots", 75), ("fennel", 45),
            ("currants", 40), ("squash", 70), ("basil", 30), ("chestnuts", 60), ("parsnips", 35), ("olives", 55),
            ("dates", 40), ("turnips", 50), ("hazelnuts", 35), ("nettles", 25), ("lemons", 65), ("rhubarb", 45),
        ]
        let colors = [clay, sea, night, ochre], style = NSMutableParagraphStyle()
        (style.alignment, style.lineHeightMultiple) = (.center, 0.78)
        var words = AttributedString()
        for (index, basket) in baskets.enumerated() {
            words += AttributedString(basket.name.uppercased() + " ", attributes: AttributeContainer([
                .font: UIFont(name: "AvenirNextCondensed-Heavy", size: 8 + basket.count * 0.36)!,
                .foregroundColor: UIColor(colors[index % colors.count]), .paragraphStyle: style,
            ]))
        }
        return words
    }()

    private static let stream = walden.components(separatedBy: "Time is but")[1]
    private static let walden = """
        I went to the woods because I wished to live deliberately, to front only the essential facts of life, and see if I could \
        not learn what it had to teach, and not, when I came to die, discover that I had not lived. I did not wish to live what \
        was not life, living is so dear; nor did I wish to practise resignation, unless it was quite necessary. I wanted to live \
        deep and suck out all the marrow of life, to live so sturdily and Spartan-like as to put to rout all that was not life, \
        to cut a broad swath and shave close, to drive life into a corner, and reduce it to its lowest terms, and, if it proved \
        to be mean, why then to get the whole and genuine meanness of it, and publish its meanness to the world; or if it were \
        sublime, to know it by experience, and be able to give a true account of it in my next excursion.
        Let us spend one day as deliberately as Nature, and not be thrown off the track by every nutshell and mosquito’s wing \
        that falls on the rails. Let us rise early and fast, or break fast, gently and without perturbation; let company come \
        and let company go, let the bells ring and the children cry, determined to make a day of it.
        Time is but the stream I go a-fishing in. I drink at it; but while I drink I see the sandy bottom and detect how shallow \
        it is. Its thin current slides away, but eternity remains. I would drink deeper; fish in the sky, whose bottom is pebbly \
        with stars. I cannot count one. I know not the first letter of the alphabet. I have always been regretting that I was \
        not as wise as the day I was born. The intellect is a cleaver; it discerns and rifts its way into the secret of things. \
        I do not wish to be any more busy with my hands than is necessary. My head is hands and feet. I feel all my best \
        faculties concentrated in it. My instinct tells me that my head is an organ for burrowing, as some creatures use their \
        snout and fore-paws, and with it I would mine and burrow my way through these hills. I think that the richest vein is \
        somewhere hereabouts; so by the divining rod and thin rising vapors I judge; and here I will begin to mine.
        """
}

// MARK: - Pictures

extension Cookbook {
    static let pear = cutOut(CGSize(width: 700, height: 1000), pearShapes)
    /// The same on white paper, with nothing transparent about it.
    static let pearOnWhite = cutOut(CGSize(width: 700, height: 1000), pearShapes, on: .white)
    static let balloon = cutOut(CGSize(width: 400, height: 600), [
        (ink, """
            M 144 448 L 149 448 161 530 156 530 Z M 198 448 L 203 448 203 530 198 530 Z M 251 448 L 256 448 244 530 \
            239 530
            """),
        (ink, "M 152 526 L 248 526 248 580 C 248 588 244 592 236 592 L 164 592 C 156 592 152 588 152 580"),
        (clay, "M 200 6 C 314 6 392 92 392 200 392 312 312 372 262 452 L 138 452 C 88 372 8 312 8 200 8 92 86 6 200 6"),
        (sand, """
            M 200 6 C 284.4 6 342.1 92 342.1 200 342.1 312 282.9 372 245.9 452 L 154.1 452 C 117.1 372 57.9 312 57.9 \
            200 57.9 92 115.6 6 200 6
            """),
        (clay, """
            M 200 6 C 247.9 6 280.6 92 280.6 200 280.6 312 247 372 226 452 L 174 452 C 153 372 119.4 312 119.4 200 \
            119.4 92 152.1 6 200 6
            """),
        (sand, """
            M 200 6 C 216 6 226.9 92 226.9 200 226.9 312 215.7 372 208.7 452 L 191.3 452 C 184.3 372 173.1 312 173.1 \
            200 173.1 92 184 6 200 6
            """),
    ])
    static let hills = cutOut(CGSize(width: 900, height: 600), [
        (ochre, "M 655 90 C 707 90 750 133 750 185 750 237 707 280 655 280 603 280 560 237 560 185 560 133 603 90 655 90"),
        (clay, "M 0 330 C 140 250 260 250 420 330 560 400 720 300 900 340 L 900 600 0 600"),
        (sea, "M 0 430 C 180 360 330 470 480 460 640 450 760 390 900 440 L 900 600 0 600"),
        (night, "M 0 540 C 220 470 420 560 900 530 L 900 600 0 600"),
    ], on: sand)

    private static let pearShapes = [
        (ink, "M 333 232 C 334 170 350 108 372 60 380 50 396 54 398 66 372 116 358 172 357 232"),
        (sea, "M 362 142 C 410 38 536 22 618 92 566 170 440 204 362 142"),
        (ochre, """
            M 342 212 C 398 200 436 254 441 338 448 470 638 520 640 702 642 868 540 978 424 966 392 963 370 956 338 \
            958 178 992 58 868 58 700 58 520 238 470 250 330 256 250 292 206 342 212
            """),
        (clay, """
            M 342 212 C 398 200 436 254 441 338 448 470 638 520 640 702 642 868 540 978 424 966 590 860 560 640 440 \
            520 350 430 372 300 342 212
            """),
    ]

    /// A picture made of shapes that are cut out of colored paper, one on top of another.
    private static func cutOut(_ size: CGSize, _ shapes: [(color: Color, outline: String)], on paper: Color = .clear) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        (format.scale, format.opaque) = (1, paper != .clear)
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            UIColor(paper).setFill()
            renderer.fill(CGRect(origin: .zero, size: size))
            for shape in shapes {
                UIColor(shape.color).setFill()
                UIBezierPath(cgPath: path(shape.outline)).fill()
            }
        }
    }

    /// A path written as in an SVG, with moves, lines and curves to places on the picture.
    private static func path(_ outline: String) -> CGPath {
        let path = CGMutablePath()
        var command = Substring(), numbers: [CGFloat] = []
        func point(_ index: Int) -> CGPoint { CGPoint(x: numbers[2 * index], y: numbers[2 * index + 1]) }
        for word in outline.split(separator: " ") {
            guard let number = Double(word) else {
                (command, numbers) = (word, [])
                if command == "Z" { path.closeSubpath() }
                continue
            }
            numbers.append(number)
            switch (command, numbers.count) {
            case ("M", 2): path.move(to: point(0))
            case ("L", 2): path.addLine(to: point(0))
            case ("C", 6): path.addCurve(to: point(2), control1: point(0), control2: point(1))
            default: continue
            }
            numbers = []
        }
        return path
    }
}

/// Five points, the first one at the top.
struct Star: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addLines((0..<10).map { corner in
                let angle = CGFloat(corner) / 10 * 2 * .pi - .pi / 2, reach = corner.isMultiple(of: 2) ? 0.5 : 0.24
                return CGPoint(x: rect.midX + cos(angle) * reach * rect.width, y: rect.midY + sin(angle) * reach * rect.height)
            })
            path.closeSubpath()
        }
    }
}
