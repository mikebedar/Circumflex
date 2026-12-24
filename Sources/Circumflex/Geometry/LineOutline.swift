import CoreGraphics

extension CGPath {
    /// The outline of a block of text, given the boxes its lines are in: down one side of it from the end of one line to the end
    /// of the next, and up the other from start to start. It's empty if there aren't any lines.
    ///
    /// Whatever is between the leftmost and the rightmost words at some height is part of the block. So text in two columns is
    /// one block, and so is a line that's divided by a picture.
    static func outline(ofLines lines: [CGRect]) -> CGPath {
        let lines = lines.filter { $0.width > 0 && $0.height > 0 }.sorted { $0.minY < $1.minY }
        let heights = Set(lines.flatMap { [$0.minY, $0.maxY] }).sorted()
        var left: [CGPoint] = [], right: [CGPoint] = [], next = 0, row: [CGRect] = []
        for (top, bottom) in zip(heights, heights.dropFirst()) {
            while next < lines.count, lines[next].minY <= top { row.append(lines[next]); next += 1 }
            row.removeAll { $0.maxY <= top }
            // Where there's nothing, between two lines or two paragraphs, the outline goes straight from one to the other.
            guard let start = row.map(\.minX).min(), let end = row.map(\.maxX).max() else { continue }
            left += [CGPoint(x: start, y: top), CGPoint(x: start, y: bottom)]
            right += [CGPoint(x: end, y: top), CGPoint(x: end, y: bottom)]
        }
        let path = CGMutablePath()
        guard !left.isEmpty else { return path }
        path.addLines(between: right + left.reversed())
        path.closeSubpath()
        return path
    }
}
