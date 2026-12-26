import CoreGraphics

/// How text flows around an item that lies on top of it.
///
/// As in a page layout program, only text *behind* the item gives way: a text frame in front of the item ignores it.
public struct Runaround: Hashable, Sendable {
    /// The outline that text keeps clear of.
    public enum Shape: Hashable, Sendable {
        /// The item's box.
        case box
        /// What shows of the picture through its clipping path, or its box when it has none.
        case clippingPath
        /// An outline of its own, whatever the picture is clipped to. One you drew counts in full, even where it goes outside
        /// the box. One that's traced counts only inside the box.
        case contour(ClippingPath)
        /// The lines of the text in it, each from where its words start to where they end, however wide the frame is. Between
        /// two lines, or two columns, there's no way through. A text frame with nothing in it isn't in the way. For a picture
        /// it's the box.
        ///
        /// Those lines have to be set before the text that follows them. Where that can't be, because the story goes on behind
        /// the frame, or because each of two stories would have to be set before the other, it's the box.
        case lines
    }

    /// What text does when it meets the shape.
    public enum Behavior: Hashable, Sendable, CaseIterable {
        /// It carries on beside it.
        case beside
        /// It stops above it and carries on below, leaving both sides empty.
        case jumpOver
        /// It stops above it and carries on at the top of the next column.
        case jumpToNextColumn
        /// It's set as if the shape weren't there, and then its lines slide aside, each of them whole. That's for a shape that
        /// moves, because no line breaks anywhere else on account of it. The lines above and below come along part of the way.
        ///
        /// No line leaves its column. One that has no room left gets smaller, down to half its size. So leave some: lines slide
        /// best where they're shorter than the column is wide, and a `tailIndent` in their paragraph style makes them so.
        ///
        /// With ``Side/both`` they go to whichever side has more room. When the shape crosses the middle of the column, that's
        /// suddenly the other one, so choose ``Side/left`` or ``Side/right`` for a shape that does.
        case slideAside
    }

    /// What text follows in a view that has text of its own, in place of a shape.
    public enum Lines: Sendable {
        /// The lines of the text in the view, each from where its words start to where they end.
        case lines
    }

    /// Which sides of the shape text may use when it flows beside it.
    public enum Side: Hashable, Sendable, CaseIterable {
        case both
        case left
        case right
        /// Whichever side of the shape has more room in the column.
        case largest
    }

    public var shape: Shape
    public var behavior: Behavior
    public var side: Side
    /// How far text stays from the shape. The same distance on every edge follows the outline evenly all around.
    ///
    /// It makes no difference to a shape with nothing inside it. An outline like that doesn't push text at all, and neither does
    /// an item with no width or no height.
    public var outset: Edges
    /// Turns the shape inside out: text runs only inside it, and the ``outset`` is how far in from its edges the text stays, with
    /// the `left` of it at the left. ``behavior`` and ``side`` make no difference then.
    public var isInverted: Bool
    /// Whether text stays out of holes in the shape, such as the middle of a ring.
    public var ignoresHoles: Bool
    /// Gaps beside the shape narrower than this are left empty.
    public var minimumTextWidth: CGFloat

    public init(_ shape: Shape, outset: Edges = 12, side: Side = .both, behavior: Behavior = .beside, isInverted: Bool = false,
                ignoresHoles: Bool = true, minimumTextWidth: CGFloat = 24) {
        self.shape = shape
        self.behavior = behavior
        self.side = side
        self.outset = outset
        self.isInverted = isInverted
        self.ignoresHoles = ignoresHoles
        self.minimumTextWidth = minimumTextWidth
    }

    /// Whether text is set as if the shape weren't there, and its lines only slide out of the way of it afterwards.
    var slidesLines: Bool { behavior == .slideAside && !isInverted }
}
