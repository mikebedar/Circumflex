# Cookbook

Every option there is, by what you'd want to do with it. Look for the picture that's closest to what you have in mind: the code
under it is what drew it.

`story`, `poem` and the like are `AttributedString`s that have their fonts and colors with them. `pear`, `balloon` and `hills` are
`UIImage`s, and `clay`, `sand` and `paper` are colors. How the parts fit together is in the [README](../README.md), and whole
pages are in the [gallery](Gallery.md).

<table>
<tr><th colspan="4" align="left"><a href="#columns-and-frames">Columns and frames</a></th></tr>
<tr>
<td width="25%" valign="top"><a href="#set-text-in-columns"><img src="Images/Cookbook/columns.webp" alt=""></a><br><a href="#set-text-in-columns">Set text in columns</a></td>
<td width="25%" valign="top"><a href="#let-text-go-on-in-another-frame"><img src="Images/Cookbook/frames.webp" alt=""></a><br><a href="#let-text-go-on-in-another-frame">Let text go on in another frame</a></td>
<td width="25%" valign="top"><a href="#pour-text-into-a-shape"><img src="Images/Cookbook/shapes.webp" alt=""></a><br><a href="#pour-text-into-a-shape">Pour text into a shape</a></td>
<td width="25%" valign="top"><a href="#put-it-in-a-scroll-view"><img src="Images/Cookbook/scrolling.webp" alt=""></a><br><a href="#put-it-in-a-scroll-view">Put it in a scroll view</a></td>
</tr>
<tr>
<td valign="top"><a href="#show-the-beginning-and-the-rest-when-asked"><img src="Images/Cookbook/read-more.webp" alt=""></a><br><a href="#show-the-beginning-and-the-rest-when-asked">Show the beginning, and the rest when asked</a></td>
<td valign="top"><a href="#use-the-fonts-of-your-app"><img src="Images/Cookbook/plain-text.webp" alt=""></a><br><a href="#use-the-fonts-of-your-app">Use the fonts of your app</a></td>
<td></td>
<td></td>
</tr>
<tr><th colspan="4" align="left"><a href="#around-things">Around things</a></th></tr>
<tr>
<td valign="top"><a href="#run-text-around-a-picture"><img src="Images/Cookbook/picture.webp" alt=""></a><br><a href="#run-text-around-a-picture">Run text around a picture</a></td>
<td valign="top"><a href="#run-it-around-a-shape"><img src="Images/Cookbook/portrait.webp" alt=""></a><br><a href="#run-it-around-a-shape">Run it around a shape</a></td>
<td valign="top"><a href="#put-a-picture-in-a-corner-with-a-caption"><img src="Images/Cookbook/figure.webp" alt=""></a><br><a href="#put-a-picture-in-a-corner-with-a-caption">Put a picture in a corner, with a caption</a></td>
<td valign="top"><a href="#keep-text-to-one-side"><img src="Images/Cookbook/one-side.webp" alt=""></a><br><a href="#keep-text-to-one-side">Keep text to one side</a></td>
</tr>
<tr>
<td valign="top"><a href="#put-a-quote-in-the-middle"><img src="Images/Cookbook/quote.webp" alt=""></a><br><a href="#put-a-quote-in-the-middle">Put a quote in the middle</a></td>
<td valign="top"><a href="#begin-with-a-large-letter"><img src="Images/Cookbook/initial.webp" alt=""></a><br><a href="#begin-with-a-large-letter">Begin with a large letter</a></td>
<td valign="top"><a href="#go-on-below-a-picture-or-in-the-next-column"><img src="Images/Cookbook/skipped.webp" alt=""></a><br><a href="#go-on-below-a-picture-or-in-the-next-column">Go on below a picture, or in the next column</a></td>
<td valign="top"><a href="#leave-narrow-gaps-empty"><img src="Images/Cookbook/narrow-gaps.webp" alt=""></a><br><a href="#leave-narrow-gaps-empty">Leave narrow gaps empty</a></td>
</tr>
<tr>
<td valign="top"><a href="#write-inside-a-ring"><img src="Images/Cookbook/ring.webp" alt=""></a><br><a href="#write-inside-a-ring">Write inside a ring</a></td>
<td valign="top"><a href="#write-inside-a-picture"><img src="Images/Cookbook/inside.webp" alt=""></a><br><a href="#write-inside-a-picture">Write inside a picture</a></td>
<td valign="top"><a href="#put-a-picture-between-two-stories"><img src="Images/Cookbook/two-stories.webp" alt=""></a><br><a href="#put-a-picture-between-two-stories">Put a picture between two stories</a></td>
<td></td>
</tr>
<tr><th colspan="4" align="left"><a href="#lines">Lines</a></th></tr>
<tr>
<td valign="top"><a href="#balance-a-headline"><img src="Images/Cookbook/headlines.webp" alt=""></a><br><a href="#balance-a-headline">Balance a headline</a></td>
<td valign="top"><a href="#set-a-paragraph-as-in-a-book"><img src="Images/Cookbook/body.webp" alt=""></a><br><a href="#set-a-paragraph-as-in-a-book">Set a paragraph as in a book</a></td>
<td valign="top"><a href="#give-every-paragraph-its-own-way"><img src="Images/Cookbook/article.webp" alt=""></a><br><a href="#give-every-paragraph-its-own-way">Give every paragraph its own way</a></td>
<td valign="top"><a href="#break-lines-anywhere"><img src="Images/Cookbook/pi.webp" alt=""></a><br><a href="#break-lines-anywhere">Break lines anywhere</a></td>
</tr>
<tr><th colspan="4" align="left"><a href="#things-that-move">Things that move</a></th></tr>
<tr>
<td valign="top"><a href="#have-lines-step-aside"><img src="Images/Cookbook/passing.webp" alt=""></a><br><a href="#have-lines-step-aside">Have lines step aside</a></td>
<td valign="top"><a href="#open-the-text-for-something"><img src="Images/Cookbook/opening.webp" alt=""></a><br><a href="#open-the-text-for-something">Open the text for something</a></td>
<td valign="top"><a href="#fade-in-what-is-new"><img src="Images/Cookbook/answer.webp" alt=""></a><br><a href="#fade-in-what-is-new">Fade in what is new</a></td>
<td valign="top"><a href="#have-type-fill-its-shape"><img src="Images/Cookbook/recap.webp" alt=""></a><br><a href="#have-type-fill-its-shape">Have type fill its shape</a></td>
</tr>
<tr>
<td valign="top"><a href="#draw-the-words-yourself"><img src="Images/Cookbook/read-aloud.webp" alt=""></a><br><a href="#draw-the-words-yourself">Draw the words yourself</a></td>
<td valign="top"><a href="#make-a-word-cloud"><img src="Images/Cookbook/cloud.webp" alt=""></a><br><a href="#make-a-word-cloud">Make a word cloud</a></td>
<td></td>
<td></td>
</tr>
<tr><th colspan="4" align="left"><a href="#pages">Pages</a></th></tr>
<tr>
<td valign="top"><a href="#put-a-page-together"><img src="Images/Cookbook/page.webp" alt=""></a><br><a href="#put-a-page-together">Put a page together</a></td>
<td valign="top"><a href="#let-people-change-it"><img src="Images/Cookbook/editor.webp" alt=""></a><br><a href="#let-people-change-it">Let people change it</a></td>
<td valign="top"><a href="#change-it-from-code"><img src="Images/Cookbook/changed.webp" alt=""></a><br><a href="#change-it-from-code">Change it from code</a></td>
<td valign="top"><a href="#cut-pictures-out"><img src="Images/Cookbook/cut-outs.webp" alt=""></a><br><a href="#cut-pictures-out">Cut pictures out</a></td>
</tr>
<tr>
<td valign="top"><a href="#turn-things"><img src="Images/Cookbook/turned.webp" alt=""></a><br><a href="#turn-things">Turn things</a></td>
<td valign="top"><a href="#put-text-on-a-picture"><img src="Images/Cookbook/cover.webp" alt=""></a><br><a href="#put-text-on-a-picture">Put text on a picture</a></td>
<td valign="top"><a href="#link-frames"><img src="Images/Cookbook/chain.webp" alt=""></a><br><a href="#link-frames">Link frames</a></td>
<td valign="top"><a href="#have-a-page-do-all-that-too"><img src="Images/Cookbook/effects.webp" alt=""></a><br><a href="#have-a-page-do-all-that-too">Have a page do all that, too</a></td>
</tr>
<tr>
<td valign="top"><a href="#show-a-page-in-uikit"><img src="Images/Cookbook/uikit.webp" alt=""></a><br><a href="#show-a-page-in-uikit">Show a page in UIKit</a></td>
<td></td>
<td></td>
<td></td>
</tr>
<tr><th colspan="4" align="left"><a href="#printing-and-finding-out-where-text-went">Printing, and finding out where text went</a></th></tr>
<tr>
<td valign="top"><a href="#continue-on-another-page"><img src="Images/Cookbook/pages.webp" alt=""></a><br><a href="#continue-on-another-page">Continue on another page</a></td>
<td valign="top"><a href="#make-a-pdf"><img src="Images/Cookbook/pdf.webp" alt=""></a><br><a href="#make-a-pdf">Make a PDF</a></td>
<td valign="top"><a href="#mark-words"><img src="Images/Cookbook/found.webp" alt=""></a><br><a href="#mark-words">Mark words</a></td>
<td valign="top"><a href="#number-the-lines"><img src="Images/Cookbook/numbered.webp" alt=""></a><br><a href="#number-the-lines">Number the lines</a></td>
</tr>
</table>

## Columns and frames

### Set text in columns

<p><img src="Images/Cookbook/columns.webp" width="720" alt="A page of justified text in three columns"></p>

A `TextFlow` has the text, and a `TextFlowFrame` in it is where the text goes. All columns of a frame are as wide as each other,
and the `gutter` is the space between them.

```swift
TextFlow(story) {
    TextFlowFrame(columns: 3, gutter: 24)
}
```

### Let text go on in another frame

<p><img src="Images/Cookbook/frames.webp" width="720" alt="A narrow column of text beside a picture with hills, and the text goes on in two columns below that"></p>

There can be any number of frames, in stacks, grids or whatever layout you like. When one is full, the text goes on in the next.
That's how to have a narrow column beside a wide one, too.

```swift
TextFlow(story) {
    HStack(spacing: 24) {
        TextFlowFrame()
            .frame(width: 180)
        VStack(spacing: 16) {
            Image(uiImage: hills)
                .resizable()
                .scaledToFill()
                .frame(height: 140)
                .clipped()
            TextFlowFrame(columns: 2, gutter: 24)
        }
    }
}
```

Text takes the frames in the order they're written in. If that should be another one, number them: `TextFlowFrame(order: 2)`.

### Pour text into a shape

<p><img src="Images/Cookbook/shapes.webp" width="720" alt="Three discs side by side, each full of text that goes on in the next"></p>

A frame can have any `Shape`, and text fills that. Here an inset keeps it away from the edge of the disc behind it.

```swift
TextFlow(story) {
    HStack(spacing: 16) {
        ForEach(0..<3) { _ in
            TextFlowFrame(shape: Circle().inset(by: 14))
                .background(sand, in: .circle)
        }
    }
}
```

### Put it in a scroll view

<p><img src="Images/Cookbook/scrolling.webp" width="720" alt="A title, two columns of text that end at the same height, and the author’s name below them"></p>

Where a frame isn't offered a height it's as tall as its text needs, and its columns end next to each other. Put the scroll view
around the flow, so that all that's in the flow scrolls together.

```swift
ScrollView {
    TextFlow(opening) {
        VStack(spacing: 14) {
            Text("The Stream").font(title)
            TextFlowFrame(columns: 2, gutter: 28)
            Text("Henry David Thoreau, 1854").font(caption)
        }
    }
}
```

### Show the beginning, and the rest when asked

<p><img src="Images/Cookbook/read-more.webp" width="720" alt="Six lines of text in two columns, with a button under them that says: Read more"></p>

`onFlowChange` says where the text went. Here all it's asked is whether there's more than fits.

```swift
struct ReadMore: View {
    @State private var isOpen = false
    @State private var hasMore = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextFlow(story) { TextFlowFrame(columns: 2, gutter: 28) }
                .onFlowChange { hasMore = $0.isOverset }
                .frame(height: isOpen ? nil : 102)
            if hasMore {
                Button("Read more") { isOpen = true }
            }
        }
    }
}
```

### Use the fonts of your app

<p><img src="Images/Cookbook/plain-text.webp" width="720" alt="The same sentences twice in the system’s font, on the right in a much larger size"></p>

Text can be a plain `String` as well. Without a font of its own it takes the one around it, and the line spacing, the alignment
and the size that people like to read at. Here it's at the usual size and at one that's a good deal larger.

```swift
TextFlow(plain) { TextFlowFrame() }
    .font(.body)
    .lineSpacing(4)
    .multilineTextAlignment(.leading)
```

Color is the exception, and so are kerning and underlines. SwiftUI keeps `foregroundStyle` and those to itself, so they have to be
in the text.

## Around things

### Run text around a picture

<p><img src="Images/Cookbook/picture.webp" width="720" alt="A pear between two columns of text, whose lines follow its outline on both sides"></p>

`textFlowsAround(outlineOf:)` traces whatever isn't transparent in a picture, and text follows that at the distance of the
`outset`. It's traced once for each `UIImage`, so keep it somewhere. One that's made in `body` is traced again and again.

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

If the picture is on white paper, have it trace whatever isn't white:

```swift
Image(uiImage: pearOnWhite)
    .resizable()
    .scaledToFit()
    .textFlowsAround(outlineOf: pearOnWhite, tracing: .nonWhiteAreas(), outset: 14)
```

For a picture that's hard to trace, both ways take a `threshold` for what counts, the `noise` that doesn't, and a `smoothness`.

### Run it around a shape

<p><img src="Images/Cookbook/portrait.webp" width="720" alt="A round picture with hills between two columns of text"></p>

Text can follow any `Shape`, such as the one that the view is clipped to.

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

### Put a picture in a corner, with a caption

<p><img src="Images/Cookbook/figure.webp" width="720" alt="A picture with hills in the upper right corner of a text, and a line in italics under it"></p>

Without a shape, text goes around the box of a view, whatever is in it. The `outset` can be another one on each side. Here there
isn't any at the top and on the right, where there's no text to keep away.

```swift
TextFlow(story) {
    ZStack(alignment: .topTrailing) {
        TextFlowFrame()
        VStack(alignment: .leading, spacing: 6) {
            Image(uiImage: hills)
                .resizable()
                .scaledToFit()
            Text("The hills behind the pond, early in the morning").font(caption)
        }
        .frame(width: 250)
        .textFlowsAround(outset: Edges(left: 24, bottom: 10))
    }
}
```

### Keep text to one side

<p><img src="Images/Cookbook/one-side.webp" width="720" alt="A balloon, with nothing on its left and text along its right side"></p>

`side` says where text can go: on `.both` sides, which it does unless you say otherwise, only on the `.left` or the `.right`, or
on the `.largest`, which is the one with more room.

```swift
TextFlow(story) {
    TextFlowFrame()
    Image(uiImage: balloon)
        .resizable()
        .scaledToFit()
        .frame(height: 300)
        .textFlowsAround(outlineOf: balloon, outset: 18, side: .largest)
        .offset(x: -180)
}
```

### Put a quote in the middle

<p><img src="Images/Cookbook/quote.webp" width="720" alt="A quote in large red italics between two columns of text, which come up to the ends of each of its three lines"></p>

With `.lines`, text comes up to every line of a quote, however long that is. Leave it out, and text goes around the quote's box.

```swift
TextFlow(story) {
    TextFlowFrame(columns: 2, gutter: 28)
    Text("Our life\nis frittered away\nby detail.")
        .font(.custom("Baskerville-Italic", size: 32))
        .foregroundStyle(clay)
        .multilineTextAlignment(.center)
        .textFlowsAround(.lines, outset: 14)
}
```

### Begin with a large letter

<p><img src="Images/Cookbook/initial.webp" width="720" alt="Two columns of text that begin with a white T on a red square, three lines tall"></p>

A large first letter is a view in the corner of the text, and the text goes on from the second one. Make it a little less tall
than the lines it's beside.

```swift
TextFlow(withoutItsFirstLetter) {
    ZStack(alignment: .topLeading) {
        TextFlowFrame(columns: 2, gutter: 28)
        Text("T")
            .font(.custom("Baskerville", size: 44))
            .foregroundStyle(paper)
            .frame(width: 48, height: 48)
            .background(clay)
            .textFlowsAround(outset: Edges(right: 8))
    }
}
```

### Go on below a picture, or in the next column

<p><img src="Images/Cookbook/skipped.webp" width="720" alt="The same two columns twice, with a picture in the first of them. On the left the text goes on below the picture, on the right in the second column"></p>

With `.jumpOver`, text leaves both sides of a picture empty and goes on below it, as on the left. With `.jumpToNextColumn` it goes
on at the top of the next column, as on the right.

```swift
TextFlow(story, wrapping: likeABook) {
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

### Leave narrow gaps empty

<p><img src="Images/Cookbook/narrow-gaps.webp" width="720" alt="The same balloon in a text twice. On the left there are one or two words to the right of it on every line, on the right there are none"></p>

Beside a picture there can be room for just a word or two on each line, and that's hard to read. Gaps that are narrower than
`minimumTextWidth` are left empty. That's 24 points unless you say otherwise, as on the left. On the right it's 120.

```swift
TextFlow(story) {
    TextFlowFrame()
    Image(uiImage: balloon)
        .resizable()
        .scaledToFit()
        .frame(height: 200)
        .textFlowsAround(outlineOf: balloon, minimumTextWidth: 120)
        .offset(x: 44)
}
```

### Write inside a ring

<p><img src="Images/Cookbook/ring.webp" width="720" alt="Lines of text that go across a red ring: up to it, on inside it, and on behind it"></p>

Text stays out of the holes in a shape. With `ignoresHoles: false` it goes in there as well.

```swift
TextFlow(opening) {
    let ring = Circle().inset(by: 4).stroke(lineWidth: 8)
    TextFlowFrame()
    ring
        .fill(clay)
        .frame(width: 168, height: 168)
        .textFlowsAround(ring, ignoresHoles: false)
}
```

### Write inside a picture

<p><img src="Images/Cookbook/inside.webp" width="720" alt="A pale balloon that’s filled with text, down to where the ropes begin"></p>

`isInverted` turns a shape inside out, so text goes only where the picture is. What's too narrow for it is left out here as well:
the very top, the ropes and the basket.

```swift
TextFlow(story) {
    TextFlowFrame()
    Image(uiImage: balloon)
        .resizable()
        .scaledToFit()
        .opacity(0.3)
        .textFlowsAround(outlineOf: balloon, outset: 9, isInverted: true, minimumTextWidth: 90)
}
```

### Put a picture between two stories

<p><img src="Images/Cookbook/two-stories.webp" width="720" alt="A pear between a story on the left and another one in red italics on the right. Both follow its outline"></p>

A flow can be inside another. Each keeps to its own frames, but what's in the way of the inner one is in the way of the outer one
too, so both of them run around the pear.

```swift
TextFlow(story) {
    TextFlowFrame()
        .padding(.trailing, 346)
    TextFlow(inItalics) {
        TextFlowFrame()
            .padding(.leading, 346)
        Image(uiImage: pear)
            .resizable()
            .scaledToFit()
            .frame(height: 220)
            .textFlowsAround(outlineOf: pear, outset: 14)
    }
}
```

## Lines

### Balance a headline

<p><img src="Images/Cookbook/headlines.webp" width="720" alt="The same headline twice. On the left its last line is much shorter than the others, on the right all three are about as long as each other"></p>

Unless you say otherwise every line takes as many words as fit, as on the left. That's `.standard`. With `.balanced` all lines are
about as long as each other, and there aren't more of them.

```swift
TextFlow(headline, wrapping: .balanced) { TextFlowFrame() }
```

### Set a paragraph as in a book

<p><img src="Images/Cookbook/body.webp" width="720" alt="Three narrow columns of justified text with even spaces between the words, and hyphens that stand a little outside the column"></p>

`.optimal` looks at the whole paragraph to choose where its lines end, so that none of them has to be stretched very far. Hyphens
give it more places to choose from. When hyphens, commas and periods hang outside the column, its edge looks straighter.

```swift
let likeABook = TextWrapping(.optimal, hyphenates: true, hangsPunctuation: true)
```

```swift
TextFlow(story, wrapping: likeABook) {
    TextFlowFrame(columns: 3, gutter: 24)
}
```

A justified line is filled by the spaces between its words. With `spreadsLetters: true` a very loose one is filled by its letters
too.

### Give every paragraph its own way

<p><img src="Images/Cookbook/article.webp" width="720" alt="A headline whose two lines are about as long as each other, and three paragraphs of justified text under it"></p>

Any paragraph can have a `textWrapping` of its own, and the others go by the flow's. In an `NSAttributedString` it's the attribute
`.textWrapping`.

```swift
var title = headline, body = story
title.textWrapping = .balanced
body.textWrapping = likeABook
return title + "\n" + body
```

### Break lines anywhere

<p><img src="Images/Cookbook/pi.webp" width="720" alt="The first digits of pi, set in a circle"></p>

`.character` fills lines up to the last character that fits, wherever that is in a word.

```swift
TextFlow(digits, wrapping: .character) {
    TextFlowFrame(shape: Circle())
}
```

## Things that move

When something moves or the text changes, the text is set again at once, and that's how you see it. If that's too sudden, or you'd
like to do more with it, ask for one of these.

### Have lines step aside

<p><img src="Images/Cookbook/passing.webp" width="720" alt="The same poem three times, with a red sun that’s beside its last lines, then beside the middle, then beside the first ones. The lines near the sun have moved to the right"></p>

Words beside something that moves would jump from line to line. With `.slideAside` every line keeps its words and steps out of the
way as a whole. If it has no room left it gets a little smaller. Choose a `side` for anything that crosses the middle, because
that's where the other one becomes the larger one.

```swift
TextFlow(poem) {
    TextFlowFrame()
    Circle()
        .fill(clay)
        .frame(width: 70)
        .textFlowsAround(Circle(), side: .right, behavior: .slideAside)
        .offset(x: -84, y: y)
}
```

### Open the text for something

<p><img src="Images/Cookbook/opening.webp" width="720" alt="The same text twice. On the right it has opened for a picture, and the lines below that are the same as before, only lower"></p>

With `.makeRoom`, text opens for something that comes up in the middle of it, and closes again when that's gone. No line above or
below it changes. Those below just move down. If there's room next to it, the words that were at its height go there, all of them
on the same side. Beside something that's no taller than a line they'd leave a gap in the text, so there the rest of the paragraph
goes around it.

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

### Fade in what is new

<p><img src="Images/Cookbook/answer.webp" width="720" alt="The same three sentences three times. The last two are hardly there at first, then gray, then as black as the first one"></p>

This is for text that comes a few words at a time, and for layouts that change. New words fade in, and words that end up somewhere
else travel there. Here it is at three moments, just after the last two sentences have come.

```swift
TextFlow(text) { TextFlowFrame() }
    .animatesChanges()
```

It takes a `Spring`, if it should be faster or slower than usual: `.animatesChanges(.smooth(duration: 1))`. With `nil` the text
changes at once. Nothing travels for people who have Reduce Motion turned on.

### Have type fill its shape

<p><img src="Images/Cookbook/recap.webp" width="720" alt="Three red discs with white text in them: five words in very large type, two sentences in smaller type, and a whole paragraph in small type"></p>

`scalesText` makes the type as large as it can be with all of the text there. The range says how much smaller and larger than
it's written it may get. Everything about the text keeps its proportions.

It doesn't get smaller with every word while the text is being written. It keeps its size until something doesn't fit any more, and
then it's as much as an eighth smaller than it would have to be.

```swift
TextFlow(text) { TextFlowFrame(shape: Circle().inset(by: 16)) }
    .scalesText(0.5...4)
    .background(clay, in: .circle)
```

### Draw the words yourself

<p><img src="Images/Cookbook/read-aloud.webp" width="720" alt="A poem in two columns. The words up to the middle of the third line are black, and all the others are gray"></p>

`drawsWords` hands you one word after another to draw, and you can do with it whatever a `GraphicsContext` can do. The text is laid
out as if you hadn't, so nothing moves. Here it's a poem that's read out loud, and the words that have been said are darker.

```swift
TextFlow(largePoem) { TextFlowFrame(columns: 2) }
    .drawsWords { word, context in
        context.opacity = word.index < spoken ? 1 : 0.3
        word.draw(in: &context)
    }
```

For something that goes on by itself, put the flow into a `TimelineView`. With `.animatesChanges()` as well, you're handed each
word where it is on its way. Words that are gone aren't handed to you, so they vanish at once.

### Make a word cloud

<p><img src="Images/Cookbook/cloud.webp" width="720" alt="The names of fruits and vegetables in many sizes and four colors, filling the outline of a pear"></p>

A word cloud is text inside a picture, in type that fills it. What color a word is, and how large next to the others, is in the
text.

```swift
TextFlow(harvest) {
    TextFlowFrame()
    Image(uiImage: pear)
        .resizable()
        .scaledToFit()
        .opacity(0.15)
        .textFlowsAround(outlineOf: pear, outset: 6, isInverted: true)
}
.scalesText(0.2...4)
```

## Pages

A `PageLayout` is a whole page as a value. Your code can change anything on it, and so can people with their fingers.

### Put a page together

<p><img src="Images/Cookbook/page.webp" width="720" alt="A page with a title, three columns of text, and a pear between the second and the third"></p>

The items are what's on the page, from back to front. The stories are its texts, and each says which frames it goes through. A
picture has text run around it without being asked.

```swift
let page = PageLayout(size: CGSize(width: 664, height: 330), items: [
    .text(id: "title", frame: CGRect(x: 0, y: 0, width: 664, height: 34)),
    .text(id: "left", frame: CGRect(x: 0, y: 50, width: 430, height: 280), columns: 2, gutter: 24),
    .text(id: "right", frame: CGRect(x: 454, y: 50, width: 210, height: 280)),
    .picture(id: "pear", image: pear, frame: CGRect(x: 364, y: 76, width: 156, height: 223),
             clippingPath: .alphaChannel()),
], stories: [
    PageStory(id: "headline", text: chapter, frames: ["title"]),
    PageStory(id: "story", text: story, frames: ["left", "right"], wrapping: likeABook),
])
```

A `LayoutCanvas` shows it, as large as fits: `LayoutCanvas(page: .constant(page))`.

### Let people change it

<p><img src="Images/Cookbook/editor.webp" width="720" alt="The same page with blue lines around its frames, and handles around the pear to resize and turn it"></p>

Give the canvas a binding, and people can move, resize and turn whatever is on the page, and undo it. That's what the tool
`.items` is for. With `.link` and `.unlink` they change where text goes on, and with `.clippingPath` they draw the outline of a
picture.

```swift
struct Editor: View {
    @State var page: PageLayout
    @State var selection: PageItem.ID?

    var body: some View {
        LayoutCanvas(page: $page, selection: $selection, tool: .items)
            .guides(.frames)
    }
}
```

The guides are lines over the page that show how it's made: `.frames`, `.links`, `.clippingPaths`, `.runarounds`, and a mark where
text is left over (`.overset`).

### Change it from code

<p><img src="Images/Cookbook/changed.webp" width="720" alt="The same page again, with the pear lying on its side further to the left, and the last column in the shape of an ellipse"></p>

Whatever you know the `id` of you can change, and the text is set again. `items` and `stories` are arrays, so you can put more on
the page, and there are `bringToFront`, `sendToBack` and `remove`.

```swift
var page = page
page["pear"]?.frame.origin.x = 137
page["pear"]?.rotation = .degrees(-60)
page["pear"]?.runaround?.minimumTextWidth = 60
page["right"]?.textFrame?.shape = .ellipse
page[story: "story"]?.wrapping = .optimal
```

### Cut pictures out

<p><img src="Images/Cookbook/cut-outs.webp" width="720" alt="Two columns of text around four pictures: one in its rectangle, one cut out as an ellipse, a pear along its outline, and one as a star"></p>

A `clippingPath` is the part of a picture that shows, and text follows it. It can be a path of your own, or traced from the
picture. `scaling` says how the picture goes into its frame: `.fit`, `.fill` or `.stretch`.

```swift
let around = Runaround(.clippingPath, side: .largest)
let page = PageLayout(size: CGSize(width: 664, height: 330), items: [
    .text(id: "story", frame: CGRect(x: 0, y: 0, width: 664, height: 330), columns: 2, gutter: 28),
    .picture(image: hills, frame: CGRect(x: 0, y: 6, width: 150, height: 100), runaround: around),
    .picture(image: hills, frame: CGRect(x: 162, y: 174, width: 156, height: 112),
             clippingPath: .ellipse, runaround: around),
    .picture(image: pear, frame: CGRect(x: 350, y: 4, width: 112, height: 160),
             clippingPath: .alphaChannel(), runaround: around),
    .picture(image: hills, frame: CGRect(x: 500, y: 156, width: 164, height: 164),
             scaling: .fill, clippingPath: .path(star), runaround: around),
], stories: [PageStory(text: story, frames: ["story"], wrapping: likeABook)])
```

A path like the star's comes from any `CGPath`, and so from any SwiftUI `Shape`:

```swift
let box = CGRect(x: 0, y: 0, width: 100, height: 100)
let star = UnitPath(Star().path(in: box).cgPath, in: box)
```

### Turn things

<p><img src="Images/Cookbook/turned.webp" width="720" alt="A quote in red italics that rises to the right, across two columns of text that come up to its lines"></p>

Anything on a page can be turned, and text goes around it as it is then. A text frame is only in the way of other text if you give
it a `runaround`. Here that follows the lines of the quote, and `Runaround(.box)` would follow its frame.

```swift
let turned = PageLayout(size: CGSize(width: 664, height: 330), items: [
    .text(id: "story", frame: CGRect(x: 0, y: 0, width: 664, height: 330), columns: 2, gutter: 28),
    .text(id: "quote", frame: CGRect(x: 182, y: 110, width: 300, height: 110),
          rotation: .degrees(-12), runaround: Runaround(.lines, outset: 14, side: .largest)),
], stories: [
    PageStory(text: story, frames: ["story"], wrapping: likeABook),
    PageStory(text: quotation, frames: ["quote"], wrapping: .balanced),
])
```

### Put text on a picture

<p><img src="Images/Cookbook/cover.webp" width="720" alt="A headline in the sky of a picture with hills and a large sun"></p>

Text only gives way to what's in front of it, so it runs right over a picture that comes before its frame. If the picture has to
be in front, set its `runaround` to `nil`.

```swift
let cover = PageLayout(size: CGSize(width: 664, height: 330), items: [
    .picture(image: hills, frame: CGRect(x: 0, y: 0, width: 664, height: 330), scaling: .fill),
    .text(id: "title", frame: CGRect(x: 24, y: 24, width: 380, height: 120)),
], stories: [PageStory(text: headline, frames: ["title"], wrapping: .balanced)])
```

### Link frames

<p><img src="Images/Cookbook/chain.webp" width="720" alt="Four text frames, one of them round, with blue arrows from each to the one where its text goes on"></p>

A story goes through its frames in the order it has them in. Here the canvas shows that with arrows, because its guides are
`[.frames, .links]`. A frame can have a `shape` too, and `insets` that keep the text away from the edge of it.

```swift
let chain = PageLayout(size: CGSize(width: 664, height: 330), items: [
    .text(id: "a", frame: CGRect(x: 0, y: 0, width: 200, height: 330)),
    .text(id: "b", frame: CGRect(x: 232, y: 0, width: 200, height: 130)),
    .text(id: "c", frame: CGRect(x: 464, y: 0, width: 200, height: 200),
          insets: 22, shape: .ellipse),
    .text(id: "d", frame: CGRect(x: 232, y: 226, width: 432, height: 104), columns: 2, gutter: 32),
], stories: [PageStory(text: story, frames: ["a", "b", "c", "d"], wrapping: .optimal)])
```

You can link frames later as well. This has the text go on in the last one right after the second, and leaves the circle empty:

```swift
page.unlink(after: "b")
try page.link("b", to: "d")
```

### Have a page do all that, too

<p><img src="Images/Cookbook/effects.webp" width="720" alt="A text that has opened for a quote on the right, whose large type fills a circle"></p>

Whatever moves in a flow can move on a page. Making room is what a runaround does, and the range for the size of the type belongs
to the story. Here the quote is as large as fits its circle, and the text has opened for it.

```swift
let effects = PageLayout(size: CGSize(width: 664, height: 330), items: [
    .text(id: "story", frame: CGRect(x: 0, y: 0, width: 664, height: 330)),
    .text(id: "quote", frame: CGRect(x: 454, y: 66, width: 210, height: 210),
          insets: 12, shape: .ellipse, runaround: Runaround(.contour(.ellipse), behavior: .makeRoom)),
], stories: [
    PageStory(text: story, frames: ["story"], wrapping: likeABook),
    PageStory(id: "quote", text: quotation, frames: ["quote"], scaling: 0.5...3),
])
```

Words fade in and travel if you ask the canvas for it:

```swift
LayoutCanvas(page: $page)
    .animatesChanges()
```

### Show a page in UIKit

<p><img src="Images/Cookbook/uikit.webp" width="720" alt="The page with the pear and all of its guides: frames, outlines, an arrow from one frame to the next, and a mark where text is left over"></p>

`LayoutCanvasView` is the same canvas as a `UIView`, here that of a view controller. It calls you when someone changes the page or
selects something on it, and when the text has been set again. If nobody should change anything, turn `isEditable` off. When your
app goes on to another page, `open(_:)` it, and undo starts over.

```swift
override func loadView() {
    let canvas = LayoutCanvasView(page: page)
    canvas.guides = .all
    canvas.selection = "left"
    canvas.onPageChange = { [weak self] in self?.page = $0 }
    canvas.onFlowChange = { flow in
        print(flow[story: "story"]?.isOverset == true ? "There's text left over" : "It all fits")
    }
    view = canvas
}
```

## Printing, and finding out where text went

### Continue on another page

<p><img src="Images/Cookbook/pages.webp" width="720" alt="Three small pages side by side, with a text that goes on from each to the next"></p>

A story goes from frame to frame, but not from one `PageLayout` to another. What didn't fit on a page is its `oversetText`, and
you can make that the story of the next one.

```swift
func pages(for story: NSAttributedString, size: CGSize) -> [PageLayout] {
    let composer = PageComposer(), frame = CGRect(origin: .zero, size: size).insetBy(dx: 20, dy: 24)
    var pages: [PageLayout] = [], rest: NSAttributedString? = story
    while let text = rest {
        let page = PageLayout(size: size, items: [.text(id: "text", frame: frame)], stories: [
            PageStory(id: "story", text: text, frames: ["text"], wrapping: likeABook),
        ])
        pages.append(page)
        rest = composer.compose(page)[story: "story"]?.oversetText
        // On a page that's too small for a single line this would go on forever.
        if rest?.length == text.length { break }
    }
    return pages
}
```

To leaf through them, put them in a `TabView`:

```swift
struct Booklet: View {
    let pages: [PageLayout]

    var body: some View {
        TabView {
            ForEach(pages.indices, id: \.self) { index in
                LayoutCanvas(page: .constant(pages[index]))
                    .disabled(true)
            }
        }
        .tabViewStyle(.page)
    }
}
```

### Make a PDF

<p><img src="Images/Cookbook/pdf.webp" width="720" alt="A part of the page with the pear, much enlarged. The letters are perfectly sharp"></p>

A `PageComposer` draws a page into any context. In a PDF the text stays text, so it can be searched, and it's sharp at any size.
This is a part of one, enlarged.

```swift
func pdf(of pages: [PageLayout], size: CGSize) -> Data {
    let composer = PageComposer()
    return UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: size)).pdfData { pdf in
        for page in pages {
            pdf.beginPage()
            composer.draw(page, in: pdf.cgContext)
        }
    }
}
```

### Mark words

<p><img src="Images/Cookbook/found.webp" width="720" alt="Two columns of text in which every “life” has an ochre box behind it"></p>

A word knows its `text`, its `rect` and the `line` it's on, so you can draw something behind it before you draw the word.

```swift
TextFlow(story) { TextFlowFrame(columns: 2, gutter: 28) }
    .drawsWords { word, context in
        if word.text.localizedStandardContains(search) {
            let box = Path(roundedRect: word.rect.insetBy(dx: -3, dy: 0), cornerRadius: 4)
            context.fill(box, with: .color(ochre.opacity(0.5)))
        }
        word.draw(in: &context)
    }
```

### Number the lines

<p><img src="Images/Cookbook/numbered.webp" width="720" alt="A text with a small 5 and 10 in the margin beside those lines"></p>

`onFlowChange` hands you every line with its `text`, its `range`, and its `rect` in the frame that it's in.

```swift
struct Numbered: View {
    @State private var lines: [LineFlow] = []

    var body: some View {
        TextFlow(story) { TextFlowFrame() }
            .onFlowChange { lines = $0.lines }
            .overlay(alignment: .topLeading) {
                ForEach(Array(stride(from: 4, to: lines.count, by: 5)), id: \.self) { line in
                    Text("\(line + 1)")
                        .font(caption)
                        .position(x: -24, y: lines[line].rect.midY)
                }
            }
            .padding(.leading, 40)
    }
}
```
