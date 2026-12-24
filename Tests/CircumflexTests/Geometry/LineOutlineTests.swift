import CoreGraphics
import Testing
@testable import Circumflex

@Suite("The outline of a block of lines")
struct LineOutlineTests {
    /// What's closed at a height, by the package's own reading of the outline.
    private static func closed(_ lines: [CGRect], at y: CGFloat) -> [ClosedRange<CGFloat>] {
        let outline = Outline(CGPath.outline(ofLines: lines)), silhouette = Silhouette(outline, .identity)
        return silhouette.covered(from: y, to: y + 0.01).joined(in: Span(-1000, 1000)).map { $0.start...$0.end }
    }

    private static func expect(_ lines: [CGRect], at y: CGFloat, _ wanted: [ClosedRange<CGFloat>],
                               sourceLocation: SourceLocation = #_sourceLocation) {
        let closed = closed(lines, at: y)
        let isRight = closed.count == wanted.count && zip(closed, wanted).allSatisfy {
            abs($0.lowerBound - $1.lowerBound) < 0.02 && abs($0.upperBound - $1.upperBound) < 0.02
        }
        if !isRight { Issue.record("at \(y) it's \(closed) and not \(wanted)", sourceLocation: sourceLocation) }
    }

    @Test("It's as wide as each line at the height of that line")
    func lines() {
        let lines = [CGRect(x: 40, y: 0, width: 100, height: 20), CGRect(x: 10, y: 20, width: 160, height: 20),
                     CGRect(x: 70, y: 40, width: 40, height: 20)]
        Self.expect(lines, at: 10, [40...140])
        Self.expect(lines, at: 30, [10...170])
        Self.expect(lines, at: 50, [70...110])
        Self.expect(lines, at: 61, [])
    }

    @Test("It goes straight across the space between two paragraphs")
    func spaces() {
        let lines = [CGRect(x: 0, y: 0, width: 100, height: 20), CGRect(x: 40, y: 40, width: 100, height: 20)]
        Self.expect(lines, at: 30, [20...120])
        Self.expect(lines, at: 25, [10...110])
    }

    @Test("Text in columns is one block, and so is a line that something divides")
    func columns() {
        let lines = [CGRect(x: 0, y: 0, width: 100, height: 20), CGRect(x: 0, y: 20, width: 80, height: 20),
                     CGRect(x: 120, y: 5, width: 90, height: 20)]
        Self.expect(lines, at: 2, [0...100])
        Self.expect(lines, at: 10, [0...210])
        Self.expect(lines, at: 22, [0...210])
        Self.expect(lines, at: 30, [0...80])
    }

    @Test("Two lines that only meet at a corner, or not even there, have nothing between them", arguments: [100, 101, 300] as [CGFloat])
    func apart(x: CGFloat) {
        let lines = [CGRect(x: 0, y: 0, width: 100, height: 20), CGRect(x: x, y: 20, width: 100, height: 20)]
        Self.expect(lines, at: 10, [0...100])
        Self.expect(lines, at: 19.9, [0...100])
        Self.expect(lines, at: 20.1, [x...(x + 100)])
        // The same with the lines out by as much as adding up their heights can be.
        for hair in [1e-9, -1e-9] as [CGFloat] {
            let lines = [lines[0], lines[1].offsetBy(dx: 0, dy: hair)]
            Self.expect(lines, at: 19.9, [0...100])
            Self.expect(lines, at: 20.1, [x...(x + 100)])
        }
    }

    @Test("Without any lines, or only with some that have no size, there's nothing in it")
    func nothing() {
        #expect(CGPath.outline(ofLines: []).isEmpty)
        #expect(CGPath.outline(ofLines: [CGRect(x: 5, y: 5, width: 0, height: 20), CGRect(x: 5, y: 5, width: 9, height: 0)]).isEmpty)
    }

    @Test("It takes no longer for a long text than for several short ones")
    func longText() {
        func time(_ count: Int) -> UInt64 {
            let lines = (0..<count).map { CGRect(x: CGFloat($0 % 7), y: CGFloat($0) * 20, width: 300, height: 20) }
            let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            for _ in 0..<(40_000 / count) { _ = CGPath.outline(ofLines: lines) }
            return clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start
        }
        #expect(time(40_000) < 8 * time(100))
    }
}
