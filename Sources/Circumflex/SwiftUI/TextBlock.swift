import SwiftUI

/// Some text in a view, for other text to follow the lines of.
struct TextBlock {
    /// The box that the words of each line are in, in the coordinates of the view that the anchors are of.
    let lines: [CGRect]
    let anchors: Anchor<[CGPoint]>
}

extension EnvironmentValues {
    /// Whether there's a view around this one that has the lines of the text in it followed. SwiftUI tells about those of a
    /// `Text`, and a ``TextFlow`` has to tell about its own.
    @Entry var linesAreFollowed = false
}

extension View {
    /// Tells where the lines of every `Text` in this view are.
    ///
    /// While something is moved by an animation, SwiftUI doesn't say where a text is, but where it's going to be, or even that
    /// it's somewhere else altogether. So there's a view of our own in the same place, which is moved along with it.
    func tellingWhereTextIs() -> some View {
        // Behind the view, it isn't in the way of touches.
        backgroundPreferenceValue(Text.LayoutKey.self) { texts in
            GeometryReader { geometry in
                ForEach(texts.indices, id: \.self) { index in
                    let text = texts[index], origin = geometry[text.origin]
                    Color.clear.textFlowPart(.text(lines: text.layout.words)).offset(x: origin.x, y: origin.y)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            // Without this, SwiftUI stops the app if the view's position isn't a number.
            .geometryGroup()
        }
    }
}

private extension Text.Layout {
    /// The box that the words of each line are in.
    ///
    /// SwiftUI says where every glyph is, but not what character it's for. That matters for the space that a line ends in if
    /// its paragraph goes on, since there's nothing to see there.
    var words: [CGRect] {
        /// Lines that may end in a space, each up to one that doesn't.
        var passages: [[Glyphs]] = []
        for line in compactMap(Glyphs.init) {
            // Characters are counted from the start of their paragraph. A hyphen that was added has the number of the next
            // letter, and something invisible that ends a line has a number but no glyph.
            if let before = passages.last?.last, before.last.distance(to: line.first) == 1 {
                passages[passages.count - 1].append(line)
            } else {
                passages.append([line])
            }
        }
        let widths = passages.joined().flatMap(\.widths), ends = passages.flatMap { $0.dropLast().map(\.lastWidth) }
        /// Whether a line ends in something as wide as a space, going by the whole text: spaces are narrow, at least one glyph in
        /// twenty is one, and so is what most lines end in.
        func endsLikeASpace(_ line: Glyphs) -> Bool {
            let width = line.lastWidth
            return width < 0.6 * line.box.height && 20 * widths.count { $0 == width } >= widths.count
                && 2 * ends.count { $0 == width } >= ends.count
        }
        return passages.flatMap { lines in
            lines.wordsInLine
                ?? lines.dropLast().map { endsLikeASpace($0) ? $0.boxOfRest : $0.box } + [lines[lines.count - 1].box]
        }
    }
}

/// The glyphs on a line of a `Text`. The one that's read last may be a space.
private struct Glyphs {
    /// The first character and the last, as they're read.
    let first: Text.Layout.CharacterIndex, last: Text.Layout.CharacterIndex
    /// The box around all of them, and the one around all but the last.
    let box: CGRect, boxOfRest: CGRect
    /// How wide each is, rounded to a size that rounding doesn't change.
    let widths: [CGFloat], lastWidth: CGFloat
    /// Whether the last one is on the right.
    let endsAtRight: Bool

    init?(_ line: Text.Layout.Line) {
        let glyphs = line.joined().flatMap { slice in
            slice.characterIndices.max().map { [(character: $0, box: slice.typographicBounds.rect)] } ?? []
        }.sorted { $0.character < $1.character }
        guard let start = glyphs.first, let end = glyphs.last else { return nil }
        (first, last) = (start.character, end.character)
        box = glyphs.reduce(.null) { $0.union($1.box) }
        boxOfRest = glyphs.count > 1 ? glyphs.dropLast().reduce(.null) { $0.union($1.box) } : box
        widths = glyphs.map { ($0.box.width * 64).rounded() / 64 }
        lastWidth = widths[widths.count - 1]
        endsAtRight = end.box.midX > boxOfRest.midX
    }
}

private extension [Glyphs] {
    /// The box of the words on each line of a passage, or `nil` if where the lines are doesn't tell.
    ///
    /// The last line has no space. So if the text is centered, or aligned on the side where lines end, it's the words of the
    /// others that are in line with it. On the side where lines start, a space makes no difference.
    var wordsInLine: [CGRect]? {
        let foot = self[count - 1].box, others = dropLast()
        let endsAtRight = 2 * others.count(where: \.endsAtRight) >= others.count
        func isInLine(_ box: CGRect, _ side: KeyPath<CGRect, CGFloat>) -> Bool {
            abs(box[keyPath: side] - foot[keyPath: side]) < 0.1
        }
        guard !others.allSatisfy({ isInLine($0.box, endsAtRight ? \.minX : \.maxX) }) else { return nil }
        let fitting = [\CGRect.midX, endsAtRight ? \.maxX : \.minX].compactMap { side -> [CGRect]? in
            let words = others.compactMap { line in [line.boxOfRest, line.box].first { isInLine($0, side) } }
            return words.count == others.count ? words + [foot] : nil
        }
        // If all letters are as wide as one another, both can fit. Then it's the one with the most spaces.
        return fitting.min { $0.reduce(0) { $0 + $1.width } < $1.reduce(0) { $0 + $1.width } }
    }
}
