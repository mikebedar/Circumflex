import Circumflex
import UIKit

/// The first pages of Moby-Dick, in the shape of what they lead up to. The whale isn't drawn: it's where the text is.
enum WhalePage {
    static let layout = PageLayout(size: CGSize(width: 900, height: 600), items: [
        .text(id: "chapter", frame: CGRect(x: 38, y: 60, width: 824, height: 440)),
        // The chapter runs only inside its outline. What's in front of it, the title and the breath, doesn't notice.
        .picture(id: "whale", image: Whale.eye, frame: CGRect(x: 38, y: 68, width: 820, height: 433),
                 runaround: Runaround(.contour(.path(Whale.outline)), outset: 0, isInverted: true, ignoresHoles: false,
                                      minimumTextWidth: 11)),
        .text(id: "title", frame: CGRect(x: 52, y: 462, width: 330, height: 66)),
        .text(id: "credit", frame: CGRect(x: 54, y: 536, width: 420, height: 16)),
    ] + breath.indices.map { blow("breath \($0)", turned: 0.42 + 0.31 * CGFloat($0)) }, stories: [
        PageStory(id: "chapter", text: .styled(loomings, charter("Roman", 7.05), leading: 8.2, color: foam,
                                               alignment: .justified),
                  frames: ["chapter"], wrapping: TextWrapping(.optimal, hyphenates: true)),
        PageStory(id: "title", text: .styled("The Whale", UIFont(name: "BodoniSvtyTwoITCTT-BookIta", size: 58)!, leading: 60,
                                             color: foam), frames: ["title"]),
        PageStory(id: "credit", text: .styled("The first pages of Moby-Dick, by Herman Melville", Typeface.serif(11.5),
                                              leading: 15, color: foam.withAlphaComponent(0.72)), frames: ["credit"]),
    ] + breath.enumerated().map { index, shout in
        PageStory(id: "breath \(index)", text: .styled(shout, charter("Italic", 9), leading: 12,
                                                       color: foam.withAlphaComponent(0.8), alignment: .right),
                  frames: ["breath \(index)"])
    })

    private static let breath = ["There she blows!", "there she blows!", "A hump like a snow-hill!", "It is Moby Dick!"]

    /// A line of text that comes down to the blowhole, stopping a little way off.
    private static func blow(_ id: PageItem.ID, turned angle: CGFloat) -> PageItem {
        let length: CGFloat = 130, off = 32 + length / 2
        let middle = CGPoint(x: 116 - cos(angle) * off, y: 190 - sin(angle) * off)
        return .text(id: id, frame: CGRect(x: middle.x - length / 2, y: middle.y - 7, width: length, height: 14),
                     rotation: .radians(angle))
    }

    private static let foam = UIColor(red: 0.93, green: 0.96, blue: 0.95, alpha: 1)

    private static func charter(_ style: String, _ size: CGFloat) -> UIFont { UIFont(name: "Charter-\(style)", size: size)! }

    /// Darker the deeper it gets, with some light left near the surface.
    static let paper = UIImage.drawn("The sea", CGSize(width: 450, height: 300)) { context in
        let all = CGPath(rect: CGRect(x: 0, y: 0, width: 450, height: 300), transform: nil)
        let depths = [
            UIColor(red: 0.09, green: 0.33, blue: 0.40, alpha: 1), UIColor(red: 0.04, green: 0.19, blue: 0.27, alpha: 1),
            UIColor(red: 0.02, green: 0.08, blue: 0.14, alpha: 1),
        ]
        context.pour(depths, into: all, from: .zero, to: CGPoint(x: 0, y: 300), at: [0, 0.45, 1])
        context.glow(UIColor(red: 0.55, green: 0.85, blue: 0.85, alpha: 0.28), at: CGPoint(x: 330, y: -30), radius: 260)
    }

    /// A line here and there is a paragraph of its own in the book. In a whale they're better run together.
    private static let loomings = """
        Call me Ishmael. Some years ago—never mind how long precisely—having little or no money in my purse, and nothing \
        particular to interest me on shore, I thought I would sail about a little and see the watery part of the world. It is \
        a way I have of driving off the spleen and regulating the circulation. Whenever I find myself growing grim about the \
        mouth; whenever it is a damp, drizzly November in my soul; whenever I find myself involuntarily pausing before coffin \
        warehouses, and bringing up the rear of every funeral I meet; and especially whenever my hypos get such an upper hand \
        of me, that it requires a strong moral principle to prevent me from deliberately stepping into the street, and \
        methodically knocking people’s hats off—then, I account it high time to get to sea as soon as I can. This is my \
        substitute for pistol and ball. With a philosophical flourish Cato throws himself upon his sword; I quietly take to \
        the ship. There is nothing surprising in this. If they but knew it, almost all men in their degree, some time or \
        other, cherish very nearly the same feelings towards the ocean with me. There now is your insular city of the \
        Manhattoes, belted round by wharves as Indian isles by coral reefs—commerce surrounds it with her surf. Right and \
        left, the streets take you waterward. Its extreme downtown is the battery, where that noble mole is washed by waves, \
        and cooled by breezes, which a few hours previous were out of sight of land. Look at the crowds of water-gazers there. \
        Circumambulate the city of a dreamy Sabbath afternoon. Go from Corlears Hook to Coenties Slip, and from thence, by \
        Whitehall, northward. What do you see?—Posted like silent sentinels all around the town, stand thousands upon \
        thousands of mortal men fixed in ocean reveries. Some leaning against the spiles; some seated upon the pier-heads; \
        some looking over the bulwarks of ships from China; some high aloft in the rigging, as if striving to get a still \
        better seaward peep. But these are all landsmen; of week days pent up in lath and plaster—tied to counters, nailed to \
        benches, clinched to desks. How then is this? Are the green fields gone? What do they here? But look! here come more \
        crowds, pacing straight for the water, and seemingly bound for a dive. Strange! Nothing will content them but the \
        extremest limit of the land; loitering under the shady lee of yonder warehouses will not suffice. No. They must get \
        just as nigh the water as they possibly can without falling in. And there they stand—miles of them—leagues. Inlanders \
        all, they come from lanes and alleys, streets and avenues—north, east, south, and west. Yet here they all unite. Tell \
        me, does the magnetic virtue of the needles of the compasses of all those ships attract them thither? Once more. Say \
        you are in the country; in some high land of lakes. Take almost any path you please, and ten to one it carries you \
        down in a dale, and leaves you there by a pool in the stream. There is magic in it. Let the most absent-minded of men \
        be plunged in his deepest reveries—stand that man on his legs, set his feet a-going, and he will infallibly lead you \
        to water, if water there be in all that region. Should you ever be athirst in the great American desert, try this \
        experiment, if your caravan happen to be supplied with a metaphysical professor. Yes, as every one knows, meditation \
        and water are wedded for ever. But here is an artist. He desires to paint you the dreamiest, shadiest, quietest, most \
        enchanting bit of romantic landscape in all the valley of the Saco. What is the chief element he employs? There stand \
        his trees, each with a hollow trunk, as if a hermit and a crucifix were within; and here sleeps his meadow, and there \
        sleep his cattle; and up from yonder cottage goes a sleepy smoke. Deep into distant woodlands winds a mazy way, \
        reaching to overlapping spurs of mountains bathed in their hill-side blue. But though the picture lies thus tranced, \
        and though this pine-tree shakes down its sighs like leaves upon this shepherd’s head, yet all were vain, unless the \
        shepherd’s eye were fixed upon the magic stream before him. Go visit the Prairies in June, when for scores on scores \
        of miles you wade knee-deep among Tiger-lilies—what is the one charm wanting?—Water—there is not a drop of water \
        there! Were Niagara but a cataract of sand, would you travel your thousand miles to see it? Why did the poor poet of \
        Tennessee, upon suddenly receiving two handfuls of silver, deliberate whether to buy him a coat, which he sadly \
        needed, or invest his money in a pedestrian trip to Rockaway Beach? Why is almost every robust healthy boy with a \
        robust healthy soul in him, at some time or other crazy to go to sea? Why upon your first voyage as a passenger, did \
        you yourself feel such a mystical vibration, when first told that you and your ship were now out of sight of land? Why \
        did the old Persians hold the sea holy? Why did the Greeks give it a separate deity, and own brother of Jove? Surely \
        all this is not without meaning. And still deeper the meaning of that story of Narcissus, who because he could not \
        grasp the tormenting, mild image he saw in the fountain, plunged into it and was drowned. But that same image, we \
        ourselves see in all rivers and oceans. It is the image of the ungraspable phantom of life; and this is the key to it \
        all.
        """
}
