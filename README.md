<p align="center">
  <img src="Docs/Images/icon.png" width="128" alt="">
</p>

<h1 align="center">Circumflex</h1>

<p align="center">
  <b>Page layout for iOS.</b><br>
  Text that runs around pictures, through columns, and from one frame into the next.
</p>

<p align="center">
  <img src="Docs/Images/still-water.webp" width="100%" alt="Two columns of text about a pond, with a red and white carp swimming up between them. The lines on both sides follow its shape.">
</p>

<p align="center"><sub>A page from the demo. There the carp swims, and the lines around it are set again as it goes.</sub></p>

In print you can put a picture in the middle of the text, cut it out along its outline, and the words run around it. On a
phone, text still comes in rectangles.

Circumflex brings that kind of page layout to iOS: clipping paths of any shape, runaround, columns, linked frames, and lines that
are broken with the whole paragraph in view. It's a Swift package for SwiftUI and UIKit, built on TextKit 2.

The name is Latin for *bent around*, which is what the lines do.

## Gallery

Every page here is set by the package, in one go, from a description that you can read. Click one to see it large, with how
it's made and its source.

<p align="center">
  <a href="Docs/Gallery.md#the-whale"><img src="Docs/Images/whale.webp" width="49%" alt="The first pages of Moby-Dick, set in the shape of a white whale in a dark sea"></a>
  <a href="Docs/Gallery.md#we-choose-to-go-to-the-moon"><img src="Docs/Images/moon.webp" width="49%" alt="Kennedy’s speech about the Moon, set on the dark part of a crescent Moon"></a>
</p>
<p align="center">
  <a href="Docs/Gallery.md#the-twenty-seventh-letter"><img src="Docs/Images/ampersand.webp" width="32.4%" alt="An essay in two columns around a large red ampersand"></a>
  <a href="Docs/Gallery.md#what-the-wood-remembers"><img src="Docs/Images/violin.webp" width="32.4%" alt="Two columns of text with a violin between them, each following its own side of it"></a>
  <a href="Docs/Gallery.md#arch"><img src="Docs/Images/arch.webp" width="32.4%" alt="A magazine page with a red high-heeled shoe, and a sentence in the air under its arch"></a>
</p>
<p align="center">
  <a href="Docs/Gallery.md#down-the-rabbit-hole"><img src="Docs/Images/alice.webp" width="65.9%" alt="Two pages of Alice in Wonderland, with a watch on a chain and the Mouse’s tale in the shape of a tail"></a>
  <a href="Docs/Gallery.md#the-paris-courant"><img src="Docs/Images/courant.webp" width="32.3%" alt="The front page of a newspaper from 1783, with a balloon rising between its columns"></a>
</p>

They're all in the [demo app](#the-demo), where you can take hold of anything on them and watch the text follow.

## What it does

- **Text runs around anything.** A picture's clipping path can be any path at all: concave, hollow, in several pieces or
  crossing itself. Trace it from the picture, draw it in code, or draw it with a finger. Text follows it at the distance you
  set, on both sides or on one.
- **Other text, too.** Put a quote in the middle of a story, and the story comes up to every one of its lines.
- **Things can move through the text.** Words needn't jump from line to line then. The lines can step aside, each of them whole,
  or the text opens for what's coming and closes again behind it.
- **Changes are easy on the eye.** Text that comes a few words at a time fades in, and words that have to go somewhere else
  travel there.
- **Type fills its frame.** Have it as large as a frame or a shape allows, however much there is to say.
- **The words are yours to draw.** Light them up as they're read out loud, or mark the ones that someone is looking for.
- **Text fills any shape.** A circle, a letter, the outline of a whale: give a text frame a shape, and its columns are cut out of
  that.
- **Lines break well.** Balanced lines for headlines, lines chosen for the paragraph as a whole for body text, or plain
  filling. Each paragraph can have its own way. Hyphenation and hanging punctuation are options.
- **Columns.** A text frame has as many as you need, with the gutter and margins you choose. Hebrew and Arabic fill them from
  the right.
- **Linked frames.** Text that doesn't fit in one frame carries on in the next. Make a frame smaller and the text moves along
  the chain.
- **Everything stays live.** Drag, resize or turn a picture or a frame and the text is set again as you go. Only what the
  change affects is set, so it keeps up with a finger.

None of it is in the way of plain text in a column. That's `TextFlow(story) { TextFlowFrame() }`, and everything else is something
you ask for.

## Cookbook

The [cookbook](Docs/Cookbook.md) begins with [which type to use](Docs/Cookbook.md#which-type-to-use): a `TextFlow` for text that's
part of your app, or a `PageLayout` for pages that people arrange, save and print. Then there's a recipe for everything, from
[coloring some of the words](Docs/Cookbook.md#color-some-of-the-words) to
[making a PDF](Docs/Cookbook.md#make-a-pdf-and-share-or-print-it), each with a picture and the code that drew it.

<p align="center">
  <a href="Docs/Cookbook.md#run-text-around-a-picture"><img src="Docs/Images/Cookbook/picture.webp" width="32.4%" alt="A pear between two columns of text, whose lines follow its outline on both sides"></a>
  <a href="Docs/Cookbook.md#continue-in-another-frame"><img src="Docs/Images/Cookbook/frames.webp" width="32.4%" alt="A narrow column of text beside a picture with hills, and the text goes on in two columns below that"></a>
  <a href="Docs/Cookbook.md#put-a-picture-with-a-caption-in-a-corner"><img src="Docs/Images/Cookbook/figure.webp" width="32.4%" alt="A picture with hills in the upper right corner of a text, and a line in italics under it"></a>
</p>
<p align="center">
  <a href="Docs/Cookbook.md#clip-pictures-to-a-shape"><img src="Docs/Images/Cookbook/cut-outs.webp" width="32.4%" alt="Two columns of text around four pictures: one in its rectangle, one cut out as an ellipse, a pear along its outline, and one as a star"></a>
  <a href="Docs/Cookbook.md#turn-a-quote"><img src="Docs/Images/Cookbook/turned.webp" width="32.4%" alt="A quote in red italics that rises to the right, across two columns of text that come up to its lines"></a>
  <a href="Docs/Cookbook.md#put-text-on-top-of-a-picture"><img src="Docs/Images/Cookbook/cover.webp" width="32.4%" alt="A headline in the sky of a picture with hills and a large sun"></a>
</p>

## Installation

In Xcode, choose File › Add Package Dependencies… and enter `https://github.com/mikebedar/Circumflex`. Or add it to a package:

```swift
dependencies: [
    .package(url: "https://github.com/mikebedar/Circumflex", from: "1.3.0"),
],
targets: [
    .target(name: "MyApp", dependencies: ["Circumflex"]),
]
```

It needs iOS 18 or later and has no dependencies of its own. It's built with Xcode 27. The newest thing it uses came with the
iOS 26 SDK, so Xcode 26 ought to do as well.

## SwiftUI

Lay out your views as you always do, and put a `TextFlowFrame` wherever there should be text. The text fills the first,
carries on in the next, and runs around every view with a `textFlowsAround`.

```swift
import Circumflex
import SwiftUI

struct Article: View {
    let story: AttributedString
    let amphora: UIImage
    @State private var place = CGPoint(x: 300, y: 260)

    var body: some View {
        TextFlow(story, wrapping: .optimal) {
            TextFlowFrame(columns: 2, gutter: 20)
            Image(uiImage: amphora)
                .resizable()
                .scaledToFit()
                .frame(width: 180)
                .textFlowsAround(outlineOf: amphora, outset: 14)
                .position(place)
                .gesture(DragGesture().onChanged { place = $0.location })
        }
    }
}
```

Views that you put straight into a flow lie on top of each other, as in a `ZStack`. To lay them out any other way, use the stacks
and grids you know.

`textFlowsAround(Circle())` follows a shape instead, and `textFlowsAround()` the view's own box. Positions, offsets, rotation,
scaling and animation all take the text with them. A shape can have the text inside it, too: `TextFlowFrame(shape: Circle())`.

Style the text as you would for a `Text`. Fonts, colors and Markdown carry over. Text without a font of its own takes the
environment's, with Dynamic Type, line spacing and alignment. SwiftUI keeps `foregroundStyle`, `kerning`, `tracking`,
`underline` and `textCase` to itself, so put those in the text. Before iOS 26 it has no way to say which font a `Font` is
either, so there only the text styles are recognized: `.body`, `.title3` and so on, in bold and italic too. Give text in any
other font a `UIFont`.

A few things that are good to know:

- **Height.** A frame takes the height it's offered. Where it isn't offered one, as in a `ScrollView` or a `List`, it's as tall
  as its text needs, pictures included. `fixedSize(horizontal: false, vertical: true)` on the flow makes it that tall anywhere.
  Several frames like that share the text, and they're all as tall as each other. If you give some of them a height, the others
  share the rest. Put the scroll view around the flow, not inside it.
- **Lists.** On iOS 18 a `List` makes its rows a little taller than they ask to be, and the frame with them. The same `fixedSize`
  keeps it as tall as its text. A `List` also doesn't notice when a `LazyVGrid` in it would like to be another height, so have a
  `Grid` there.
- **Chains.** Text fills the frames in the order they're written in, or the way you number them with `order`. They all have to be
  there: text skips those that a `LazyVStack`, a `List` or a `TabView` with pages hasn't loaded.
- **Column widths.** The columns of a frame are all equally wide. For a narrow one beside a wide one, give each a frame of its
  own: `HStack(spacing: 20) { TextFlowFrame().frame(width: 120); TextFlowFrame() }`.
- **Outlines.** Keep the `UIImage` that you give to `textFlowsAround(outlineOf:)`. It's traced once, so one that's made in `body`
  is traced again and again.
- **Text that doesn't fit.** `onFlowChange` tells you where the text went, and `oversetText` is what's left over.
- **Touches.** A tap on the text counts for the button or gesture that the text is part of. What the text runs around keeps its
  own.

### A quote in the text

What the text runs around can be text itself. With `.lines` it follows the lines of a quote, however long each of them is:

<p align="center">
  <img src="Docs/Images/quote.webp" width="100%" alt="Two columns of text with a quote in red italics across the middle. The lines beside it come up to the ends of the quote’s own lines.">
</p>

```swift
struct Essay: View {
    let story: AttributedString
    let quote: AttributedString

    var body: some View {
        TextFlow(story, wrapping: .optimal) {
            TextFlowFrame(columns: 2, gutter: 28)
            Text(quote)
                .font(.title.italic())
                .multilineTextAlignment(.center)
                .frame(width: 280)
                .textFlowsAround(.lines, outset: 16)
        }
    }
}
```

Leave `.lines` out, and the text goes around the quote's box instead. To balance the lines of the quote, make it a flow of its
own that's as tall as its text:

```swift
TextFlow(quote, wrapping: .balanced) { TextFlowFrame() }
    .fixedSize(horizontal: false, vertical: true)
```

People can type in it if it's a `TextField`. SwiftUI doesn't say where the lines of one are, so put a `Text` with the same words
behind it, aligned the same way, and the story follows that:

```swift
TextField("Quote", text: $quote, axis: .vertical)
    .background(alignment: .center) { Text(quote.isEmpty ? "Quote" : quote).hidden() }
```

### Something that moves

When something moves through a text, words jump from line to line beside it, and that's hard on the eye. With `.slideAside` the
lines are set as if there were nothing in the way. Then each of them moves aside in one piece, and back when there's room again:

<p align="center">
  <img src="Docs/Images/poem.webp" width="100%" alt="The same poem three times, with a balloon that’s below it at first, then beside its middle, then above it. The lines near the balloon have moved to the right of it, and every line has the same words each time.">
</p>

```swift
struct Ascent: View {
    let poem: AttributedString
    let balloon: UIImage
    @State private var isAloft = false

    var body: some View {
        TextFlow(poem) {
            TextFlowFrame()
            Image(uiImage: balloon)
                .resizable()
                .scaledToFit()
                .frame(width: 120)
                .textFlowsAround(outlineOf: balloon, side: .right, behavior: .slideAside)
                .offset(x: -120, y: isAloft ? -60 : 600)
                .animation(.easeOut(duration: 8), value: isAloft)
        }
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { isAloft = true }
    }
}
```

Choose a `side` for anything that crosses the middle of the column. Without one, lines go to the side that has more room, and
that's suddenly the other one then.

A line never leaves its column. When there's no room left it gets smaller, down to half its size. A poem has room to spare at the
end of its lines, and a `tailIndent` leaves some in any other text:

```swift
let style = NSMutableParagraphStyle()
style.tailIndent = -60
story.mergeAttributes(AttributeContainer([.paragraphStyle: style]))
```

### Text that makes room

When a picture or a card comes up in the middle of a text, everything after it would be set again. With `.makeRoom` the text just
opens for it, and closes when it's gone. No line above or below it changes:

<p align="center">
  <img src="Docs/Images/Cookbook/opening.webp" width="100%" alt="The same text twice. On the right it has opened for a picture, and the lines below that are the same as before, only lower.">
</p>

```swift
TextFlow(story) {
    TextFlowFrame()
    Image(uiImage: hills)
        .resizable()
        .scaledToFill()
        .frame(height: isOpen ? 110 : 0)
        .clipped()
        .textFlowsAround(outset: isOpen ? 12 : 0, behavior: .makeRoom)
}
.animation(.smooth, value: isOpen)
```

If there's room beside it, the words that were at its height go there. They all go to the same side, so that they read on without
a jump, and that looks best around something near the edge of a wide column.

### Text that changes

Words that come one after another, or a layout that changes, needn't make a text jump. Words that are new can fade in, words that
end up somewhere else can travel there, and those that are gone can fade out:

<p align="center">
  <img src="Docs/Images/Cookbook/answer.webp" width="100%" alt="The same three sentences three times. The last two are hardly there at first, then gray, then as black as the first one.">
</p>

```swift
TextFlow(answer) { TextFlowFrame() }
    .animatesChanges()
```

### Type that fills its frame

The size of the type can go by how much there is to say, so that it fills its frame. Here it's anything from half as large as
it's written to three times as large. Everything about the text keeps its proportions:

<p align="center">
  <img src="Docs/Images/Cookbook/recap.webp" width="100%" alt="Three red discs with white text in them: five words in very large type, two sentences in smaller type, and a whole paragraph in small type.">
</p>

```swift
TextFlow(recap) { TextFlowFrame(shape: Circle()) }
    .scalesText(0.5...3)
```

While the text is being written, a few words at a time, its size stays the same until something doesn't fit any more. Then it gets
a little smaller than it would have to, so that it can stay that way for a while.

### Words that you draw

Your app can draw the words itself, one after another. They stay where they are whatever you make of them, and VoiceOver reads
them as it would have:

<p align="center">
  <img src="Docs/Images/Cookbook/read-aloud.webp" width="100%" alt="The same poem three times. More and more of its words are black, and all the others are gray.">
</p>

```swift
TextFlow(poem) { TextFlowFrame() }
    .drawsWords { word, context in
        context.opacity = word.index < spoken ? 1 : 0.3
        word.draw(in: &context)
    }
```

## A page people can edit

`PageLayout` is a page as a plain value: its size, the items on it from back to front, and the stories that flow through its
text frames. `LayoutCanvas` shows one in SwiftUI and `LayoutCanvasView` in UIKit. People can move, resize and turn items, link
frames and draw clipping paths on it, and you get the page back as they do.

```swift
struct Editor: View {
    @State private var page: PageLayout

    init(guitar: UIImage, headline: AttributedString, article: AttributedString) {
        var page = PageLayout(size: CGSize(width: 612, height: 792), items: [
            .text(id: "headline", frame: CGRect(x: 36, y: 36, width: 540, height: 80)),
            .text(id: "left", frame: CGRect(x: 36, y: 130, width: 340, height: 626), columns: 2),
            .text(id: "right", frame: CGRect(x: 396, y: 330, width: 180, height: 426)),
            .picture(id: "guitar", image: guitar, frame: CGRect(x: 200, y: 260, width: 260, height: 260),
                     clippingPath: .alphaChannel()),
        ])
        page.stories = [
            PageStory(id: "title", text: headline, frames: ["headline"], wrapping: .balanced),
            PageStory(id: "body", text: article, frames: ["left", "right"], wrapping: .optimal),
        ]
        _page = State(initialValue: page)
    }

    var body: some View {
        LayoutCanvas(page: $page, tool: .items)
            .guides([.frames, .links])
            .background(.white)
    }
}
```

The canvas has no paper of its own, which is why there's a white background. Text that has no color is black, in dark mode too.
Nothing is drawn over the page unless you ask for it: the edges of the frames and the links between them, as here, or a mark on
every story that doesn't fit (`.overset`).

Photos can be as large as they come out of the camera. They're shown with no more pixels than the screen has for them, and other
threads prepare those ahead of time.

The page changes at every step of a drag, and SwiftUI then makes everything again that reads it. So give the canvas a small view
of its own, as here, and keep toolbars and inspectors out of that view's `body`.

In UIKit it's the same page with callbacks in place of a binding:

```swift
let canvas = LayoutCanvasView(page: page)
canvas.guides = [.frames, .links]
canvas.onPageChange = { document.page = $0 }
```

Everything on the page can be changed from code at any time, in either of them, and the text is set again:

```swift
page["left"]?.textFrame?.columns = 3
page["guitar"]?.runaround = Runaround(.clippingPath, outset: 16, side: .largest)
page[story: "body"]?.wrapping = TextWrapping(.optimal, hyphenates: true, hangsPunctuation: true)
```

What people do to the page can be undone, through the undo manager that's there for the view. To show another page in the same
canvas call `open(_:)`, or in SwiftUI give the canvas another `id(_:)`. Then undo doesn't reach back into the last one.

A page can do what a flow can. Its items have the same runarounds, a story whose type fills its frames has a `scaling`, and words
fade in and travel if you ask the canvas for it: `.animatesChanges()` in SwiftUI, and `canvas.animatesChanges = .smooth` in UIKit.
Drawing the words yourself is the one thing that's only for flows.

## Pictures and what text does about them

Text gives way to items in front of it. Put a picture behind a frame, or set its `runaround` to `nil`, and text runs straight
over it.

A **clipping path** says which part of a picture shows:

| | |
|---|---|
| `.alphaChannel()` | Traced around everything that isn't transparent |
| `.nonWhiteAreas()` | Traced around everything that isn't white, for pictures without transparency |
| `.path(UnitPath(path, in: bounds))` | Any `CGPath`: drawn in code, a letter from a font, or converted from an SVG |

A **runaround** says how text keeps clear of an item. It can follow the clipping path, the box, or an outline of its own that
the picture isn't clipped to. A picture that's added with `.picture(…)` has one that follows its clipping path, or its box if it
has none.

A text frame has no runaround until you give it one. Then the text behind it goes around its box, or around the lines of the text
in it. That's how to put a quote on a page:

```swift
page.items.append(.text(id: "quote", frame: CGRect(x: 106, y: 560, width: 200, height: 120),
                        runaround: Runaround(.lines)))
page.stories.append(PageStory(id: "quote", text: quote, frames: ["quote"], wrapping: .balanced))
```

| Setting | |
|---|---|
| `shape` | `.clippingPath`, `.box`, `.contour(…)`, or the `.lines` of the text in a frame |
| `outset` | How far text stays away: 12 points unless you say otherwise, the same all around or different on each side |
| `side` | `.both`, `.left`, `.right`, or `.largest` for whichever has more room |
| `behavior` | Text goes on `.beside` it, or below it (`.jumpOver`), or in the next column (`.jumpToNextColumn`), or its lines stay whole and slide out of the way (`.slideAside`), or it opens for it (`.makeRoom`) |
| `isInverted` | Text runs only inside the shape |
| `ignoresHoles` | Whether text stays out of the holes in a shape |
| `minimumTextWidth` | Gaps narrower than this are left empty |

A text frame can have a **shape**, which its text fills. It can be any `UnitPath`, and the frame's `insets` follow its outline:

```swift
page["right"]?.textFrame = PageItem.TextFrame(insets: 8, shape: .ellipse)
```

## Wrapping

| `TextWrapping` | |
|---|---|
| `.standard` | Each line takes as many words as fit it |
| `.balanced` | Lines as even as they can be, without using more of them. For headlines and captions |
| `.optimal` | Breaks chosen for the paragraph as a whole. For body text, and best when it's justified |
| `.character` | Words broken anywhere |

Any of them can also hyphenate (`hyphenates`) and hang punctuation outside the column (`hangsPunctuation`). Justified lines are
filled by the spaces between their words, and by their letters too only if you ask for it (`spreadsLetters`). It all works
beside pictures as well, where every line has a different width.

A story has one wrapping, and a paragraph can have its own:

```swift
text[headline].textWrapping = .balanced
```

## Printing, and finding out where text went

`PageComposer` is what's underneath both canvases. Use it by itself to print a page or to find out where text went. In a PDF the
text stays text, so it's sharp at any size and can be searched.

```swift
let composer = PageComposer()
let pdf = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: page.size)).pdfData {
    $0.beginPage()
    composer.draw(page, in: $0.cgContext)
}

let flow = composer.compose(page)
let lines = flow[frame: "left"]?.lines          // with their text, and where each one is
let isOverset = flow[story: "body"]?.isOverset  // whether some of it didn't fit
let rest = flow[story: "body"]?.oversetText     // what didn't fit
```

A story doesn't go on from one `PageLayout` to another by itself. You can give what didn't fit to a story on the next one, and
the cookbook [shows how](Docs/Cookbook.md#split-a-long-text-into-pages). Or make the whole document one tall page, with the sheets
one under another, and text can move between them as people edit it. To print a page like that, draw it once for every sheet,
each time from a sheet further down. Only what's on that sheet goes into the PDF:

```swift
let pdf = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: sheet)).pdfData {
    for top in stride(from: 0, to: page.size.height, by: sheet.height) {
        $0.beginPage()
        $0.cgContext.translateBy(x: 0, y: -top)
        composer.draw(page, in: $0.cgContext)
    }
}
```

## The demo

Open `Demo/CircumflexDemo.xcodeproj` and run it on an iPad or an iPhone. It has the pages from the gallery, a page for each of the
things above, and an editor where you can change every setting and move everything. You can put pictures of your own on a page
too, from Photos or by dropping them on it. To run it on a device, choose your team in the project's signing settings first.

## What it doesn't do

- Text on the page is for reading. There's no insertion point and no selection, and links in it can't be tapped. Edit it
  somewhere else and set `PageStory.text`.
- Lists made with `NSTextList` are set without their bullets or numbers. Put those in the text.
- Pictures and Genmoji can be part of the text, but views can't (`NSTextAttachmentViewProvider`).
- The subject of an ordinary photo isn't found for you. VisionKit can lift it (`ImageAnalysisInteraction.subjects`), and the
  image that gives you has an alpha channel to trace.
- A clipping path saved in a Photoshop file isn't read. Turn it into a `CGPath` yourself, or have one traced.
- Lines run across the page. There's no vertical text.
- The canvas speaks English, on its buttons and to VoiceOver. To have it speak anything else, put its words in your app's
  `Localizable` strings.

## Working on it

`Scripts/test.sh` runs the tests in a simulator, or some of them if you name their suites. Set `CIRCUMFLEX_PROOFS` to a folder to
have the pages they set saved there as pictures, and `CIRCUMFLEX_LONG=1` to try thousands more random pages. They also draw the
pictures in the cookbook, and tell you when one of them has changed. Then `Scripts/cookbook.sh` puts the new one there.
[Docs/ARCHITECTURE.md](Docs/ARCHITECTURE.md) explains how it works and what TextKit really does.

## License

MIT. See [LICENSE](LICENSE).
