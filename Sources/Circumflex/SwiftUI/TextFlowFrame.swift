import SwiftUI
import Synchronization

/// A place for the text of the ``TextFlow`` it's in.
///
/// It takes all the space it's offered. Where it isn't offered a height, as in a `ScrollView` or a `List`, it's as tall as its
/// text needs with everything that's in the way. Several frames like that share the text, as the columns of one do: they're all
/// as tall as each other, and no taller than it takes for all of it to fit. If you give some of them a height, with
/// `frame(height:)` for instance, those take what fits in them and the others share the rest.
///
/// A `List` can offer a row more than it asks for, on iOS 18 nearly always, and a frame takes that too. To keep it as tall as
/// its text, give the flow a `fixedSize(horizontal: false, vertical: true)`. When a `LazyVGrid` in a `List` would like to be
/// another height the list doesn't notice, whatever is in the grid, so have a `Grid` there.
///
/// Text fills the frames in the order they're written in, and each frame's columns in the direction the environment reads.
/// Number the frames to have it go another way. The frames all have to be there: in a `LazyVStack`, a `List` or a `TabView` with
/// pages, text skips those that haven't been loaded.
///
/// The text can fill any shape:
///
///     TextFlowFrame(shape: Circle())
///         .aspectRatio(1, contentMode: .fit)
///
/// A circle is never larger than its frame is wide, so there's an end to how much text fits in it. That's why it has a height
/// here even in a scroll view, and what's left over is up to you. An `Ellipse` can be as tall as its text needs.
public struct TextFlowFrame: View {
    private let columns: Int
    private let gutter: CGFloat
    private let shape: AnyShape?
    private let order: Int
    @State private var memory = FrameMemory()
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.textByItself) private var text
    @Environment(\.frameHeights) private var heights

    /// - Parameters:
    ///   - columns: How many columns the frame is divided into, from 1 to 100.
    ///   - gutter: The space between columns.
    ///   - shape: The shape that the text fills, drawn in the frame's box. The columns are cut out of it.
    ///   - order: Where the frame comes in the chain. Lower numbers are filled first, and frames with the same number in the
    ///     order they're written in. A `zIndex` changes that order, so number the frames if you give one of them a `zIndex`.
    public init(columns: Int = 1, gutter: CGFloat = 14, shape: some Shape = Rectangle(), order: Int = 0) {
        self.columns = columns
        self.gutter = gutter
        self.shape = shape is Rectangle ? nil : AnyShape(shape)
        self.order = order
    }

    public var body: some View {
        let textFrame = PageItem.TextFrame(columns: columns, gutter: gutter), rule = heights?.rule ?? FrameHeights.Rule()
        FrameLayout(textFrame: textFrame, text: text, rule: rule, memory: memory) { Color.clear.textFlowPart(.ownHeight) }
            .modifier(FrameReport(frame: TextFlowPart.Frame(
                textFrame: textFrame, shape: shape, order: order, direction: layoutDirection, memory: memory, rule: rule)))
            .contentShape(memory.touches)
    }
}

/// Tells the flow about a frame.
private struct FrameReport: ViewModifier, Animatable {
    private(set) var frame: TextFlowPart.Frame

    func body(content: Content) -> some View {
        content.transformTextFlowParts { parts, anchors in
            guard let ownHeight = parts.popLast()?.anchors else { return }
            parts.append(TextFlowPart(role: .frame(frame, ownHeight: ownHeight), anchors: anchors))
        }
    }

    /// A shape that changes in an animation has the text in it keep up.
    nonisolated var animatableData: AnyShape.AnimatableData {
        get { frame.shape?.animatableData ?? .zero }
        set { frame.shape?.animatableData = newValue }
    }
}

/// Takes all the space it's offered, as a color does. Where it isn't offered a height, it's as tall as its text needs.
///
/// The one view in it can't be seen. It's as tall as that would be, and it's a point wide if the frame has ever been asked, so
/// that the flow knows. SwiftUI also tells a frame the height it asked for as if it were any other, and it's only from this that
/// the two can be told apart. Being a view, it keeps up with the frame when that's animated.
private struct FrameLayout: Layout {
    let textFrame: PageItem.TextFrame
    let text: TextByItself?
    let rule: FrameHeights.Rule
    /// A `List` asks once, and then not again until the row would be another height, so the frame remembers that it was asked.
    let memory: FrameMemory

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard proposal.height == nil, let width = proposal.width, width.isFinite, let ownHeight = ownHeight(width) else {
            return proposal.replacingUnspecifiedDimensions()
        }
        memory.answer(ownHeight, at: width, by: rule)
        // Things that have no height are never looked at again in a lazy stack, whatever becomes of them. This is too little to
        // be seen.
        return CGSize(width: width, height: max(ownHeight, 0x1p-10))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let height = memory.hasBeenAsked ? ownHeight(bounds.width) : nil
        // SwiftUI stops an app that puts a view nowhere, though it doesn't mind a frame that has been moved there.
        let origin = bounds.origin.x.isFinite && bounds.origin.y.isFinite ? bounds.origin : .zero
        for view in subviews {
            view.place(at: origin, proposal: ProposedViewSize(width: height == nil ? 0 : 1, height: height ?? 0))
        }
    }

    private func ownHeight(_ width: CGFloat) -> CGFloat? {
        text.map { rule.height(of: memory, FrameShape(textFrame, width: width), for: $0) }
    }
}

/// What a frame remembers from one layout to the next.
@MainActor
final class FrameMemory {
    /// Where the frame takes touches.
    let touches = TouchArea()
    /// Whether it's told how tall to be, though there was a time when it wasn't.
    var isTold = false
    /// What it said when it was asked how tall it would like to be, for the last few widths. Layouts aren't always worked out on
    /// the main thread.
    private nonisolated let answers = Mutex<[Answer]>([])

    struct Answer: Sendable {
        let width: CGFloat
        let height: CGFloat
        /// Which rule it went by.
        let version: Int
    }

    /// Whether anybody has ever asked the frame how tall it would like to be.
    nonisolated var hasBeenAsked: Bool { answers.withLock { !$0.isEmpty } }

    /// What it said the last time it was asked with this width.
    nonisolated func answer(at width: CGFloat) -> Answer? {
        answers.withLock { $0.last { abs($0.width - width) < 0.01 } }
    }

    nonisolated func hasAnswered(by rule: FrameHeights.Rule) -> Bool {
        answers.withLock { $0.contains { $0.version == rule.version } }
    }

    nonisolated func answer(_ height: CGFloat, at width: CGFloat, by rule: FrameHeights.Rule) {
        answers.withLock { answers in
            answers.removeAll { abs($0.width - width) < 0.01 }
            if answers.count == 8 { answers.removeFirst() }
            answers.append(Answer(width: width, height: height, version: rule.version))
        }
    }
}

/// Where a frame takes touches, so that a tap on the text counts for whatever the text is part of: everywhere but where there's
/// something text runs around. That may be behind the frame, and it has a right to its own.
struct TouchArea: Shape {
    private let holes = Holes()

    /// SwiftUI asks for this when there's a touch, so it always knows where things are by then.
    func path(in rect: CGRect) -> Path { holes.paths.withLock { $0 }.reduce(Path(rect)) { $0.subtracting($1) } }

    /// Leaves out what's inside these, which are in the frame's own coordinates.
    func leaveOut(_ paths: [Path]) { holes.paths.withLock { $0 = paths } }

    private final class Holes: Sendable {
        let paths = Mutex<[Path]>([])
    }
}

extension EnvironmentValues {
    /// The text of the flow that a frame is in, or `nil` if it isn't in one.
    @Entry var textByItself: TextByItself?
    /// How tall the frames of that flow are if nobody tells them.
    @Entry var frameHeights: FrameHeights?
}
