import Circumflex
import UIKit

/// The page in the view controller: a notice in two linked frames, with a jar photographed on white between them.
enum NoticePage {
    static let layout = PageLayout(size: CGSize(width: 560, height: 700), items: [
        .filled("panel", .tint, frame: CGRect(x: 0, y: 0, width: 560, height: 156)),
        .text(id: "label", frame: CGRect(x: 42, y: 40, width: 476, height: 12)),
        .text(id: "title", frame: CGRect(x: 42, y: 56, width: 476, height: 84)),
        .text(id: "first", frame: CGRect(x: 42, y: 184, width: 230, height: 474)),
        .text(id: "second", frame: CGRect(x: 288, y: 184, width: 230, height: 474)),
        .picture(id: "jar", image: Amphora.onWhite, frame: CGRect(x: 188, y: 262, width: 184, height: 286),
                 clippingPath: .nonWhiteAreas(), runaround: Runaround(.clippingPath, outset: 13)),
    ], stories: [
        PageStory(id: "label", text: .label("Notice to view controllers"), frames: ["label"]),
        PageStory(id: "title", text: .styled("One view, and a page to put in it", Typeface.display(38), leading: 39),
                  frames: ["title"], wrapping: .balanced),
        PageStory(id: "story", text: .body(story, size: 13, leading: 16), frames: ["first", "second"], wrapping: .bookish),
    ])

    private static let story = """
        This screen has no SwiftUI in it. A view controller made a canvas, gave it a page and added it to its view, and that \
        was the end of the setting up.
        The page is a plain value: a size, a list of boxes from back to front, and the stories that run through them. Change any \
        of it and hand it back, and the text is set again. Nothing needs to be told that it has changed.
        It works in the other direction too. While you drag the jar, the canvas calls back with the page as it stands, so the \
        controller can save it, draw it somewhere else or argue with it. Another call says where the text went, which is how the \
        line under the page knows whether everything fits.
        The two columns here are separate frames with a link between them, and the picture lies over both. Its outline was found \
        by looking for the white it was photographed on. Pull the jar down to the foot of the page and the words close up above \
        it. Take it away altogether, and they behave as if it had never been there.
        Undo belongs to the window, as it does everywhere else, so a shake or a keyboard will do as well as the buttons.
        If you’d like to break something, choose the last tool and tap the first frame. The second one empties, and the notice \
        stops in the middle of a sentence. The tool beside it puts it right.
        """
}
