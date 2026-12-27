# How Circumflex works

Circumflex sets text on a page the way a page layout program does: in frames with several columns, in chains of linked frames,
and around pictures. TextKit 2 does the typesetting. This is about the parts TextKit doesn't have, and how the two fit
together.

## The problem

`NSTextLayoutManager` fills one text container. It has no columns, no way to carry on in another container, no way to say
that text should jump over something, and no wrapping mode that balances lines. What it does have is one hook that's enough
to build all of that on: a container can be asked, line by line, how much room there is.

## One strip

Printers set type in a galley, one long column, and cut it up to fit the page. So does this. All the columns of all the
frames in a chain are laid end to end on one tall strip (`GalleyStrip`), and a story runs down it. Going to the next column,
the next frame or below a picture are all the same thing: the next line has a place further down the strip.

`x` is always in the coordinates of the frame a line is in. `y` runs down the strip, and `Column.frameY` turns it back into
the frame's own.

## The plan decides, TextKit typesets

    PageLayout ──► PageComposer ──► StoryComposer ──► Typesetter ──► NSTextLayoutManager
     (values)       (per page)       (per story)          ▲    ▲             │
                        │                  │              │    │  "how wide is this line, and
                     Obstacle          Paragraph ─────────┘    └── may it break here?"
                   (per item in      (its plan and
                     front)            its lines)
                                           ▲
                                      LinePlanner ◄── ParagraphMetrics, GalleyStrip

Before a paragraph is set, `LinePlanner` works out where every one of its lines breaks and where each goes. It works from
`ParagraphMetrics`, which measures the paragraph once with Core Text, so trying out thousands of ways to break it is only
arithmetic. That's what makes the balanced and optimal modes possible, and it's why they work beside a picture as well as in
an empty column: every line knows how wide it will be before anything is set.

TextKit is then made to follow the plan (`Typesetter`). The container gives the line that starts at a given character the
width it was planned to have, and the layout manager's delegate refuses breaks after the planned one. That's all TextKit is
told. It believes it's filling one column whose lines happen to have different widths. When the lines come back they're
matched to the plan **by the character they start with**, and drawn one by one where the plan says. The plan is the authority
on where a line goes and which text is on it. TextKit is the authority on how the line is set: shaping, kerning,
bidirectional text, justification, hyphens, underlines, attachments.

If TextKit does end a line somewhere else, sooner or later than it was asked to, the rest of the paragraph is planned again
from there. Whatever TextKit's lines turn out to hold is what the plan says from then on, so nothing can go missing between
the two.

TextKit gets one paragraph at a time, each in a small document that's thrown away afterwards. The lines it made are kept,
with the layout fragment they're part of, and go on drawing without the rest. A document with the whole story in it isn't any
quicker, and it isn't safe: TextKit goes through other paragraphs to see how far down one is, without knowing how wide their
lines should be, and that can come back later as if they had been set.

## Finding the best breaks

`.standard` and `.character` fill one line after another (`LineFilling`). `.balanced` and `.optimal` weigh up whole
paragraphs (`LineSearch`), and `LineCosts` says how bad a line looks. How good the rest of the text can look doesn't depend on
how it got to where it is. So it's enough to know the best way to each place where a line could start, a line at a time, which
is how TeX does it too. A test compares what it finds with every way there is.

What counts, apart from how loose or how short each line is:

- In justified text, a word with a whole line to itself looks like the end of a paragraph, so that's avoided at any cost. Beside
  a picture it's worth a few loose lines to avoid it. In ragged text it only shows if the word is short.
- A single word on the last line is worse the shorter it is.
- Lines that are balanced go by how long they look, and punctuation at the end of one hardly shows. By itself that would speak
  against ending a line with a comma, because then it looks shorter than one without. But nowhere does a headline break better.
  So a line that ends in a word costs as much more as the comma would have.
- Passing over a row that the text had room for leaves a hole. So the foot of a column isn't left empty to put a line with a
  tall word or picture on it at the head of the next.
- A hyphen costs something, two in a row cost more, and three are hardly ever worth it.

Beside a picture there's more to it. How much room a line has depends on how high up it is, a line can come in several parts,
and a tall word can move it down. Seeing what's free at some height is most of the work then, so `RowFinder` remembers every
row it has seen for as long as it takes to plan a paragraph. A search may only look so many times. If that isn't enough it
makes do with the rows it knows, and if it finds nothing at all, the lines are filled.

## What text keeps clear of

`Geometry` turns a clipping path into the parts of a line that are closed, in steps that are worked out again as seldom as
possible:

- `ClippingPath` is an outline that was drawn, or how to trace one from the picture (`ImageTracer`, `CurveFitter`).
- `Contour` is what's inside it, in straight lines that don't cross. That's done once for each picture.
- `RunaroundArea` is that at the picture's size, cut off at its box, with the outset added. It's done again when one of those
  changes, but not when the picture is moved or turned.
- `Silhouette` is that where the picture is, in the coordinates of the text frame. It's done again at every step of a drag.
- `Obstacle` is what the frame's lines ask: which parts of a line are closed between two heights, and where's the next place
  down that could have more room.

A line is as tall as its text, so what counts isn't where the outline crosses one height but everywhere it goes between two.

Text can also follow the lines of the text in front of it (`Runaround.Shape.lines`). Those have to be set first, so
`WorkingPage` puts every story after the ones whose lines it follows. When a story is set, an outline is made of the places its
words are in (`LineOutline`), and that takes the place of `.lines`. From there on it's an outline like any other. So a change to a
quote that leaves its lines as long as they were doesn't touch the text around it.

## What goes around the layout

There are things text can do that have little to do with how it's laid out, and the code that breaks lines and sets them knows
nothing of those. Each has files of its own, goes around the rest, and isn't there at all unless somebody asks for it:

    TypeFitter ──► RoomMaker ──► StoryComposer ──► LineSlider ──► WordMotion
    how large      opens the     everything        moves lines    how words get
    the type is    text          above             aside          to their place

A story that wants none of it goes straight through, and comes out as its `StoryComposer` has set it.

### Lines that slide aside

When something goes through a text, breaking the lines anew at every step makes words jump from line to line, and nobody sees
the movement for it. `Runaround.Behavior.slideAside` is for that. The page is set as if the thing weren't there. When all of that
is done, `LineSlider` moves the lines out of its way, each of them in one piece. The planner and TextKit never hear of it. So
nothing is typeset while the thing moves, and a page without one is set as it always was.

- What's beside a line pushes it until it's clear. What's above or below pushes it as well, and less the further away it is. So a
  thing that goes by sends a wave through the text, and no line sets off all at once.
- A line can go as far as the edge of its column, or up to whatever it was set around. If that's not far enough it gets smaller,
  and the lines near it do a little of the same. Its letters lose more of their width than of their height
  (`LineFlow.squeeze`). If they only got narrower they'd soon look pinched, and if they shrank evenly the line would look like a
  footnote.
- When there's something on either side, what pushes to the left goes first, and what pushes to the right finds the line where
  that left it. Added up they'd make it jump as soon as the second came near.

A test follows both ends of every line while something goes by, a point at a time, and sees to it that none of them ever jumps.

### Text that opens

With `.makeRoom` a text opens for something that comes up in the middle of it, and nothing above or below that changes. Here,
too, the page is first set as if the thing weren't there. Then `RoomMaker` goes through the lines once more from the top, and
puts each right below the one before it, just as it was. Where the thing is in the way, the next words are planned for the room
beside it, as any others would be. Below it the lines go on as they were.

- For that, the words beside it have to end where one of the lines ended. So they hardly ever fill all of the room, and there'd
  be a gap under the last of them. Instead, all the lines there are made shorter by the same amount, until they just reach the
  foot of the thing (`GalleyStrip.Column.slack`). They're shorter at their ragged ends, where it doesn't show. Justified lines
  have none, so those keep further away from the thing.
- If a line can't be as it was, because it's in a column of another width by now or beside something else, the rest of its
  paragraph is planned as if it had never been set.

On random pages, a test compares every line above and below with what it was.

### Type that fills its frames

`TypeFitter` sets a story in one size after another, until it knows the largest that all of it fits in. The sizes are one and a
half percent apart, which nobody can see. From one moment to the next it's mostly the same size again, and then two layouts are
enough: one in that size, and one in the next, which has to be too large. Every size that was tried lately has a composer of its
own, so neither of them does more than it would for a text that has only one size.

Every word moves when the size changes. So while a text is being written, a few words at a time, it stays the same until
something doesn't fit any more. Then the text gets about an eighth smaller than it would have to, which is enough for a while.
That's over when more of it changes at once, or when its frames are a twelfth larger or smaller than they were when it last
changed. From then on the type goes along with them step by step. So how large it is depends on what was there before, and nothing
else about a layout does.

### Words on their way

`animatesChanges` lays nothing out. The text is where it belongs at once, and only what there is to see of it takes its time
(`WordMotion`). A word that's somewhere else now travels there, one that's new fades in, and one that's gone fades out. Which is
which follows from how the old text and the new one begin and end alike (`TextEdit`).

- When something moves through a text there's one change right after another, and lines that travel would always be late. So a
  line that still has the same words, and hasn't gone far, just goes along with what pushes it.
- In justified text, letters are further apart on one line than on the next. If a word would have to be stretched by more than
  four percent, its letters travel one by one.
- Only what's moving is drawn again. In a `TextFlow`, the lines at rest have a canvas of their own (`LivelyText`). On a
  `LayoutCanvasView`, whatever travels is a layer that's drawn once and then moved (`MovingText`).

For this, and for the words that an app draws itself, it has to be known where every letter is. TextKit only says where a caret
goes, and in text that runs both ways that isn't where a word starts or ends. So `WordFinder` has Core Text set the line once
more, from the same text and to the same width, and goes by that. What's drawn is still TextKit's line, cut off at the edges of
the word.

## Setting only what changed

A story of 3,300 words takes TextKit about ten milliseconds to typeset, on an M1 Max in the simulator, built for release.
Measuring it takes three, and planning it between a half and two and a half, or up to ten if it's hyphenated. So nothing is done
again that doesn't have to be, typesetting least of all.

- A paragraph is **planned** again only if it starts somewhere else than before, or something changed between where it starts
  and the furthest place its plan looked at (`ParagraphPlan.reach`, `GalleyStrip.changes`).
- A paragraph is **typeset** again only if that gave its lines different text or different widths (`LineMeasure`). Mostly it
  didn't: when a picture moves, the paragraphs beside it break differently, and the ones further down just move up or down
  a line, into the next column or into the next frame. Their lines are kept and put in the new place.
- When text changes, paragraphs that didn't are kept with everything that's known about them.
- A frame keeps what it knows about the things in front of it until one of those near it changes (`PageComposer.Setting`), and
  the outline of a picture is kept for as long as it's on the page (`ContourCache`). So moving one picture takes no longer in
  a document of a hundred sheets than on a page of its own.
- Stories that nothing touched aren't looked at.
- When a page is drawn into part of a context, only what shows there is drawn. So printing a long document a sheet at a time
  takes no longer than it has to, and each sheet has just its own text and pictures in it.

Dragging a traced picture through that story typesets three to five paragraphs a step. It takes about three milliseconds when
lines are filled, and four or five in the modes that search. Typing a letter takes half a millisecond, and with 50,000 words
two and a half.

The rule that keeps this honest is a test: after any series of changes, the result must be identical to setting the page
from scratch. (Type that fills its frames is the exception, while somebody is writing it.)

## Drawing only what's near

On a `LayoutCanvasView` every item has a view, and every line of text a layer (`ShownLine`). So when a picture is dragged and the
lines below it move along, nothing is drawn again for them. Moving a layer costs next to nothing.

Lines and images only have something in them while they're near the screen. They're drawn with as many pixels as they cover on it,
however far the scroll view that the canvas is in has been zoomed, and a line that's magnified a lot is drawn in pieces. So a
document of a hundred sheets takes no more memory than one of a few, and text is always sharp.

A photograph has many times the pixels it covers, so it's drawn again, with its width and height halved as often as nobody can
see it (`ImageVersion`). Other threads do that while it's still on its way to the screen. The main thread only waits for it if
it's in sight already.

Nobody tells a view when something it's in is scrolled, zoomed or moved. So the canvas watches the layers above its own
(`Surroundings`), and is laid out again when there's something else of it to see. While fingers are zooming, what's drawn stays as
it is. It's drawn again when they're done.

## What TextKit does, as measured

Found by experiment on iOS 18.6, 26.5 and 27.0, and the same on all three unless it says otherwise. The code depends on
these.

- `lineFragmentRect(forProposedRect:at:writingDirection:remaining:)` is honored for every line, whatever width it returns.
  The index is an offset into the document. It's asked two or three times for the first line of each paragraph, so it has to
  give the same answer every time. On iOS 18 it isn't asked about an empty line that a line separator makes.
- Returning `.zero` ends layout there, but then the last line can claim all the text that's left: its `characterRange` does so
  after a line separator, though it only draws its own. So text that there's no room for is given lines as wide as it likes,
  and those are left out.
- `shouldBreakLineBefore` is only asked when what's left doesn't all fit. So a plan can't end a fragment early if the rest of
  the paragraph would fit in it. If every break is refused, TextKit splits a word where it has to, which is how words are
  broken anywhere (`TextWrapping.Mode.character`). `NSLineBreakMode.byCharWrapping` would start lines with spaces.
- TextKit offers the same breaks as `CFStringTokenizer`'s line break unit. If none of them fits, it offers the place after the
  last hard space that does, and then splits the word where `CTTypesetterSuggestClusterBreak` would.
- A justified line is filled in three steps. The spaces between its words get up to half an em wider, then its letters are
  spread by up to about a seventh of an em, and then the spaces take whatever is left. In a font that has rules of its own for
  this, a `just` table like Hoefler Text's, letters are spread after half as much. A line without spaces has its letters spread
  at once, and in Chinese and Japanese every character takes a share. It can't be told not to spread letters. But a space can
  be made wider by kerning it, and then that's how wide TextKit takes it to be. So the plan says how much the spaces of a loose
  line need (`PlannedFragment.wordSpace`), and what's left for TextKit to fill is less than it spreads letters for.
- A paragraph is hyphenated if its style has a `hyphenationFactor` of 1, and that's all it takes. Turning on
  `NSTextLayoutManager.usesHyphenation` as well makes TextKit lose track of the soft hyphens in it.
- Tab stops are measured from the edge of the column if the text runs from left to right, but from where the line starts if it
  runs from right to left. A line goes by the stops of the style that's on its first character. The lines we have set have no
  indents, so their stops are moved instead, and if a paragraph's first line is indented differently from the rest, the text
  after it is given stops of its own (`TabRuler`, `Typesetter`). Stops that end up before the text are left in: when the text
  has passed the last one, the next are counted from there.
- TextKit can break before a tab as well as after it. Where nothing can break after it, it breaks before it only if the tab
  itself doesn't fit. That's so if a minus sign, a straight quote or a space comes next. After a Hebrew word it's so for every
  tab on iOS 18.0, and on 18.6 if digits or Latin letters come next. So no line of a justified paragraph is planned to end
  before such a tab (`ParagraphMetrics.breaks`).
- When it adds a hyphen to a line, TextKit forgets the line's tab stops. So a line with a tab in it is never given one.
- Past the last tab stop of a style whose `defaultTabInterval` is zero, text runs off the end of the line or layout never
  finishes. So it's given an interval if it has none.
- A picture in the text can make itself fit the line it's offered. But what TextKit offers it is the width of the container,
  however wide the line is, and if the picture's answer changes TextKit takes its new width and keeps its old height. So before
  a paragraph with pictures is planned they're measured for the column it's likely to start in, and once more if it turns out to
  start in one of another width. TextKit is then given pictures that stay as large as that (`Attachments.fixed`).
- A vertical tab doesn't end a line in TextKit, though it does in Core Text. A form feed, a next line character and a line
  separator do in both. TextKit gets a line separator for all four.
- The height of a line is set by the fonts that were asked for, not by the ones that stand in for missing characters.
  With `a`, `d` and `l` the largest ascent, descent and leading on the line: the height is `a + d`, times the line height
  multiple, held between the minimum and maximum, plus `l`. The baseline is `d + l` above the bottom. The spaces a line ends
  in count. The newline or line separator it ends in doesn't, unless there's nothing else on the line.
- **Before iOS 27, in any container that isn't a plain rectangle, a line is as tall as the paragraph's base font even when
  something larger is on it**, so lines overlap. It happens with plain exclusion paths too. We're not affected, because the
  plan has its own line heights and lines are placed by their baseline.
- Space before a paragraph is added after the container has answered, to every line of the paragraph. Justified lines are
  broken to the width less the indents, but stretched to the full width and then moved by the indent. So the plan does
  indents and paragraph spacing itself, and TextKit is given a copy of each paragraph without them (`Paragraph.text`). The
  story's own text is never changed.
- Before iOS 26, an empty line that's centered or aligned on the right is placed as if it were as wide as its container. Ours is
  ten million points wide, so what it says about such a line is put right (`Typesetter`).
- `NSTextLineFragment.locationForCharacter(at:)` says 0 for something invisible at the end of a line, like a zero-width space.
  And on a line that runs both ways, where the space after a word is needn't be where the words end: in English, a number
  after a Hebrew word stands to the left of it. Where the whole line ends is always right. So on such a line that's what is
  asked, and the spaces are measured and taken off (`Typesetter.words`). The boxes of a selection are wrong in many of the same
  places, and they take twenty times as long.
- In a script without spaces, what's left of a word that had to be broken may not be a word to TextKit, and it ends the line
  sooner. So on a line with nothing else, it's refused every break but the one that was planned (`PlannedFragment.isRestOfWord`).
- `NSTextLineFragment.draw(at:in:)` draws a line by itself, with its underlines, backgrounds and hyphen, wherever you like.
  It needs nothing but the `NSTextLayoutFragment` it's part of, and draws nothing at all once that has gone. The line doesn't
  keep it, so we do. A test only sees this if it empties the autorelease pool before it draws.

## What SwiftUI tells about text

A `TextFlow` can follow the lines of a `Text`, and all it has to go by is what SwiftUI says about those (`Text.LayoutKey`). This
was found the same way, on iOS 18.0 as well.

- SwiftUI says where every glyph is and the number of its character, but not which character that is. So the space that a line
  ends in looks like any other glyph, and counting it would keep the text on that side a little too far away. The last line of a
  paragraph has no such space, and neither has one that the numbers don't go on from: a hyphen that was added has the number of
  the next letter, and a zero-width space has a number but no glyph. If the text is centered, or aligned on the side where lines
  end, the other lines show their space by not being in line with those. If it's aligned where lines start there's nothing to
  see, and the space is taken to be the narrow glyph that most lines end in. With 308 fonts that was wrong for one line in 28,
  and then the gap beside that line is off by the width of a space.
- While text is moved in an animation, the anchor it comes with is already where it's going to be. Where it is on the way there
  can be read behind it, in a view that's moved along. So its lines are told by a view of our own in the same place
  (`tellingWhereTextIs`).
- A view that's turned or scaled is put on whole pixels. The views that say where the lines of a `TextFlow` are have so many
  pixels to a point that it makes no difference.
- It says nothing about the text in a `TextField`. But that has its lines where a `Text` with the same words has them.

## How tall frames are that nobody gives a height

In a `ScrollView` or a `List`, a `TextFlowFrame` has to say how tall it would like to be. SwiftUI asks every frame by itself, and
before anybody knows where the things in the way of the text will be. So the frames of a flow go by what came of it the last time
(`FrameHeights`):

- A frame says how tall it would have to be if there was nothing but the text and the frames that share it (`TextByItself`), and
  adds what turned out to be missing, which is the same for all of them.
- When everything has its place, the flow tries which height is the least at which all of the text fits with things where they
  are now. If that isn't what the frames asked for, what they go by changes, and SwiftUI lays them out again.

All of that comes before anything is drawn. It mostly takes one more layout and never more than a dozen, because after the first
step frames only grow. Otherwise a picture at the foot of a frame could move up and down with it forever.

What SwiftUI does was measured on iOS 18.0 and 27.1, and it's the same on both unless it says otherwise:

- A scroll view and a stack ask every frame again in the same pass. A `List` first lays its rows out as tall as they were. Then it
  asks, and then it lays them out again, but only if a row is going to be another height. So there are layouts in which nobody has
  heard yet what the frames would like (`Need.isInterim`).
- A frame that's given a height isn't asked any more, but nothing says that this is why. It's found out by having them all asked
  again: it's the one that doesn't answer.
- A frame is offered the height it asked for as if it were any other. To tell the two apart, there's a view in it that can't be
  seen, which is always as tall as the frame would like to be.
- A frame doesn't always get what it asks for. In a row everything is as tall as the tallest thing in it, a stack divides up what
  it has too much of, a `frame(maxHeight:)` holds a frame back, and on iOS 18 a list makes every row 14 points taller. Frames that
  share the text ask for as little as they can, so it matters what they'll get. What's known about that comes from the last few
  heights they asked for (`Stretch`).
- A lazy stack never looks again at something that has no height. So a frame without any text in it is a thousandth of a point
  tall.
- When a `LazyVGrid` in a `List` would like to be another height, the list doesn't notice, whatever is in the grid.

## Rules of the page

- Text gives way only to items in front of it, so the z-order decides.
- An item's runaround works in the text frame's own coordinates, so turning either of them works.
- An outline can be any path: concave, hollow, in pieces, crossing itself, with any number of points. Its inside is what
  non-zero winding says, because that's how UIKit, SwiftUI, SVG and fonts fill paths. (Letters in the system font are made of
  strokes that overlap, and the even-odd rule would punch holes in 21 of the 70 we tried.) The picture's clip, the runaround,
  the guides and the clipping path tool all have to use it, or text would follow a shape other than the one you see.
- With `.clippingPath`, text follows what shows: the outline, less whatever's outside the picture or its box. With `.contour`,
  an outline that was drawn counts in full, and one that was traced counts less whatever's outside the picture or its box. The
  picture's own clipping path makes no difference to either.
- With `.lines`, each line counts from its first word to its last, without the spaces around them, and from the top of the line to
  its foot. What's between two lines or two columns counts as well, so text can't come through there. A frame that has no text in
  it isn't in the way of anything.
- Text that goes on behind a frame of its own story goes around the box of that frame, because its lines can't be set first. So it
  is if each of two stories would have to be set before the other. Then it's the frame in front that counts as a box, whichever
  story comes first on the page.
- With `.slideAside`, every line has the text it would have if the item weren't there, and goes to one side until it's clear. The
  lines above and below come along part of the way, up to three times the height of a line from the item. A line that has too little
  room gets smaller, down to half its size, and those within two and a half times its height do a little of the same. Lines that
  are taller than 34 points count as 34 for that, or in large type everything would move.
- A line that slides never leaves its column, and never gets in the way of what it was set around. If it has no room even at half
  its size, some of it stays behind the item. If it was flush with an edge of the column it stays flush with it, unless that's
  the side it's pushed from.
- Text that follows lines which slide aside follows them to where they've gone.
- With `.makeRoom`, every line that isn't beside the item has the words it would have if the item weren't there. What's beside
  it is all on one side, the one with more room unless the runaround says which, and it's the words of as many whole lines as
  there's room for. If not even those of one line fit, nothing goes there. Beside something that's no taller than a line that
  would leave a gap in the text, so the rest of the paragraph is set around it, if there's room for half a line at least.
- A paragraph that ends beside such an item isn't stretched to fill the room, and neither is the next one, if it starts there.
- What text opens for makes no difference in the columns next to it, and the punctuation at their edges may hang into its
  outset.
- A story with a `scaling` is set in the largest type that all of it fits in, or in the smallest if it fits in none. Everything
  in it that has a size goes along: line heights, indents, tab stops, the space between letters, shadows and pictures.
- A word is what's between two spaces, with its punctuation. A no-break space holds two together. In scripts that have no spaces
  between words, it's as much as stays together when a line breaks. A word that's broken at the end of a line is still one.
- An outline with nothing inside it blocks nothing. Anything in one that's too thin to be seen, less than about a fiftieth of
  a point, needn't count.
- The shape of a text frame is an outline like any other, only that what's outside it is in the way (`PageItem.edge`). The insets
  of the frame are measured from there. If there's nothing inside it, it's the whole frame.
- A line goes to the first place below the one before it where its first word fits, to a hundredth of a point. So text goes on
  exactly below something that's right across the column, and a word that's too wide for the gaps beside a picture goes down
  until there's one it fits. A word that's wider than the column is broken. A picture in the text can't be, so if it's wider than
  the column it gets a line to itself, where nothing's in the way, and sticks out at the end.
- That place has to be tall enough for the word too, or for its first character if words can be broken anywhere. If something
  taller comes further along, it's on the line only if the line has room where it's as tall as that. If not, the line ends
  before it. In the modes that search, the line can also go further down, to where all of it fits, if that comes out better.
- The words on the two sides of something very narrow, like the tip of a leaf, are kept as far apart as a space would keep them.
  Otherwise they'd read as one.
- A justified line is filled by the spaces between its words, however wide that makes them. Its letters stay as they are unless
  `TextWrapping.spreadsLetters` is on, and so does a word that has a line to itself.
- Beside a picture, indents are counted from where the text could start and end, not from the edge of the column. Otherwise a
  picture at the edge would swallow them, and you couldn't see where a paragraph begins.
- However large they are, indents leave 24 points of a column for the text, or all of it if it's no wider than that. In a column
  too narrow for them they get smaller together. Otherwise making a frame narrower could leave a paragraph with nowhere to go,
  and everything after it as well. An indent, a space or a kern that isn't a number counts as none.
- A paragraph that doesn't say which way it runs goes by its first letter, or the first mark that has a direction, as Unicode has
  it. What's set apart from the text around it, by the marks there are for that, doesn't count. It's the same on every system and
  in every language. Before iOS 26, TextKit doesn't do that by itself, so it's always told.
- Columns are filled the way the story is read: from the right if its first paragraph that has anything to tell by, a style or a
  letter, runs from right to left. Digits, signs and pictures don't tell.
- Text that's too long for its tab stop starts where the tab is. From right to left, text at a left stop goes on from the stop
  instead. Both are what TextKit does. Text that ends at a stop or is centered on one isn't stretched, because it would move.
- A bullet or a number at the start of a paragraph stays with the text that the tab after it leads to. So the two can pass over a
  place where the bullet alone would fit.
- Space before a paragraph isn't kept at the head of a column.
- Punctuation hangs only where the text meets the edge of its column, not where it meets a picture. And only if there's room
  for all of it there, before anything that text keeps clear of, like a picture right beside the column or in the gutter. A
  period, a comma, a quotation mark or a hyphen that's a word by itself stays in the column. Marks that never hang by more
  than a part of their width, like dashes, hang by that much even then.
