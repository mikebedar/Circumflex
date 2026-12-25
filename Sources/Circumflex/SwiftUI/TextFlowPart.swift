import SwiftUI

/// What a ``TextFlow`` has to know about a view inside it: that it's a place for text, or that text runs around it.
///
/// Views send these up as a preference, with anchors that say where they ended up. The flow resolves the anchors against
/// itself while SwiftUI is still working out what to draw, so nothing is laid out twice.
struct TextFlowPart {
    enum Role {
        case frame(Frame, ownHeight: Anchor<[CGPoint]>)
        /// The view inside a frame that's as tall as the frame would be if nobody told it how tall to be. The frame takes it
        /// out again.
        case ownHeight
        case obstacle(Outline, Runaround, LayoutDirection)
        /// Text in a view that has the lines of its text followed, as the box that the words of each line are in. The view takes
        /// them into its outline.
        case text(lines: [CGRect])
    }

    /// A place for text, as the app describes it.
    struct Frame {
        let textFrame: PageItem.TextFrame
        /// The shape its text fills, or `nil` if that's its box.
        var shape: AnyShape?
        let order: Int
        let direction: LayoutDirection
        let memory: FrameMemory
        /// What the frame went by when it was laid out.
        let rule: FrameHeights.Rule
    }

    /// What text keeps clear of.
    enum Outline: Sendable {
        case box
        case shape(AnyShape)
        case picture(UIImage, ClippingPath)
        /// The lines of every text in the view, or its box if there are none.
        case lines([TextBlock])
    }

    /// The parts of a flow, from back to front, which is the order they're written in unless a `zIndex` says otherwise.
    struct Key: PreferenceKey {
        static let defaultValue: [TextFlowPart] = []
        static func reduce(value: inout [TextFlowPart], nextValue: () -> [TextFlowPart]) { value += nextValue() }
    }

    let role: Role
    /// Points in the view that tell where it is, how large it is and what's been done to it.
    let anchors: Anchor<[CGPoint]>

    /// The view's top left, top right and bottom left corners, and the points one to the right of the first and one below it.
    /// Anchors keep up with an animation. A `GeometryReader` gives the size a view is going to have as soon as it sets off.
    static let points = Anchor<[CGPoint]>.Source([
        .topLeading, .topTrailing, .bottomLeading, .point(CGPoint(x: 1, y: 0)), .point(CGPoint(x: 0, y: 1)),
    ])

    var isFrame: Bool { if case .frame = role { true } else { false } }
    var text: TextBlock? { if case .text(let lines) = role { TextBlock(lines: lines, anchors: anchors) } else { nil } }
}

extension TextFlowPart.Outline {
    /// The outline as it's drawn in the view, whose size is `size`. `nil` if it's a box that's still a box where it ended up.
    /// Where lines of text are is up to the texts.
    func path(in size: CGSize, _ direction: LayoutDirection, isSlanted: Bool, _ contours: ContourCache) -> CGPath? {
        let box = CGRect(origin: .zero, size: size)
        switch self {
        case .box, .lines:
            return isSlanted ? CGPath(rect: box, transform: nil) : nil
        case .shape(let shape):
            return shape.outline(in: size, direction)
        case .picture(let image, let tracing):
            let rect = PageItem.Picture(image).imageRect(in: size)
            var place = CGAffineTransform(a: rect.width, b: 0, c: 0, d: rect.height, tx: rect.minX, ty: rect.minY)
            return contours.outline(tracing, of: image).copy(using: &place)
        }
    }
}

extension AnyShape {
    /// The outline as it's drawn in a view of this size.
    func outline(in size: CGSize, _ direction: LayoutDirection) -> CGPath {
        let path = path(in: CGRect(origin: .zero, size: size)).cgPath
        guard layoutDirectionBehavior == .mirrors(in: direction) else { return path }
        var mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: size.width, ty: 0)
        return path.copy(using: &mirror) ?? path
    }
}

extension View {
    /// Tells the ``TextFlow`` around this view what it is and where.
    func textFlowPart(_ role: TextFlowPart.Role) -> some View {
        transformTextFlowParts { parts, anchors in parts.append(TextFlowPart(role: role, anchors: anchors)) }
    }

    /// Changes what the views inside this one tell the flow, with anchors that say where this one is.
    func transformTextFlowParts(_ change: @escaping (inout [TextFlowPart], Anchor<[CGPoint]>) -> Void) -> some View {
        modifier(ExactAnchors(change: change))
    }
}

/// Takes anchors as if the screen had pixels too small to matter.
///
/// SwiftUI shows everything on whole pixels, and that's where anchors are. A view can come out a pixel larger or smaller each
/// time all of its flow moves, and then lines would break in other places. A frame could also be a pixel narrower than it was
/// when it said how tall it has to be, and need another line.
private struct ExactAnchors: ViewModifier {
    let change: (inout [TextFlowPart], Anchor<[CGPoint]>) -> Void
    @Environment(\.displayScale) private var displayScale

    func body(content: Content) -> some View {
        content
            .environment(\.displayScale, displayScale)
            .transformAnchorPreference(key: TextFlowPart.Key.self, value: TextFlowPart.points, transform: change)
            .environment(\.displayScale, 0x1p24)
    }
}
