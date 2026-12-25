import Circumflex
import UIKit

/// Two columns with a violin between them, each following its own side of it.
enum ViolinPage {
    static let paper = UIImage.plain(UIColor(red: 0.965, green: 0.945, blue: 0.910, alpha: 1))
    static let layout = PageLayout(size: CGSize(width: 638, height: 850), items: [
        .text(id: "title", frame: CGRect(x: 50, y: 52, width: 226, height: 122)),
        .text(id: "standfirst", frame: CGRect(x: 384, y: 62, width: 202, height: 80)),
        .text(id: "essay", frame: CGRect(x: 52, y: 189.5, width: 534, height: 588), columns: 2, gutter: 31),
        .picture(id: "violin", image: Violin.image, frame: violin, clippingPath: .alphaChannel(),
                 runaround: Runaround(.clippingPath, outset: 12.5, minimumTextWidth: 45)),
    ], stories: [
        PageStory(id: "title", text: .styled("What the wood remembers", italic(38), leading: 38), frames: ["title"],
                  wrapping: TextWrapping(.balanced)),
        PageStory(id: "standfirst", text: .styled("Nearly five hundred years old, and nobody has found anything to add.",
                                                  italic(14), leading: 18, color: .clay, alignment: .right),
                  frames: ["standfirst"], wrapping: TextWrapping(.balanced)),
        PageStory(id: "essay", text: .prose(essay, UIFont(name: "Cochin", size: 11.3)!, leading: 14), frames: ["essay"],
                  wrapping: .bookish),
    ])

    /// In the middle of the page, and almost as tall.
    private static let violin: CGRect = {
        let height: CGFloat = 768, width = height * Violin.size.width / Violin.size.height
        return CGRect(x: 319 - width / 2, y: 47, width: width, height: height)
    }()

    private static func italic(_ size: CGFloat) -> UIFont { UIFont(name: "Cochin-Italic", size: size)! }

    private static let essay = """
        Nobody invented the violin, or nobody we can name. It turns up in the north of Italy around 1530, in the corners of \
        paintings, played by angels, already more or less finished.
        Every line of it is there for a reason. The waist is drawn in so that the bow can get at the outer strings. The belly \
        is arched as a bridge is arched, because four strings are pressing down on it with the weight of a small child. \
        Inside, between the belly and the back, held by nothing but pressure, stands a stick of spruce no thicker than a \
        pencil. Move it by the width of a hair and the voice is a different one. The English call it the sound post. The \
        French call it l’âme, the soul.
        It takes some seventy pieces, nearly all of them wood: spruce for the belly, because it’s light and stiff, and grows \
        straight; maple for the back, the ribs and the neck, because it is hard, and because it flames under varnish; ebony \
        wherever a finger or a string would wear anything else away. The glue is weaker than the wood, and that is on purpose. \
        In a dry winter the seam opens instead of the belly, and a repairer with a thin knife can take the whole thing apart \
        and put it together again. Most of the old ones have been open a dozen times.
        A bow is a stick with a hundred and fifty hairs from the tail of a horse. They catch the string and let it go, catch \
        it and let it go, a few hundred times a second, and the string, which would rather stay where it was, complains. By \
        itself that is no louder than a mosquito. But the bridge rocks with it from foot to foot. One foot stands beside the \
        soul, and hardly moves. The other sets the whole belly going, and the air in the body, and then the air in the room.
        Antonio Stradivari worked on that outline for seventy years, in one town, Cremona, and he was still at the bench when \
        he died in 1737, near ninety. He tried it longer, flatter, wider, redder. Around 1700 he stopped looking, because he \
        had found it. Some six hundred and fifty of his instruments are left, and a good many are still at work, which can’t \
        be said of much else from the year 1715.
        People have looked for his secret ever since: in the varnish, in the water, in the long cold winters that made the \
        spruce grow slowly. They have weighed his violins, and photographed the inside of them, and copied them to a tenth of \
        a millimeter. The copies are very good. With their eyes covered, even great players can’t always tell.
        Pianos have changed beyond recognition since his day, and ships, and governments. The violin hasn’t. A player from \
        1715 could walk into any concert hall tonight, pick one up, and wonder only at how high we tune it.
        Perhaps it’s only this. A thing that has been played every day for three hundred years has been listened to every day \
        for three hundred years. Wood is patient. It can’t hold a tune, but it may remember being asked.
        """
}
