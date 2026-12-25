import Circumflex
import UIKit

/// Four text frames with one to four columns, in type that suits the length of their lines.
enum ColumnsPage {
    static let layout = PageLayout(size: CGSize(width: 638, height: 850), items: [
        .filled("panel", .tint, frame: CGRect(x: 42, y: 182, width: 554, height: 168)),
        .filled("rule", .ink, frame: CGRect(x: 42, y: 90, width: 554, height: 0.5)),
        .text(id: "title", frame: CGRect(x: 42, y: 40, width: 554, height: 44)),
        .text(id: "one", frame: CGRect(x: 42, y: 106, width: 554, height: 58)),
        .text(id: "two", frame: CGRect(x: 42, y: 182, width: 554, height: 168), columns: 2, gutter: 22,
              insets: Edges(top: 16, left: 20, bottom: 14, right: 20)),
        .text(id: "three", frame: CGRect(x: 42, y: 374, width: 554, height: 208), columns: 3, gutter: 16),
        .filled("lower rule", .clay, frame: CGRect(x: 42, y: 602, width: 554, height: 0.75)),
        .text(id: "four", frame: CGRect(x: 42, y: 620, width: 554, height: 150), columns: 4, gutter: 14),
    ], stories: [
        PageStory(id: "title", text: .styled("The length of a line", Typeface.display(38), leading: 42), frames: ["title"]),
        PageStory(id: "one", text: .styled(one, Typeface.italic(20), leading: 26, color: .faint), frames: ["one"],
                  wrapping: .balanced),
        PageStory(id: "two", text: .body(two, size: 14, leading: 17), frames: ["two"], wrapping: .bookish),
        PageStory(id: "three", text: .body(three), frames: ["three"], wrapping: .bookish),
        PageStory(id: "four", text: .body(four, size: 9.4, leading: 11.5), frames: ["four"], wrapping: .bookish),
    ])

    private static let one = """
        One column across the whole page is a long way for the eye to travel, so the type has to be large, and the lines well \
        apart, or you’ll lose your place on the way back.
        """

    private static let two = """
        Two columns halve the journey. The type can come down in size, and each line still holds the nine or ten words that \
        most people read comfortably. This frame has a margin inside it as well, so that its text stands clear of the edges of \
        the panel behind.
        The space between columns is the gutter. It should be plainly wider than the space between words, or the eye will jump \
        across it, and not so wide that the columns drift apart and look like strangers. As much as the distance between two \
        lines, or a little more, is a good place to start.
        """

    private static let three = """
        Three is where most magazines settle. It gives a designer something to build with: a picture can take one column, or \
        two, or all three, and a headline can run over any of them. The lines hold six or seven words, short enough to be taken \
        in at a glance and long enough to hyphenate without shame.
        A frame with three columns is still one frame. Text runs to the foot of the first, then starts again at the head of the \
        second, and if you drag the frame’s lower edge up, the words move along to make up for it. Nothing has to be cut up and \
        poured again by hand.
        It’s the most forgiving number as well. A caption can sit under a picture in one column while the story goes on in the \
        other two. A quotation can be lifted out and set across a pair of them. Leave one empty and you have a margin wide \
        enough for notes, which looks generous and costs nothing but paper.
        Rivers of white are less of a danger here than in anything narrower, though they do turn up. Hyphenation is usually the \
        answer, and after that a word changed here or there. Editors used to sit beside the compositor and do exactly that, \
        cutting a line to fit and never telling the writer.
        Try it. Take hold of a corner and make the frame narrower, and the three columns share out what’s left between them. \
        Then open the inspector and ask for two. They needn’t come out level. If the text stops halfway down the last one, \
        that’s where a small picture goes, or a line about the author, or nothing at all.
        """

    private static let four = """
        Four columns belong to newspapers, indexes and the backs of packets. With three or four words to a line there’s a break \
        every second or so, which feels quick, and suits things that are looked up and not read through.
        Look at how a timetable or a price list is set and you’ll see what narrow columns are good at. The eye drops straight \
        down and stops when it finds what it came for. Nobody is asked to settle in.
        There’s room for more of them, too. Small type takes up less of the page, so a newspaper can fit the football, the \
        weather and the chess problem on a sheet that a novel would fill with one conversation.
        It’s hard work for justified text. The fewer spaces there are, the more each has to stretch, so this is where hyphens \
        earn their keep, and where it pays to weigh up a paragraph as a whole and not a line at a time.
        Names and long words are the worst of it. If the spaces still look loose, let the right-hand edge go ragged: nobody ever \
        complained that a timetable wasn’t square.
        A heading every few inches helps, since there’s little else to tell one gray strip from the next. And keep pictures to \
        whole columns where you can. There isn’t the width to share a line with one.
        Small type wants its lines a little further apart than you’d think, in proportion. These are nine and a half points on \
        eleven and a half.
        """
}
