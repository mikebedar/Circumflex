import CoreGraphics

/// Slides the lines of a text aside for something that goes through it (``Runaround/Behavior/slideAside``).
///
/// This comes after everything else. The planner and TextKit never hear of such a thing, so no line breaks anywhere else because
/// of it, and a page without one is set as if there were no such thing as this.
///
/// A line stays in one piece and slides until it's clear. The lines above and below come along part of the way, so something that
/// goes by sends a wave through the text, and no line sets off all at once. Where there isn't enough room to slide, a line gets
/// smaller, and again those near it do a little of the same.
struct LineSlider {
    /// What goes through a text frame, in the frame's own coordinates.
    let things: [Obstacle]
    /// The frame, with what its text was set around.
    let frame: FlowFrame

    /// How far above and below others lines come along, in heights of a line: with one that slides, and with one that gets smaller.
    private static let reach: (sliding: CGFloat, shrinking: CGFloat) = (3, 2.5)
    /// The tallest that a line counts as for that. In large type everything would come along otherwise, from the first line to the
    /// last.
    private static let tallest: CGFloat = 34
    /// The smallest that a line gets. If there's still too little room for it, some of it stays behind the thing, because a line
    /// never leaves its column.
    private static let least: CGFloat = 0.5

    /// How far above or below a line something can be and still move it.
    static let farthest = reach.sliding * tallest

    /// How much of the way something comes along that's this far from what goes all of it.
    private static func share(at distance: CGFloat, reach: CGFloat) -> CGFloat {
        distance < reach ? (1 + cos(.pi * max(0, distance) / reach)) / 2 : 0
    }

    func callAsFunction(_ column: ColumnFlow) -> ColumnFlow {
        let outlines = things.compactMap { Outline($0, in: column.rect) }
        let heights = column.lines.compactMap(\.words?.height).sorted()
        guard !outlines.isEmpty, !heights.isEmpty else { return column }
        let height = min(Self.tallest, heights[heights.count / 2])
        var places = column.lines.map {
            place(for: $0.words ?? .zero, among: outlines, in: column.rect, reach: height * Self.reach.sliding)
        }
        let small = places.filter { $0.scale < 1 }
        for index in places.indices {
            let place = places[index]
            let scale = small.reduce(place.scale) { scale, other in
                let distance = abs(other.box.midY - place.box.midY)
                return min(scale, 1 - (1 - other.scale) * Self.share(at: distance, reach: height * Self.reach.shrinking))
            }
            // Anything less is a rounding error.
            places[index].scale = scale < 0.999999 ? scale : 1
        }
        return ColumnFlow(rect: column.rect, lines: zip(column.lines, places).map { line, place in
            place.isAsBefore ? line : line.squeezed(by: place.scale, from: place.start)
        })
    }

    private func place(for words: CGRect, among outlines: [Outline], in column: CGRect, reach: CGFloat) -> Place {
        guard words.width > 0 else { return Place(words, lean: 0) }
        // The room there is between what the line was set around, which is found just as it was then.
        let top = words.minY + GalleyStrip.tolerance, bottom = words.maxY - GalleyStrip.tolerance
        let measure = Span(column.minX, column.maxX)
        let gaps = frame.obstacles.flatMap { $0.blocked(from: top, to: bottom, in: column) }.gaps(in: measure)
        let gap = gaps.first { $0.start < words.midX && $0.end > words.midX } ?? measure
        // All that's free there, but for what the words slide aside for.
        let free = Span(min(gap.start, words.minX), max(gap.end, words.maxX)), spare = free.width - words.width
        func push(from x: CGFloat, in room: Span, toTheRight: Bool, reach: CGFloat) -> CGFloat {
            outlines.filter { $0.sendsRight == toTheRight }.map { $0.push(from: x, on: words, in: room, reach: reach) }.max() ?? 0
        }

        var lean: CGFloat = 0
        if spare > 0.5 {
            lean = (words.minX - free.start) / spare
        } else {
            // Justified text is flush on both sides, and stays so on the one that nothing in the column pushes lines away from.
            // That has to be clear from further away than anything moves them.
            let right = push(from: measure.start, in: measure, toTheRight: true, reach: reach * 4)
            let left = push(from: measure.end, in: measure, toTheRight: false, reach: reach * 4)
            if right > 0 { lean = right / (right + left) }
        }

        // What sends them to the left goes first, and what sends them to the right finds them there. So if there's something on
        // either side, neither makes them jump when it comes near.
        var place = Place(words, lean: lean).mirrored
        place.slide(by: push(from: words.maxX, in: free, toTheRight: false, reach: reach), upTo: -free.start)
        place = place.mirrored
        let end = max(place.room.end, free.end - push(from: free.end, in: free, toTheRight: false, reach: reach))
        place.slide(by: push(from: place.start, in: free, toTheRight: true, reach: reach), upTo: end)
        return place
    }

    /// Where the words of a line go.
    private struct Place {
        /// Where they are with nothing in the way.
        let box: CGRect
        /// The same from left to right.
        private var words: Span
        /// Where there's room for them now, up to as much as they took.
        private(set) var room: Span
        /// How much smaller they are.
        var scale: CGFloat = 1
        /// Where they are in their room if they don't fill it, from 0 at its start to 1 at its end. It's where they were in the
        /// column, so text that's flush with an edge of that stays flush with it, unless it's pushed away from there.
        private var lean: CGFloat

        init(_ box: CGRect, lean: CGFloat) {
            (self.box, self.lean) = (box, lean)
            words = Span(box.minX, box.maxX)
            room = words
        }

        var start: CGFloat { room.start + (room.width - words.width * scale) * lean }
        var isAsBefore: Bool { scale == 1 && room == words }

        /// The same in a mirror, where what's to the left is to the right. Nothing gets lost by going there and back.
        var mirrored: Place {
            var place = self
            place.words = Span(-words.end, -words.start)
            place.room = Span(-room.end, -room.start)
            place.lean = 1 - lean
            return place
        }

        /// Sends them to the right by some distance, but no further than to `end`. They get smaller where that's too near.
        mutating func slide(by push: CGFloat, upTo end: CGFloat) {
            guard push > 0 else { return }
            let start = start, width = words.width * scale
            let fit = Self.scale(for: (end - start - push) / width, ease: 0.08 * min(1, push / box.height))
            scale = max(LineSlider.least, scale * fit)
            let first = min(start + push, end - words.width * scale)
            room = Span(first, min(end, first + width))
        }

        /// How much smaller something gets if there's room for this much of it. It begins shortly before it has to, so that it
        /// doesn't come to a stop with a jolt.
        private static func scale(for room: CGFloat, ease: CGFloat) -> CGFloat {
            if room >= 1 + ease { return 1 }
            if room <= 1 - ease { return room }
            return 1 - (1 + ease - room) * (1 + ease - room) / (4 * ease)
        }
    }

    /// How far a thing comes into a column at each height.
    private struct Outline {
        /// Whether lines go to the right of it.
        let sendsRight: Bool
        private let top: CGFloat, bottom: CGFloat
        /// The parts of the column that it takes, from top to bottom.
        private var slices: [(top: CGFloat, bottom: CGFloat, span: Span)] = []

        /// `nil` if it doesn't come into the column at all.
        init?(_ thing: Obstacle, in column: CGRect) {
            guard thing.right > column.minX, thing.left < column.maxX else { return nil }
            sendsRight = thing.openSide(in: column) == .right
            (top, bottom) = (thing.top, thing.bottom)
            let count = min(128, max(32, Int((bottom - top) / 4))), height = (bottom - top) / CGFloat(count)
            for index in 0..<count {
                let top = top + CGFloat(index) * height, spans = thing.covered(from: top, to: top + height, in: column)
                guard let first = spans.first, let last = spans.last else { continue }
                slices.append((top, top + height, Span(first.start, last.end)))
            }
        }

        /// How far it pushes the end of some words that's at `x`. What's beside them pushes them all the way, and what's above or
        /// below less the further it is.
        func push(from x: CGFloat, on words: CGRect, in room: Span, reach: CGFloat) -> CGFloat {
            guard words.minY - bottom < reach, top - words.maxY < reach else { return 0 }
            return slices.reduce(0) { most, slice in
                let push = sendsRight ? slice.span.end - x : x - slice.span.start
                guard push > most, slice.span.start < room.end, slice.span.end > room.start else { return most }
                let distance = max(words.minY - slice.bottom, slice.top - words.maxY)
                return max(most, push * LineSlider.share(at: distance, reach: reach))
            }
        }
    }
}

extension StoryFlow {
    /// The same lines, out of the way of what goes through each of the frames.
    func slidAside(for things: [[Obstacle]], in frames: [FlowFrame]) -> StoryFlow {
        guard things.contains(where: { !$0.isEmpty }) else { return self }
        let slid = zip(self.frames, zip(things, frames)).map { flow, place in
            let slide = LineSlider(things: place.0, frame: place.1)
            return place.0.isEmpty ? flow : FrameFlow(id: flow.id, columns: flow.columns.map { slide($0) })
        }
        return StoryFlow(id: id, frames: slid, oversetRange: oversetRange, text: text)
    }
}

private extension LineFlow {
    /// The same line with all of it this much narrower, and its words starting at `x`. Its letters get less narrow than that and
    /// smaller instead, because they'd soon look pinched.
    func squeezed(by scale: CGFloat, from x: CGFloat) -> LineFlow {
        guard let words else { return self }
        var line = self
        line.squeeze = CGSize(width: scale, height: pow(scale, 0.6))
        line.rect = CGRect(x: x - (words.minX - rect.minX) * scale, y: rect.minY, width: rect.width * scale, height: rect.height)
        line.words = CGRect(x: x, y: words.minY, width: words.width * scale, height: words.height)
        // Its middle stays at the height it was.
        line.baseline -= (1 - line.squeeze.height) * 0.35 * (baseline - rect.minY)
        return line
    }
}
