import Circumflex
import UIKit

/// A page from a fashion magazine. The last paragraph stands in the air under the shoe.
enum ArchPage {
    static let paper = UIImage.plain(UIColor(red: 0.945, green: 0.940, blue: 0.938, alpha: 1))
    static let layout = PageLayout(size: CGSize(width: 638, height: 850), items: [
        .text(id: "title", frame: CGRect(x: 38, y: 56, width: 560, height: 270)),
        .text(id: "left", frame: CGRect(x: 48, y: 236, width: 260, height: 351)),
        .text(id: "right", frame: CGRect(x: 330, y: 236, width: 260, height: 372)),
        .text(id: "air", frame: CGRect(x: 316, y: 604, width: 226, height: 140)),
        .picture(id: "shoe", image: Shoe.image, frame: CGRect(x: 8, y: 372, width: 620, height: 620 * 0.62),
                 runaround: Runaround(.contour(Shoe.outline), outset: 13, minimumTextWidth: 58)),
    ], stories: [
        PageStory(id: "title", text: .styled("Arch", UIFont(name: "Didot", size: 190)!, leading: 176, tracking: -6),
                  frames: ["title"]),
        PageStory(id: "essay", text: .prose(essay, bodoni("Book"), leading: 15.2, color: .black),
                  frames: ["left", "right"], wrapping: .bookish),
        PageStory(id: "air", text: .styled(air, bodoni("BookIta"), leading: 14.5, color: red), frames: ["air"],
                  wrapping: TextWrapping(.optimal)),
    ])

    private static let red = UIColor(red: 0.74, green: 0.03, blue: 0.09, alpha: 1)

    private static func bodoni(_ style: String) -> UIFont { UIFont(name: "BodoniSvtyTwoITCTT-\(style)", size: 12)! }

    private static let essay = """
        The first high heels were worn by men on horses. Persian riders had them a thousand years ago, to keep a foot in the \
        stirrup while they stood up to shoot. They came west with the ambassadors of the Shah, and the gentlemen of Europe, \
        who had no arrows to shoot, put them on to look taller than one another. Louis XIV wore his with red heels, and let \
        nobody else at court have the color unless he was fond of them. It was the quickest way there has ever been to see who \
        was in favor: one looked at the floor.
        In Venice the ladies had already gone further, on platforms as high as a chair, with a maid on each side to hold on \
        to. An English traveler saw one of them fall down the steps of a bridge in 1608, and wrote home that he didn’t pity \
        her in the least.
        When the heads came off in 1793, the heels came off as well. A citizen stood flat on the ground, like every other \
        citizen. Men have never really gone back to them since, apart from cowboys, who have stirrups.
        The needle had to wait for steel. A wooden heel breaks if it’s thinner than a thumb, so for three centuries a heel had \
        to look as if it could hold somebody up. Then, in the fifties, the shoemakers of Paris and Milan put a metal pin \
        through the middle of it, and it no longer had to look like anything. It shrank until it was a line. They named it \
        after a dagger.
        Making one is closer to building a boat than to sewing a dress. The leather is pulled wet over a wooden foot, nailed \
        down, and left there until it has forgotten that it was ever flat. Under the arch goes a strip of sprung steel, which \
        nobody sees and everybody stands on.
        It makes no sense, and everybody knows it. A heel like that comes down harder on the floor than an elephant does; \
        there were museums that asked ladies to leave theirs at the door. One walks on them as one speaks a foreign language, \
        with small steps, hoping it looks easy. And yet everything above them straightens up, like a room when somebody comes \
        in.
        """

    private static let air = "It’s a bridge with one pier, and what holds it up is the shape of the air underneath."
}
