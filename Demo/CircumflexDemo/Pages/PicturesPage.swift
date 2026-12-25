import Circumflex
import UIKit

/// A block of text, and three pictures under it waiting to be dragged into the middle. The last one is still to be cut out.
enum PicturesPage {
    static let layout = PageLayout(size: CGSize(width: 638, height: 850), items: [
        .filled("rule", .ink, frame: CGRect(x: 42, y: 90, width: 554, height: 0.5)),
        .filled("shelf", .tint, frame: CGRect(x: 42, y: 552, width: 554, height: 256)),
        .text(id: "title", frame: CGRect(x: 42, y: 40, width: 554, height: 44)),
        .text(id: "block", frame: CGRect(x: 42, y: 106, width: 554, height: 420), columns: 2, gutter: 16),
        .text(id: "label 1", frame: CGRect(x: 42, y: 784, width: 174, height: 12)),
        .text(id: "label 2", frame: CGRect(x: 232, y: 784, width: 174, height: 12)),
        .text(id: "label 3", frame: CGRect(x: 422, y: 784, width: 174, height: 12)),
        .picture(id: "pear", image: Pear.image, frame: CGRect(x: 59, y: 570, width: 140, height: 200),
                 clippingPath: .alphaChannel(), runaround: runaround),
        .picture(id: "jar", image: Amphora.onWhite, frame: CGRect(x: 254, y: 570, width: 129, height: 200),
                 clippingPath: .nonWhiteAreas(), runaround: runaround),
        .picture(id: "photograph", image: JarOnShelf.image, frame: CGRect(x: 440, y: 570, width: 137, height: 200),
                 runaround: runaround),
    ], stories: [
        PageStory(id: "title", text: .styled("Put one in the middle", Typeface.display(38), leading: 42), frames: ["title"]),
        PageStory(id: "story", text: .body(story, size: 12, leading: 15), frames: ["block"], wrapping: .bookish),
        PageStory(id: "label 1", text: .label("On nothing", alignment: .center), frames: ["label 1"]),
        PageStory(id: "label 2", text: .label("On white", alignment: .center), frames: ["label 2"]),
        PageStory(id: "label 3", text: .label("Not cut out yet", alignment: .center), frames: ["label 3"]),
    ])

    /// Gaps with room for only one word are left empty.
    private static let runaround = Runaround(.clippingPath, outset: 11, minimumTextWidth: 44)

    private static let story = """
        There’s a block of text here, and under it three pictures. The thing to do is to put one in the middle of the other. \
        Take hold of the pear and drag it up into the words.
        They make way as it comes. Put it down where it looks right, and they’ll stay out of its way: in at the waist, out again \
        around the belly, and always the same distance from the skin. Nothing has been covered up, and nothing has been lost. \
        The words that were in the middle have moved along, and the end of the story has come down the page to make up for it.
        Take the pear away again and everything closes up, as if it had never been there.
        Slowly is better than quickly, the first time. Follow one line as the pear goes by: it shortens, hands its last word \
        down to the next, shortens again, and fills out once the pear has passed. Every line on the page is doing the same.
        It sounds like very little, and for most of the history of printing it was a day’s work. The picture came first, and the \
        type was fitted to it a line at a time by somebody with a great deal of patience. Nobody moved a picture to see how it \
        would look. You got it right, or you lived with it.
        The middle is the hardest place to put one, and the best. At the edge of a column a picture only makes the lines \
        shorter. Across the gap between two columns it takes a bite out of each, and the page seems to have been built around \
        it. Leave a little air on both sides, and nobody will notice how much has been going on.
        The jar was photographed on white paper. You can’t see the paper, because wherever the picture is white it has been cut \
        away, so the text comes as close to the glaze as it did to the pear.
        The last picture hasn’t been cut out at all. Put it in the middle and the text keeps to its box, with the wall and the \
        shelf and all. Now tap it, choose the last of the four tools, and draw around the jar with a finger. It needn’t be neat. \
        When you lift your finger the wall is gone, and the text has come in to take its place.
        If you don’t care for what you’ve cut, undo it and cut it again. Or bring in all three at once. There won’t be room for \
        every word, and a red mark at the foot of the column will say so. They haven’t gone anywhere. Take a picture out, and \
        they’ll be back.
        """
}
