import Circumflex
import UIKit

/// The page the app opens on: a feature in a magazine about type, 225 by 300 millimeters.
///
/// The grid is three columns of 174 points with 16 between them. Everything is hung from it, and the text sits on lines 13
/// points apart.
enum MagazinePage {
    static let layout = PageLayout(size: CGSize(width: 638, height: 850), items: [
        .filled("rule", .ink, frame: CGRect(x: 42, y: 50, width: 554, height: 0.5)),
        .filled("panel", .tint, frame: CGRect(x: 42, y: 646, width: 174, height: 156)),
        .filled("lower rule", .clay, frame: CGRect(x: 232, y: 646, width: 364, height: 0.75)),
        .text(id: "running head", frame: CGRect(x: 42, y: 34, width: 260, height: 12)),
        .text(id: "issue", frame: CGRect(x: 336, y: 34, width: 260, height: 12)),
        .text(id: "kicker", frame: CGRect(x: 42, y: 61, width: 260, height: 12)),
        .text(id: "headline", frame: CGRect(x: 42, y: 80, width: 554, height: 118)),
        .text(id: "standfirst", frame: CGRect(x: 42, y: 204, width: 364, height: 66)),
        .text(id: "body", frame: CGRect(x: 42, y: 288, width: 554, height: 338), columns: 3, gutter: 16),
        .text(id: "continued label", frame: CGRect(x: 232, y: 654, width: 364, height: 12)),
        .text(id: "continued", frame: CGRect(x: 232, y: 672, width: 364, height: 130), columns: 2, gutter: 16),
        .text(id: "try", frame: CGRect(x: 42, y: 646, width: 174, height: 156),
              insets: Edges(top: 14, left: 14, bottom: 10, right: 12)),
        .text(id: "folio", frame: CGRect(x: 42, y: 818, width: 554, height: 14)),
        .text(id: "pull quote", frame: CGRect(x: 422, y: 405, width: 174, height: 104), insets: Edges(top: 15, bottom: 8),
              runaround: Runaround(.box, outset: 0, behavior: .jumpOver)),
        .picture(id: "jar", image: Amphora.image, frame: CGRect(x: 139, y: 312, width: 170, height: 264),
                 clippingPath: .alphaChannel(), runaround: Runaround(.clippingPath, outset: 11, minimumTextWidth: 48)),
    ], stories: [
        PageStory(id: "running head", text: .label("Circumflex Quarterly", color: .ink), frames: ["running head"]),
        PageStory(id: "issue", text: .label("The runaround issue", color: .faint, alignment: .right), frames: ["issue"]),
        PageStory(id: "kicker", text: .label("The composing room"), frames: ["kicker"]),
        PageStory(id: "headline", text: .styled("Making way for the picture", Typeface.display(60), leading: 57),
                  frames: ["headline"], wrapping: .balanced),
        PageStory(id: "standfirst", text: .styled(standfirst, Typeface.italic(17), leading: 21, color: .faint),
                  frames: ["standfirst"], wrapping: .balanced),
        PageStory(id: "article", text: .body(article), frames: ["body", "continued"], wrapping: .bookish),
        PageStory(id: "pull quote", text: .styled("Nobody reads the shape, but everybody feels it.", Typeface.italic(22),
                                                  leading: 25, color: .clay, alignment: .center),
                  frames: ["pull quote"], wrapping: .balanced),
        PageStory(id: "continued label", text: .label("Making way, continued"), frames: ["continued label"]),
        PageStory(id: "try", text: .suggestions(suggestions), frames: ["try"], wrapping: .balanced),
        PageStory(id: "folio", text: .styled("Set in Baskerville & Gill Sans. The jar is drawn in code.", Typeface.italic(10),
                                             leading: 13, color: .faint, alignment: .center), frames: ["folio"]),
    ])

    private static let standfirst = """
        Running text around a picture used to take a saw & most of an afternoon. Now it takes a finger. The craft hasn’t \
        changed: it’s knowing how much room to leave.
        """

    private static let suggestions = """
        Drag the jar across the columns.
        Pull a corner of the body text, and see where the words go.
        Give the text four columns, or two.
        Tap the quote and change what it says.
        Undo as often as you like.
        """

    private static let article = """
        Every page begins as an argument between a rectangle and everything that isn’t one. The column is the rectangle. It is \
        dependable, it is easy to read, and left to itself it would fill the whole sheet. Then somebody brings in a picture.
        In a metal shop that was a serious matter. Lines were set to a fixed width, the measure, and type could no more flow \
        around a curve than bricks could. So the compositor traced the picture on a proof, worked out how much shorter each line \
        would have to be, set them one at a time and packed the gaps with blank metal, because anything loose would move in the \
        press. Shift the picture by a finger’s width and it was all to do again.
        Now you pick the picture up and put it down somewhere else. The words close behind it and part in front of it, and you \
        can find out what a page wants by trying it. What hasn’t changed is the judgment.
        Stand the text too close and it snags on the outline. Stand it too far off and the picture floats in a puddle of white. \
        Let it into a gap that’s too narrow and you get one word, alone, holding its breath. A good rule is to keep text as far \
        from a picture as the columns are from each other, and to skip any gap that wouldn’t hold two or three words.
        A square picture is easy company. It takes its corner, and the lines beside it are all the same length. Shapes with a \
        waist teach you more. This jar has one below the lip and another above the foot. Follow the edge of the column down: the \
        lines draw out beside the neck, shorten over the shoulder and come home again at the base. Nobody reads the shape, but \
        everybody feels it.
        Narrow lines are hard on justified text. There are fewer spaces to share out what’s left over, so they swell, and holes \
        open up that the eye falls through. The cure is to look at the paragraph as a whole. Take a word back from one line, \
        break a long one in the next, and four lines come out even where one would have been a disaster.
        Turn the page upside down and half close your eyes. Now you can see what the type is doing and not what it’s saying. An \
        even gray is good. A white river running down through a paragraph isn’t, and nor is a ladder of hyphens at the ends of \
        four lines in a row.
        When the column runs out, the story doesn’t have to. It carries on in whatever frame it’s linked to, which is what it’s \
        doing here. Nothing is lost on the way, and nothing has to be pasted in twice.
        So pick up the jar. Put it somewhere it has no business being, and watch the words find their way around. If you don’t \
        like it there, put it back.
        """
}
