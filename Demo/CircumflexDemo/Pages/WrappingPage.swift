import Circumflex
import UIKit

/// The same words in the same width, broken into lines in four ways.
enum WrappingPage {
    static let layout: PageLayout = {
        var page = PageLayout(size: CGSize(width: 638, height: 850), items: [
            .text(id: "title", frame: CGRect(x: 42, y: 40, width: 554, height: 44)),
            .text(id: "standfirst", frame: CGRect(x: 42, y: 86, width: 554, height: 42)),
            .filled("rule", .ink, frame: CGRect(x: 42, y: 138, width: 554, height: 0.5)),
        ], stories: [
            PageStory(id: "title", text: .styled("Where to end a line", Typeface.display(38), leading: 42), frames: ["title"]),
            PageStory(id: "standfirst", text: .styled(standfirst, Typeface.italic(15), leading: 19, color: .faint),
                      frames: ["standfirst"], wrapping: .balanced),
        ])
        for (index, way) in ways.enumerated() {
            let x = 42 + CGFloat(index) * 142, label = "label \(way.id)"
            let note = NSAttributedString.styled(way.note, Typeface.italic(11.5), leading: 14, color: .faint)
            page.items += [
                .text(id: label, frame: CGRect(x: x, y: 152, width: 128, height: 40)),
                .text(id: way.id, frame: CGRect(x: x, y: 204, width: 128, height: 604)),
            ]
            page.stories += [
                PageStory(id: label, text: .label(way.title + "\n", spaceAfter: 2) + note, frames: [label], wrapping: .balanced),
                PageStory(id: way.id, text: article, frames: [way.id],
                          wrapping: TextWrapping(way.mode, hyphenates: way.mode != .character)),
            ]
        }
        return page
    }()

    private static let ways: [(id: String, title: String, note: String, mode: TextWrapping.Mode)] = [
        ("standard", "Standard", "Fills a line, then thinks about the next one", .standard),
        ("balanced", "Balanced", "Makes all the lines about the same length", .balanced),
        ("optimal", "Optimal", "Weighs up the paragraph as a whole", .optimal),
        ("character", "Character", "Breaks when a line is full, even in a word", .character),
    ]

    private static let standfirst = """
        Four settings of the same words in the same width. Look down the right edge of the headings, and at the spaces \
        between the words underneath.
        """

    /// Filled one by one, the lines of both headings leave a single word for the last.
    private static let article: NSAttributedString = heading("How to hide the white in small type\n") + .body("""
        Readers never see spaces until they go wrong. In a narrow column of justified text they go wrong quite easily: a long \
        word won’t fit, so it’s sent down to the next line, and the handful of spaces it leaves behind have to stretch to fill \
        the gap.
        A few of those in a row and a white crack runs down the paragraph. Compositors called them rivers, and turned the proof \
        upside down to look for them, because it’s easier to see the spaces when you can’t read the words.

        """) + heading("\nHeadings want something else again\n", spaceBefore: 12) + .body("""
        There are no spaces to stretch in a heading, but there’s an edge to look at. Fill the lines one by one and the last may \
        be left with a single word on it, like somebody who missed the bus. Make them all about the same length and it looks as \
        if somebody meant it.
        Which way is best depends on what the text is for. A novel wants its paragraphs weighed up. A headline wants balance. A \
        table of numbers wants every character where it belongs.
        """)

    private static func heading(_ text: String, spaceBefore: CGFloat = 0) -> NSAttributedString {
        .styled(text, Typeface.display(16), leading: 18, spaceBefore: spaceBefore, spaceAfter: 6)
    }
}
