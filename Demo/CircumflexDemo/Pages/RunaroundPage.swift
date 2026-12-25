import Circumflex
import SwiftUI

/// Six ways for text to run around something, each described by the text that's doing it.
enum RunaroundPage {
    static let layout: PageLayout = {
        var page = PageLayout(size: CGSize(width: 638, height: 850), items: [
            .text(id: "title", frame: CGRect(x: 42, y: 40, width: 554, height: 44)),
            .filled("rule", .ink, frame: CGRect(x: 42, y: 90, width: 554, height: 0.5)),
        ], stories: [PageStory(id: "title", text: .styled("Six ways around", Typeface.display(38), leading: 42),
                               frames: ["title"])])
        for (index, example) in examples.enumerated() {
            let x: CGFloat = index.isMultiple(of: 2) ? 42 : 327, y = 104 + CGFloat(index / 2) * 238
            let label = "label \(index + 1)", text = "text \(index + 1)"
            page.items.append(.text(id: label, frame: CGRect(x: x, y: y, width: 269, height: 12)))
            page.items.append(.text(id: text, frame: CGRect(x: x, y: y + 16, width: 269, height: 208)))
            page.stories.append(PageStory(id: label, text: .label(example.title), frames: [label]))
            page.stories.append(PageStory(id: text, text: .body(example.text), frames: [text], wrapping: .bookish))
            page.items.append(PageItem(id: "picture \(index + 1)", frame: example.frame.offsetBy(dx: x, dy: y + 16),
                                       rotation: example.rotation, runaround: example.runaround,
                                       content: .picture(example.picture)))
        }
        return page
    }()

    private struct Example {
        let title: String, text: String, picture: PageItem.Picture, frame: CGRect
        var rotation = Angle.zero
        let runaround: Runaround
    }

    private static let examples = [
        Example(title: "A box", text: """
            The plainest way: text keeps clear of the box the picture is in, whatever’s inside. It suits photographs, which are \
            boxes already, and it’s the kindest to the reader, because every line beside it is the same length.
            Text can go down both sides, or only the left, or only the right, or whichever side has more room. Give each edge \
            its own distance if you like. The one at the foot often wants a little less than the others, since the space under a \
            line of type makes it look further away than it is. Push the picture into the middle, and the text will find both \
            sides.
            """, picture: PageItem.Picture(Amphora.detail, scaling: .fill), frame: CGRect(x: 169, y: 3, width: 100, height: 124),
            runaround: Runaround(.box, outset: 11)),
        Example(title: "An ellipse", text: """
            A clipping path cuts the picture out, and text can run around the path rather than the box. An ellipse is the \
            simplest one that isn’t a rectangle. Portraits used to be cut like this to send as keepsakes, and lockets still are.
            The lines draw in and let out again so evenly that you hardly notice they’re doing it, and that’s the best that can \
            be said of any runaround. If you can see the trouble it went to, move the picture a few points and look again.
            """, picture: PageItem.Picture(Amphora.detail, scaling: .fill, clippingPath: .ellipse),
            frame: CGRect(x: 0, y: 38, width: 128, height: 128), runaround: Runaround(.clippingPath, outset: 11)),
        Example(title: "Alpha channel", text: """
            Here the outline comes from the picture itself. It has nothing behind it, so its edge is wherever the paint stops, \
            and nobody had to draw around it. The spaces under the handles are left alone, because a single letter in there \
            would look like a mistake. You can let text in if you want to see for yourself.
            Watch the lines at the shoulder. The jar is widest just below it, and the words on either side are at their \
            shortest, but they’re still words and not crumbs.
            """, picture: PageItem.Picture(Amphora.image, clippingPath: .alphaChannel()),
            frame: CGRect(x: 85, y: 27, width: 99, height: 154), runaround: Runaround(.clippingPath, outset: 10)),
        Example(title: "Non-white areas", text: """
            The same jar, photographed on white paper. There’s no transparency to go by, so the outline is found by looking for \
            where the white ends. How near to white counts as white is up to you: too strict, and a shadow becomes part of the \
            shape; too easy, and a highlight on the glaze lets the paper in.
            This is how it was mostly done when pictures came off a scanner. Text goes down one side only, which is easier to \
            read when there’s a lot of it, and shows off the outline better.
            """, picture: PageItem.Picture(Amphora.onWhite, clippingPath: .nonWhiteAreas()),
            frame: CGRect(x: -10, y: 4, width: 128, height: 199), runaround: Runaround(.clippingPath, outset: 10, side: .right)),
        Example(title: "Inside out", text: """
            Turn a runaround inside out and text goes into the shape instead of around it. You wouldn’t set a novel this way, \
            but a recipe, a toast or a few lines at the end of a chapter can carry it off. The lines at the top and the bottom \
            are short, so there’s more to break and less to hide behind. Choose a shape that’s wide for most of its height, such \
            as a plate, and write to fit: cut a word here and add one there, as was done with this, until the last line sits in \
            the curve as though that’s where it was going.
            """, picture: PageItem.Picture(.plate, clippingPath: .ellipse), frame: CGRect(x: 0, y: 0, width: 269, height: 208),
            runaround: Runaround(.clippingPath, outset: 17, isInverted: true, minimumTextWidth: 80)),
        Example(title: "Jump over", text: """
            Sometimes the kindest thing text can do is stop. When a picture leaves too little room beside it, let the lines end \
            above and take up again below.
            Nothing is squeezed and nothing is lost. A drawing that runs nearly to the edges of the column is best treated so, \
            and so is a formula, a table or a jar that’s having a lie down.
            """, picture: PageItem.Picture(Amphora.image, clippingPath: .alphaChannel()),
            frame: CGRect(x: 82, y: 23, width: 105, height: 163), rotation: .degrees(90),
            runaround: Runaround(.clippingPath, outset: 8, behavior: .jumpOver)),
    ]
}
