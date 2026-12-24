import CoreGraphics

/// A box that text is set in, in one column or several.
///
/// A text frame holds no text itself. The text is a ``Story``, which fills the frame's columns in turn and then carries on
/// in the next frame it's linked to. A story in Hebrew or Arabic starts in the column on the right.
public struct TextFrame: Hashable, Sendable {
    /// How many columns the frame is divided into, from 1 to 100.
    public var columns: Int { didSet { columns = Self.possible(columns) } }
    /// The space between columns.
    public var gutter: CGFloat
    /// The space between the frame's edges and its text.
    public var insets: Edges

    public init(columns: Int = 1, gutter: CGFloat = 14, insets: Edges = 0) {
        self.columns = Self.possible(columns)
        self.gutter = gutter
        self.insets = insets
    }

    private static func possible(_ columns: Int) -> Int { min(max(columns, 1), 100) }

    /// The frame's columns, left to right, in the coordinates of a frame of `size`.
    public func columnRects(in size: CGSize) -> [CGRect] {
        let text = CGRect(origin: .zero, size: size).inset(by: insets)
        let width = max(0, (text.width - gutter * CGFloat(columns - 1)) / CGFloat(columns))
        return (0..<columns).map { column in
            CGRect(x: text.minX + CGFloat(column) * (width + gutter), y: text.minY, width: width, height: text.height)
        }
    }
}
