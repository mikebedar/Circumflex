# ``Circumflex``

Page layout for iOS: text that runs around pictures, through columns, and from one frame into the next.

## Overview

Text on a phone comes in rectangles. Circumflex sets it the way a page layout program does. A picture has a clipping path, which
can be any shape at all, and text follows it at the distance you choose. Text fills as many columns as you like, carries on in the
next frame when one is full, and its lines are broken with the whole paragraph in view. When something moves, only the lines that
it makes a difference to are set again, so the text keeps up with a finger.

There are three ways to use it:

- In a SwiftUI layout of your own, put a ``TextFlow`` around the views and a ``TextFlowFrame`` wherever there should be text.
  Text runs around every view that has a
  ``SwiftUICore/View/textRunaround(_:outset:side:flow:isInverted:ignoresHoles:minimumLineWidth:)``, or around the lines of the
  text in one that has a ``SwiftUICore/View/textRunaround(_:outset:side:flow:minimumLineWidth:)``.
- Describe a whole page as a ``PageLayout`` and show it with ``LayoutCanvas`` in SwiftUI or ``LayoutCanvasView`` in UIKit.
  People can rearrange it with their fingers.
- Set a page with a ``PageComposer`` to print it, to draw it anywhere else, or to find out where its text goes.

```swift
let page = PageLayout(size: CGSize(width: 612, height: 792), items: [
    .text("article", frame: CGRect(x: 36, y: 36, width: 540, height: 720), columns: 2),
    .picture("pear", Picture(pear, clippingPath: .alphaChannel()),
             frame: CGRect(x: 200, y: 260, width: 220, height: 290)),
], stories: [
    Story("body", text: article, frames: ["article"], wrapping: .optimal),
])
```

## Topics

### Text in a SwiftUI layout

- ``TextFlow``
- ``TextFlowFrame``
- ``SwiftUICore/View/textRunaround(_:outset:side:flow:isInverted:ignoresHoles:minimumLineWidth:)``
- ``SwiftUICore/View/textRunaround(outlineOf:tracing:outset:side:flow:isInverted:ignoresHoles:minimumLineWidth:)``
- ``SwiftUICore/View/textRunaround(_:outset:side:flow:minimumLineWidth:)``
- ``TextLines``

### Pages

- ``PageLayout``
- ``PageItem``
- ``TextFrame``
- ``Picture``
- ``Story``

### Showing and editing a page

- ``LayoutCanvas``
- ``LayoutCanvasView``

### Text that makes way

- ``Runaround``
- ``ClippingPath``
- ``UnitPath``
- ``Edges``

### Lines and how they break

- ``TextWrapping``
- ``Foundation/AttributeScopes/CircumflexAttributes``
- ``Foundation/NSAttributedString/Key/textWrapping``

### Where the text went

- ``PageComposer``
- ``PageFlow``
- ``StoryFlow``
- ``FrameFlow``
- ``ColumnFlow``
- ``LineFlow``
