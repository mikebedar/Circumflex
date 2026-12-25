import Circumflex
import UIKit

/// A story that runs through three frames and has more to say than they've room for, with a fourth frame waiting.
///
/// The labels are at the right, because arrows from frame to frame come in at the left.
enum LinksPage {
    static let layout = PageLayout(size: CGSize(width: 638, height: 850), items: [
        .filled("rule", .ink, frame: CGRect(x: 42, y: 90, width: 554, height: 0.5)),
        .filled("panel", .tint, frame: CGRect(x: 42, y: 614, width: 554, height: 180)),
        .text(id: "title", frame: CGRect(x: 42, y: 40, width: 554, height: 44)),
        .text(id: "label one", frame: CGRect(x: 42, y: 104, width: 364, height: 12)),
        .text(id: "first", frame: CGRect(x: 42, y: 120, width: 364, height: 158), columns: 2, gutter: 16),
        .text(id: "label two", frame: CGRect(x: 422, y: 104, width: 174, height: 12)),
        .text(id: "second", frame: CGRect(x: 422, y: 120, width: 174, height: 223)),
        .text(id: "label three", frame: CGRect(x: 232, y: 374, width: 364, height: 12)),
        .text(id: "third", frame: CGRect(x: 232, y: 390, width: 364, height: 184), columns: 2, gutter: 16),
        .text(id: "label four", frame: CGRect(x: 232, y: 626, width: 348, height: 12)),
        .text(id: "fourth", frame: CGRect(x: 232, y: 642, width: 348, height: 136), columns: 2, gutter: 16),
        .text(id: "hint", frame: CGRect(x: 58, y: 626, width: 146, height: 152)),
        .picture(id: "jar", image: Amphora.image, frame: CGRect(x: 42, y: 304, width: 174, height: 270),
                 clippingPath: .alphaChannel(), runaround: Runaround(.clippingPath, outset: 11)),
    ], stories: [
        PageStory(id: "title", text: .styled("To be continued", Typeface.display(38), leading: 42), frames: ["title"]),
        PageStory(id: "label one", text: .label("One", alignment: .right), frames: ["label one"]),
        PageStory(id: "label two", text: .label("Two", alignment: .right), frames: ["label two"]),
        PageStory(id: "label three", text: .label("Three", alignment: .right), frames: ["label three"]),
        PageStory(id: "label four", text: .label("Four", alignment: .right), frames: ["label four"]),
        PageStory(id: "story", text: .body(story), frames: ["first", "second", "third"], wrapping: .bookish),
        PageStory(id: "hint", text: .suggestions(hint), frames: ["hint"], wrapping: .balanced),
    ])

    private static let hint = """
        The story is too long for three frames, and a red mark on the last one says so.
        Choose the link tool, tap the third frame, then the fourth, and it carries on.
        Then pull the first frame shorter and see how far the words go.
        """

    private static let story = """
        A story doesn’t have to stay where it’s put. Give it a frame and it fills it from the top. If there’s more to say when \
        it reaches the bottom, it goes on to the next frame in the chain, wherever that is on the page.
        This is the whole of the idea, and newspapers have run on it for a century. The front page has room for a dozen \
        beginnings and hardly any endings. So each one starts, gets into its stride, and breaks off with an apology and a page \
        number.
        Linking frames keeps the pieces in one piece. They’re only windows, and the same text passes behind all of them. Make \
        the first one shorter, and the words that no longer fit don’t vanish. They turn up at the head of the second, which \
        pushes some of its own along to the third, and so on down the line. Make it taller and they all come back.
        It’s worth trying with a finger. Take the lower edge of the first frame and pull it up a few lines. You’ll see the words \
        cross the page, and you’ll see that you never have to go looking for them.
        Frames in a chain can be different sizes, and they usually are. They can have different numbers of columns, and pictures \
        in the way. Each takes as much as it has room for and hands on the rest, without needing to know what comes next.
        Order matters more than position. A reader’s eye goes down and to the right, so that’s the way a chain should run. You \
        could link these frames backwards and the text would go along with it without a murmur, but nobody would thank you.
        None of it has to be planned. Start with one frame and as much as you’ve got to say. When it’s full, draw another \
        wherever there’s space and link the two, and go on like that until the red mark goes out.
        Nor does the chain mind what you do to it later. Write a new paragraph at the start and everything after it shuffles \
        along, from frame to frame, to the very end. Take a frame out of the middle, and the ones on either side of it join hands.
        It works for more than overflow. A caption can start beside a photograph and finish under it. A list of names can run \
        down the outer edge of one page and on to the next. As long as the frames are linked you can write first and decide \
        where it all goes later, which is how most people would rather work.
        And when the chain comes to an end before the story does, you’re told. The words that are left over are kept, and the \
        last frame carries a mark to say that there’s more. It’s one of the oldest signs in page layout and the easiest to \
        overlook, right up to the moment when the printed copies come back with the last sentence missing.
        The cure is another frame. Link it to the end of the chain, and the rest of the story walks in and sits down. That’s \
        what has just happened, if you’re reading this.
        """
}
