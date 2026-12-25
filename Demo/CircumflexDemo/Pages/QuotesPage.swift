import Circumflex
import UIKit

/// Two quotes lifted out of the text they're from, which comes up to every one of their lines. It's by Henry David Thoreau, from
/// the second chapter of "Walden".
enum QuotesPage {
    static let layout = PageLayout(size: CGSize(width: 638, height: 850), items: [
        .text(id: "title", frame: CGRect(x: 42, y: 40, width: 554, height: 44)),
        .filled("rule", .ink, frame: CGRect(x: 42, y: 90, width: 554, height: 0.5)),
        .filled("panel", .tint, frame: CGRect(x: 331, y: 690, width: 265, height: 120)),
        .text(id: "chapter", frame: CGRect(x: 42, y: 108, width: 554, height: 702), columns: 2, gutter: 24),
        .text(id: "stream", frame: CGRect(x: 194, y: 236, width: 250, height: 252), runaround: Runaround(.lines, outset: 13)),
        .text(id: "detail", frame: CGRect(x: 42, y: 640, width: 150, height: 84),
              runaround: Runaround(.lines, outset: Edges(top: 8, bottom: 6, right: 13))),
        .text(id: "try", frame: CGRect(x: 331, y: 690, width: 265, height: 120),
              insets: Edges(top: 14, left: 14, bottom: 10, right: 14), runaround: Runaround(.box, outset: 10)),
    ], stories: [
        PageStory(id: "title", text: .styled("Where I lived, and what I lived for", Typeface.display(34), leading: 42),
                  frames: ["title"]),
        PageStory(id: "chapter", text: .body(chapter, size: 13.2, leading: 17) + .styled(
            "\nHenry David Thoreau, Walden, 1854", Typeface.italic(12), leading: 17, color: .faint, alignment: .right),
                  frames: ["chapter"], wrapping: .bookish),
        PageStory(id: "stream", text: .styled(stream, Typeface.italic(29), leading: 34, color: .clay, alignment: .center),
                  frames: ["stream"]),
        PageStory(id: "detail", text: .styled(detail, Typeface.italic(22), leading: 26, color: .clay), frames: ["detail"]),
        PageStory(id: "try", text: .suggestions(suggestions), frames: ["try"], wrapping: .balanced),
    ])

    /// Both are broken where someone reading aloud would pause.
    private static let stream = """
        Time is but\u{2028}the stream I go\u{2028}a-fishing in. I drink at it;\u{2028}but while I drink I see\u{2028}\
        the sandy bottom\u{2028}and detect how\u{2028}shallow it is.
        """

    private static let detail = "Our life\u{2028}is frittered away\u{2028}by detail."

    private static let suggestions = """
        Drag a quote to somewhere else, or turn it.
        Tap one and change what it says, and the text beside it follows.
        In the inspector, under Runaround, choose the box instead, to see the difference.
        """

    private static let chapter = """
        I went to the woods because I wished to live deliberately, to front only the essential facts of life, and see if I \
        could not learn what it had to teach, and not, when I came to die, discover that I had not lived. I did not wish to \
        live what was not life, living is so dear; nor did I wish to practise resignation, unless it was quite necessary. I \
        wanted to live deep and suck out all the marrow of life, to live so sturdily and Spartan-like as to put to rout all \
        that was not life, to cut a broad swath and shave close, to drive life into a corner, and reduce it to its lowest \
        terms, and, if it proved to be mean, why then to get the whole and genuine meanness of it, and publish its meanness \
        to the world; or if it were sublime, to know it by experience, and be able to give a true account of it in my next \
        excursion.
        Still we live meanly, like ants; though the fable tells us that we were long ago changed into men; like pygmies we \
        fight with cranes; it is error upon error, and clout upon clout, and our best virtue has for its occasion a \
        superfluous and evitable wretchedness. Our life is frittered away by detail. An honest man has hardly need to count \
        more than his ten fingers, or in extreme cases he may add his ten toes, and lump the rest. Simplicity, simplicity, \
        simplicity! I say, let your affairs be as two or three, and not a hundred or a thousand; instead of a million count \
        half a dozen, and keep your accounts on your thumb nail.
        Let us spend one day as deliberately as Nature, and not be thrown off the track by every nutshell and mosquito’s \
        wing that falls on the rails. Let us rise early and fast, or break fast, gently and without perturbation; let \
        company come and let company go, let the bells ring and the children cry, determined to make a day of it.
        Time is but the stream I go a-fishing in. I drink at it; but while I drink I see the sandy bottom and detect how \
        shallow it is. Its thin current slides away, but eternity remains. I would drink deeper; fish in the sky, whose \
        bottom is pebbly with stars. I cannot count one. I know not the first letter of the alphabet. I have always been \
        regretting that I was not as wise as the day I was born. The intellect is a cleaver; it discerns and rifts its way \
        into the secret of things. I do not wish to be any more busy with my hands than is necessary. My head is hands and \
        feet. I feel all my best faculties concentrated in it. My instinct tells me that my head is an organ for burrowing, \
        as some creatures use their snout and fore-paws, and with it I would mine and burrow my way through these hills. I \
        think that the richest vein is somewhere hereabouts; so by the divining rod and thin rising vapors I judge; and here \
        I will begin to mine.
        """
}
