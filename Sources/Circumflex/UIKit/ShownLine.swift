import UIKit

/// A line of text on screen, or the part of one that's to one side of an obstacle.
///
/// It's drawn in pieces that have a layer each. Nearly always there's only one. But a line that's magnified can be many times as
/// long as the screen is wide, and then only the pieces that are near the screen are there.
@MainActor final class ShownLine {
    private(set) var line: LineFlow?
    private var pieces: [Piece: LineLayer] = [:]
    private var reach: (above: CGFloat, below: CGFloat, beside: CGFloat) = (0, 0, 0)
    private var density: CGFloat = 0
    /// Where the line starts, on its baseline, in pixels from the corner that its pieces are counted from.
    private var origin = CGPoint.zero

    private struct Piece: Hashable { let column: Int, row: Int }

    /// How many pixels a piece is across.
    private static let side: CGFloat = 1024
    /// The most pixels a line is drawn with. What's near a screen never takes as many.
    private static let most: CGFloat = 23_000_000

    /// Puts the line where it belongs in its frame, and has it drawn if it doesn't look as it did.
    func show(_ line: LineFlow, near: [CGRect], fit: PageFit, traits: UITraitCollection, in frame: CALayer) {
        let looksTheSame = self.line?.looksLike(line) == true
        if !looksTheSame { reach = line.reach }
        self.line = line
        // TextKit has the box in the wrong place if text runs from right to left and ends in a tab. The words are where they are.
        let box = line.words.map(line.rect.union) ?? line.rect
        let ink = CGRect(x: box.minX - reach.beside, y: line.baseline - reach.above,
                         width: box.width + reach.beside * 2, height: reach.above + reach.below)
        let part = near.reduce(CGRect.null) { $0.union($1.intersection(ink)) }
        guard !part.isEmpty else { return remove() }
        let sharpest = (Self.most / (part.width * part.height)).squareRoot()
        let density = fit.isChanging && !pieces.isEmpty ? self.density : min(fit.density, sharpest)

        // Layers cover whole pixels, and the baseline is on one. So a line can move down the page without being drawn again.
        // Along the line, letters are placed more finely than that.
        let above = (reach.above * density).rounded(.up), below = (reach.below * density).rounded(.up)
        let beside = (reach.beside * density).rounded(.up), start = line.rect.minX * density
        let before = ((line.rect.minX - box.minX) * density).rounded(.up)
        let size = CGSize(width: (box.width * density).rounded(.up) + 1 + beside * 2, height: above + below)
        let corner = CGPoint(x: start.rounded(.down) - before - beside, y: (line.baseline * density).rounded() - above)
        let origin = CGPoint(x: start - corner.x, y: above)
        // Even a tiny step can take a letter to the next part of a pixel that it can start at, so only rounding errors don't count.
        let hasSlid = max(abs(origin.x - self.origin.x), abs(origin.y - self.origin.y)) > 0.000001
        let mustDraw = !looksTheSame || density != self.density || hasSlid
        if mustDraw { (self.density, self.origin) = (density, origin) }

        let columns = Self.pieces(from: part.minX * density - corner.x, to: part.maxX * density - corner.x, of: size.width)
        let rows = Self.pieces(from: part.minY * density - corner.y, to: part.maxY * density - corner.y, of: size.height)
        for (piece, layer) in pieces where !columns.contains(piece.column) || !rows.contains(piece.row) {
            layer.removeFromSuperlayer()
            pieces[piece] = nil
        }
        for column in columns {
            for row in rows {
                let piece = Piece(column: column, row: row), known = pieces[piece], layer = known ?? LineLayer()
                let x = CGFloat(column) * Self.side, y = CGFloat(row) * Self.side
                layer.line = line
                layer.position = CGPoint(x: (corner.x + x) / density, y: (corner.y + y) / density)
                guard mustDraw || known == nil else { continue }
                layer.show(line, from: CGPoint(x: (self.origin.x - x) / density, y: (self.origin.y - y) / density),
                           size: CGSize(width: min(Self.side, size.width - x) / density,
                                        height: min(Self.side, size.height - y) / density), density: density, traits: traits)
                guard known == nil else { continue }
                frame.addSublayer(layer)
                pieces[piece] = layer
            }
        }
    }

    /// Which pieces of a side of the line a stretch of it is on.
    private static func pieces(from start: CGFloat, to end: CGFloat, of length: CGFloat) -> Range<Int> {
        let first = Int(max(0, start) / side), last = Int((min(end, length) / side).rounded(.up))
        return first..<max(first, last)
    }

    /// Draws the line again in the colors it has now.
    func draw(with traits: UITraitCollection) {
        for layer in pieces.values { layer.draw(with: traits) }
    }

    func remove() {
        pieces.values.forEach { $0.removeFromSuperlayer() }
        pieces = [:]
    }
}

/// A piece of a line of text.
final class LineLayer: CALayer {
    fileprivate(set) var line: LineFlow?
    /// The parts of the line that are drawn, if that isn't all of it.
    private var parts: [CGRect]?
    /// Whether it's light or dark, what the tint is, and anything else that colors depend on.
    private var traits = UITraitCollection()
    /// Where the line starts, on its baseline, in the layer.
    private var origin = CGPoint.zero

    override init() {
        super.init()
        anchorPoint = .zero
    }

    override init(layer: Any) { super.init(layer: layer) }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func action(forKey event: String) -> (any CAAction)? { nil }

    /// Has a line drawn, or only some parts of it.
    ///
    /// - Parameters:
    ///   - origin: Where it starts, on its baseline, in the layer.
    ///   - density: How many pixels there are to a point.
    func show(_ line: LineFlow, _ parts: [CGRect]? = nil, from origin: CGPoint, size: CGSize, density: CGFloat,
              traits: UITraitCollection) {
        (self.line, self.parts, self.origin, contentsScale) = (line, parts, origin, density)
        bounds.size = size
        draw(with: traits)
    }

    /// Draws it again in the colors it has now.
    func draw(with traits: UITraitCollection) {
        self.traits = traits
        setNeedsDisplay()
    }

    override func draw(in context: CGContext) {
        guard let line else { return }
        context.translateBy(x: origin.x - line.rect.minX, y: origin.y - line.baseline)
        UIGraphicsPushContext(context)
        traits.performAsCurrent {
            if let parts { line.draw(parts, in: context) } else { line.draw(in: context) }
        }
        UIGraphicsPopContext()
    }
}

extension LineFlow {
    /// Whether the line is somewhere it can be shown. In a frame with endless insets, say, it isn't.
    var canBeShown: Bool { rect.canBeShown && abs(baseline) < 1e9 }

    /// Whether the line looks the same as another, wherever they are.
    func looksLike(_ other: LineFlow) -> Bool {
        guard squeeze == other.squeeze else { return false }
        if fragment === other.fragment { return true }
        // A column can get wider in many tiny steps, and they add up. So only rounding errors don't count here either.
        guard range.length == other.range.length, endsInHyphen == other.endsInHyphen,
              abs(rect.width - other.rect.width) < 0.000001 else { return false }
        return fragment.attributedString.attributedSubstring(from: fragment.characterRange)
            .isEqual(to: other.fragment.attributedString.attributedSubstring(from: other.fragment.characterRange))
    }

    /// How far there may be ink: above and below the baseline, and past either end of the line.
    ///
    /// It isn't always inside the line's box, as punctuation hangs, and lines can be set closer together than what's on them is
    /// tall.
    var reach: (above: CGFloat, below: CGFloat, beside: CGFloat) {
        let ink = fragment.attributedString.reach(in: fragment.characterRange)
        return (max(ink.above, baseline - rect.minY), max(ink.below, rect.maxY - baseline), ink.beside)
    }
}

extension FrameFlow {
    /// How far there may be ink above and below the boxes of its lines.
    var overhang: CGFloat {
        var paragraph: NSTextLayoutFragment?, reach: (above: CGFloat, below: CGFloat, beside: CGFloat) = (0, 0, 0)
        return lines.map { line in
            // All the lines of a paragraph are taken to be like the one of them that has the most.
            if line.layout !== paragraph {
                let text = line.fragment.attributedString
                (paragraph, reach) = (line.layout, text.reach(in: NSRange(location: 0, length: text.length)))
            }
            return max(reach.above - line.baseline + line.rect.minY, reach.below - line.rect.maxY + line.baseline)
        }.max() ?? 0
    }
}

extension NSAttributedString {
    /// How far there may be ink from the lines that a range of the text is on: above and below the baseline, and past either end.
    ///
    /// Swashes and accents stick out of a font's own box by up to 0.4 of its height.
    func reach(in range: NSRange) -> (above: CGFloat, below: CGFloat, beside: CGFloat) {
        var above: CGFloat = 0, below: CGFloat = 0, beside: CGFloat = 0
        enumerateAttributes(in: range) { attributes, range, _ in
            // A paragraph often ends in a larger font than the rest of it is in, and there's nothing of that to see.
            let visible = (string as NSString).rangeOfCharacter(from: Self.visible, options: [], range: range)
            guard visible.length > 0 else { return }
            let font = attributes[.font] as? UIFont ?? .systemFont(ofSize: 12)
            let raised = attributes[.baselineOffset] as? CGFloat ?? 0
            let pictures = attributes[.attachment] == nil ? [:] : Attachments(in: attributedSubstring(from: range)).bounds
            let up = pictures.values.map(\.maxY).reduce(font.ascender + font.lineHeight * 0.4 + raised, max)
            let down = pictures.values.map { -$0.minY }.reduce(font.lineHeight * 0.4 - font.descender - raised, max)
            // What's endlessly large or far away can't be seen either.
            guard [up, down, font.lineHeight].allSatisfy({ abs($0) < 1e9 }) else { return }
            (above, below, beside) = (max(above, up), max(below, down), max(beside, font.lineHeight))
        }
        return (above, below, beside)
    }

    private static let visible = CharacterSet.whitespacesAndNewlines.union(.controlCharacters).inverted
}
