import CoreGraphics

/// A stretch of a line, from one x to another.
struct Span: Hashable, Sendable {
    var start: CGFloat
    var end: CGFloat

    init(_ start: CGFloat, _ end: CGFloat) {
        self.start = start
        self.end = end
    }

    var width: CGFloat { max(0, end - start) }
}

extension [Span] {
    /// The parts of `whole` that these spans cover between them, left to right and not overlapping.
    func joined(in whole: Span) -> [Span] { gaps(in: whole).gaps(in: whole) }

    /// The parts of `whole` that none of these spans cover, left to right. The spans may overlap and come in any order.
    func gaps(in whole: Span) -> [Span] {
        var gaps: [Span] = [], x = whole.start
        for span in sorted(by: { $0.start < $1.start }) where span.end > x {
            if span.start >= whole.end { break }
            if span.start > x { gaps.append(Span(x, span.start)) }
            x = span.end
        }
        if x < whole.end { gaps.append(Span(x, whole.end)) }
        return gaps
    }
}
