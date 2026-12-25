import Circumflex
import UIKit

/// The speech that sent people to the Moon, on the part of it that's dark.
enum MoonPage {
    static let paper = UIImage.plain(UIColor(red: 0.022, green: 0.024, blue: 0.032, alpha: 1), "The night sky")
    static let layout = PageLayout(size: CGSize(width: 900, height: 600), items: [
        .text(id: "speech", frame: moon),
        .picture(id: "moon", image: Moon.image, frame: moon,
                 runaround: Runaround(.contour(.path(Moon.dark)), outset: 9, isInverted: true, minimumTextWidth: 40)),
        .text(id: "title", frame: CGRect(x: 54, y: 48, width: 260, height: 110)),
        .text(id: "credit", frame: CGRect(x: 55, y: 524, width: 200, height: 36)),
    ], stories: [
        PageStory(id: "speech", text: .styled(speech, futura(12.8), leading: 17.6, color: gray(0.72), alignment: .justified),
                  frames: ["speech"], wrapping: TextWrapping(.optimal, hyphenates: true)),
        PageStory(id: "title", text: .styled("We choose\nto go to\nthe Moon", futura(30), leading: 34, color: gray(0.97)),
                  frames: ["title"]),
        PageStory(id: "credit", text: .styled("John F. Kennedy\nRice University, September 12, 1962", futura(8.6), leading: 13,
                                              color: gray(0.55), tracking: 0.3), frames: ["credit"]),
    ])

    private static let moon = CGRect(x: 322, y: 30, width: 540, height: 540)

    /// The plaque they left up there is set in it.
    private static func futura(_ size: CGFloat) -> UIFont { UIFont(name: "Futura-Medium", size: size)! }
    private static func gray(_ white: CGFloat) -> UIColor { UIColor(white: white, alpha: 1) }

    private static let speech = """
        We set sail on this new sea because there is new knowledge to be gained, and new rights to be won, and they must be \
        won and used for the progress of all people. For space science, like nuclear science and all technology, has no \
        conscience of its own. Whether it will become a force for good or ill depends on man, and only if the United States \
        occupies a position of pre-eminence can we help decide whether this new ocean will be a sea of peace or a new \
        terrifying theater of war. I do not say that we should or will go unprotected against the hostile misuse of space any \
        more than we go unprotected against the hostile use of land or sea, but I do say that space can be explored and \
        mastered without feeding the fires of war, without repeating the mistakes that man has made in extending his writ \
        around this globe of ours. There is no strife, no prejudice, no national conflict in outer space as yet. Its hazards \
        are hostile to us all. Its conquest deserves the best of all mankind, and its opportunity for peaceful cooperation may \
        never come again. But why, some say, the Moon? Why choose this as our goal? And they may well ask, why climb the \
        highest mountain? Why, 35 years ago, fly the Atlantic? Why does Rice play Texas? We choose to go to the Moon. We \
        choose to go to the Moon in this decade and do the other things, not because they are easy, but because they are hard, \
        because that goal will serve to organize and measure the best of our energies and skills, because that challenge is \
        one that we are willing to accept, one we are unwilling to postpone, and one which we intend to win, and the others, \
        too.
        """
}
