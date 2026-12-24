import UIKit

/// What TextKit does with some text in an empty column if nobody tells it where lines end.
enum PlainTextKit {
    /// Each line, and where it is in the column.
    static func lines(of text: NSAttributedString, width: CGFloat) -> [(line: NSTextLineFragment, rect: CGRect)] {
        let storage = NSTextContentStorage(), manager = NSTextLayoutManager()
        let container = NSTextContainer(size: CGSize(width: width, height: 0))
        container.lineFragmentPadding = 0
        storage.addTextLayoutManager(manager)
        manager.textContainer = container
        storage.attributedString = text
        var lines: [(NSTextLineFragment, CGRect)] = []
        manager.enumerateTextLayoutFragments(from: nil, options: .ensuresLayout) { layout in
            let place = layout.layoutFragmentFrame
            lines += layout.textLineFragments.map { ($0, $0.typographicBounds.offsetBy(dx: place.minX, dy: place.minY)) }
            return true
        }
        return lines
    }

    /// Where the first line ends.
    static func firstEnd(of text: NSAttributedString, width: CGFloat) -> Int {
        lines(of: text, width: width).first.map { NSMaxRange($0.line.characterRange) } ?? 0
    }
}
