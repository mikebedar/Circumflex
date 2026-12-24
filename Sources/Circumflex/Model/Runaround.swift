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
    public enum Flow: Hashable, Sendable, CaseIterable {
        /// It carries on beside it.
        case beside
        /// It stops above it and carries on below, leaving both sides empty.
        case jumpOver
        /// It stops above it and carries on at the top of the next column.
        case jumpToNextColumn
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
    public var flow: Flow
    public var side: Side
    /// How far text stays from the shape. The same distance on every edge follows the outline evenly all around.
    ///
    /// It makes no difference to a shape with nothing inside it. An outline like that doesn't push text at all, and neither does
    /// an item with no width or no height.
    public var outset: Edges
    /// Turns the shape inside out: text runs only inside it. ``flow`` and ``side`` make no difference then.
    public var isInverted: Bool
    /// Whether text stays out of holes in the shape, such as the middle of a ring.
    public var ignoresHoles: Bool
    /// Gaps beside the shape narrower than this are left empty.
    public var minimumLineWidth: CGFloat

    public init(_ shape: Shape, outset: Edges = 0, side: Side = .both, flow: Flow = .beside, isInverted: Bool = false,
                ignoresHoles: Bool = true, minimumLineWidth: CGFloat = 24) {
        self.shape = shape
        self.flow = flow
        self.side = side
        self.outset = outset
        self.isInverted = isInverted
        self.ignoresHoles = ignoresHoles
        self.minimumLineWidth = minimumLineWidth
    }
}
