import SwiftUI
import Synchronization

/// A flow's text with nothing in its way. It's what frames go by when they have to say how tall they are before anybody knows
/// where the things in their way are going to be.
struct TextByItself: Sendable {
    let story: PageStory
    private let composer: Composer

    init(_ story: PageStory, _ composer: Composer) {
        self.story = story
        self.composer = composer
    }

    /// How tall frames have to be for all of the text, or for as much as goes in at all if they're too narrow for some of it.
    /// They're all as tall as each other.
    func height(in frames: [FrameShape]) -> CGFloat { composer.height(of: story, in: frames) }

    /// Sets the text to find out. It's kept from one text to the next, so that only what's different is set again. Layouts aren't
    /// always worked out on the main thread, hence the lock.
    final class Composer: Sendable {
        private struct State {
            let composer = StoryComposer()
            var story: PageStory?
            var heights: [[FrameShape]: CGFloat] = [:]
            /// The last height for each kind of frame, whatever the text and the widths were.
            var latest: [[PageItem.TextFrame]: CGFloat] = [:]
        }

        private let state = Mutex(State())

        func height(of story: PageStory, in frames: [FrameShape]) -> CGFloat {
            state.withLock { state in
                if !story.isSet(like: state.story) || state.heights.count > 100 { state.heights = [:] }
                state.story = story
                if let height = state.heights[frames] { return height }
                func flow(_ height: CGFloat) -> StoryFlow {
                    state.composer.compose(story, in: frames.map {
                        FlowFrame(id: "", size: CGSize(width: $0.width, height: height), textFrame: $0.textFrame, obstacles: [])
                    })
                }
                let kind = frames.map(\.textFrame), columns = kind.reduce(0) { $0 + $1.columns }
                let all = leastHeight(columns: columns, near: state.latest[kind]) { flow($0).foot() }
                // A letter that's wider than every column never goes in, and nor does anything after it.
                let rest = all == nil ? flow(longestColumn).oversetRange : nil
                let height = all ?? leastHeight(columns: columns) { flow($0).foot(leaving: rest) } ?? 0
                (state.heights[frames], state.latest[kind]) = (height, height)
                return height
            }
        }
    }
}

/// All that matters about a frame when it's to be found out how tall it has to be.
struct FrameShape: Hashable {
    let textFrame: PageItem.TextFrame
    let width: CGFloat

    init(_ textFrame: PageItem.TextFrame, width: CGFloat) {
        self.textFrame = textFrame
        // The flow finds out how wide a frame is to this precision.
        self.width = (width * 256).rounded() / 256
    }
}

private extension StoryFlow {
    /// How far down the text reaches in the frames, or `nil` if more of it is left over than has to be.
    func foot(leaving rest: NSRange? = nil) -> CGFloat? {
        oversetRange == rest ? frames.flatMap(\.lines).map(\.rect.maxY).max() ?? 0 : nil
    }
}

/// The strip that text is set on has no longer columns than this.
private let longestColumn: CGFloat = 500_000

/// The least height, in whole points, at which there's room for all of a text, or `nil` if no height is enough.
///
/// In one column that's as far down as the text reaches when there's no end to the column. With several, or in a shape that's
/// stretched along with the frame, it has to be tried, and as setting a long text again and again takes a while, that starts from
/// a good guess.
///
/// - Parameters:
///   - guess: The least height before whatever it was that changed.
///   - foot: How far down the text reaches in columns of a height, or `nil` if it doesn't all fit. In a shape, that's its foot.
func leastHeight(columns: Int, isShaped: Bool = false, near guess: CGFloat? = nil, foot: (CGFloat) -> CGFloat?) -> CGFloat? {
    /// Rounding can put the foot of a line a hair further down than it is, which the strip allows for.
    func whole(_ foot: CGFloat) -> CGFloat { min(max(0, foot - 0.01).rounded(.up), longestColumn) }

    var tooLow: CGFloat = -1, enough: CGFloat?, next: CGFloat, step: CGFloat = 16
    if columns > 1 || isShaped, let guess {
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
            let height = max(tooLow + 1, min(next, whole(foot))), wasJustBelow = enough == next + 1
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
