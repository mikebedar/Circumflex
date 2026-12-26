import UIKit
@testable import Circumflex

/// The lines of a text that other text follows, as far as they can be told from the text, and where on the page it is.
struct Block: Equatable {
    /// What each line takes up at the least and at the most. Where it's certain, the two are nearly the same.
    private(set) var lines: [(least: CGRect, most: CGRect)] = []
    /// Whether there's a line that could be anywhere in the frame, or not be there at all.
    private(set) var isUnsure = false
    /// Whether it could be the frame's box that's followed, because the lines can't be set before the text that would follow them.
    let isMaybeBox: Bool

    /// Before iOS 26, TextKit puts the spaces that a line ends in at the right of its box even if they're at the left of the line.
    private static let hasOldBoxes = if #available(iOS 26, *) { false } else { true }

    static func == (a: Block, b: Block) -> Bool {
        a.isUnsure == b.isUnsure && a.isMaybeBox == b.isMaybeBox && a.lines.map(\.least) == b.lines.map(\.least)
            && a.lines.map(\.most) == b.lines.map(\.most)
    }

    /// `lines` are those in the frame, and `manuscript` is the text of their story.
    init(_ lines: [LineFlow], of manuscript: Manuscript?, isMaybeBox: Bool) {
        self.isMaybeBox = isMaybeBox
        guard let manuscript else { return }
        let blank = CharacterSet.whitespacesAndNewlines.union(.init(charactersIn: "\u{200B}"))
        for line in lines {
            let text = manuscript.substring(line.range), rect = line.rect
            if text.unicodeScalars.allSatisfy(blank.contains) { continue }
            let paragraph = manuscript.paragraphs[manuscript.paragraph(at: line.range.location)]
            // They're smaller if the line slid aside and ran out of room.
            let width = manuscript.width(of: line) * line.squeeze.width
            let spaces = manuscript.widthOfSpaces(endingIn: line.range) * line.squeeze.width
            // How far TextKit and Core Text may be apart. Whether the space after a letter that's spread apart counts is open.
            let end = NSMaxRange(manuscript.inked(line.range)) - 1
            func spread(at offset: Int) -> CGFloat { max(manuscript.tracking(at: offset), manuscript.kerning(at: offset)) }
            let slack = 0.6 + spread(at: line.range.location) + spread(at: end)

            var least = rect.minX...rect.maxX, most = least
            if text.unicodeScalars.first.map(blank.contains) == true || text.trimmingCharacters(in: .newlines).hasSuffix("\t") {
                // Where a tab goes is another matter. It isn't worth knowing here.
                isUnsure = true
            } else if text.contains("\t") || manuscript.runsBothWays(line.range) {
                least = (rect.minX + spaces)...max(rect.minX + spaces, rect.maxX - spaces)
            } else {
                let isAtTheRight = paragraph.isRightToLeft && !Self.hasOldBoxes
                let words = isAtTheRight ? (rect.maxX - width)...rect.maxX : rect.minX...(rect.minX + width)
                // Words that were moved apart reach both ends of the box. If they wouldn't have been much narrower than that with
                // the space after them, there's no telling.
                if paragraph.style.alignment != .justified { most = words }
                if paragraph.style.alignment != .justified || rect.width < width + spaces + 1 { least = words }
            }
            func box(_ span: ClosedRange<CGFloat>, by slack: CGFloat) -> CGRect {
                let left = span.lowerBound - slack, right = span.upperBound + slack
                return CGRect(x: left <= right ? left : span.middle, y: rect.minY, width: max(0, right - left), height: rect.height)
            }
            self.lines.append((box(least, by: -slack), box(most, by: slack)))
        }
    }

    /// Everything that's between the first and the last words at any height, and between one line and the next.
    func outline(isGenerous: Bool, box: CGRect) -> CGPath {
        let whole = CGPath(rect: box, transform: nil)
        if isUnsure, !isGenerous { return CGMutablePath() }
        let path = Self.path(around: lines.map { isGenerous ? $0.most : $0.least })
        guard isMaybeBox || isUnsure else { return path }
        return isGenerous ? path.union(whole) : path.intersection(whole)
    }

    private static func path(around lines: [CGRect]) -> CGPath {
        let path = CGMutablePath(), heights = Set(lines.flatMap { [$0.minY, $0.maxY] }).sorted()
        var above: CGRect?
        for (top, bottom) in zip(heights, heights.dropFirst()) {
            let row = lines.filter { $0.minY < (top + bottom) / 2 && $0.maxY > (top + bottom) / 2 }
            guard let left = row.map(\.minX).min(), let right = row.map(\.maxX).max() else { continue }
            let slab = CGRect(x: left, y: top, width: right - left, height: bottom - top)
            path.addRect(slab)
            if let above, above.maxY < top {
                path.addLines(between: [CGPoint(x: above.minX, y: above.maxY), CGPoint(x: above.maxX, y: above.maxY),
                                        CGPoint(x: right, y: top), CGPoint(x: left, y: top)])
                path.closeSubpath()
            }
            above = slab
        }
        return path
    }
}
