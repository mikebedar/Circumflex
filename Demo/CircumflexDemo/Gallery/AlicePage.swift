import Circumflex
import UIKit

/// Two pages of Alice’s Adventures in Wonderland, a book whose printer had to do all of this by hand.
enum AlicePage {
    static let layout = PageLayout(size: CGSize(width: 980, height: 640), items: [
        .text(id: "chapter", frame: CGRect(x: 64, y: 58, width: 372, height: 66)),
        .text(id: "down", frame: CGRect(x: 64, y: 142, width: 372, height: 440)),
        // The first line begins beside the top of the initial, and the others follow its leg down.
        PageItem(id: "initial", frame: initial.frame(at: CGPoint(x: 62, y: 146), height: 84),
                 runaround: Runaround(.contour(initial.outline), outset: Edges(top: 0, left: 0, bottom: 6, right: 5),
                                      side: .right), content: .picture(initial.picture)),
        .picture(id: "watch", image: Watch.image, frame: CGRect(x: 304, y: 0, width: 156, height: 566),
                 clippingPath: .alphaChannel(), runaround: Runaround(.clippingPath, side: .left)),
        .text(id: "sad", frame: CGRect(x: 544, y: 66, width: 372, height: 118)),
        .text(id: "bend", frame: CGRect(x: 544, y: 225, width: 372, height: 364)),
        // The words are the tail, and the page around it keeps out of their way.
        .text(id: "tale", frame: tale.frame, runaround: Runaround(.contour(.path(tale.outline)), outset: 14, side: .right)),
    ], stories: [
        PageStory(id: "chapter", text: .styled("CHAPTER I\n", bodoni("Book", 9.5), leading: 16, tracking: 2.4, alignment: .center,
                                               spaceAfter: 6)
            + .styled("Down the Rabbit-Hole", bodoni("BookIta", 27), leading: 34, alignment: .center), frames: ["chapter"]),
        PageStory(id: "down", text: .prose(down, text, leading: 16.1), frames: ["down"], wrapping: .bookish),
        PageStory(id: "sad", text: .prose(sad, text, leading: 16.1), frames: ["sad"], wrapping: .bookish),
        PageStory(id: "bend", text: .prose(bend, text, leading: 16.1), frames: ["bend"], wrapping: .bookish),
        PageStory(id: "tale", text: tale.text, frames: ["tale"]),
    ])

    private static let text = bodoni("Book", 11.85)
    private static let initial = Glyph("A", bodoni("Book", 400), UIColor(red: 0.62, green: 0.13, blue: 0.10, alpha: 1))

    private static func bodoni(_ style: String, _ size: CGFloat) -> UIFont {
        UIFont(name: "BodoniSvtyTwoITCTT-\(style)", size: size)!
    }

    static let paper = UIImage.drawn("An open book", CGSize(width: 980, height: 640)) { context in
        let all = CGPath(rect: CGRect(x: 0, y: 0, width: 980, height: 640), transform: nil)
        context.fill(all, UIColor(red: 0.972, green: 0.950, blue: 0.900, alpha: 1))
        let shade = UIColor(red: 0.42, green: 0.31, blue: 0.18, alpha: 1)
        // The gutter, where the two pages go down into the spine.
        context.pour([0.0, 0.05, 0.20, 0.05, 0.0].map { shade.withAlphaComponent($0) }, into: all,
                     from: CGPoint(x: 400, y: 0), to: CGPoint(x: 580, y: 0), at: [0, 0.35, 0.5, 0.65, 1])
    }

    /// The Mouse’s tale, which gets smaller toward the end like any other.
    private static let tale = Tale(lines: [
        "Fury said to", "a mouse, That", "he met in the", "house, ‘Let us", "both go to law:", "I will prose-",
        "cute you.—Come,", "I’ll take no de-", "nial; We must", "have a trial:", "For really this", "morning I’ve",
        "nothing to do.’", "Said the mouse", "to the cur,", "‘Such a trial,", "dear Sir, With", "no jury or", "judge, would",
        "be wasting", "our breath.’", "‘I’ll be judge,", "I’ll be jury,’", "Said cunning", "old Fury: ‘I’ll", "try the whole",
        "cause, and", "condemn", "you to", "death.’",
    ], at: CGPoint(x: 560, y: 158))

    /// Lines that swing from side to side on their way down the page.
    private struct Tale {
        let text: NSAttributedString
        let frame: CGRect
        let outline: UnitPath

        init(lines: [String], at origin: CGPoint) {
            let text = NSMutableAttributedString()
            var y: CGFloat = 0, spine: [CGPoint] = [], widths: [CGFloat] = []
            for (index, line) in lines.enumerated() {
                let along = CGFloat(index) / CGFloat(lines.count - 1), size = 15 * pow(0.43, along), leading = size * 1.24
                let font = AlicePage.bodoni("Book", size)
                let width = NSAttributedString(string: line, attributes: [.font: font]).size().width
                // Five bends, as Alice counted them.
                let middle = 118 - 66 * sin(5 * .pi * along + 0.5) * (1 - 0.35 * along)
                text.append(.styled(line + (index == lines.count - 1 ? "" : "\n"), font, leading: leading,
                                    indent: middle - width / 2))
                spine += [CGPoint(x: middle, y: y + 1), CGPoint(x: middle, y: y + leading - 1)]
                widths += [width, width]
                y += leading
            }
            frame = CGRect(origin: origin, size: CGSize(width: 250, height: y + 1))
            self.text = text
            outline = UnitPath(.ribbon(spine, widths: widths), in: CGRect(origin: .zero, size: frame.size))
        }
    }

    private static let down = """
        lice was beginning to get very tired of sitting by her sister on the bank, and of having nothing to do: once or twice \
        she had peeped into the book her sister was reading, but it had no pictures or conversations in it, ‘and what is the \
        use of a book,’ thought Alice ‘without pictures or conversations?’
        So she was considering in her own mind (as well as she could, for the hot day made her feel very sleepy and stupid), \
        whether the pleasure of making a daisy-chain would be worth the trouble of getting up and picking the daisies, when \
        suddenly a White Rabbit with pink eyes ran close by her.
        There was nothing so very remarkable in that; nor did Alice think it so very much out of the way to hear the Rabbit \
        say to itself, ‘Oh dear! Oh dear! I shall be late!’ (when she thought it over afterwards, it occurred to her that she \
        ought to have wondered at this, but at the time it all seemed quite natural); but when the Rabbit actually took a \
        watch out of its waistcoat-pocket, and looked at it, and then hurried on, Alice started to her feet, for it flashed \
        across her mind that she had never before seen a rabbit with either a waistcoat-pocket, or a watch to take out of it, \
        and burning with curiosity, she ran across the field after it, and fortunately was just in time to see it pop down a \
        large rabbit-hole under the hedge.
        """

    private static let sad = """
        ‘Mine is a long and a sad tale!’ said the Mouse, turning to Alice, and sighing.
        ‘It is a long tail, certainly,’ said Alice, looking down with wonder at the Mouse’s tail; ‘but why do you call it \
        sad?’ And she kept on puzzling about it while the Mouse was speaking, so that her idea of the tale was something like \
        this:—
        """

    private static let bend = """
        ‘You are not attending!’ said the Mouse to Alice severely. ‘What are you thinking of?’
        ‘I beg your pardon,’ said Alice very humbly: ‘you had got to the fifth bend, I think?’
        ‘I had not!’ cried the Mouse, sharply and very angrily.
        ‘A knot!’ said Alice, always ready to make herself useful, and looking anxiously about her. ‘Oh, do let me help to \
        undo it!’
        ‘I shall do nothing of the sort,’ said the Mouse, getting up and walking away. ‘You insult me by talking such \
        nonsense!’
        ‘I didn’t mean it!’ pleaded poor Alice. ‘But you’re so easily offended, you know!’
        The Mouse only growled in reply.
        """
}
