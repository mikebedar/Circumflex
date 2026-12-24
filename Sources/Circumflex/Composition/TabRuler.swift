import UIKit

/// Where tabs take the text after them on a line. These are TextKit's rules.
struct TabRuler {
    private let stops: [NSTextTab]
    private let interval: CGFloat
    private let isRightToLeft: Bool

    /// How near a tab has to be to a stop to count as past it.
    private static let near: CGFloat = 0.001

    /// `indent` is how far from the edge of its column the text on the line starts.
    init(_ style: NSParagraphStyle, indent: CGFloat, isRightToLeft: Bool) {
        stops = Self.stops(of: style, indent: indent, isRightToLeft: isRightToLeft)
        interval = Self.interval(of: style)
        self.isRightToLeft = isRightToLeft
    }

    /// The tab stops of a line, measured from where its text starts.
    ///
    /// In a paragraph style they're measured from the edge of the column, except that TextKit measures them from the text if
    /// that runs from right to left. Stops that are behind the text are still there, because the ones that follow the last of
    /// them by themselves are counted from it.
    static func stops(of style: NSParagraphStyle, indent: CGFloat, isRightToLeft: Bool) -> [NSTextTab] {
        let edge = isRightToLeft || !indent.isFinite ? 0 : -max(0, indent), stops = style.tabStops.filter(\.location.isFinite)
        return (stops.isEmpty ? [NSTextTab(textAlignment: .natural, location: 0)] : stops).map {
            NSTextTab(textAlignment: $0.alignment, location: edge + $0.location, options: $0.options)
        }
    }

    /// How far apart the stops are that follow the last one.
    ///
    /// Without that, TextKit lets text run off the end of its line, or never finishes. When a style doesn't say, this is as far
    /// apart as its own are.
    static func interval(of style: NSParagraphStyle) -> CGFloat {
        style.defaultTabInterval > 0 && style.defaultTabInterval.isFinite ? style.defaultTabInterval : 28
    }

    /// Where the text after a tab goes.
    struct Place {
        /// Where it starts.
        var start: CGFloat
        /// How much of its width is in front of its stop: all of it, half or none. If it gets wider, it starts that much sooner.
        var share: CGFloat = 0
    }

    /// `x` is where the tab is, and `width` is how wide the text after it is, up to the next tab or the end of the line. A
    /// stop for decimals puts the middle of the first of some characters on it. `middle` gives how far from the start of the
    /// text that is, and whether there are spaces before it.
    func place(after x: CGFloat, width: CGFloat, middle: (CharacterSet) -> (x: CGFloat, hasSpaces: Bool)?) -> Place {
        guard let stop = stops.first(where: { $0.location > x + Self.near }) else {
            let last = stops.last?.location ?? 0
            return Place(start: last + (((x + Self.near - last) / interval).rounded(.down) + 1) * interval)
        }
        // Text that's too long for its stop starts where the tab is.
        func place(_ length: CGFloat, share: CGFloat) -> Place {
            let start = stop.location - length
            return start > x ? Place(start: start, share: share) : Place(start: x)
        }
        if let decimals = stop.options[.columnTerminators] as? CharacterSet {
            guard let middle = middle(decimals) else { return place(width, share: 1) }
            return place(middle.x, share: middle.hasSpaces ? 1 : 0)
        }
        switch stop.alignment {
        case .center: return place(width / 2, share: 0.5)
        case .right where !isRightToLeft: return place(width, share: 1)
        // Except here, where it goes on from the stop.
        case .left where isRightToLeft && x + width <= stop.location: return place(width, share: 1)
        default: return Place(start: stop.location)
        }
    }
}
