import SwiftUI
import Synchronization

/// A place for the text of the ``TextFlow`` it's in.
///
/// It takes all the space it's offered. Where it isn't offered a height, as in a `ScrollView` or a `List`, it's as tall as its
/// text needs with everything that's in the way, and with several columns that's the least height at which it all fits.
///
/// A `List` can offer a row more than it asks for, on iOS 18 nearly always, and a frame takes that too. To keep it as tall as
/// its text, give the flow a `fixedSize(horizontal: false, vertical: true)`.
///
/// Text fills the frames in the order they're written in, and each frame's columns in the direction the environment reads.
/// Number the frames to have it go another way. A frame that isn't offered a height takes all the text that's left, so in a
/// chain of frames every one but the last needs one, from `frame(height:)` for instance. The frames all have to be there, too: in
/// a `LazyVStack`, a `List` or a `TabView` with pages, text skips those that haven't been loaded.
public struct TextFlowFrame: View {
    private let columns: Int
    private let gutter: CGFloat
    private let order: Int
    @State private var memory = FrameMemory()
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.textByItself) private var text

    /// - Parameters:
    ///   - columns: How many columns the frame is divided into, from 1 to 100.
    ///   - gutter: The space between columns.
    ///   - order: Where the frame comes in the chain. Lower numbers are filled first, and frames with the same number in the
    ///     order they're written in. A `zIndex` changes that order, so number the frames if you give one of them a `zIndex`.
    public init(columns: Int = 1, gutter: CGFloat = 14, order: Int = 0) {
        self.columns = columns
        self.gutter = gutter
        self.order = order
    }

    public var body: some View {
        let textFrame = TextFrame(columns: columns, gutter: gutter), extra = memory.extra
        let frame = TextFlowPart.Frame(textFrame: textFrame, order: order, direction: layoutDirection, memory: memory,
                                       extra: extra)
        FrameLayout(textFrame: textFrame, text: text, extra: extra ?? 0) { Color.clear.textFlowPart(.ownHeight) }
            .transformTextFlowParts { parts, anchors in
                guard let ownHeight = parts.popLast()?.anchors else { return }
                parts.append(TextFlowPart(role: .frame(frame, ownHeight: ownHeight), anchors: anchors))
            }
            .contentShape(memory.touches)
    }
}

/// Takes all the space it's offered, as a color does. Where it isn't offered a height, it's as tall as its text needs.
///
/// The one view in it can't be seen. It's as tall as that would be, and it's a point wide if the frame has ever been asked, so
/// that the flow knows. SwiftUI also tells a frame the height it asked for as if it were any other, and it's only from this that
/// the two can be told apart. Being a view, it keeps up with the frame when that's animated.
private struct FrameLayout: Layout {
    let textFrame: TextFrame
    let text: TextByItself?
    let extra: CGFloat

    func makeCache(subviews: Subviews) -> Bool { false }

    /// A `List` asks once and never again, so this is kept.
    func updateCache(_ hasBeenAsked: inout Bool, subviews: Subviews) {}

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache hasBeenAsked: inout Bool) -> CGSize {
        guard proposal.height == nil, let width = proposal.width, width.isFinite, let ownHeight = ownHeight(width) else {
            return proposal.replacingUnspecifiedDimensions()
        }
        hasBeenAsked = true
        return CGSize(width: width, height: ownHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache hasBeenAsked: inout Bool) {
        let height = hasBeenAsked ? ownHeight(bounds.width) : nil
        // SwiftUI stops an app that puts a view nowhere, though it doesn't mind a frame that has been moved there.
        let origin = bounds.origin.x.isFinite && bounds.origin.y.isFinite ? bounds.origin : .zero
        for view in subviews {
            view.place(at: origin, proposal: ProposedViewSize(width: height == nil ? 0 : 1, height: height ?? 0))
        }
    }

    private func ownHeight(_ width: CGFloat) -> CGFloat? { text.map { max(0, $0.height(in: textFrame, width: width) + extra) } }
}

/// What a frame needs to have room for its text.
struct FrameNeed: Hashable {
    /// What the frame's ``FrameMemory/extra`` was when this was worked out.
    let extra: CGFloat?
    /// How tall its text would be by itself.
    let byItself: CGFloat
    /// How tall the frame has to be, with everything where it is now. `nil` if there's no height at which all the text fits.
    let height: CGFloat?
}

/// What a frame remembers from one layout to the next.
@Observable @MainActor
final class FrameMemory {
    /// How much taller than its text by itself the frame is, if it isn't told how tall to be. It's what the things in the way
    /// make of it, or less than nothing if frames before it take some of the text. `nil` if there's no height at which it all
    /// fits. Then the frame is as tall as its text would be by itself, and some of it is left over.
    private(set) var extra: CGFloat? = 0
    /// Where the frame takes touches.
    @ObservationIgnored let touches = TouchArea()
    /// What it needed when it was last laid out.
    @ObservationIgnored private(set) var last: FrameNeed?
    /// How often its height has changed because of what the change before did to its text.
    @ObservationIgnored private var steps = 0
    /// How often its height has changed since the app last had time for anything else.
    @ObservationIgnored private var stepsAtOnce = 0

    /// Makes the frame as tall as it has to be.
    ///
    /// That can take a few steps. A picture in the middle of a frame, or at its foot, moves as soon as the frame has another
    /// height, and then the text may need yet another. To come to an end with it, the frame only ever grows after the first
    /// step, so it can end up a little taller than it has to be. If it isn't tall enough after a dozen steps it never will be,
    /// because what's in the way grows with it. Two flows that keep moving each other's pictures are stopped as well.
    func meet(_ need: FrameNeed) {
        // There's already been another step since this was worked out, so there's something newer on its way.
        guard need.extra == extra else { return }
        if let last, last.extra != extra { steps += 1 } else if need != last { steps = 0 }
        last = need

        var next: CGFloat?
        if let height = need.height {
            let isTooLow = height > need.byItself + (extra ?? 0)
            next = steps == 0 || (isTooLow && steps < 12) ? height - need.byItself : isTooLow ? nil : extra
        }
        guard next != extra, stepsAtOnce < 40 else { return }
        if stepsAtOnce == 0 { DispatchQueue.main.async { self.stepsAtOnce = 0 } }
        stepsAtOnce += 1
        extra = next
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
}

/// A flow's text with nothing in its way. It's what a frame goes by when it has to say how tall it is before anybody knows where
/// the things in its way are going to be.
struct TextByItself: Sendable {
    let story: Story
    private let composer: Composer

    init(_ story: Story, _ composer: Composer) {
        self.story = story
        self.composer = composer
    }

    /// How tall a frame has to be for all of the text, or for as much as goes in at all if it's too narrow for some of it.
    func height(in textFrame: TextFrame, width: CGFloat) -> CGFloat {
        // The flow finds out how wide the frame is to this precision.
        composer.height(of: story, in: textFrame, width: (width * 256).rounded() / 256)
    }

    /// Sets the text to find out. It's kept from one text to the next, so that only what's different is set again. Layouts aren't
    /// always worked out on the main thread, hence the lock.
    final class Composer: Sendable {
        private struct Shape: Hashable {
            let textFrame: TextFrame
            let width: CGFloat
        }

        private struct State {
            let composer = StoryComposer()
            var story: Story?
            var heights: [Shape: CGFloat] = [:]
            /// The last height for each kind of frame, whatever the text and the width were.
            var latest: [TextFrame: CGFloat] = [:]
        }

        private let state = Mutex(State())

        func height(of story: Story, in textFrame: TextFrame, width: CGFloat) -> CGFloat {
            state.withLock { state in
                if !story.isSet(like: state.story) || state.heights.count > 100 { state.heights = [:] }
                state.story = story
                let shape = Shape(textFrame: textFrame, width: width)
                if let height = state.heights[shape] { return height }
                func flow(_ height: CGFloat) -> StoryFlow {
                    let size = CGSize(width: width, height: height)
                    return state.composer.compose(story, in: [FlowFrame(id: "", size: size, textFrame: textFrame, obstacles: [])])
                }
                let all = leastHeight(columns: textFrame.columns, near: state.latest[textFrame]) { flow($0).foot() }
                // A letter that's wider than the column never goes in, and nor does anything after it.
                let rest = all == nil ? flow(longestColumn).oversetRange : nil
                let height = all ?? leastHeight(columns: textFrame.columns) { flow($0).foot(leaving: rest) } ?? 0
                (state.heights[shape], state.latest[textFrame]) = (height, height)
                return height
            }
        }
    }
}

extension StoryFlow {
    /// How far down the text reaches in the last frames of the chain, or `nil` if more of it is left over than has to be.
    func foot(inLast count: Int = 1, leaving rest: NSRange? = nil) -> CGFloat? {
        oversetRange == rest ? frames.suffix(count).flatMap(\.lines).map(\.rect.maxY).max() ?? 0 : nil
    }
}

/// The strip that text is set on has no longer columns than this.
private let longestColumn: CGFloat = 500_000

/// The least height, in whole points, at which there's room for all of a text, or `nil` if no height is enough.
///
/// In one column that's as far down as the text reaches when there's no end to the column. With several it has to be tried, and
/// as setting a long text again and again takes a while, that starts from a good guess.
///
/// - Parameters:
///   - guess: The least height before whatever it was that changed.
///   - foot: How far down the text reaches in columns of a height, or `nil` if it doesn't all fit.
func leastHeight(columns: Int, near guess: CGFloat? = nil, foot: (CGFloat) -> CGFloat?) -> CGFloat? {
    /// Rounding can put the foot of a line a hair further down than it is, which the strip allows for.
    func whole(_ foot: CGFloat) -> CGFloat { min(max(0, foot - 0.01).rounded(.up), longestColumn) }

    var tooLow: CGFloat = -1, enough: CGFloat?, next: CGFloat, step: CGFloat = 16
    if columns > 1, let guess {
        // It's most often the same again. Then the point that's too low comes first, and the text is left as it's going to be.
        (next, step) = (max(0, guess - 1), 1)
    } else {
        guard let foot = foot(longestColumn) else { return nil }
        next = (whole(foot) / CGFloat(columns)).rounded(.up)
        if columns == 1 { tooLow = next - 1 }
    }
    while true {
        if let foot = foot(next) {
            // No column has anything in it further down than this, so nothing changes until the frame is lower still.
            let height = min(next, whole(foot)), wasJustBelow = enough == next + 1
            guard height - tooLow > 1 else { return height }
            enough = height
            next = wasJustBelow ? max(height - step, ((height + tooLow) / 2).rounded(.down)) : height - 1
        } else {
            tooLow = next
            if let enough {
                guard enough - tooLow > 1 else { return enough }
                next = max(enough - step, ((enough + tooLow) / 2).rounded(.down))
            } else {
                guard next < longestColumn else { return nil }
                next = min(next + step, longestColumn)
            }
        }
        step = max(16, step * 4)
    }
}
