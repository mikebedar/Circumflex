import CoreGraphics

/// A text frame as its text meets it: how big it is, how it's divided, and what lies in front of it or next to it.
struct FlowFrame: Equatable {
    let id: PageItem.ID
    let size: CGSize
    let textFrame: PageItem.TextFrame
    let obstacles: [Obstacle]

    /// The frame's columns in the order a story fills them, which is the way its text is read.
    func columnRects(isRightToLeft: Bool) -> [CGRect] {
        let rects = textFrame.columnRects(in: size)
        return isRightToLeft ? rects.reversed() : rects
    }
}
