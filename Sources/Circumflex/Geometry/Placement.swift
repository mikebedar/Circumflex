import CoreGraphics

/// How an item's own coordinates, with the origin at the top left of its box before it's turned, relate to the page's.
struct Placement: Hashable, Sendable {
    let toPage: CGAffineTransform
    let fromPage: CGAffineTransform

    init(frame: CGRect, rotation: CGFloat) {
        // A box that isn't turned is only moved, and stays free of rounding.
        toPage = rotation == 0
            ? CGAffineTransform(translationX: frame.minX, y: frame.minY)
            : CGAffineTransform(translationX: -frame.width / 2, y: -frame.height / 2)
                .concatenating(CGAffineTransform(rotationAngle: rotation))
                .concatenating(CGAffineTransform(translationX: frame.midX, y: frame.midY))
        fromPage = toPage.inverted()
    }

    /// From this item's coordinates to another's.
    func transform(to other: Placement) -> CGAffineTransform { toPage.concatenating(other.fromPage) }
}

extension PageItem {
    var placement: Placement { Placement(frame: frame, rotation: rotation) }
}
