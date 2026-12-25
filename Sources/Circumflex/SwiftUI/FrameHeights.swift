import SwiftUI

/// How tall those frames of a flow are that nobody tells how tall to be. They're all as tall as each other, as columns are, and
/// no taller than it takes for all of the text to fit.
///
/// SwiftUI asks each of them by itself, before anybody knows where the things in the way of the text are going to be. So they go
/// by what came of it the last time, and it can take a few steps until they're right. All of those come before anything is drawn.
@Observable @MainActor
final class FrameHeights {
    /// What the frames go by when they're asked how tall they'd like to be.
    struct Rule: Hashable {
        /// The frames that share the text, in the order it fills them. One that isn't among them hasn't been laid out with them
        /// yet, and would like to have room for all of the text.
        var sharers: [Sharer] = []
        /// How much taller they are than if there was nothing but them and the text. It's what the things in the way make of it,
        /// or less than nothing if frames that are told how tall to be take some of the text. `nil` if there's no height at which
        /// it all fits. Then they're as tall as they'd be with nothing in the way, and some of it is left over.
        var extra: CGFloat? = 0
        /// How often there has been another rule.
        var version = 0

        /// How tall a frame would like to be if it was this wide.
        func height(of frame: FrameMemory, _ shape: FrameShape, for text: TextByItself) -> CGFloat {
            let id = ObjectIdentifier(frame)
            guard sharers.contains(where: { $0.id == id }) else { return text.height(in: [shape]) }
            return max(0, text.height(in: sharers.map { $0.id == id ? shape : $0.shape ?? shape }) + (extra ?? 0))
        }
    }

    struct Sharer: Hashable {
        /// The frame's ``FrameMemory``.
        let id: ObjectIdentifier
        /// `nil` if it's the only one, because the others are who it matters to.
        let shape: FrameShape?
    }

    /// What the frames need to have room for the text.
    struct Need: Hashable {
        /// What they went by when this was worked out.
        let rule: Rule
        let sharers: [Sharer]
        /// What SwiftUI makes of the heights that they ask for.
        var stretches = [Stretch()]
        /// Whether SwiftUI still has to hear what they'd like by this rule. A `List` first lays a row out as tall as it was.
        var isInterim = false
        /// How wide and how tall all the frames of the chain are.
        var widths: [CGFloat] = [], heights: [CGFloat] = []
        /// How tall those are that don't share the text.
        var told: [CGFloat] = []
        /// How tall they'd have to be if there was nothing but them and the text.
        let byThemselves: CGFloat
        /// How tall they have to be, with everything where it is now. `nil` if there's no height at which all the text fits.
        let height: CGFloat?
    }

    private(set) var rule = Rule()
    /// What they needed when they were last laid out.
    @ObservationIgnored private var last: Need?
    /// How often the rule has changed because of what the change before did to the text.
    @ObservationIgnored private var steps = 0
    /// How often the rule has changed since the app last had time for anything else.
    @ObservationIgnored private var stepsAtOnce = 0
    /// The frames that share the text, and what SwiftUI makes of the heights that they ask for.
    @ObservationIgnored private var group: (sharers: [ObjectIdentifier], stretches: [Stretch]) = ([], [])

    /// Makes the frames as tall as they have to be.
    ///
    /// That can take a few steps. A picture in the middle of a frame, or at its foot, moves as soon as the frame has another
    /// height, and then the text may need yet another. To come to an end with it, frames only ever grow after the first step
    /// unless they've turned out to be taller than they asked to be, so they can end up a little taller than they have to be. If
    /// they aren't tall enough after a dozen steps they never will be, because what's in the way grows with them. Two flows that
    /// keep moving each other's pictures are stopped as well.
    func meet(_ need: Need) {
        // There's already been another step since this was worked out, so there's something newer on its way.
        guard need.rule == rule else { return }
        let own = need.byThemselves + (rule.extra ?? 0)
        var isOther = need.sharers != rule.sharers, isNews = false
        if let last {
            // In a `List`, what comes of a step can take two layouts, or only one if a row stays as tall as it was. So it takes
            // more than another layout to tell that something else has happened.
            let isElse = last.told != need.told || last.byThemselves != need.byThemselves || last.heights == need.heights
            if last.rule != rule {
                steps += 1
            } else if last != need, !last.isInterim || (isElse && last.sharers.map(\.id) == need.sharers.map(\.id)) {
                steps = 0
            }
            // How wide the frames are has nothing to do with how tall they are, and nor has what's in them.
            if last.widths != need.widths || last.byThemselves != need.byThemselves { isOther = true }
            isNews = zip(last.stretches, need.stretches).contains { abs($0.height(for: own) - $1.height(for: own)) > 0.01 }
        }
        last = need

        var next = rule
        next.sharers = need.sharers
        if let height = need.height, steps < 12 || (own >= height && !isOther) {
            if own < height || isOther || steps == 0 || (isNews && steps < 5) { next.extra = height - need.byThemselves }
        } else {
            next.extra = nil
        }
        // To begin with, that's how tall a frame is that has all of the text to itself.
        if rule.sharers.isEmpty, next.sharers.count == 1, next.extra == 0 { return }
        // A frame that suddenly has another height may have been told to. Then it's the only one that won't be asked again.
        guard next != rule || (isNews && steps == 0), steps < 13, stepsAtOnce < 40 else { return }
        if stepsAtOnce == 0 { DispatchQueue.main.async { self.stepsAtOnce = 0 } }
        stepsAtOnce += 1
        next.version += 1
        rule = next
    }

    /// Finds out how tall the frames have to be, with everything where it is now.
    ///
    /// - Parameter set: Sets the text in frames that are this tall, and says where it goes column by column.
    /// - Returns: How tall every frame of the chain is with that, and what to ``meet(_:)`` for it. `nil` if they're all told.
    func fit(_ frames: [FlowPlaces.Frame], _ text: TextByItself, set: ([CGFloat]) -> StoryFlow) -> ([CGFloat], Need?) {
        let given = frames.map(\.height), rule = frames.map(\.part.rule).max { $0.version < $1.version } ?? Rule()
        let (sharers, isSettled) = sharers(among: frames, rule, text), isShared = sharers.count > 1
        if !isSettled { lookAgain(at: frames.filter { $0.ownHeight != nil }.map(\.part.memory), rule) }
        guard let first = sharers.first else { return (given, nil) }
        let ids = sharers.map { ObjectIdentifier(frames[$0].part.memory) }
        if ids != group.sharers { group = (ids, ids.map { _ in Stretch() }) }
        // What SwiftUI makes of their heights can be seen as soon as they've all asked for the same. A frame that's the only one
        // has no use for it.
        let own = sharers.map { frames[$0].ownHeight ?? 0 }, areSame = own.allSatisfy { abs($0 - own[0]) < 0.01 }
        if isShared, isSettled, areSame {
            for (number, index) in sharers.enumerated() { group.stretches[number].learn(from: own[0], to: given[index]) }
        }
        let stretches = group.stretches

        /// How tall every frame is if those that share the text ask for this height.
        func heights(for own: CGFloat) -> [CGFloat] {
            var heights = given
            for (index, stretch) in zip(sharers, stretches) { heights[index] = stretch.height(for: own) }
            return heights
        }
        /// How far down the text reaches in each of those, in the frame's own points, or `nil` if it doesn't all fit.
        func feet(for own: CGFloat) -> [CGFloat]? {
            let flow = set(heights(for: own))
            guard !flow.isOverset else { return nil }
            var columns = flow.frames[...], feet: [CGFloat] = []
            for (index, frame) in frames.enumerated() {
                defer { columns = columns.dropFirst(frame.part.textFrame.columns) }
                guard sharers.contains(index) else { continue }
                // A shape goes all the way down in its frame, and if the frame was lower the shape would be too.
                guard frame.part.shape == nil else { feet.append(heights(for: own)[index]); continue }
                let lines = columns.prefix(frame.part.textFrame.columns).flatMap(\.lines)
                feet.append((lines.map(\.rect.maxY).max() ?? 0) / frame.scale)
            }
            return feet
        }
        let columns = frames[first...].reduce(0) { $0 + $1.part.textFrame.columns }
        let shapes = sharers.map { FrameShape(frames[$0].part.textFrame, width: frames[$0].width) }
        let byThemselves = text.height(in: shapes)
        let isShaped = sharers.contains { frames[$0].part.shape != nil }
        var height = leastHeight(columns: columns, isShaped: isShaped, near: last?.height ?? byThemselves) { own in
            feet(for: own).map { zip(stretches, $0).map { $0.own(for: $1) }.max() ?? 0 }
        }
        // Next to something taller they'd be as tall if they asked for nothing. They still ask for what the text in them needs,
        // so that there's room for it when that isn't there any more.
        if isShared, let least = height, let foot = feet(for: least)?.max().map({ ($0 - 0.01).rounded(.up) }),
           foot > least, heights(for: foot) == heights(for: least) { height = foot }

        var result = given
        if let height, rule.extra != nil {
            // In frames that are as tall as they like, columns are as low as they can be, even before the frames have been laid
            // out again. If they don't all ask for the same yet, or for enough, it's known what they're going to be.
            let next = heights(for: height), areToChange = isShared && isSettled && (!areSame || own[0] < height)
            for (index, own) in zip(sharers, own) where areToChange || abs(given[index] - own) < 0.01 {
                result[index] = next[index]
            }
        }
        let isInterim = !isSettled && sharers.contains { frames[$0].part.memory.answer(at: frames[$0].width) != nil }
        return (result, Need(rule: rule, sharers: zip(ids, shapes).map { Sharer(id: $0, shape: isShared ? $1 : nil) },
                             stretches: stretches, isInterim: isInterim, widths: frames.map(\.width), heights: given,
                             told: frames.indices.filter { !sharers.contains($0) }.map { given[$0] },
                             byThemselves: byThemselves, height: height))
    }

    /// Which frames nobody tells how tall to be, and whether SwiftUI knows how tall they'd like to be.
    ///
    /// SwiftUI asks all of those again whenever that's something else, and it doesn't ask a frame that it has told since. In a
    /// `List` that can take it another layout, so as long as nobody has been asked at all, it's the same frames as before.
    private func sharers(among frames: [FlowPlaces.Frame], _ rule: Rule, _ text: TextByItself) -> ([Int], isSettled: Bool) {
        let asked = frames.indices.filter { frames[$0].ownHeight != nil }, areAsked = asked.map { index in
            let frame = frames[index], shape = FrameShape(frame.part.textFrame, width: frame.width)
            let answer = frame.part.memory.answer(at: frame.width)
            return answer?.version == rule.version && answer?.height == rule.height(of: frame.part.memory, shape, for: text)
        }
        let isSettled = areAsked.contains(true)
        if isSettled { for (index, isAsked) in zip(asked, areAsked) { frames[index].part.memory.isTold = !isAsked } }
        return (asked.filter { !frames[$0].part.memory.isTold }, isSettled)
    }

    /// Finds out whether SwiftUI has asked a frame since that used to be told, or hasn't asked one that used to be.
    ///
    /// When a row of a `List` turns out to be no taller or lower than before, it isn't laid out again after everything in it has
    /// been asked. A frame that has just been let go can be as tall as before by chance, and then nobody would notice.
    private func lookAgain(at frames: [FrameMemory], _ rule: Rule) {
        DispatchQueue.main.async { [self] in
            let areAsked = frames.map { $0.hasAnswered(by: rule) }
            guard self.rule == rule, steps < 12, areAsked.contains(true) else { return }
            let others = zip(frames, areAsked).filter { $0.isTold == $1 }
            guard !others.isEmpty else { return }
            for (frame, isAsked) in others { frame.isTold = !isAsked }
            self.rule.version += 1
        }
    }
}

/// What SwiftUI makes of the heights that a frame asks for.
///
/// In a row, everything is as tall as the tallest thing in it. So a frame can be taller than it would like to be, by as much as
/// there is above or below another one, or because of a picture that has its own height. A stack that has more room than it needs
/// divides it up, and a `frame(maxHeight:)` holds a frame back. Whatever it is, a frame that asks for less never gets more, it
/// doesn't lose more than it asked for less, and the lower it already is, the less it loses. So a few heights say a lot about
/// all the others.
struct Stretch: Hashable {
    /// What came of a few heights, the lowest first.
    private var seen: [Seen] = []

    private struct Seen: Hashable {
        let own: CGFloat
        let height: CGFloat
    }

    /// How tall the frame is if this is what it asks for. If that isn't known yet it's as low as it can be.
    func height(for own: CGFloat) -> CGFloat {
        let next = seen.firstIndex { $0.own >= own } ?? seen.count
        let low = next > 0 ? seen[next - 1] : Seen(own: 0, height: 0)
        let fromBelow = low.height + (next > 1 ? rise(from: next - 2, isAtMost: false) : 0) * (own - low.own)
        guard next < seen.count else { return next > 0 && isHeldBack(low) ? low.height : max(own, fromBelow) }
        let high = seen[next], isKnown = next + 1 < seen.count && !isHeldBack(seen[next + 1])
        let fromAbove = high.height - (isKnown ? rise(from: next, isAtMost: true) : 1) * (high.own - own)
        return own == high.own ? high.height : min(high.height, max(fromBelow, fromAbove))
    }

    /// The least it can ask for, in whole points, to be this tall. Rounding can make that a hair too much.
    func own(for height: CGFloat) -> CGFloat {
        var tooLow: CGFloat = -1, enough = max(height, (seen.last?.own ?? 0) + 1).rounded(.up)
        while enough - tooLow > 1 {
            let middle = ((enough + tooLow) / 2).rounded(.down)
            if self.height(for: middle) < height - 0.01 { tooLow = middle } else { enough = middle }
        }
        return enough
    }

    /// How much taller it gets with every point that it asks for, between what was seen there and the next.
    private func rise(from index: Int, isAtMost: Bool) -> CGFloat {
        let asked = seen[index + 1].own - seen[index].own, got = max(0, seen[index + 1].height - seen[index].height)
        // Rows of a list end on a whole pixel, so less than a point doesn't mean anything.
        let isNone = got < 1, isAll = abs(got - asked) < 1
        return isNone && isAll ? (isAtMost ? 1 : 0) : isNone ? 0 : isAll ? 1 : min(1, got / asked)
    }

    /// Takes in how tall it was when it asked for a height.
    mutating func learn(from own: CGFloat, to height: CGFloat) {
        let new = Seen(own: own, height: height)
        // It would have been as tall if it had only asked for that.
        if isHeldBack(new) { add(Seen(own: height, height: height)) }
        add(new)
    }

    /// What doesn't go with something new was different then, so it's forgotten.
    private mutating func add(_ new: Seen) {
        guard !seen.contains(new) else { return }
        seen.removeAll { $0.own == new.own && abs($0.height - new.height) < 1 }
        let agrees = seen.allSatisfy { old in
            let (low, high) = old.own < new.own ? (old, new) : (new, old), rise = high.height - low.height
            return low.own < high.own && rise > -1 && rise < high.own - low.own + 1
        }
        if !agrees { seen = [] }
        if seen.count == 8 { seen.remove(at: new.own - seen[0].own < seen[7].own - new.own ? 7 : 0) }
        seen.insert(new, at: seen.firstIndex { $0.own > new.own } ?? seen.count)
    }

    private func isHeldBack(_ seen: Seen) -> Bool { seen.height <= seen.own - 1 }
}
