import CoreGraphics

/// A distance for each edge of a box: a text frame's insets, or how far a runaround holds text off.
///
/// One number is all four edges, so `outset: 12` and `insets: Edges(top: 8)` both read as they should.
public struct Edges: Hashable, Codable, Sendable {
    public var top: CGFloat
    public var left: CGFloat
    public var bottom: CGFloat
    public var right: CGFloat

    public init(top: CGFloat = 0, left: CGFloat = 0, bottom: CGFloat = 0, right: CGFloat = 0) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
    }

    public init(_ all: CGFloat) {
        self.init(top: all, left: all, bottom: all, right: all)
    }

    public static let zero = Edges(0)

    /// Whether every edge has the same distance.
    public var isUniform: Bool { top == left && left == bottom && bottom == right }
}

extension Edges: ExpressibleByFloatLiteral, ExpressibleByIntegerLiteral {
    public init(floatLiteral value: Double) { self.init(CGFloat(value)) }
    public init(integerLiteral value: Int) { self.init(CGFloat(value)) }
}

extension CGRect {
    /// The rectangle with each edge moved inwards.
    func inset(by edges: Edges) -> CGRect {
        CGRect(x: minX + edges.left, y: minY + edges.top,
               width: max(0, width - edges.left - edges.right), height: max(0, height - edges.top - edges.bottom))
    }
}
