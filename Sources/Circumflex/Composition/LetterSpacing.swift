import UIKit

/// Where the letters of a paragraph are spread apart, and how much space there is after each of them.
struct LetterSpacing {
    private struct Part {
        let end: Int
        let space: CGFloat
        /// Where its first letter ends, if the one before that has its own spacing.
        let first: Int
    }

    private var starts: [Int] = []
    private var parts: [Part] = []

    init(_ text: NSAttributedString) {
        let string = text.string as NSString
        // Where the last part ended that has its letters further apart or closer together.
        var end = -1
        text.enumerateAttribute(.tracking, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            guard let space = value as? CGFloat, space != 0, space.isFinite else { return }
            let follows = end == range.location
            end = NSMaxRange(range)
            guard space > 0 else { return }
            starts.append(range.location)
            parts.append(Part(end: end, space: space, first: follows ? range.location
                : NSMaxRange(string.rangeOfComposedCharacterSequence(at: range.location))))
        }
    }

    /// How much there is after the letter that ends at an offset.
    func space(after end: Int) -> CGFloat { part(at: end)?.space ?? 0 }

    /// How much of that there has to be room for if the letter is the last on its line.
    ///
    /// There needn't be any, except after a letter that's spread when none before it on the line is or is squeezed. That's how
    /// Core Text sees it, and TextKit goes by that.
    func room(after end: Int) -> CGFloat {
        guard let part = part(at: end), end <= part.first else { return 0 }
        return part.space
    }

    private func part(at end: Int) -> Part? {
        let index = starts.firstIndex(after: end - 1) - 1
        return index >= 0 && end <= parts[index].end ? parts[index] : nil
    }
}
