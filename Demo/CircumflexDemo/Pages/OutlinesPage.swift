import Circumflex
import UIKit

/// Clipping paths that nobody could mistake for a box: one with holes, one in pieces, and one cut out by hand.
enum OutlinesPage {
    static let layout = PageLayout(size: CGSize(width: 638, height: 850), items: [
        .text(id: "title", frame: CGRect(x: 42, y: 40, width: 554, height: 44)),
        .filled("rule", .ink, frame: CGRect(x: 42, y: 90, width: 554, height: 0.5)),
        .text(id: "label 1", frame: CGRect(x: 42, y: 104, width: 269, height: 12)),
        .text(id: "holes", frame: CGRect(x: 42, y: 120, width: 554, height: 260), columns: 2, gutter: 16),
        .picture(id: "glasses", image: Spectacles.image, frame: CGRect(x: 133, y: 187.2, width: 372, height: 138),
                 clippingPath: .alphaChannel(), runaround: Runaround(.clippingPath, outset: 7, ignoresHoles: false)),
        .text(id: "label 2", frame: CGRect(x: 42, y: 404, width: 269, height: 12)),
        .text(id: "pieces", frame: CGRect(x: 42, y: 420, width: 269, height: 390)),
        .picture(id: "pears", image: FallenPears.image, frame: CGRect(x: 32, y: 456, width: 270, height: 335),
                 clippingPath: .alphaChannel(), runaround: Runaround(.clippingPath, outset: 9, minimumTextWidth: 50)),
        .text(id: "label 3", frame: CGRect(x: 327, y: 404, width: 269, height: 12)),
        .text(id: "scissors", frame: CGRect(x: 327, y: 420, width: 269, height: 390)),
        .picture(id: "jar", image: JarOnShelf.image, frame: CGRect(x: 420, y: 502, width: 193, height: 281),
                 clippingPath: .path(JarOnShelf.cut), runaround: Runaround(.clippingPath, outset: 10, minimumTextWidth: 40)),
    ], stories: [
        PageStory(id: "title", text: .styled("Any shape at all", Typeface.display(38), leading: 42), frames: ["title"]),
        PageStory(id: "label 1", text: .label("With holes"), frames: ["label 1"]),
        PageStory(id: "holes", text: .body(holes), frames: ["holes"], wrapping: .bookish),
        PageStory(id: "label 2", text: .label("In pieces"), frames: ["label 2"]),
        PageStory(id: "pieces", text: .body(pieces), frames: ["pieces"], wrapping: .bookish),
        PageStory(id: "label 3", text: .label("Cut out by hand"), frames: ["label 3"]),
        PageStory(id: "scissors", text: .body(scissors), frames: ["scissors"], wrapping: .bookish),
    ])

    private static let holes = """
        Pictures worth cutting out are seldom boxes, and some of them have holes. The safe thing is to keep text out of a hole, \
        and that’s what happens unless you say otherwise. But when a hole is wide enough for a word or two you can let the text \
        in, as it’s been let in here.
        These glasses were painted on nothing, lenses and all, and their outline was found by looking for the paint. That gave \
        one edge around the outside and another around each lens. A line that meets the frame stops short of it, takes up again \
        inside, stops once more and comes out on the other side. Read straight across, as you would with the glasses on your nose.
        Nobody had to say where the holes were. Slide the glasses to another part of the page and you’ll see different words \
        through them, which is how glasses ought to behave.
        There’s a limit to how narrow a gap the text will go into, so the crescents at the top and the foot of a lens stay \
        empty. One syllable on its own is worse than none. Turn the holes off in the inspector and the glasses might as well be \
        a mask.
        It’s easy to overdo this. A hole in the middle of a column slows people down, because the eye has to jump the rim twice \
        on every line. In a novel that would be unforgivable. On a poster or a menu, or a page where somebody’s going to stop \
        and look anyway, it can be the best thing there. Keep the type small for the size of the hole, and make what’s in it \
        worth reading.
        Other things with holes in them: handles, hoops, keys, doughnuts and the letter O.
        """

    private static let pieces = """
        A picture can come in as many pieces as it likes. There are three here, two pears and a leaf, but only one picture: take \
        hold of any of them and the others come too. The text finds its way between them wherever there’s room, and closes up \
        again underneath.
        Each pear goes in at the waist, and the lines beside it go in as well. Where the big one swells they give way. Nobody \
        drew any of that. It’s where the paint stops.
        Lower down, the second pear takes the left and the text goes over to the right, as far as the leaf. A line that finds \
        two gaps will use them both, as long as each is wide enough to be worth it. How wide that is, is up to you. Here it’s \
        fifty points, so that nobody has to read one word at a time.
        The leaf is small, but it counts. Specks don’t. Anything under a certain size is taken for dust, and the text runs \
        over it.
        """

    private static let scissors = """
        Sometimes a picture gives nothing away. This jar stood on a shelf in front of a blue wall, and no computer could be sure \
        where one stopped and the other started. So somebody took the scissors to it, and wasn’t too careful.
        It took twenty-three cuts. Tap the picture, choose the last of the four tools, and there’s a point at every corner. Drag \
        one out and the text moves over. Draw a loop that starts inside the outline and you’ve cut a hole. Start outside, and \
        you’ve added a piece.
        Taking great care can be a mistake. A loose cut with some of the wall left on looks like something a person did, and it \
        gives the text an edge it can follow without fussing over every handle.
        A path can go anywhere: in at the foot, out at the belly, across itself if you insist. The text will follow.
        """
}
