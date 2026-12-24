# Gallery

Eight pages, each set by Circumflex from one `PageLayout`. They're in the [demo app](../README.md#the-demo), where you can drag
anything on them somewhere else and the text follows. All the fonts come with iOS, and all the pictures are drawn in code.

- [Still Water](#still-water)
- [The Whale](#the-whale)
- [The Twenty-Seventh Letter](#the-twenty-seventh-letter)
- [What the Wood Remembers](#what-the-wood-remembers)
- [Arch](#arch)
- [We Choose to Go to the Moon](#we-choose-to-go-to-the-moon)
- [Down the Rabbit-Hole](#down-the-rabbit-hole)
- [The Paris Courant](#the-paris-courant)

## Still Water

![Two columns of text about a pond, with a red and white carp swimming up between them](Images/still-water.webp)

In the app the carp swims: up between the columns, and back around through the first of them. The text is set again at every
step. It doesn't follow each fin, which would make it restless, but a smooth line around the whole fish, worked out for that
very moment from the bend in its back. Gaps that are too narrow to read stay empty, so no word is ever stranded.

```swift
.picture("carp", Picture(koi.image()), frame: koi.frame,
         runaround: Runaround(.contour(.path(koi.outline)), outset: 14, side: .largest,
                              minimumLineWidth: 122))
```

[KoiPage.swift](../Demo/CircumflexDemo/Gallery/KoiPage.swift) · [Koi.swift](../Demo/CircumflexDemo/Art/Koi.swift)

## The Whale

![The first pages of Moby-Dick, set in the shape of a white whale in a dark sea](Images/whale.webp)

Nobody drew a whale here. It's where the text is: the opening of *Moby-Dick* runs inside an outline, which is an ordinary
runaround turned inside out. The eye is a hole in it. The breath is four small frames of a line each, turned.

```swift
.picture("whale", Picture(Whale.eye), frame: CGRect(x: 38, y: 68, width: 820, height: 433),
         runaround: Runaround(.contour(.path(Whale.outline)), isInverted: true,
                              ignoresHoles: false, minimumLineWidth: 11))
```

[WhalePage.swift](../Demo/CircumflexDemo/Gallery/WhalePage.swift) · [Whale.swift](../Demo/CircumflexDemo/Art/Whale.swift)

## The Twenty-Seventh Letter

![An essay in two columns around a large red ampersand](Images/ampersand.webp)

The ampersand is a letter from a font, Baskerville Italic, turned into a path. It lies across both columns, and each of them
follows its own side of it. Both end on the same line.

[AndPage.swift](../Demo/CircumflexDemo/Gallery/AndPage.swift)

## What the Wood Remembers

![Two columns of text with a violin between them, each following its own side of it](Images/violin.webp)

One frame with two columns, and a violin between them. The outline is traced from the picture's alpha channel, so there was
nothing to draw: waist, corners, scroll and pegs are all in it.

```swift
.picture("violin", Picture(Violin.image, clippingPath: .alphaChannel()), frame: violin,
         runaround: Runaround(.clippingPath, outset: 12.5, minimumLineWidth: 45))
```

[ViolinPage.swift](../Demo/CircumflexDemo/Gallery/ViolinPage.swift) · [Violin.swift](../Demo/CircumflexDemo/Art/Violin.swift)

## Arch

![A magazine page with a red high-heeled shoe, and a sentence in the air under its arch](Images/arch.webp)

The essay comes down in two linked frames and stops where the shoe begins. The last sentence is in a frame of its own behind
the shoe, and it takes the only shape that's left: the air under the arch.

[ArchPage.swift](../Demo/CircumflexDemo/Gallery/ArchPage.swift) · [Shoe.swift](../Demo/CircumflexDemo/Art/Shoe.swift)

## We Choose to Go to the Moon

![Kennedy's speech about the Moon, set on the dark part of a crescent Moon](Images/moon.webp)

What John F. Kennedy said at Rice University in 1962, on the part of the Moon that has no light on it. As with the whale, the
text runs only inside the shape. The lines are justified on both of its edges, one a circle and the other an ellipse.

[MoonPage.swift](../Demo/CircumflexDemo/Gallery/MoonPage.swift) · [Moon.swift](../Demo/CircumflexDemo/Art/Moon.swift)

## Down the Rabbit-Hole

![Two pages of Alice in Wonderland, with a watch on a chain and the Mouse's tale in the shape of a tail](Images/alice.webp)

Two pages of *Alice's Adventures in Wonderland*. The first lines follow the leg of the red A, and the ones after that make way
for the watch and for every link of its chain. The Mouse's tale was in the shape of a tail in the first edition too, in 1865,
when all of it had to be done by hand. Here it's a text frame that other text runs around, bend by bend.

```swift
.text("tale", frame: tale.frame,
      runaround: Runaround(.contour(.path(tale.outline)), outset: 14, side: .right))
```

[AlicePage.swift](../Demo/CircumflexDemo/Gallery/AlicePage.swift) · [Watch.swift](../Demo/CircumflexDemo/Art/Watch.swift)

## The Paris Courant

![The front page of a newspaper from 1783, with a balloon rising between its columns](Images/courant.webp)

The day after two people flew for the first time. The balloon rises between two columns, and both of them follow it from the
crown down to the basket. The headlines have balanced lines, the figures stand under one another on tab stops, and the rules
are items on the page like everything else.

[CourantPage.swift](../Demo/CircumflexDemo/Gallery/CourantPage.swift) · [Balloon.swift](../Demo/CircumflexDemo/Art/Balloon.swift)

## The words

Herman Melville, Lewis Carroll and John F. Kennedy are in the public domain. Everything else was written for these pages and is
under the same [license](../LICENSE) as the code. The Paris Courant never existed, but the flight did.
