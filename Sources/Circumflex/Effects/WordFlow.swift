import SwiftUI

/// A word of a ``TextFlow``, where it is at the moment.
///
/// That's what's between two spaces, with its punctuation. In scripts that don't put spaces between words it's as much as stays
/// together when a line breaks: a word in Thai, and mostly a character in Chinese and Japanese.
public struct WordFlow {
    /// Which word of the text it is, from 0. The two parts of a word that's broken at the end of a line count as one.
    public let index: Int
    public let text: String
    /// Where it is in the text.
    public let range: NSRange
    /// Which line of its frame it's on, from 0.
    public let line: Int
    /// Its box: from where it starts to where it ends, and as tall as its line. It has no width if there's nothing of the word to
    /// see, because it's only a mark that joins others, say.
    public let rect: CGRect
    /// The y of the baseline.
    public let baseline: CGFloat

    /// The parts of the line that are drawn for it.
    let parts: [CGRect]
    let flow: LineFlow

    /// Draws the word where it is, or wherever the context has been moved, turned or scaled to.
    public func draw(in context: inout GraphicsContext) { flow.draw(parts, in: &context) }
}

extension LineFlow {
    /// Draws only what's in some parts of the line.
    func draw(_ parts: [CGRect], in context: inout GraphicsContext) {
        context.drawLayer { layer in
            // What goes on behind two words, like a background, mustn't show where one of them ends and the next one starts.
            layer.clip(to: Path { $0.addRects(parts) }, style: FillStyle(antialiased: false))
            layer.withCGContext { context in
                UIGraphicsPushContext(context)
                draw(in: context)
                UIGraphicsPopContext()
            }
        }
    }

    /// The same in a context of Core Graphics, which has to be UIKit's current one.
    func draw(_ parts: [CGRect], in context: CGContext) {
        // Clipped to nothing at all, it would draw everything.
        guard !parts.isEmpty else { return }
        context.saveGState()
        context.setShouldAntialias(false)
        context.clip(to: parts)
        context.setShouldAntialias(true)
        draw(in: context)
        context.restoreGState()
    }
}

extension WordFinder {
    /// The words on the lines of a column, numbered from `first`.
    func words(on lines: [LineFlow], from first: Int = 0) -> [WordFlow] {
        var words: [WordFlow] = [], next = first
        for (number, line) in lines.enumerated() {
            let text = line.text as NSString, contents = contents(of: line)
            for word in contents.words {
                // A hyphen that was added is part of the word it breaks.
                let isLast = word.range.upperBound == contents.hyphen?.lowerBound
                let parts = contents.parts(of: isLast ? word.range.lowerBound..<contents.hyphen!.upperBound : word.range)
                let rooms = parts.isEmpty ? [contents.place(of: word.range)].map { Span($0, $0) } : parts.map(\.room)
                words.append(WordFlow(
                    index: word.isRest ? max(0, next - 1) : next, text: text.substring(with: NSRange(word.range)),
                    range: NSRange(location: line.range.location + word.range.lowerBound, length: word.range.count), line: number,
                    rect: rooms.map { line.rect(of: $0) }.reduce(.null) { $0.union($1) }, baseline: line.baseline,
                    parts: parts.map { line.part($0.share, contents.reach) }, flow: line))
                if !word.isRest { next += 1 }
            }
        }
        return words
    }
}

/// A snippet of a line: a word, some letters of one, or a hyphen that was added.
struct Snippet {
    let line: LineFlow
    /// Where its letters are in the line's text.
    let letters: Range<Int>
    /// Whether a word starts with it, and whether it's the hyphen.
    let isStart: Bool, isHyphen: Bool
    /// Whether it runs from right to left.
    let isReversed: Bool
    /// Where there's something of it to see first, on the baseline. The room it takes can start before that, if lines are
    /// justified.
    let anchor: CGPoint
    /// How wide that is.
    let width: CGFloat
    /// How large its type is, across and down.
    let type: CGSize
    /// The parts of the line that are drawn for it.
    let parts: [CGRect]
}

extension WordFinder {
    /// The words on a line, cut where they start to run the other way, and the hyphen that was added to the last one.
    func snippets(of line: LineFlow) -> [Snippet] {
        let contents = contents(of: line), letters = contents.words.flatMap { contents.runs(in: $0.range) }
        return (letters + [contents.hyphen].compactMap(\.self)).map { snippet($0, of: line) }
    }

    /// Some letters of a line that run the same way.
    func snippet(_ letters: Range<Int>, of line: LineFlow) -> Snippet {
        let contents = contents(of: line), text = line.fragment.attributedString
        let place = line.fragment.characterRange.location + min(letters.lowerBound, line.range.length - 1)
        let type = max(0.001, (text.attribute(.font, at: place, effectiveRange: nil) as? UIFont)?.pointSize ?? 12)
        let (ink, isReversed) = contents.ink(of: letters) ?? (Span(0, 0), false), start = isReversed ? ink.end : ink.start
        return Snippet(line: line, letters: letters, isStart: contents.words.contains { $0.range.lowerBound == letters.lowerBound },
                       isHyphen: letters == contents.hyphen, isReversed: isReversed,
                       anchor: CGPoint(x: line.rect.minX + start * line.squeeze.width, y: line.baseline),
                       width: ink.width * line.squeeze.width,
                       type: CGSize(width: type * line.squeeze.width, height: type * line.squeeze.height),
                       parts: contents.parts(of: letters).map { line.part($0.share, contents.reach) })
    }
}

private extension LineFlow {
    /// A part of the line as a box.
    func rect(of span: Span) -> CGRect {
        CGRect(x: rect.minX + span.start * squeeze.width, y: rect.minY, width: span.width * squeeze.width, height: rect.height)
    }

    /// The same, but as tall as anything that's drawn there. Lines can be much closer together than what's on them is tall.
    func part(_ span: Span, _ reach: (above: CGFloat, below: CGFloat)) -> CGRect {
        var part = rect(of: span)
        part.origin.y = min(rect.minY - rect.height, baseline - reach.above)
        part.size.height = max(rect.maxY + rect.height, baseline + reach.below) - part.minY
        return part
    }
}
