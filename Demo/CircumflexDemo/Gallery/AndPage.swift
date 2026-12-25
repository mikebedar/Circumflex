import Circumflex
import UIKit

/// An essay on the ampersand, set around a very large one.
enum AndPage {
    static let paper = UIImage.plain(UIColor(red: 0.975, green: 0.958, blue: 0.925, alpha: 1))
    static let layout = PageLayout(size: CGSize(width: 638, height: 850), items: [
        .text(id: "title", frame: CGRect(x: 58, y: 64, width: 522, height: 52)),
        .text(id: "essay", frame: CGRect(x: 60, y: 144, width: 518, height: 596), columns: 2, gutter: 24),
        // It lies across both columns, and each of them follows its own side.
        PageItem(id: "ampersand", frame: ampersand.frame(at: CGPoint(x: 156, y: 293), height: 335),
                 runaround: Runaround(.contour(ampersand.outline), outset: 12.5, side: .largest, minimumTextWidth: 66),
                 content: .picture(ampersand.picture)),
        .text(id: "folio", frame: CGRect(x: 58, y: 792, width: 522, height: 16)),
    ], stories: [
        PageStory(id: "title", text: .styled("The twenty-seventh letter", Typeface.italic(41), leading: 48, alignment: .center)
            .tightened(at: 0, by: 3), frames: ["title"]),
        PageStory(id: "essay", text: .body(essay, size: 11.2, leading: 14.8), frames: ["essay"], wrapping: .bookish),
        PageStory(id: "folio", text: .styled("27", Typeface.serif(11), leading: 14, color: vermilion, alignment: .center),
                  frames: ["folio"]),
    ])

    private static let vermilion = UIColor(red: 0.80, green: 0.19, blue: 0.12, alpha: 1)
    private static let ampersand = Glyph("&", Typeface.italic(1150), vermilion)

    private static let essay = """
        There was a time when the alphabet had one more letter than it has now. Children learned it last, after Z, and they \
        learned to say it in a way that explained itself. A letter that could also be a word was read out as one: A, per se A; \
        I, per se I. Per se is Latin for by itself. So at the end of the lesson, with everybody looking at the door, the whole \
        class sang out X, Y, Z and, per se, and. Say that every morning for a hundred years and see what is left of it. By the \
        1830s it had worn down to a single word, and the word was ampersand.
        The sign is a good deal older than its name. It is the Latin et, written by people in a hurry. Somebody scratched one \
        on a wall in Pompeii, e and t leaning together like two friends on the way home, and in the year 79 the wall was \
        buried in ash. Seven centuries later the scribes of Charlemagne had folded the two letters into one. By then hardly \
        anybody could have said which stroke was which, and it has been changing ever since. In 1953 the typographer Jan \
        Tschichold published a small book of nothing but ampersands, hundreds of them, laid out like butterflies.
        Upright type makes a sensible knot of it, a clerk’s sign, fit for invoices. The italic is another matter. Give an \
        engraver a slanting letter and no rules, and he remembers that it was once two, and lets them dance. The e curls over, \
        the t throws out an arm, and a stroke that has no business there at all swings back under the line for the pleasure of \
        coming home. This one goes back to a type cut in Birmingham in the 1750s for John Baskerville, who had taught \
        handwriting and carved headstones before he ever printed a page, and who knew what a pen does when it is happy.
        People still choose a typeface by its ampersand, as they might choose a dog by its ears. They’ll tell you to take the \
        italic one even in an upright line, because it’s the better dancer. It stands between the names over a shop, and \
        between the names on a wedding invitation, and it does what the word can’t: it holds both of them by the hand. \
        Programmers use it too. They use it in pairs, to say that two things must be true at once, which isn’t a bad \
        description of a marriage either.
        The French call it the esperluette, which sounds like something small that hops. The Germans call it the and-sign, and \
        get on with it.
        Strictly speaking it is no use for anything. The word has three letters, and nobody ever ran out of paper for want of \
        two. But a page isn’t made of meaning alone. Somewhere on it there ought to be one thing that is there because it is \
        beautiful & for no other reason.
        """
}
