# Cookbook

What you can do with Circumflex, one example at a time. Each has a picture and the code that drew it.

- **New here?** Read [Which type to use](#which-type-to-use) and [A first flow](#a-first-flow). After that you can follow all the
  others, in any order.
- **Looking for something?** [All recipes](#all-recipes) shows a picture of each.
- **Does something look different from what you expected?** There's a [list of the usual reasons](#if-something-looks-wrong).

## Which type to use

Circumflex has three types that lay out text. Most apps need only the first.

| Type | What it is | Use it for |
|---|---|---|
| [`TextFlow`](#textflow-frames-and-columns) | A SwiftUI view. You lay it out like any other, with stacks, padding and offsets. | Text that's part of your app: an article, a card, a welcome screen, an answer from an AI. **Start with this one.** |
| [`PageLayout`](#pagelayout-pages-to-arrange-and-save) | A page: a list of text frames and pictures, each with a position and a size in points. You show it in a `LayoutCanvas`, or in UIKit in a `LayoutCanvasView`. | A page that people arrange with their fingers, that's saved, or that looks the same everywhere: a poster, a flyer, a photo book. |
| [`PageComposer`](#pagecomposer-pdfs-images-and-long-texts) | It lays out and draws a `PageLayout` without showing it on the screen. | A PDF, a printout, a picture of a page, or finding out how much text fits on one. |

**Why isn't one enough?** Because there are two answers to the question of who decides where things are. Here's the same page made
in both ways, each on a narrow screen and on a wide one:

<p><img src="Images/Cookbook/types.webp" width="720" alt="The same text with a pear, four times. As a TextFlow it has shorter lines on the narrow screen, in type of the same size. As a PageLayout it has the same lines there, only smaller."></p>

- **In a `TextFlow`, SwiftUI decides.** On the narrow screen the lines are shorter and the type stays as large as it was. The text
  follows dark mode, and it gets larger for people who have chosen larger type. But nothing in it has a place that's written down.
  If people should move things around, and find them there the next day, you'd have to write all of that yourself.
- **On a `PageLayout`, the page decides.** Everything has a place that's written down. So people can move things and undo that, your
  app can save where they are, and what's printed is what was on the screen. But on the narrow screen the whole page gets smaller,
  type and all.

**And why a third?** A `PageLayout` only says where the frames are, and not which words end up in them. On the screen, the canvas
works that out. Where there is no canvas, as for a PDF, a `PageComposer` does.

Apart from that, a flow and a page are the same. Both take an
[`AttributedString`](#attributedstring-fonts-colors-and-paragraphs) with the fonts and colors of the text, and a
[`TextWrapping`](#textwrapping-where-lines-break) that says where its lines break. In both, text goes around things by the same
rules. So a text can move from one to the other, and [this table](#pagelayout-pages-to-arrange-and-save) says what's called what.

Two more things that help you choose:

- **In a UIKit app**, show a page with [`LayoutCanvasView`](#show-a-page-in-uikit), or put a `TextFlow` in a `UIHostingController`.
- **If people should select the text, or tap links in it**, use a `Text` from SwiftUI. Neither a flow nor a page can do that.

## A first flow

<p><img src="Images/Cookbook/first-flow.webp" width="720" alt="Three steps: a text by itself, the text with an orange circle lying on it, and the text going around the circle"></p>

[Add the package](../README.md#installation) to your app first. After that, this is all the code there is to it. The numbers are
the ones in the picture:

```swift
import Circumflex
import SwiftUI

struct FirstFlow: View {
    let story = """
        Time is but the stream I go a-fishing in. I drink at it; but while I drink I see the sandy \
        bottom and detect how shallow it is. Its thin current slides away, but eternity remains. I \
        would drink deeper; fish in the sky, whose bottom is pebbly with stars.
        """

    var body: some View {
        // 1. A flow has a text, and a frame is where the text goes.
        TextFlow(story) {
            ZStack(alignment: .trailing) {
                TextFlowFrame()

                // 2. You can put any other view there as well …
                Circle()
                    .fill(.orange)
                    .frame(width: 72, height: 72)
                    // 3. … and have the text go around it.
                    .textFlowsAround(Circle())
            }
        }
        // Only as tall as its text
        .fixedSize(horizontal: false, vertical: true)
        .padding()
    }
}
```

Five things to know before you go on:

- **A frame takes all the space there is.** Without the `fixedSize`, this flow would fill the screen. The text would be at the top
  and the circle in the middle, where the two never meet. In a [scroll view](#put-a-flow-in-a-scroll-view) you don't need it,
  because a flow is as tall as its text there anyway.
- **Text that doesn't fit isn't shown.** Make the frame larger then, add [another one](#continue-in-another-frame), or use a scroll
  view.
- **Text needs some room around it**, which is what `.padding()` is for. At the very edge of the screen, hyphens and commas that
  [stick out a little](#textwrapping-where-lines-break) would be cut off.
- **Views that you put straight into a flow lie on top of each other**, centered, as in a `ZStack`. Use an `HStack` or a `VStack`
  to have them side by side or one below another.
- **Code that begins with `TextFlow` goes into the `body` of a view. Code that makes a text goes into a property or a function**, as
  in [the next recipe](#choose-a-font-and-a-color), because SwiftUI doesn't take lines like `text.font = .title` in a `body`.

**The other recipes leave out the padding, and use names for things of yours.** Put in your own text, picture or color for these:

| Names | What they are |
|---|---|
| `story`, `shortStory`, `secondStory`, `paragraph`, `title`, `headline`, `quotation`, `poem`, `digits` | Texts (`AttributedString`). In the pictures they're set in Baskerville, and [this is how](#align-indent-and-space-paragraphs). |
| `pear`, `pearOnWhite`, `balloon`, `hills` | Pictures (`UIImage`) |
| `clay`, `sand`, `ochre`, `sea`, `night`, `paper` | Colors (`Color`) |

Most of the pictures show a layout that's 664 points wide, which fits on an iPad held upright. On a phone, take fewer columns.

## All recipes

<table>
<tr><th colspan="4" align="left"><a href="#attributedstring-fonts-colors-and-paragraphs"><code>AttributedString</code>: fonts, colors and paragraphs</a></th></tr>
<tr>
<td width="25%" valign="top"><a href="#choose-a-font-and-a-color"><img src="Images/Cookbook/font-and-color.webp" alt=""></a><br><a href="#choose-a-font-and-a-color">Choose a font and a color</a></td>
<td width="25%" valign="top"><a href="#color-some-of-the-words"><img src="Images/Cookbook/colored-words.webp" alt=""></a><br><a href="#color-some-of-the-words">Color some of the words</a></td>
<td width="25%" valign="top"><a href="#make-words-bold-or-italic-with-markdown"><img src="Images/Cookbook/markdown.webp" alt=""></a><br><a href="#make-words-bold-or-italic-with-markdown">Make words bold or italic with Markdown</a></td>
<td width="25%" valign="top"><a href="#put-a-headline-over-the-text"><img src="Images/Cookbook/with-headline.webp" alt=""></a><br><a href="#put-a-headline-over-the-text">Put a headline over the text</a></td>
</tr>
<tr>
<td valign="top"><a href="#align-indent-and-space-paragraphs"><img src="Images/Cookbook/paragraphs.webp" alt=""></a><br><a href="#align-indent-and-space-paragraphs">Align, indent and space paragraphs</a></td>
<td valign="top"><a href="#make-a-list-with-bullets"><img src="Images/Cookbook/list.webp" alt=""></a><br><a href="#make-a-list-with-bullets">Make a list with bullets</a></td>
<td valign="top"><a href="#show-markdown-with-headings-and-lists"><img src="Images/Cookbook/headings.webp" alt=""></a><br><a href="#show-markdown-with-headings-and-lists">Show Markdown with headings and lists</a></td>
<td valign="top"><a href="#let-the-type-follow-the-size-people-have-chosen"><img src="Images/Cookbook/plain-text.webp" alt=""></a><br><a href="#let-the-type-follow-the-size-people-have-chosen">Let the type follow the size people have chosen</a></td>
</tr>
<tr>
<td valign="top"><a href="#put-a-symbol-between-the-words"><img src="Images/Cookbook/symbol.webp" alt=""></a><br><a href="#put-a-symbol-between-the-words">Put a symbol between the words</a></td>
<td></td>
<td></td>
<td></td>
</tr>
<tr><th colspan="4" align="left"><a href="#textwrapping-where-lines-break"><code>TextWrapping</code>: where lines break</a></th></tr>
<tr>
<td valign="top"><a href="#balance-a-headline"><img src="Images/Cookbook/headlines.webp" alt=""></a><br><a href="#balance-a-headline">Balance a headline</a></td>
<td valign="top"><a href="#get-rid-of-wide-gaps-in-justified-text"><img src="Images/Cookbook/body.webp" alt=""></a><br><a href="#get-rid-of-wide-gaps-in-justified-text">Get rid of wide gaps in justified text</a></td>
<td valign="top"><a href="#wrap-each-paragraph-in-its-own-way"><img src="Images/Cookbook/article.webp" alt=""></a><br><a href="#wrap-each-paragraph-in-its-own-way">Wrap each paragraph in its own way</a></td>
<td valign="top"><a href="#break-lines-anywhere"><img src="Images/Cookbook/pi.webp" alt=""></a><br><a href="#break-lines-anywhere">Break lines anywhere</a></td>
</tr>
<tr><th colspan="4" align="left"><a href="#textflow-frames-and-columns"><code>TextFlow</code>: frames and columns</a></th></tr>
<tr>
<td valign="top"><a href="#set-text-in-columns"><img src="Images/Cookbook/columns.webp" alt=""></a><br><a href="#set-text-in-columns">Set text in columns</a></td>
<td valign="top"><a href="#continue-in-another-frame"><img src="Images/Cookbook/frames.webp" alt=""></a><br><a href="#continue-in-another-frame">Continue in another frame</a></td>
<td valign="top"><a href="#fill-a-circle-or-another-shape"><img src="Images/Cookbook/shapes.webp" alt=""></a><br><a href="#fill-a-circle-or-another-shape">Fill a circle or another shape</a></td>
<td valign="top"><a href="#make-the-type-as-large-as-fits"><img src="Images/Cookbook/recap.webp" alt=""></a><br><a href="#make-the-type-as-large-as-fits">Make the type as large as fits</a></td>
</tr>
<tr>
<td valign="top"><a href="#set-a-headline-over-a-full-screen-photo"><img src="Images/Cookbook/photo.webp" alt=""></a><br><a href="#set-a-headline-over-a-full-screen-photo">Set a headline over a full-screen photo</a></td>
<td valign="top"><a href="#put-a-flow-in-a-scroll-view"><img src="Images/Cookbook/scrolling.webp" alt=""></a><br><a href="#put-a-flow-in-a-scroll-view">Put a flow in a scroll view</a></td>
<td valign="top"><a href="#add-a-read-more-button"><img src="Images/Cookbook/read-more.webp" alt=""></a><br><a href="#add-a-read-more-button">Add a “Read more” button</a></td>
<td></td>
</tr>
<tr><th colspan="4" align="left"><a href="#textflow-around-pictures-and-other-views"><code>TextFlow</code>: around pictures and other views</a></th></tr>
<tr>
<td valign="top"><a href="#run-text-around-a-picture"><img src="Images/Cookbook/picture.webp" alt=""></a><br><a href="#run-text-around-a-picture">Run text around a picture</a></td>
<td valign="top"><a href="#drag-a-picture-through-the-text"><img src="Images/Cookbook/dragged.webp" alt=""></a><br><a href="#drag-a-picture-through-the-text">Drag a picture through the text</a></td>
<td valign="top"><a href="#run-text-around-a-circle-or-another-shape"><img src="Images/Cookbook/portrait.webp" alt=""></a><br><a href="#run-text-around-a-circle-or-another-shape">Run text around a circle or another shape</a></td>
<td valign="top"><a href="#put-a-picture-with-a-caption-in-a-corner"><img src="Images/Cookbook/figure.webp" alt=""></a><br><a href="#put-a-picture-with-a-caption-in-a-corner">Put a picture with a caption in a corner</a></td>
</tr>
<tr>
<td valign="top"><a href="#keep-text-on-one-side-of-a-picture"><img src="Images/Cookbook/one-side.webp" alt=""></a><br><a href="#keep-text-on-one-side-of-a-picture">Keep text on one side of a picture</a></td>
<td valign="top"><a href="#leave-narrow-gaps-empty"><img src="Images/Cookbook/narrow-gaps.webp" alt=""></a><br><a href="#leave-narrow-gaps-empty">Leave narrow gaps empty</a></td>
<td valign="top"><a href="#put-a-quote-in-the-middle-of-the-text"><img src="Images/Cookbook/quote.webp" alt=""></a><br><a href="#put-a-quote-in-the-middle-of-the-text">Put a quote in the middle of the text</a></td>
<td valign="top"><a href="#start-with-a-drop-cap"><img src="Images/Cookbook/initial.webp" alt=""></a><br><a href="#start-with-a-drop-cap">Start with a drop cap</a></td>
</tr>
<tr>
<td valign="top"><a href="#continue-below-a-picture-or-in-the-next-column"><img src="Images/Cookbook/skipped.webp" alt=""></a><br><a href="#continue-below-a-picture-or-in-the-next-column">Continue below a picture, or in the next column</a></td>
<td valign="top"><a href="#write-inside-a-ring"><img src="Images/Cookbook/ring.webp" alt=""></a><br><a href="#write-inside-a-ring">Write inside a ring</a></td>
<td valign="top"><a href="#write-inside-a-picture"><img src="Images/Cookbook/inside.webp" alt=""></a><br><a href="#write-inside-a-picture">Write inside a picture</a></td>
<td valign="top"><a href="#put-a-picture-between-two-texts"><img src="Images/Cookbook/two-stories.webp" alt=""></a><br><a href="#put-a-picture-between-two-texts">Put a picture between two texts</a></td>
</tr>
<tr><th colspan="4" align="left"><a href="#textflow-movement-and-change"><code>TextFlow</code>: movement and change</a></th></tr>
<tr>
<td valign="top"><a href="#have-lines-step-aside-for-something-that-moves"><img src="Images/Cookbook/passing.webp" alt=""></a><br><a href="#have-lines-step-aside-for-something-that-moves">Have lines step aside for something that moves</a></td>
<td valign="top"><a href="#make-room-for-something-that-appears"><img src="Images/Cookbook/opening.webp" alt=""></a><br><a href="#make-room-for-something-that-appears">Make room for something that appears</a></td>
<td valign="top"><a href="#fade-in-new-words-as-in-a-chat"><img src="Images/Cookbook/answer.webp" alt=""></a><br><a href="#fade-in-new-words-as-in-a-chat">Fade in new words, as in a chat</a></td>
<td></td>
</tr>
<tr><th colspan="4" align="left"><a href="#textflow-words-and-lines"><code>TextFlow</code>: words and lines</a></th></tr>
<tr>
<td valign="top"><a href="#highlight-words-as-theyre-read-out-loud"><img src="Images/Cookbook/read-aloud.webp" alt=""></a><br><a href="#highlight-words-as-theyre-read-out-loud">Highlight words as they’re read out loud</a></td>
<td valign="top"><a href="#mark-search-results"><img src="Images/Cookbook/found.webp" alt=""></a><br><a href="#mark-search-results">Mark search results</a></td>
<td valign="top"><a href="#make-a-word-cloud"><img src="Images/Cookbook/cloud.webp" alt=""></a><br><a href="#make-a-word-cloud">Make a word cloud</a></td>
<td valign="top"><a href="#number-the-lines"><img src="Images/Cookbook/numbered.webp" alt=""></a><br><a href="#number-the-lines">Number the lines</a></td>
</tr>
<tr><th colspan="4" align="left"><a href="#pagelayout-pages-to-arrange-and-save"><code>PageLayout</code>: pages to arrange and save</a></th></tr>
<tr>
<td valign="top"><a href="#make-a-page-and-show-it"><img src="Images/Cookbook/page.webp" alt=""></a><br><a href="#make-a-page-and-show-it">Make a page and show it</a></td>
<td valign="top"><a href="#change-whats-on-a-page"><img src="Images/Cookbook/changed.webp" alt=""></a><br><a href="#change-whats-on-a-page">Change what’s on a page</a></td>
<td valign="top"><a href="#let-people-rearrange-a-page"><img src="Images/Cookbook/editor.webp" alt=""></a><br><a href="#let-people-rearrange-a-page">Let people rearrange a page</a></td>
<td valign="top"><a href="#let-people-edit-a-pages-text-and-its-color"><img src="Images/Cookbook/card.webp" alt=""></a><br><a href="#let-people-edit-a-pages-text-and-its-color">Let people edit a page’s text and its color</a></td>
</tr>
<tr>
<td valign="top"><a href="#save-a-page-and-open-it-again"><img src="Images/Cookbook/saved.webp" alt=""></a><br><a href="#save-a-page-and-open-it-again">Save a page and open it again</a></td>
<td valign="top"><a href="#clip-pictures-to-a-shape"><img src="Images/Cookbook/cut-outs.webp" alt=""></a><br><a href="#clip-pictures-to-a-shape">Clip pictures to a shape</a></td>
<td valign="top"><a href="#turn-a-quote"><img src="Images/Cookbook/turned.webp" alt=""></a><br><a href="#turn-a-quote">Turn a quote</a></td>
<td valign="top"><a href="#put-text-on-top-of-a-picture"><img src="Images/Cookbook/cover.webp" alt=""></a><br><a href="#put-text-on-top-of-a-picture">Put text on top of a picture</a></td>
</tr>
<tr>
<td valign="top"><a href="#link-text-frames"><img src="Images/Cookbook/chain.webp" alt=""></a><br><a href="#link-text-frames">Link text frames</a></td>
<td valign="top"><a href="#animate-the-changes-on-a-page"><img src="Images/Cookbook/effects.webp" alt=""></a><br><a href="#animate-the-changes-on-a-page">Animate the changes on a page</a></td>
<td valign="top"><a href="#show-a-page-in-uikit"><img src="Images/Cookbook/uikit.webp" alt=""></a><br><a href="#show-a-page-in-uikit">Show a page in UIKit</a></td>
<td></td>
</tr>
<tr><th colspan="4" align="left"><a href="#pagecomposer-pdfs-images-and-long-texts"><code>PageComposer</code>: PDFs, images and long texts</a></th></tr>
<tr>
<td valign="top"><a href="#split-a-long-text-into-pages"><img src="Images/Cookbook/pages.webp" alt=""></a><br><a href="#split-a-long-text-into-pages">Split a long text into pages</a></td>
<td valign="top"><a href="#make-a-pdf-and-share-or-print-it"><img src="Images/Cookbook/pdf.webp" alt=""></a><br><a href="#make-a-pdf-and-share-or-print-it">Make a PDF, and share or print it</a></td>
<td valign="top"><a href="#make-an-image-of-a-page-or-a-flow"><img src="Images/Cookbook/image.webp" alt=""></a><br><a href="#make-an-image-of-a-page-or-a-flow">Make an image of a page or a flow</a></td>
<td></td>
</tr>
</table>

## `AttributedString`: fonts, colors and paragraphs

Fonts and colors are part of the text. You put them into an `AttributedString`, which is Swift's own type for text with a style,
and give that to a `TextFlow` or to a page. **The color has to be in the text**: `.foregroundStyle(.red)` on a flow does nothing.

If your text needs no style at all, a plain `String` will do, as in the [first flow](#a-first-flow).

### Choose a font and a color

<p><img src="Images/Cookbook/font-and-color.webp" width="720" alt="Good morning, once in bold red letters and once in indigo italics"></p>

Set `font` and `foregroundColor` on the text, and give the text to a flow:

```swift
struct Greeting: View {
    var body: some View {
        TextFlow(text) {
            TextFlowFrame()
        }
    }

    private var text: AttributedString {
        var text = AttributedString("Good morning")
        text.font = .largeTitle.bold()
        text.foregroundColor = .red
        return text
    }
}
```

For any other font, whether it's your own or comes with iOS, set `uiKit.font` to a `UIFont`:

```swift
var text = AttributedString("Good morning")
text.uiKit.font = UIFont(name: "Baskerville-Italic", size: 36)
text.foregroundColor = .indigo
```

- `text.font` is for text styles such as `.body` and `.largeTitle`, which can be bold or italic. From iOS 26 on, it takes every
  other `Font` as well. On iOS 18 those are ignored, while `uiKit.font` works everywhere.
- Text without a color is black, and white in dark mode. Colors like `.red`, and those in your asset catalog, change with dark mode
  too.
- On [a page](#make-a-page-and-show-it) it's the same text: `PageStory(text: text, frames: ["title"])`. The only difference is that
  text without a color stays black there, in dark mode too.

### Color some of the words

<p><img src="Images/Cookbook/colored-words.webp" width="720" alt="A text about pears. The words “from the inside out” are red, and “pear” is highlighted in yellow each time."></p>

Find the words in the text, and set the color of only that part:

```swift
var text = AttributedString("""
    Pick a pear while it’s hard, because a pear ripens from the inside out. Press it just below \
    the stem. If it gives a little, the pear is ready.
    """)
text.uiKit.font = UIFont(name: "Baskerville", size: 26)

// One place in the text
if let range = text.range(of: "from the inside out") {
    text[range].foregroundColor = .red
}

// Every place where it says “pear”
for range in text.characters.ranges(of: "pear") {
    text[range].backgroundColor = .yellow
}
```

These work the same way, for part of a text (`text[range]`) or for all of it (`text`):

| Set this | To this | For |
|---|---|---|
| `foregroundColor` | `.red` | The color of the letters |
| `backgroundColor` | `.yellow` | The color behind them |
| `font`, or `uiKit.font` | `.title`, or a `UIFont` | Another font or size |
| `inlinePresentationIntent` | `.stronglyEmphasized` or `.emphasized` | Bold or italic, in the font that the words have |
| `underlineStyle`, `strikethroughStyle` | `.single` | A line under the words, or through them |
| `kern` | `1.5` | More space between letters, in points |
| `baselineOffset` | `6` | Words that are raised, or lowered with a number below 0 |

### Make words bold or italic with Markdown

<p><img src="Images/Cookbook/markdown.webp" width="720" alt="Two paragraphs about pears with some words in bold, one in italics, and a sentence that’s crossed out"></p>

`AttributedString(localized:)` reads the Markdown in a text that you write in your code. Bold and italic words use the bold and the
italic of whatever font you choose:

```swift
var text = AttributedString(localized: """
    Press the pear **just below the stem**, and *very* gently. ~~Squeeze its belly.~~

    Is it hard? Put it next to a banana for a day.
    """)
text.uiKit.font = UIFont(name: "Baskerville", size: 26)
```

- A plain `String` isn't read as Markdown. `TextFlow("**Good** morning")` shows the asterisks.
- This reads only what's within a line. For headings and lists, and for Markdown that comes from a server or a language model,
  there's [a recipe of its own](#show-markdown-with-headings-and-lists).

### Put a headline over the text

<p><img src="Images/Cookbook/with-headline.webp" width="720" alt="A large red headline, How to Ripen a Pear, with two lines of text under it"></p>

Style the headline and the text one after another, and add them up. The `\n` ends the headline's line:

```swift
var headline = AttributedString("How to Ripen a Pear\n")
headline.uiKit.font = UIFont(name: "Baskerville-SemiBold", size: 30)
headline.foregroundColor = .red

// A little space under it
let style = NSMutableParagraphStyle()
style.paragraphSpacing = 6
headline.mergeAttributes(AttributeContainer([.paragraphStyle: style]))

var article = AttributedString("""
    Pick it while it’s hard, and leave it on the table for a few days. In a paper bag with a \
    banana it takes half as long. Then press it just below the stem.
    """)
article.uiKit.font = UIFont(name: "Baskerville", size: 20)

let text = headline + article
```

If the text has columns, that headline is in the first of them. For one that goes across all columns, put a `Text` above the frame:

```swift
TextFlow(article) {
    VStack(alignment: .leading, spacing: 12) {
        Text("How to Ripen a Pear")
            .font(.title.bold())
        TextFlowFrame(columns: 2)
    }
}
```

### Align, indent and space paragraphs

<p><img src="Images/Cookbook/paragraphs.webp" width="720" alt="The same two paragraphs twice: with a ragged right edge and tight lines, and justified, with more space between the lines and the second paragraph indented"></p>

All of that is in an `NSMutableParagraphStyle`, which you merge into the text. This function makes a paragraph look as it does in a
book:

```swift
func bookText(_ words: String, indent: CGFloat = 0) -> AttributedString {
    let style = NSMutableParagraphStyle()
    style.alignment = .justified
    style.lineSpacing = 3
    style.firstLineHeadIndent = indent

    var text = AttributedString(words)
    text.uiKit.font = UIFont(name: "Baskerville", size: 16)
    text.mergeAttributes(AttributeContainer([.paragraphStyle: style]))

    // How its lines break. The next group of recipes is about that.
    text.textWrapping = TextWrapping(.optimal, hyphenates: true, hangsPunctuation: true)
    return text
}
```

The `story` in the other recipes is made with it. A line break ends each paragraph, and all but the first are indented:
`bookText("I went to the woods …\n") + bookText("Let us spend one day …", indent: 16)`.

| Property of the style | What it does |
|---|---|
| `alignment` | `.left`, `.center`, `.right` or `.justified` |
| `lineSpacing` | Space between the lines of a paragraph, in points |
| `paragraphSpacing` | Space after each paragraph |
| `firstLineHeadIndent` | How far the first line of a paragraph is indented |
| `headIndent`, `tailIndent` | How far all the other lines are indented, and where lines end. `tailIndent = -20` ends them 20 points before the edge |

### Make a list with bullets

<p><img src="Images/Cookbook/list.webp" width="720" alt="Three items with bullets. The second takes two lines, and both of them start at the same distance from the edge."></p>

Begin each item with a bullet and a tab (`\t`). `headIndent` is for the lines after the first one, so that they start below the
words and not below the bullet:

```swift
func list(_ items: [String]) -> AttributedString {
    let style = NSMutableParagraphStyle()
    style.paragraphSpacing = 6
    // The words start 22 points from the edge, after the bullet and on every line below it.
    style.tabStops = [NSTextTab(textAlignment: .natural, location: 22)]
    style.headIndent = 22

    var text = AttributedString(items.map { "•\t" + $0 }.joined(separator: "\n"))
    text.uiKit.font = UIFont(name: "Baskerville", size: 20)
    text.mergeAttributes(AttributeContainer([.paragraphStyle: style]))
    return text
}
```

The list in the picture:

```swift
TextFlow(list([
    "Pick it while it’s hard.",
    "Leave it on the table for a few days. In a paper bag with a banana it takes half as long.",
    "Press it just below the stem. If it gives a little, it’s ready.",
])) {
    TextFlowFrame()
}
```

For numbers, write `"1.\t"`, `"2.\t"` and so on in place of the bullet.

### Show Markdown with headings and lists

<p><img src="Images/Cookbook/headings.webp" width="720" alt="On the left a text in Markdown, with number signs, asterisks and hyphens. On the right the same text with a large heading, bold and italic words, and bullets."></p>

Go through the text line by line. How a line begins tells you what it is, and so which font and paragraph style it gets:

```swift
func text(fromMarkdown markdown: String) -> AttributedString {
    var text = AttributedString()
    for line in markdown.split(separator: "\n") {
        var words = String(line)
        var font = UIFont(name: "Baskerville", size: 18)
        let style = NSMutableParagraphStyle()
        style.paragraphSpacing = 8

        if words.hasPrefix("## ") {
            // A heading
            words.removeFirst(3)
            font = UIFont(name: "Baskerville-SemiBold", size: 26)
        } else if words.hasPrefix("- ") {
            // An item of a list
            words = "•\t" + words.dropFirst(2)
            style.tabStops = [NSTextTab(textAlignment: .natural, location: 20)]
            style.headIndent = 20
        }

        var paragraph = boldAndItalic(words)
        paragraph.uiKit.font = font
        paragraph.mergeAttributes(AttributeContainer([.paragraphStyle: style]))

        if !text.characters.isEmpty { text += "\n" }
        text += paragraph
    }
    return text
}

/// Reads the asterisks in a line. If it can't, the line stays as it is.
func boldAndItalic(_ words: String) -> AttributedString {
    let options = AttributedString.MarkdownParsingOptions(
        interpretedSyntax: .inlineOnlyPreservingWhitespace,
        failurePolicy: .returnPartiallyParsedIfPossible
    )
    let text = try? AttributedString(markdown: words, options: options)
    return text ?? AttributedString(words)
}
```

- This knows `##` and `-`. Other kinds of lines, such as `###`, `1.` or `>`, take one more `else if` each.
- If the text arrives in pieces, as it does from a language model, [add them up first](#fade-in-new-words-as-in-a-chat).

### Let the type follow the size people have chosen

<p><img src="Images/Cookbook/plain-text.webp" width="720" alt="The same short text in type of the usual size, and in larger type"></p>

Text without a font of its own takes the font, line spacing and alignment from the views around it, as a `Text` does. So it gets
larger when people choose larger type in Settings (Dynamic Type):

```swift
TextFlow("Pears ripen from the inside out. Press the neck. If it gives a little, it’s ready.") {
    TextFlowFrame()
}
.font(.body)
.lineSpacing(4)
```

A `UIFont` always has the size you give it. `@ScaledMetric` makes that size follow the setting as well:

```swift
struct ScaledText: View {
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 18

    var body: some View {
        TextFlow(text) {
            TextFlowFrame()
        }
    }

    private var text: AttributedString {
        var text = AttributedString("Pears ripen from the inside out.")
        text.uiKit.font = UIFont(name: "Baskerville", size: size)
        return text
    }
}
```

### Put a symbol between the words

<p><img src="Images/Cookbook/symbol.webp" width="720" alt="Tap, a red heart, to find a recipe again"></p>

Any `UIImage` can stand in the text like a letter. For a symbol, take one that's made for the font of the words:

```swift
let font = UIFont(name: "Baskerville", size: 26)!
let size = UIImage.SymbolConfiguration(font: font)
let heart = UIImage(systemName: "heart.fill", withConfiguration: size)!
let attachment = NSTextAttachment(image: heart.withTintColor(.systemRed))

var text = AttributedString("Tap ")
text += AttributedString(NSAttributedString(attachment: attachment))
text += AttributedString(" to find a recipe again.")
text.uiKit.font = font
```

- A photo can stand between two paragraphs in the same way, and it stays between them wherever they go. Put `"\n"` before and after
  it, and give it a size: `attachment.bounds = CGRect(x: 0, y: 0, width: 240, height: 160)`.
- Only pictures can be part of the text. For something people can tap, such as a button, put a view into the flow and have the text
  [go around it](#textflow-around-pictures-and-other-views).

## `TextWrapping`: where lines break

A `TextWrapping` says how lines are filled. Give one to a flow, to a story on a page, or to a single paragraph. It has a mode:

| Mode | What it does | Use it for |
|---|---|---|
| `.standard` | Each line takes as many words as fit. This is what you get if you don't choose. | Short texts |
| `.balanced` | The lines of a paragraph are about as long as each other. | Headlines, quotes, captions |
| `.optimal` | Looks at the whole paragraph, so that no line is much looser than the next. | Long texts, above all justified ones |
| `.character` | Lines are filled to the last letter, wherever that is in a word. | Digits, codes, patterns |

And each mode has these options:

| Option | What it does |
|---|---|
| `hyphenates: true` | Breaks long words at the ends of lines, by the rules of the text's language. That's the text's `languageIdentifier`, or else the language of the device. |
| `hangsPunctuation: true` | Lets hyphens, commas and periods stick out a little, which makes the edge of the text look straighter. |
| `spreadsLetters: true` | Lets letters move apart too, and not only words, where a justified line is very loose. |

### Balance a headline

<p><img src="Images/Cookbook/headlines.webp" width="720" alt="The same headline twice. The usual way its last line is a single word, and balanced its lines are about equally long."></p>

`.balanced` keeps a headline from ending in a line with a single word:

```swift
TextFlow(headline, wrapping: .balanced) {
    TextFlowFrame()
}
```

### Get rid of wide gaps in justified text

<p><img src="Images/Cookbook/body.webp" width="720" alt="The same justified paragraph twice: with wide gaps between the words, and with a few hyphens and much smaller gaps"></p>

Justified text has wide gaps where a long word didn't fit on a line, and the narrower the column, the wider they are. Break words
with hyphens, and choose `.optimal` to spread what's left evenly:

```swift
TextFlow(paragraph, wrapping: TextWrapping(.optimal, hyphenates: true, hangsPunctuation: true)) {
    TextFlowFrame()
}
```

### Wrap each paragraph in its own way

<p><img src="Images/Cookbook/article.webp" width="720" alt="A headline with two lines of about the same length, and a justified paragraph with hyphens under it"></p>

Set `textWrapping` on a part of the text. It counts for that paragraph, whatever the flow says:

```swift
var title = headline
title.textWrapping = .balanced

var article = shortStory
article.textWrapping = TextWrapping(.optimal, hyphenates: true)

let text = title + "\n" + article
```

### Break lines anywhere

<p><img src="Images/Cookbook/pi.webp" width="720" alt="The digits of pi, filling a circle"></p>

`.character` breaks words, or here a number with hundreds of digits, wherever a line is full:

```swift
TextFlow(digits, wrapping: .character) {
    TextFlowFrame(shape: Circle())
}
```

## `TextFlow`: frames and columns

A `TextFlow` is a view that has a text, and in it a layout of your own. These are its parts:

| Part | What it does |
|---|---|
| `TextFlow(text) { … }` | Has the text. In the braces you lay out frames, pictures and any other views. |
| `TextFlowFrame()` | Is where the text goes. There can be several in a flow, and each can have columns. |
| `.textFlowsAround(…)` on a view in the flow | Makes the text [go around that view](#textflow-around-pictures-and-other-views). |
| `.scalesText(…)` on the flow | Makes the type [as large as fits](#make-the-type-as-large-as-fits). |
| `.animatesChanges()` on the flow | [Fades in new words](#fade-in-new-words-as-in-a-chat), and has the others travel to their new places. |
| `.drawsWords { … }`, `.onFlowChange { … }` on the flow | Let you [draw words](#textflow-words-and-lines) yourself, and tell you where they are. |

What's in the last three rows belongs to the flow itself. Put it right after the flow's closing brace, before `.padding`, `.frame`
and anything else that comes from SwiftUI.

### Set text in columns

<p><img src="Images/Cookbook/columns.webp" width="720" alt="A page of justified text in three columns"></p>

Say how many columns the frame has. The `gutter` is the space between them, in points:

```swift
TextFlow(story) {
    TextFlowFrame(columns: 3, gutter: 24)
}
```

The columns of a frame all have the same width. For different widths, [use a frame for each](#continue-in-another-frame).

Three columns are too many for a phone. SwiftUI's size class says how much room there is:

```swift
struct Columns: View {
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        TextFlow(story) {
            TextFlowFrame(columns: sizeClass == .compact ? 1 : 3, gutter: 24)
        }
    }
}
```

### Continue in another frame

<p><img src="Images/Cookbook/frames.webp" width="720" alt="A narrow column of text beside a picture with hills. The text goes on in two columns below the picture."></p>

Put several frames into one flow, wherever you like. The text fills the first one and goes on in the next:

```swift
TextFlow(story) {
    HStack(spacing: 24) {
        // The text starts here …
        TextFlowFrame()
            .frame(width: 190)

        VStack(spacing: 16) {
            Image(uiImage: hills)
                .resizable()
                .scaledToFill()
                // 140 points high, and no wider than there's room
                .frame(minWidth: 0, maxHeight: 140)
                .clipped()

            // … and goes on here.
            TextFlowFrame(columns: 2, gutter: 24)
        }
    }
}
```

Frames are filled in the order you write them. If you want another order, number them. The lowest number comes first, so here the
text starts on the right:

```swift
HStack(spacing: 24) {
    TextFlowFrame(order: 2)
    TextFlowFrame(order: 1)
}
```

### Fill a circle or another shape

<p><img src="Images/Cookbook/shapes.webp" width="720" alt="Three discs in a row, filled with a text that goes on from one to the next"></p>

A frame can have any SwiftUI `Shape`, also one that you've drawn yourself. The frame itself can't be seen, so give it a background
of the same shape:

```swift
TextFlow(story) {
    HStack(spacing: 16) {
        ForEach(0..<3) { _ in
            TextFlowFrame(shape: Circle().inset(by: 12))
                .background(sand, in: .circle)
        }
    }
}
```

- `inset(by: 12)` keeps the letters away from the edge.
- To have a short text fill the shape, let the flow [choose the size of the type](#make-the-type-as-large-as-fits).

### Make the type as large as fits

<p><img src="Images/Cookbook/recap.webp" width="720" alt="Three red discs, each filled with white text. The shorter the text, the larger its type."></p>

`.scalesText` takes the largest type with which all of the text fits. You say how far it may go. Here that's from half as large as
the text is written to four times as large:

```swift
struct Recap: View {
    let text: AttributedString

    var body: some View {
        TextFlow(text) {
            TextFlowFrame(shape: Circle().inset(by: 16))
        }
        // From half as large as it's written to four times as large
        .scalesText(0.5...4)
        .background(clay, in: .circle)
    }
}
```

- Everything keeps its proportions, so a headline stays larger than the text under it.
- The frame needs a size of its own. In a `ScrollView`, give the flow a height or an `aspectRatio`.
- If the text doesn't fit in the smallest size either, the rest isn't shown.

### Set a headline over a full-screen photo

<p><img src="Images/Cookbook/photo.webp" width="720" alt="A large white headline in the middle of a darkened picture with hills. Its two lines are about equally long."></p>

The photo is the background of the flow. The headline is in the middle because the flow is only as tall as its lines, and the space
around it is divided equally:

```swift
struct Welcome: View {
    var body: some View {
        TextFlow(title, wrapping: .balanced) {
            TextFlowFrame()
        }
        .multilineTextAlignment(.center)
        // Only as tall as its lines, so that it can be in the middle
        .fixedSize(horizontal: false, vertical: true)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Image(uiImage: hills)
                .resizable()
                .scaledToFill()
                // Darker, so that white letters stand out everywhere
                .overlay(.black.opacity(0.4))
                .ignoresSafeArea()
        }
    }

    private var title: AttributedString {
        var title = AttributedString("Every trail within an hour of home")
        title.uiKit.font = UIFont(name: "Baskerville-SemiBold", size: 48)
        title.foregroundColor = .white
        return title
    }
}
```

- For a headline at the bottom, write `.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)`.
- If the view doesn't fill the screen, add `.clipped()` at the end. A photo with `scaledToFill` can be larger than its place.
- Text and photo can also be [on a page](#put-text-on-top-of-a-picture), if people should move them or you want to print them.

### Put a flow in a scroll view

<p><img src="Images/Cookbook/scrolling.webp" width="720" alt="A title, two columns of text that are equally long, and a line in italics below them"></p>

Put the `ScrollView` around the flow. The frame is as tall as its text then, its columns are equally long, and other views can
follow below:

```swift
ScrollView {
    TextFlow(shortStory) {
        VStack(spacing: 14) {
            Text("The Stream")
                .font(.custom("Baskerville", size: 30))
            TextFlowFrame(columns: 2, gutter: 28)
            Text("Henry David Thoreau, 1854")
                .font(.custom("Baskerville-Italic", size: 16))
        }
    }
    .padding(.horizontal)
}
```

- The padding is inside the scroll view. Hyphens and commas may stick out of a column a little, and without the padding the scroll
  view would cut them off.
- A flow can be a row of a `List` or of a `LazyVStack`, as long as all of its frames are in the same row. A row stays empty until
  it's been on the screen, and the text would skip a frame there. The pages of a `TabView` do the same.

### Add a “Read more” button

<p><img src="Images/Cookbook/read-more.webp" width="720" alt="The first five lines of a text in two columns, and a button that says Read more"></p>

Give the flow a height to begin with. `onFlowChange` tells you whether all of the text fits, and if it doesn't, there's a button:

```swift
struct ReadMore: View {
    @State private var isOpen = false
    @State private var hasMore = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextFlow(story) {
                TextFlowFrame(columns: 2, gutter: 28)
            }
            .onFlowChange { flow in
                // Text is overset when there's more of it than fits.
                hasMore = flow.isOverset
            }
            // Room for five lines at first, and then for all of them
            .frame(height: isOpen ? nil : 110)

            if hasMore {
                Button("Read more") { isOpen = true }
            }
        }
    }
}
```

- Put this in a `ScrollView`, so that there's room for all of the text once it's open.
- `lineLimit` has no effect on a flow. Its height says how many lines there are.

## `TextFlow`: around pictures and other views

Put `textFlowsAround` on any view in a flow, and the text goes around it. You say what the text should follow:

| The text follows | With | For |
|---|---|---|
| The view's box | `.textFlowsAround()` | Cards, photos, anything with straight edges |
| A shape | `.textFlowsAround(Circle())` | [Views that are clipped to a shape](#run-text-around-a-circle-or-another-shape) |
| What's in a picture | `.textFlowsAround(outlineOf: pear)` | [Pictures without a background](#run-text-around-a-picture) |
| The lines of a text | `.textFlowsAround(.lines)` | [Quotes](#put-a-quote-in-the-middle-of-the-text) |

And you can add any of these settings, in this order:

| Setting | Without it | What it does |
|---|---|---|
| `outset` | `12` | How far the text stays away, in points. `Edges(left: 24, bottom: 10)` is different for each side, and 0 for those left out. |
| `side` | `.both` | Where text may go: `.left`, `.right`, `.both`, or `.largest` for the side with more room. |
| `behavior` | `.beside` | What the text does when it gets there. `.beside` goes past the view, `.jumpOver` goes on below it, and `.jumpToNextColumn` in the next column. `.slideAside` and `.makeRoom` are for [things that move](#textflow-movement-and-change). |
| `isInverted` | `false` | `true` puts the text [inside the shape](#write-inside-a-picture). |
| `ignoresHoles` | `true` | `false` lets text into the [holes of a shape](#write-inside-a-ring). |
| `minimumTextWidth` | `24` | Gaps that are narrower than this [stay empty](#leave-narrow-gaps-empty). |

`.lines` has all of these except `isInverted` and `ignoresHoles`.

**The order of the modifiers matters.** What gives the view its size comes before `textFlowsAround`: `resizable`, `scaledToFit`,
`frame`. What moves, turns or scales it comes after: `offset`, `position`, `rotationEffect`, `scaleEffect`.

### Run text around a picture

<p><img src="Images/Cookbook/picture.webp" width="720" alt="A pear between two columns of text, whose lines follow its outline on both sides"></p>

Give `textFlowsAround(outlineOf:)` the same `UIImage` that the view shows. The text follows the outline of what's in the picture:

```swift
TextFlow(story) {
    TextFlowFrame(columns: 2, gutter: 28)
    Image(uiImage: pear)
        .resizable()
        .scaledToFit()
        .frame(height: 280)
        .textFlowsAround(outlineOf: pear, outset: 14)
}
```

- `let pear = UIImage(named: "Pear")!` gets a picture from your asset catalog. Do that once and keep the image, because its outline
  is traced the first time it's used. An image that's made in `body` is traced over and over.
- The outline is where the picture stops being transparent. If a soft shadow counts as part of it, say how opaque a pixel has to
  be, from 0 to 1: `tracing: .alphaChannel(threshold: 0.5)`.

If a photo has a white background, trace what isn't white:

```swift
Image(uiImage: pearOnWhite)
    .resizable()
    .scaledToFit()
    .textFlowsAround(outlineOf: pearOnWhite, tracing: .nonWhiteAreas(), outset: 14)
```

### Drag a picture through the text

<p><img src="Images/Cookbook/dragged.webp" width="720" alt="The same text twice, with a pear at the upper left and at the lower right. The lines follow the pear in both places."></p>

Move the picture as you'd move any other view. The lines break again wherever it goes, and keep up with the finger:

```swift
struct DraggedPear: View {
    @State var place = CGSize.zero
    @GestureState private var drag = CGSize.zero

    var body: some View {
        TextFlow(story) {
            TextFlowFrame()
            Image(uiImage: pear)
                .resizable()
                .scaledToFit()
                .frame(height: 180)
                .textFlowsAround(outlineOf: pear, side: .largest)
                // Whatever moves the picture comes after textFlowsAround.
                .offset(x: place.width + drag.width, y: place.height + drag.height)
                .gesture(
                    DragGesture()
                        .updating($drag) { value, drag, _ in
                            drag = value.translation
                        }
                        .onEnded { value in
                            place.width += value.translation.width
                            place.height += value.translation.height
                        }
                )
        }
    }
}
```

- `side: .largest` keeps the text on the side with more room, so there's never a column that's one word wide.
- If people should also turn the picture, change its size and undo all of that, [use a page](#let-people-rearrange-a-page). Its
  canvas can do that without any code of yours.

### Run text around a circle or another shape

<p><img src="Images/Cookbook/portrait.webp" width="720" alt="A round picture with hills in the middle of two columns of text"></p>

If you clip a view to a shape, give `textFlowsAround` the same shape:

```swift
TextFlow(story) {
    TextFlowFrame(columns: 2, gutter: 28)
    Image(uiImage: hills)
        .resizable()
        .scaledToFill()
        .frame(width: 190, height: 190)
        .clipShape(.circle)
        .textFlowsAround(Circle(), outset: 14)
}
```

### Put a picture with a caption in a corner

<p><img src="Images/Cookbook/figure.webp" width="720" alt="A picture with hills in the upper right corner of a text, and a line in italics under it"></p>

The `alignment` of a `ZStack` says which corner. `textFlowsAround` is on the stack with the picture and its caption, so the text
goes around both of them:

```swift
TextFlow(story) {
    ZStack(alignment: .topTrailing) {
        TextFlowFrame()

        VStack(alignment: .leading, spacing: 6) {
            Image(uiImage: hills)
                .resizable()
                .scaledToFit()
            Text("The hills behind the pond, early in the morning")
                .font(.custom("Baskerville-Italic", size: 15))
        }
        .frame(width: 270)
        .textFlowsAround(outset: Edges(left: 24, bottom: 10))
    }
}
```

### Keep text on one side of a picture

<p><img src="Images/Cookbook/one-side.webp" width="720" alt="Text beside a balloon, twice. With side both, single words are scattered to the left of the balloon. With side right, there are none."></p>

When there's little room on one side of something, a few words end up there. `side` keeps them out:

```swift
TextFlow(story) {
    TextFlowFrame()
    Image(uiImage: balloon)
        .resizable()
        .scaledToFit()
        .frame(height: 230)
        .textFlowsAround(outlineOf: balloon, side: .right)
        .offset(x: -60)
}
```

### Leave narrow gaps empty

<p><img src="Images/Cookbook/narrow-gaps.webp" width="720" alt="A balloon in the text, twice. With a minimum of 24 points there's a column of single words on its right. With 120 points that stays empty."></p>

`minimumTextWidth` says how wide a gap has to be for text to go there. It's 24 points if you don't say, which is enough for a
short word. With 120 points, there's room for a few words or there's nothing:

```swift
TextFlow(story) {
    TextFlowFrame()
    Image(uiImage: balloon)
        .resizable()
        .scaledToFit()
        .frame(height: 200)
        .textFlowsAround(outlineOf: balloon, minimumTextWidth: 120)
        .offset(x: 50)
}
```

### Put a quote in the middle of the text

<p><img src="Images/Cookbook/quote.webp" width="720" alt="A quote in large red italics between two columns of text, whose lines come up to those of the quote"></p>

A pull quote is a `Text` like any other. With `.lines`, the text around it follows each line of the quote, however long that is:

```swift
TextFlow(story) {
    TextFlowFrame(columns: 2, gutter: 28)
    Text("Our life is frittered away by detail.")
        .font(.custom("Baskerville-Italic", size: 34))
        .foregroundStyle(clay)
        .multilineTextAlignment(.center)
        .frame(width: 250)
        .textFlowsAround(.lines, outset: 14)
}
```

Leave out `.lines`, and the text goes around the quote's box, which is 250 points wide.

To make the lines of the quote about equally long, put another flow there in place of the `Text`. `fixedSize` makes it as tall as
its lines:

```swift
TextFlow(quotation, wrapping: .balanced) {
    TextFlowFrame()
}
.frame(width: 250)
.fixedSize(horizontal: false, vertical: true)
.textFlowsAround(.lines, outset: 14)
```

People can also type in a quote while the text goes around it. The README [has the code](../README.md#a-quote-in-the-text).

### Start with a drop cap

<p><img src="Images/Cookbook/initial.webp" width="720" alt="A text that starts with a large white I on a red square, as tall as three lines"></p>

The large first letter is a view in the corner, and the text of the flow starts with the second letter:

```swift
struct DropCap: View {
    var body: some View {
        TextFlow(rest) {
            ZStack(alignment: .topLeading) {
                TextFlowFrame(columns: 2, gutter: 28)
                Text(String(story.characters.prefix(1)))
                    .font(.custom("Baskerville", size: 52))
                    .foregroundStyle(.white)
                    // As tall as three lines
                    .frame(width: 58, height: 58)
                    .background(clay)
                    .textFlowsAround(outset: Edges(right: 8))
            }
        }
        // VoiceOver reads all of the text, and not a letter and then the rest.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(story))
    }

    /// The text without its first letter
    private var rest: AttributedString {
        var rest = story
        rest.characters.removeFirst()
        // After a word of only one letter, like “I”, there's a space.
        if rest.characters.first == " " { rest.characters.removeFirst() }
        return rest
    }
}
```

### Continue below a picture, or in the next column

<p><img src="Images/Cookbook/skipped.webp" width="720" alt="Two columns with a small picture in the first, twice. With jumpOver the text goes on below the picture, and with jumpToNextColumn at the top of the second column."></p>

With `.jumpOver`, the text stops above the picture and goes on below it, and the space beside the picture stays empty. With
`.jumpToNextColumn`, it goes on at the top of the next column:

```swift
TextFlow(story) {
    ZStack(alignment: .leading) {
        TextFlowFrame(columns: 2)
        Image(uiImage: hills)
            .resizable()
            .scaledToFit()
            .frame(width: 110)
            .textFlowsAround(behavior: .jumpOver)
            .offset(x: 20)
    }
}
```

### Write inside a ring

<p><img src="Images/Cookbook/ring.webp" width="720" alt="A red ring in the middle of a text. The lines go right through it, so there's text inside the ring as well."></p>

Text stays out of the holes in a shape. Set `ignoresHoles` to `false` to let it in. Each line then goes on inside the ring and
again on its other side:

```swift
TextFlow(story) {
    let ring = Circle().inset(by: 4).stroke(lineWidth: 8)

    TextFlowFrame()
    ring
        .fill(clay)
        .frame(width: 230, height: 230)
        .textFlowsAround(ring, ignoresHoles: false)
}
```

### Write inside a picture

<p><img src="Images/Cookbook/inside.webp" width="720" alt="A pale balloon that's filled with text"></p>

`isInverted` turns the outline inside out, so the text runs in the picture and nowhere else. Make the picture pale enough to read
what's on it:

```swift
TextFlow(story) {
    TextFlowFrame()
    Image(uiImage: balloon)
        .resizable()
        .scaledToFit()
        .opacity(0.3)
        .textFlowsAround(outlineOf: balloon, isInverted: true, minimumTextWidth: 90)
}
```

`minimumTextWidth` keeps the text out of the ropes and the basket. To fill a simple shape, use a
[frame with that shape](#fill-a-circle-or-another-shape).

### Put a picture between two texts

<p><img src="Images/Cookbook/two-stories.webp" width="720" alt="A pear between a black text on the left and a red one in italics on the right. The lines of both follow its outline."></p>

One flow can be inside another. Each keeps its text to its own frames, and what's in the way of the inner text is in the way of the
outer one too. So the picture belongs in the inner flow:

```swift
TextFlow(story) {
    HStack(spacing: 28) {
        // For the story of the outer flow
        TextFlowFrame()

        // Another flow, with a story of its own
        TextFlow(secondStory) {
            ZStack(alignment: .leading) {
                TextFlowFrame()
                Image(uiImage: pear)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 154, height: 220)
                    .textFlowsAround(outlineOf: pear, outset: 14)
                    // Left by half of its width and half of the spacing: exactly between the two
                    .offset(x: -77 - 14)
            }
        }
    }
}
```

## `TextFlow`: movement and change

When something in a flow moves, its text breaks into new lines all the while. Often that's just right, and it takes no more than
[moving the view](#drag-a-picture-through-the-text). But words that keep jumping from line to line can be too restless, and text
that changes can look abrupt. These calm it down:

| What you want | How |
|---|---|
| Lines that keep their words and step aside for something | `behavior: .slideAside`, on the thing that moves |
| A text that makes room for something | `behavior: .makeRoom`, on the thing that appears |
| New words that fade in, while others travel to where they belong | `.animatesChanges()`, on the flow |

### Have lines step aside for something that moves

<p><img src="Images/Cookbook/passing.webp" width="720" alt="A poem in three moments, while a red sun rises along its left side. The lines beside the sun have moved to the right, and none has other words on it."></p>

With `.slideAside`, every line keeps its words. The lines move over as the sun goes by. Where there's too little room for a line, it
gets smaller:

```swift
struct Sunrise: View {
    @State var y: CGFloat = 90

    var body: some View {
        TextFlow(poem) {
            ZStack(alignment: .leading) {
                TextFlowFrame()
                Circle()
                    .fill(clay)
                    .frame(width: 70, height: 70)
                    .textFlowsAround(Circle(), side: .right, behavior: .slideAside)
                    .offset(x: -12, y: y)
            }
        }
        // As tall as the poem, so that the sun goes by all of its lines
        .fixedSize(horizontal: false, vertical: true)
        .onTapGesture {
            withAnimation(.smooth(duration: 3)) { y = -y }
        }
    }
}
```

- This looks best with lines that are shorter than the column, such as a poem's or a headline's, because they have room to move.
- `side: .right` sends all lines to the right. Without it they go to the side with more room, and that can change on the way.
- No line gets smaller than half its size. If that's still too long, the sun covers a part of it.

### Make room for something that appears

<p><img src="Images/Cookbook/opening.webp" width="720" alt="A paragraph twice. The second time it has opened after the fourth line, and there’s a picture with hills in the gap."></p>

With `.makeRoom`, the lines above the picture stay where they are, and those below move down without changing. The picture is there
all the time, only with no height at first:

```swift
struct Opening: View {
    @State var isOpen = false

    var body: some View {
        TextFlow(story) {
            TextFlowFrame()
            Image(uiImage: hills)
                .resizable()
                .scaledToFill()
                .frame(height: isOpen ? 110 : 0)
                .clipped()
                .textFlowsAround(outset: isOpen ? 12 : 0, behavior: .makeRoom)
        }
        .onTapGesture {
            withAnimation { isOpen.toggle() }
        }
    }
}
```

- The text opens where the picture is, here in the middle. To open it somewhere else, move the picture with `.offset(y: …)`, after
  `textFlowsAround`. [`onFlowChange`](#number-the-lines) tells you where the lines are, for example to open the text below one that
  has been tapped.
- If the picture is narrower than the text, the lines at its height break again and go beside it. All others stay as they are.

### Fade in new words, as in a chat

<p><img src="Images/Cookbook/answer.webp" width="720" alt="An answer in three moments. Its first line is there, and the rest gets darker from one to the next."></p>

Give the flow `.animatesChanges()`. When its text changes, new words fade in, and words that end up on another line travel there:

```swift
struct Answer: View {
    /// As much of the answer as there is so far
    let text: AttributedString

    var body: some View {
        TextFlow(text) {
            TextFlowFrame()
        }
        .animatesChanges()
    }
}
```

An answer from a language model comes in pieces, and mostly in Markdown. Add up the pieces as a `String`, and read all of it again
each time. A single piece can't be read by itself, because it might end in the middle of `**a bold word**`:

```swift
struct Chat: View {
    let pieces: AsyncStream<String>
    /// All that has come in so far, just as it came
    @State private var answer = ""

    var body: some View {
        ScrollView {
            Answer(text: text(fromMarkdown: answer))
                .padding()
        }
        .task {
            for await piece in pieces { answer += piece }
        }
    }
}
```

`text(fromMarkdown:)` is in [another recipe](#show-markdown-with-headings-and-lists).

- `.animatesChanges()` is for every kind of change: another text, a wider frame, something that gets in the way.
- `.animatesChanges(.smooth(duration: 1))` takes its time.
- For people who have Reduce Motion turned on, words fade in where they belong and nothing travels.

## `TextFlow`: words and lines

`drawsWords` hands you every word before it's drawn, one after another, so you can fade it, move it, or put something behind it.
`onFlowChange` tells you where all the lines are. Neither changes how the text is laid out. For words that simply have another
color, [set it in the text](#color-some-of-the-words).

| A word has | Which is |
|---|---|
| `text` | The word, with the comma or period after it |
| `index` | Which word it is, counted from 0 |
| `range` | Where it is in the text (`NSRange`) |
| `line` | Which line of its frame it's on, counted from 0 |
| `rect`, `baseline` | Its box, and the height that its letters stand on |
| `draw(in: &context)` | What draws it. A word that you don't draw can't be seen, but VoiceOver still reads it. |

### Highlight words as they’re read out loud

<p><img src="Images/Cookbook/read-aloud.webp" width="720" alt="The same poem three times. More and more of its words are black, and those that haven’t been read yet are gray."></p>

Draw the words that have been said as they are, and make the others faint:

```swift
struct ReadAloud: View {
    let text: AttributedString
    /// Where the word is that's being said
    let spoken: NSRange

    var body: some View {
        TextFlow(text) {
            TextFlowFrame()
        }
        .drawsWords { word, context in
            let isSaid = word.range.location <= spoken.location
            context.opacity = isSaid ? 1 : 0.3
            word.draw(in: &context)
        }
    }
}
```

That range comes from `AVSpeechSynthesizer`, which tells its delegate about each word that it's going to say:

```swift
import AVFoundation

@MainActor @Observable final class Reader: NSObject, AVSpeechSynthesizerDelegate {
    /// Until it starts to read, all of the text counts as said, and nothing is faint.
    private(set) var spoken = NSRange(location: NSNotFound, length: 0)
    private let synthesizer = AVSpeechSynthesizer()

    func read(_ text: AttributedString) {
        synthesizer.delegate = self
        synthesizer.speak(AVSpeechUtterance(string: String(text.characters)))
    }

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString range: NSRange,
        utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in spoken = range }
    }
}
```

And this puts the two together:

```swift
struct PoemReader: View {
    @State private var reader = Reader()

    var body: some View {
        ReadAloud(text: poem, spoken: reader.spoken)
            .onTapGesture { reader.read(poem) }
    }
}
```

### Mark search results

<p><img src="Images/Cookbook/found.webp" width="720" alt="Two columns of text in which the word life is marked in yellow each time"></p>

Compare each word with what's being searched for, and draw a box behind those that have it in them:

```swift
struct Found: View {
    let search: String

    var body: some View {
        TextFlow(story) {
            TextFlowFrame(columns: 2, gutter: 28)
        }
        .drawsWords { word, context in
            // What's drawn first is behind the word.
            if word.text.localizedStandardContains(search) {
                let box = Path(roundedRect: word.rect.insetBy(dx: -3, dy: 0), cornerRadius: 5)
                context.fill(box, with: .color(ochre.opacity(0.5)))
            }
            word.draw(in: &context)
        }
    }
}
```

The box is around whole words, with their commas. To mark only the letters that were searched for, or several words in a row, set
their `backgroundColor` [in the text](#color-some-of-the-words).

### Make a word cloud

<p><img src="Images/Cookbook/cloud.webp" width="720" alt="A pale pear, filled with the names of fruit and vegetables in different sizes and colors"></p>

This takes three things from other recipes: words in [different sizes and colors](#color-some-of-the-words), text
[inside a picture](#write-inside-a-picture), and type that's [as large as fits](#make-the-type-as-large-as-fits). In `harvest`,
each word has an amount from 0 to 100, such as `("pears", 100)` or `("mint", 25)`:

```swift
struct WordCloud: View {
    let harvest: [(name: String, amount: CGFloat)]

    var body: some View {
        TextFlow(text) {
            TextFlowFrame()
            Image(uiImage: pear)
                .resizable()
                .scaledToFit()
                .opacity(0.15)
                .textFlowsAround(outlineOf: pear, outset: 6, isInverted: true)
        }
        // Makes everything as large as fits, and keeps the words in proportion.
        .scalesText(0.2...4)
    }

    /// The more there is of something, the larger it's written.
    private var text: AttributedString {
        let colors = [clay, sea, night, ochre]
        var text = AttributedString()
        for (index, fruit) in harvest.enumerated() {
            var word = AttributedString(fruit.name.uppercased() + " ")
            word.uiKit.font = UIFont(name: "AvenirNextCondensed-Heavy", size: 8 + fruit.amount / 3)
            word.foregroundColor = colors[index % colors.count]
            text += word
        }

        // In the middle, with the lines close together
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineHeightMultiple = 0.78
        text.mergeAttributes(AttributeContainer([.paragraphStyle: style]))
        return text
    }
}
```

### Number the lines

<p><img src="Images/Cookbook/numbered.webp" width="720" alt="A text with a small 5 and 10 beside its fifth and tenth line"></p>

Keep the lines that `onFlowChange` reports, and put a number beside every fifth. When the lines change, so do the numbers:

```swift
struct Numbered: View {
    @State private var lines: [LineFlow] = []

    var body: some View {
        TextFlow(story) {
            TextFlowFrame()
        }
        .onFlowChange { lines = $0.lines }
        .overlay(alignment: .topLeading) {
            ForEach(lines.indices, id: \.self) { index in
                if (index + 1).isMultiple(of: 5) {
                    Text("\(index + 1)")
                        .font(.custom("Baskerville-Italic", size: 16))
                        .position(x: -24, y: lines[index].rect.midY)
                }
            }
        }
        // Room for the numbers
        .padding(.leading, 40)
    }
}
```

A line's `rect` is measured from the upper left corner of its frame. In a flow with several frames, `flow.frames` has the lines of
each.

## `PageLayout`: pages to arrange and save

A `PageLayout` says what's on a page and where. It has three parts:

- **`size`**, in points.
- **`items`**: text frames and pictures. Each has a `frame`, measured in points from the upper left corner of the page. The first
  item is at the back, and the last one in front.
- **`stories`**: the texts, each with the ids of the frames it goes through.

You show it in a `LayoutCanvas`, which draws the page as large as fits. If you know your way around a `TextFlow`, this is what
things are called on a page:

| In a `TextFlow` | On a `PageLayout` |
|---|---|
| `TextFlow(story, wrapping: .optimal)` | `PageStory(text: story, frames: ["left", "right"], wrapping: .optimal)` |
| `TextFlowFrame(columns: 2)` | `.text(id: "left", frame: …, columns: 2)` |
| `TextFlowFrame(shape: Circle())` | `.text(id: "left", frame: …, shape: .ellipse)` |
| The order in which you write the frames | The order of the ids in `frames` |
| `.textFlowsAround()` on a picture | Nothing. Text goes around pictures by itself. |
| `.textFlowsAround(outlineOf: pear)` | `.picture(image: pear, frame: …, clippingPath: .alphaChannel())` |
| `.textFlowsAround(.lines, outset: 14)` | `runaround: Runaround(.lines, outset: 14)` |
| `.rotationEffect(.degrees(10))` | `rotation: .degrees(10)` |
| `.scalesText(0.5...3)` | `PageStory(…, scaling: 0.5...3)` |
| `.animatesChanges()` | The same, on the canvas |
| `.onFlowChange { … }` | The same, on the canvas |
| `.drawsWords { … }` | Only flows have this. |

Two differences are easy to miss:

- **Text goes only around things that are in front of it.** What's behind the text is [under it](#put-text-on-top-of-a-picture). In
  a flow that makes no difference.
- **Text without a color is always black on a page**, in dark mode too. So give the canvas a light background. And type has the same
  size for everyone, whatever they've chosen in Settings.

### Make a page and show it

<p><img src="Images/Cookbook/page.webp" width="720" alt="A page with a title, three columns and a pear. Every item has a blue edge and a tag with its id: title, left, right and pear."></p>

This page has four items and two texts. The ids in the code are the ones in the picture:

```swift
let page = PageLayout(
    size: CGSize(width: 720, height: 386),
    items: [
        .text(id: "title", frame: CGRect(x: 28, y: 28, width: 664, height: 40)),
        .text(id: "left", frame: CGRect(x: 28, y: 82, width: 430, height: 276),
              columns: 2, gutter: 24),
        .text(id: "right", frame: CGRect(x: 482, y: 82, width: 210, height: 276)),
        .picture(id: "pear", image: pear, frame: CGRect(x: 392, y: 94, width: 156, height: 223),
                 clippingPath: .alphaChannel()),
    ],
    stories: [
        PageStory(id: "title", text: title, frames: ["title"]),
        // This one starts in "left" and goes on in "right".
        PageStory(id: "story", text: story, frames: ["left", "right"]),
    ]
)
```

Show it in a view:

```swift
struct Leaflet: View {
    let page: PageLayout

    var body: some View {
        LayoutCanvas(page: .constant(page))
            // Blue lines around everything. Leave this out for a page without them.
            .guides(.frames)
            // Nobody can move anything.
            .disabled(true)
            // The canvas has no paper of its own.
            .background(paper)
    }
}
```

- Any size will do for a page, because the canvas makes it as large as fits. For one that's printed, take the size of the paper: 612
  × 792 points is US Letter, and 595 × 842 is A4.
- Leave a margin around the text, as this page does with 28 points. What sticks out of the page isn't in a PDF, not even a hyphen.
- A page has only texts and pictures. If you need a line or a colored box, add it as a picture.
- The blue tags with the names are only in the picture above. Your page won't have them.

### Change what’s on a page

<p><img src="Images/Cookbook/changed.webp" width="720" alt="The same page with the pear leaning to the right between the first two columns, and the third column in the shape of an ellipse"></p>

A page is a value, like a number or an array. Keep it in a `var`, get an item by its id, and change it:

```swift
// The pear goes to the left and leans over.
page["pear"]?.frame.origin.x = 175
page["pear"]?.rotation = .degrees(20)

// The last column becomes an ellipse.
page["right"]?.textFrame?.shape = .ellipse
```

Pictures and texts can be replaced, and items can come and go:

```swift
// Another picture in the same place
page["pear"]?.picture?.image = balloon

// Something new, in front of everything else
let corner = CGRect(x: 28, y: 258, width: 150, height: 100)
page.items.append(.picture(id: "hills", image: hills, frame: corner))

// Another text in the same frames
page[story: "story"] = PageStory(id: "story", text: shortStory, frames: ["left", "right"])

// Take something off the page.
page.remove("title")
```

- Keep the page in `@State` and give it to the canvas as `$page`. Then you see each change at once.
- `page.bringToFront("title")` and `page.sendToBack("title")` change what's in front of what.

### Let people rearrange a page

<p><img src="Images/Cookbook/editor.webp" width="720" alt="The page with blue lines around its items. The pear is selected and has handles at its corners and edges, and one above it for turning. Below the page is a Delete button."></p>

Give the canvas a binding to your page, as in `LayoutCanvas(page: $page)`. That's all it takes. People can then tap something to
select it, drag it, and change its size or turn it with the handles or with two fingers. `page` always has what they've done.

To know what's selected, for a Delete button for example, give the canvas a second binding:

```swift
struct Editor: View {
    @State var page: PageLayout
    /// The id of what's selected
    @State var selection: PageItem.ID?

    var body: some View {
        VStack(spacing: 0) {
            LayoutCanvas(page: $page, selection: $selection)
                .guides(.frames)
                // Room for the handles
                .padding(24)

            Button("Delete") {
                if let selection { page.remove(selection) }
                selection = nil
            }
            .disabled(selection == nil)
        }
        .background(paper)
    }
}
```

The canvas has other tools as well. Choose one with `LayoutCanvas(page: $page, tool: .link)`:

| `tool:` | What a touch does |
|---|---|
| `.items` | Selects, moves, resizes and turns things. This is what you get if you don't choose. |
| `.link` | Links two text frames: tap one, and then the one where its text should go on. |
| `.unlink` | Breaks the link after the frame you tap. |
| `.clippingPath` | Cuts out the selected picture: draw a line around what should be shown. The points on that line can be moved. |

- `guides` can show more than frames: `[.frames, .links, .clippingPaths, .runarounds, .overset]`, or `.all` of these. `.overset`
  marks frames whose text doesn't fit.
- Undo works as it does everywhere in iOS, and takes back what people have done to the page. For a button, get
  `@Environment(\.undoManager)` and call its `undo()`.
- Everything on a page can be moved. What should stay where it is goes behind the canvas, as the picture does in the next recipe.

### Let people edit a page’s text and its color

<p><img src="Images/Cookbook/card.webp" width="720" alt="Two cards with the same picture of hills. One says Happy birthday in black, and the other See you soon, Ben in red."></p>

People can't type on the canvas. Give them a text field below it, and put a new `PageStory` on the page whenever they've changed
something. It has the same id and the same frames as the old one, so it takes its place:

```swift
struct CardEditor: View {
    @State var page = PageLayout(
        size: CGSize(width: 300, height: 200),
        items: [.text(id: "greeting", frame: CGRect(x: 16, y: 14, width: 170, height: 90))]
    )
    @State var greeting = "Happy birthday"
    @State var color = Color.black

    var body: some View {
        VStack(spacing: 16) {
            LayoutCanvas(page: $page)
                .aspectRatio(page.size, contentMode: .fit)
                // Behind the canvas, where nobody can move it
                .background { Image(uiImage: hills).resizable() }
            TextField("Greeting", text: $greeting)
            ColorPicker("Color", selection: $color)
        }
        .padding()
        .onChange(of: greeting, initial: true) { write() }
        .onChange(of: color) { write() }
    }

    /// Puts the greeting on the page, in its color.
    private func write() {
        var text = AttributedString(greeting)
        text.uiKit.font = UIFont(name: "Baskerville-SemiBold", size: 32)
        text.foregroundColor = color
        page[story: "greeting"] = PageStory(
            id: "greeting",
            text: text,
            frames: ["greeting"],
            // Smaller type if there's more to say than fits
            scaling: 0.3...1
        )
    }
}
```

- For a text with several lines, take a `TextEditor` in place of the `TextField`.
- What's behind the canvas isn't on the page. For a PDF, [draw it yourself](#make-a-pdf-and-share-or-print-it) before the page.

### Save a page and open it again

<p><img src="Images/Cookbook/saved.webp" width="720" alt="The page twice: with the pear on the right as the app makes it, and with the pear turned and further left, as someone has left it"></p>

A page has pictures and texts in it that your app already keeps somewhere, so `PageLayout` isn't `Codable`. Save what people can
change: where things are, and which frames each text goes through:

```swift
struct Arrangement: Codable {
    struct Place: Codable {
        var frame: CGRect
        var degrees: Double
    }

    /// Where each item is
    var places: [PageItem.ID: Place] = [:]
    /// Which frames each story goes through
    var frames: [PageStory.ID: [PageItem.ID]] = [:]

    init(of page: PageLayout) {
        for item in page.items {
            places[item.id] = Place(frame: item.frame, degrees: item.rotation.degrees)
        }
        for story in page.stories {
            frames[story.id] = story.frames
        }
    }

    func apply(to page: inout PageLayout) {
        for item in page.items {
            if let place = places[item.id] {
                page[item.id]?.frame = place.frame
                page[item.id]?.rotation = .degrees(place.degrees)
            } else {
                // Someone has deleted it.
                page.remove(item.id)
            }
        }
        for (story, frames) in frames {
            page[story: story]?.frames = frames
        }
    }
}
```

These two put it into a file and get it out again:

```swift
func save(_ page: PageLayout, to file: URL) throws {
    let data = try JSONEncoder().encode(Arrangement(of: page))
    try data.write(to: file)
}

func restore(_ page: inout PageLayout, from file: URL) throws {
    let data = try Data(contentsOf: file)
    try JSONDecoder().decode(Arrangement.self, from: data).apply(to: &page)
}
```

Save when the app leaves the screen, and not each time the page changes. During a drag, that's many times a second:

```swift
struct SavedPage: View {
    let file: URL
    @State var page: PageLayout
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        LayoutCanvas(page: $page)
            .background(paper)
            .onAppear {
                // There's no file the first time.
                try? restore(&page, from: file)
            }
            .onChange(of: scenePhase) {
                if scenePhase == .background { try? save(page, to: file) }
            }
    }
}
```

If people can do more in your app, such as adding pictures, put that into the `Arrangement` too.

### Clip pictures to a shape

<p><img src="Images/Cookbook/cut-outs.webp" width="720" alt="Two columns of text around four pictures: one in its rectangle, one cut out as an ellipse, a pear along its outline, and one as a star"></p>

A picture's `clippingPath` says which part of it shows. The text follows the same path:

```swift
let page = PageLayout(
    size: CGSize(width: 664, height: 330),
    items: [
        .text(id: "story", frame: CGRect(x: 0, y: 0, width: 664, height: 330),
              columns: 2, gutter: 28),

        // All of the picture
        .picture(image: hills, frame: CGRect(x: 0, y: 5, width: 150, height: 100)),

        // An ellipse
        .picture(image: hills, frame: CGRect(x: 514, y: 5, width: 150, height: 110),
                 clippingPath: .ellipse),

        // Everything that isn't transparent
        .picture(image: pear, frame: CGRect(x: 262, y: 88, width: 140, height: 200),
                 clippingPath: .alphaChannel()),

        // A shape of your own, with text only on the side where there's more room
        .picture(image: hills, frame: CGRect(x: 0, y: 166, width: 164, height: 164), scaling: .fill,
                 clippingPath: .path(star), runaround: Runaround(.clippingPath, side: .largest)),
    ],
    stories: [PageStory(text: story, frames: ["story"])]
)
```

A shape of your own is a `UnitPath`: a path, and the box of the picture that it's drawn on. `hills` is 900 points wide and 600 high,
and this star is in the middle of it:

```swift
let picture = CGRect(x: 0, y: 0, width: 900, height: 600)
let middle = CGRect(x: 150, y: 0, width: 600, height: 600)
let star = UnitPath(Star().path(in: middle).cgPath, in: picture)
```

The path is part of the picture, so the two are always scaled together. With `.fill`, only the middle of this picture shows in a
square frame, and that's why the star is there. The path can come from a SwiftUI `Shape`, as here, or from any `CGPath`:

```swift
struct Star: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        // Ten corners around the center, by turns far from it and close to it
        let corners = (0..<10).map { corner in
            let angle = Angle.degrees(Double(corner) * 36 - 90).radians
            let reach = corner.isMultiple(of: 2) ? 0.5 : 0.24
            return CGPoint(x: rect.midX + cos(angle) * reach * rect.width,
                           y: rect.midY + sin(angle) * reach * rect.height)
        }
        var path = Path()
        path.addLines(corners)
        path.closeSubpath()
        return path
    }
}
```

A picture's `runaround` says how the text goes around it. It has the
[settings of `textFlowsAround`](#textflow-around-pictures-and-other-views), such as `outset` and `side`, and three things to follow:

| The text follows | With |
|---|---|
| The path the picture is clipped to. This is what you get if you don't choose. | `Runaround(.clippingPath)` |
| The picture's box, whatever it's clipped to | `Runaround(.box)` |
| What's in the picture, without cutting it out. A soft shadow around it still shows. | `Runaround(.contour(.alphaChannel()))` |

### Turn a quote

<p><img src="Images/Cookbook/turned.webp" width="720" alt="A quote in red italics that rises to the right, across two columns of text that come up to its lines"></p>

Every item has a `rotation`, clockwise around its center. The quote is a text frame of its own, and it needs a `runaround` for
other text to go around it. Only pictures have one by themselves:

```swift
let turned = PageLayout(
    size: CGSize(width: 664, height: 330),
    items: [
        .text(id: "story", frame: CGRect(x: 0, y: 0, width: 664, height: 330),
              columns: 2, gutter: 28),
        .text(id: "quote", frame: CGRect(x: 178, y: 95, width: 300, height: 110),
              rotation: .degrees(-12), runaround: Runaround(.lines, outset: 14)),
    ],
    stories: [
        PageStory(text: story, frames: ["story"]),
        PageStory(text: quotation, frames: ["quote"], wrapping: .balanced),
    ]
)
```

In a flow, turn a view with `.rotationEffect(.degrees(-12))`, after its `textFlowsAround`.

### Put text on top of a picture

<p><img src="Images/Cookbook/cover.webp" width="720" alt="A headline in the sky of a picture with hills and a large sun"></p>

Text goes only around things in front of it. Put the picture before the text frame in the list, and it's behind the text:

```swift
let cover = PageLayout(
    size: CGSize(width: 664, height: 330),
    items: [
        // From back to front: first the picture, then the title on top of it
        .picture(image: hills, frame: CGRect(x: 0, y: 0, width: 664, height: 330), scaling: .fill),
        .text(id: "title", frame: CGRect(x: 24, y: 24, width: 380, height: 140)),
    ],
    stories: [
        PageStory(text: headline, frames: ["title"], wrapping: .balanced),
    ]
)
```

- `.fill` covers the frame and cuts off what hangs over. Without it all of the picture is shown, as large as fits (`.fit`).
  `.stretch` pulls it to the frame's shape.
- In a flow, text is always drawn over the views. Here's [a headline over a photo](#set-a-headline-over-a-full-screen-photo).

### Link text frames

<p><img src="Images/Cookbook/chain.webp" width="720" alt="Four text frames on a page, one of them round, with blue arrows that show where the text goes from each to the next"></p>

A story goes through its `frames` one after another. `.guides([.frames, .links])` on the canvas draws the arrows:

```swift
let chain = PageLayout(
    size: CGSize(width: 664, height: 360),
    items: [
        .text(id: "a", frame: CGRect(x: 0, y: 0, width: 200, height: 360)),
        .text(id: "b", frame: CGRect(x: 232, y: 0, width: 200, height: 140)),
        .text(id: "c", frame: CGRect(x: 464, y: 0, width: 200, height: 200),
              insets: 10, shape: .ellipse),
        .text(id: "d", frame: CGRect(x: 232, y: 230, width: 432, height: 130),
              columns: 2, gutter: 32),
    ],
    stories: [
        PageStory(text: story, frames: ["a", "b", "c", "d"]),
    ]
)
```

You can also change one link and leave the others. This takes the circle out of the chain, so the text goes from `"b"` straight to
`"d"`:

```swift
page.unlink(after: "b")
try page.link("b", to: "d")
```

`link` throws an error if the frame that you link to already has a text.

### Animate the changes on a page

<p><img src="Images/Cookbook/effects.webp" width="720" alt="A paragraph twice. The second time it has opened after the fourth line for a quote in large red italics."></p>

Give the canvas `.animatesChanges()`, and words travel to their new places whenever the page changes:

```swift
struct LivelyPage: View {
    @State var page: PageLayout

    var body: some View {
        VStack(spacing: 18) {
            LayoutCanvas(page: $page)
                .animatesChanges()
                .background(paper)
            Button("Add a quote") { addQuote(to: &page) }
        }
    }
}
```

Here a quote comes in. It's as large as its frame allows, and the text makes room for it:

```swift
func addQuote(to page: inout PageLayout) {
    // The text opens for the quote.
    page["quote"] = .text(
        id: "quote",
        frame: CGRect(x: 0, y: 108, width: 312, height: 96),
        runaround: Runaround(.box, behavior: .makeRoom)
    )
    // The quote is as large as fits its frame: half to three times as large as it's written.
    page[story: "quote"] = PageStory(
        id: "quote",
        text: quotation,
        frames: ["quote"],
        scaling: 0.5...3
    )
}
```

Only words are animated. Pictures and frames are at their new places at once.

### Show a page in UIKit

<p><img src="Images/Cookbook/uikit.webp" width="720" alt="A hot-air balloon between two columns of text, whose lines follow its outline"></p>

`LayoutCanvasView` is a `UIView` that shows a page. Its closures tell you what people do on it:

```swift
let poster = PageLayout(
    size: CGSize(width: 664, height: 330),
    items: [
        .text(id: "text", frame: CGRect(x: 0, y: 0, width: 664, height: 330),
              columns: 2, gutter: 28),
        .picture(id: "balloon", image: balloon, frame: CGRect(x: 232, y: 15, width: 200, height: 300),
                 clippingPath: .alphaChannel()),
    ],
    stories: [
        PageStory(text: story, frames: ["text"]),
    ]
)

final class PosterViewController: UIViewController {
    private let canvas = LayoutCanvasView(page: poster)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(paper)

        // Room around the page for the handles
        canvas.frame = view.bounds.insetBy(dx: 24, dy: 24)
        canvas.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(canvas)

        // Called many times while someone drags something
        canvas.onPageChange = { page in
            print("The balloon is at", page["balloon"]?.frame.origin ?? .zero)
        }
        // Called when someone taps something
        canvas.onSelectionChange = { id in
            print("Selected:", id ?? "nothing")
        }
    }
}
```

- Change `canvas.page` whenever you like, and the text is set again: `canvas.page["balloon"]?.rotation = .degrees(10)`.
- `canvas.guides`, `canvas.tool` and `canvas.selection` do what they do in SwiftUI. With `canvas.isEditable = false`, nobody can
  change the page.
- For a text that's part of your interface, use a `TextFlow` in UIKit as well:
  `UIHostingController(rootView: TextFlow(story) { TextFlowFrame() })`.

## `PageComposer`: PDFs, images and long texts

A canvas has a composer of its own, so you don't need one to show a page. Make one when there's no canvas. `compose(page)` tells you
where the text goes, and `draw(page, in: context)` draws all of it.

### Split a long text into pages

<p><img src="Images/Cookbook/pages.webp" width="720" alt="Three pages side by side, with a text that goes on from one to the next"></p>

A story can't go from one `PageLayout` to another by itself. So have each page composed, and give what doesn't fit to the next one:

```swift
func pages(for story: AttributedString, size: CGSize) -> [PageLayout] {
    let composer = PageComposer()
    let margins = CGRect(origin: .zero, size: size).insetBy(dx: 20, dy: 24)

    // The first page gets all of the text.
    var page = PageLayout(
        size: size,
        items: [.text(id: "text", frame: margins)],
        stories: [PageStory(id: "story", text: story, frames: ["text"])]
    )
    var pages = [page]

    // What doesn't fit on it goes on the next one, and so on. The limit is there because this would
    // never end if a page were too small for even one line.
    while pages.count < 1000, let rest = composer.compose(page)[story: "story"]?.oversetText {
        page[story: "story"]?.text = rest
        pages.append(page)
    }
    return pages
}
```

To leaf through them, put a canvas for each into a `TabView`:

```swift
struct Booklet: View {
    let pages: [PageLayout]

    var body: some View {
        TabView {
            ForEach(pages.indices, id: \.self) { index in
                LayoutCanvas(page: .constant(pages[index]))
                    .disabled(true)
                    .background(paper)
            }
        }
        .tabViewStyle(.page)
    }
}
```

### Make a PDF, and share or print it

<p><img src="Images/Cookbook/pdf.webp" width="720" alt="A small page with a pear between its columns, and a part of the same page much larger. The letters are as sharp there."></p>

Draw each page into a PDF. Text stays text there, so it's sharp at any size and can be searched:

```swift
@MainActor
func pdf(of pages: [PageLayout], size: CGSize) -> Data {
    let composer = PageComposer()
    let sheet = CGRect(origin: .zero, size: size)
    return UIGraphicsPDFRenderer(bounds: sheet).pdfData { pdf in
        for page in pages {
            pdf.beginPage()
            composer.draw(page, in: pdf.cgContext)
        }
    }
}
```

- For colored paper, or a picture behind the text, draw that right after `beginPage()`: `UIColor(paper).setFill()` and
  `pdf.fill(sheet)`, for example.
- A `TextFlow` can be in a PDF too. SwiftUI's [`ImageRenderer`](https://developer.apple.com/documentation/swiftui/imagerenderer)
  draws any view into one with its `render` method, and the text of a flow is text there as well. So that none of it is cut off,
  give the flow the `fixedSize` that it has in [the next recipe](#make-an-image-of-a-page-or-a-flow).

To let people share the PDF, wrap the page in a type that's `Transferable`. The PDF is made when someone shares it, and not before:

```swift
struct Flyer: Transferable {
    let page: PageLayout

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { flyer in
            await pdf(of: [flyer.page], size: flyer.page.size)
        }
        .suggestedFileName("Flyer.pdf")
    }
}
```

This is the button for it, in any view:

```swift
ShareLink(item: Flyer(page: page), preview: SharePreview("Flyer"))
```

And this offers to print a PDF:

```swift
@MainActor
func offerToPrint(_ pdf: Data) {
    let printer = UIPrintInteractionController.shared
    printer.printingItem = pdf
    printer.present(animated: true)
}
```

### Make an image of a page or a flow

<p><img src="Images/Cookbook/image.webp" width="720" alt="Two white cards: the page with the title, three columns and the pear, and the first flow with text around an orange circle"></p>

A page has no color of its own. So fill the image with one, and then draw the page on it:

```swift
func image(of page: PageLayout) -> UIImage {
    UIGraphicsImageRenderer(size: page.size).image { image in
        UIColor.white.setFill()
        image.fill(CGRect(origin: .zero, size: page.size))
        PageComposer().draw(page, in: image.cgContext)
    }
}
```

A `PageComposer` draws only pages. For a `TextFlow` there's SwiftUI's own `ImageRenderer`. Say how wide the image should be, and it
gets as tall as the text:

```swift
@MainActor
func image(of flow: some View, width: CGFloat) -> UIImage? {
    let content = flow
        // As tall as its text
        .fixedSize(horizontal: false, vertical: true)
        // Room for hyphens and commas that stick out
        .padding(12)
        .frame(width: width)
        .background(.white)
    let renderer = ImageRenderer(content: content)
    // Three pixels to a point, as on most iPhones
    renderer.scale = 3
    return renderer.uiImage
}
```

The second image above is `image(of: FirstFlow(), width: 312)`, with the view from [A first flow](#a-first-flow).

## If something looks wrong

| What you see | Why, and what to do |
|---|---|
| Xcode says “Type '()' cannot conform to 'View'” | There's a line like `text.font = .title` in a `body`. [Make the text in a property](#choose-a-font-and-a-color) or a function. |
| Xcode says “Value of type 'some View' has no member 'animatesChanges'” | That one belongs to the flow, so it comes right after the flow and before `.padding`, `.frame` and other modifiers. It's the same with `scalesText`, `drawsWords` and `onFlowChange`, and with `guides` on a canvas. |
| The text doesn't have the color you chose | `.foregroundStyle` doesn't reach the text of a flow. [Set the color in the text](#choose-a-font-and-a-color). |
| The text doesn't have the font you chose | On iOS 18, `font` knows only text styles such as `.body`. Use `uiKit.font`. If that has no effect either, the name of the font is wrong, and `UIFont(name:size:)` is `nil`. |
| There are asterisks in the text | A `String` is shown as it is. [Have the Markdown read](#make-words-bold-or-italic-with-markdown). |
| Some of the text is missing | It doesn't fit. Make the frame larger, [add another](#continue-in-another-frame), use a [scroll view](#put-a-flow-in-a-scroll-view), or have the [type get smaller](#make-the-type-as-large-as-fits). |
| An image of a flow, or a PDF, cuts off some of the text | With an `ImageRenderer`, the flow needs `.fixedSize(horizontal: false, vertical: true)`, as in [this recipe](#make-an-image-of-a-page-or-a-flow). |
| The text runs across the picture | In a flow, the picture has no `textFlowsAround`. On a page, it's [behind the text](#put-text-on-top-of-a-picture). |
| The text goes around the place where the picture was | `offset`, or whatever else moves the picture, has to come after `textFlowsAround`. |
| The text goes around the picture's box | Without `outlineOf:` that's what it follows. Or the picture has no transparent background: use [`.nonWhiteAreas()`](#run-text-around-a-picture). |
| Dragging a picture is slow | The `UIImage` is made in `body`, so its outline is traced again and again. Keep the image. |
| Single words are scattered beside a picture | Use [`side: .largest`](#keep-text-on-one-side-of-a-picture), or a larger [`minimumTextWidth`](#leave-narrow-gaps-empty). |
| There are wide gaps between words | Justified text needs room or hyphens. [Turn on `hyphenates`](#get-rid-of-wide-gaps-in-justified-text), or don't justify it. |
| Commas and hyphens at the edge are cut off | With `hangsPunctuation` they stick out a little. Leave some padding inside whatever clips the view, and [a margin](#make-a-page-and-show-it) on a page. |
| A frame stays empty | It's in a `LazyVStack`, a `List` or a paged `TabView` and hasn't been on the screen. Use a `VStack`. |
| Words don't travel or fade | `.animatesChanges()` is missing. If they only fade, Reduce Motion is on, or they've gone to another column. |
| Text can't be selected, and links can't be tapped | Flows and pages only draw their text. Use a `Text` from SwiftUI, or put a `Button` or a `Link` into the flow and have the [text go around it](#textflow-around-pictures-and-other-views). |
| A page's text can't be seen in dark mode | It's black. Give the canvas a [light background](#make-a-page-and-show-it). |
