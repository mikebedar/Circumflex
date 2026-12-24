import SwiftUI

/// What the text of a ``TextFlow`` can follow in a view, in place of a shape.
public enum TextLines: Sendable {
    /// The lines of the text in the view, each from where its words start to where they end.
    case lines
}

extension View {
    /// Makes the text of a ``TextFlow`` run around this view, following a shape.
    ///
    /// Leave the shape out for the view's own box. Whatever is applied after this and moves, turns or scales the view takes
    /// the runaround with it, so put it before an `offset`. It makes no difference whether the view is in front of the text
    /// or behind it. The other settings are those of a ``Runaround``.
    ///
    /// - Parameters:
    ///   - shape: The shape to follow, drawn in the view's box. It can be any shape at all: hollow, in pieces, crossing itself
    ///     or larger than the view. What's inside it is what `fill()` would fill.
    ///   - outset: How far text stays from the shape, however the view is scaled.
    ///   - side: Which sides of the shape text may use.
    ///   - flow: What text does when it meets the shape.
    ///   - isInverted: Turns the shape inside out, so that text runs only inside it.
    ///   - ignoresHoles: Whether text stays out of holes in the shape.
    ///   - minimumLineWidth: Gaps beside the shape narrower than this are left empty.
    public func textRunaround(_ shape: some Shape = Rectangle(), outset: Edges = 12, side: Runaround.Side = .both,
                              flow: Runaround.Flow = .beside, isInverted: Bool = false, ignoresHoles: Bool = true,
                              minimumLineWidth: CGFloat = 24) -> some View {
        modifier(TextRunaround(outline: shape is Rectangle ? .box : .shape(AnyShape(shape)), runaround: Runaround(
            .box, outset: outset, side: side, flow: flow, isInverted: isInverted, ignoresHoles: ignoresHoles,
            minimumLineWidth: minimumLineWidth)))
    }

    /// Makes the text of a ``TextFlow`` run around this view, following the outline of the picture it shows.
    ///
    ///     Image(uiImage: amphora)
    ///         .resizable().scaledToFit()
    ///         .textRunaround(outlineOf: amphora, outset: 16)
    ///
    /// The picture is taken to be as large as fits the view. Its outline is traced from its pixels once for each `UIImage`,
    /// which takes a while, so keep the image. One that's made in `body` is traced again each time the view changes.
    ///
    /// - Parameters:
    ///   - image: The picture that the view shows.
    ///   - tracing: What counts as part of the picture. Unless you say otherwise, it's whatever isn't transparent.
    ///   - outset: How far text stays from the outline, however the view is scaled.
    ///   - side: Which sides of the picture text may use.
    ///   - flow: What text does when it meets the picture.
    ///   - isInverted: Turns the outline inside out, so that text runs only inside it.
    ///   - ignoresHoles: Whether text stays out of holes in the picture.
    ///   - minimumLineWidth: Gaps beside the picture narrower than this are left empty.
    public func textRunaround(outlineOf image: UIImage, tracing: ClippingPath = .alphaChannel(), outset: Edges = 12,
                              side: Runaround.Side = .both, flow: Runaround.Flow = .beside, isInverted: Bool = false,
                              ignoresHoles: Bool = true, minimumLineWidth: CGFloat = 24) -> some View {
        modifier(TextRunaround(outline: .picture(image, tracing), runaround: Runaround(
            .box, outset: outset, side: side, flow: flow, isInverted: isInverted, ignoresHoles: ignoresHoles,
            minimumLineWidth: minimumLineWidth)))
    }

    /// Makes the text of a ``TextFlow`` run around the text in this view, line by line.
    ///
    ///     Text("Time is but the stream I go a-fishing in.")
    ///         .font(.title.italic())
    ///         .multilineTextAlignment(.center)
    ///         .frame(width: 280)
    ///         .textRunaround(.lines, outset: 18)
    ///
    /// Each line counts from where its words start to where they end, however wide the view is, and between two of them there's
    /// no way through. That goes for every `Text` in the view, and for the text of a `TextFlow` in it, which is how to have a
    /// quote with balanced lines. Nothing else in the view is in the way, unless it has a runaround of its own. If there's no
    /// text in it at all, it's the view's box.
    ///
    /// So it is for a `TextField`, because SwiftUI doesn't say where the lines of that are. Put a `Text` with the same words
    /// behind it, aligned the same way, and it's the lines of that:
    ///
    ///     TextField("Quote", text: $quote, axis: .vertical)
    ///         .background(alignment: .center) { Text(quote.isEmpty ? "Quote" : quote).hidden() }
    ///
    /// Whatever turns or scales the text goes after this.
    ///
    /// - Parameters:
    ///   - lines: Says that it's the lines to follow, and not a shape.
    ///   - outset: How far text stays from the words, however the view is scaled.
    ///   - side: Which sides of the lines text may use.
    ///   - flow: What text does when it meets the lines.
    ///   - minimumLineWidth: Gaps beside the lines narrower than this are left empty.
    public func textRunaround(_ lines: TextLines, outset: Edges = 12, side: Runaround.Side = .both,
                              flow: Runaround.Flow = .beside, minimumLineWidth: CGFloat = 24) -> some View {
        environment(\.linesAreFollowed, true)
            .tellingWhereTextIs()
            .modifier(TextRunaround(outline: .lines([]), runaround: Runaround(
                .box, outset: outset, side: side, flow: flow, minimumLineWidth: minimumLineWidth)))
    }
}

private struct TextRunaround: ViewModifier, Animatable {
    private(set) var outline: TextFlowPart.Outline
    private(set) var runaround: Runaround
    @Environment(\.layoutDirection) private var layoutDirection

    func body(content: Content) -> some View {
        content.transformTextFlowParts { parts, anchors in
            let outline = if case .lines = outline { TextFlowPart.Outline.lines(parts.compactMap(\.text)) } else { outline }
            parts.append(TextFlowPart(role: .obstacle(outline, runaround, layoutDirection), anchors: anchors))
        }
    }

    /// A shape that changes in an animation has its text keep up with it, and with how far the text stays away.
    nonisolated var animatableData: AnimatablePair<AnyShape.AnimatableData, AnimatablePair<EdgeInsets.AnimatableData, CGFloat>> {
        get {
            let shape = if case .shape(let shape) = outline { shape.animatableData } else { AnyShape.AnimatableData.zero }
            let edges = runaround.outset
            let insets = EdgeInsets(top: edges.top, leading: edges.left, bottom: edges.bottom, trailing: edges.right)
            return AnimatablePair(shape, AnimatablePair(insets.animatableData, runaround.minimumLineWidth))
        }
        set {
            if case .shape(var shape) = outline {
                shape.animatableData = newValue.first
                outline = .shape(shape)
            }
            var insets = EdgeInsets()
            insets.animatableData = newValue.second.first
            runaround.outset = Edges(top: insets.top, left: insets.leading, bottom: insets.bottom, right: insets.trailing)
            runaround.minimumLineWidth = newValue.second.second
        }
    }
}
