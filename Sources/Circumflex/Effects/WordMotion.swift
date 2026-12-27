import SwiftUI

/// How the words of a column get from where they were to where they are, when the text or its layout has changed.
///
/// Nothing is laid out for this. The text is where it belongs at once, and only what there is to see of it takes its time: words
/// that are somewhere else now travel there, new ones fade in, and those that are gone fade out.
///
/// When something moves through the text, or its column gets another size little by little, there's one change right after another.
/// Lines that have the same words on them as before keep up with that. If they traveled, they'd always be late.
struct WordMotion {
    /// What words travel by.
    struct Style: Equatable {
        let spring: Spring
        /// Whether words fade in where they belong instead, for people who'd rather not have things move on the screen.
        let onlyFades: Bool

        /// `nil` if everything is where it belongs at once: without a spring, or with one that takes no time at all or forever.
        init?(_ spring: Spring? = .smooth, onlyFades: Bool = false) {
            guard let spring, (0.001...1e6).contains(spring.duration) else { return nil }
            // One that bounces more than that, or creeps more, hardly ever comes to rest.
            let bounce = max(-0.8, min(0.9, spring.bounce))
            self.spring = bounce == spring.bounce ? spring : Spring(duration: spring.duration, bounce: bounce)
            self.onlyFades = onlyFades
        }

        /// How long it takes to fade in and out.
        fileprivate var fading: (in: TimeInterval, out: TimeInterval) { (spring.duration * 0.7, spring.duration * 0.4) }
    }

    /// A part of a line that's drawn by itself, because it isn't where it belongs yet, or isn't all there.
    struct Piece {
        let line: LineFlow
        fileprivate(set) var parts: [CGRect]
        fileprivate let anchor: CGPoint
        fileprivate let way: Way?
        fileprivate let fade: Fade?
        /// All the places that it's drawn at.
        fileprivate(set) var bounds = CGRect.null
    }

    /// How something is drawn at a moment.
    struct Look {
        var transform = CGAffineTransform.identity
        var opacity = 1.0
    }

    let style: Style
    /// The lines that are where they belong, and those that aren't or have something on them that isn't.
    private(set) var resting: [LineFlow] = [], moving: [LineFlow] = []
    /// What's drawn in place of those that aren't.
    private(set) var pieces: [Piece] = []
    /// When everything is where it belongs.
    private(set) var end: TimeInterval = 0
    /// All the places that the pieces are drawn at until then.
    private(set) var bounds = CGRect.null
    /// The text as the app has it. How large it's set can be another matter.
    private let text: NSAttributedString
    /// When it changed.
    private var start = -TimeInterval.infinity
    private var rows: [Row] = []
    /// What isn't there any more.
    private var gone: [Piece] = []

    /// A line, and what's on it if any of that is on its way or hasn't been there for long.
    fileprivate struct Row {
        let line: LineFlow
        var bits: [Bit]?
    }

    /// Something that gets where it belongs in one piece: a word, or some letters that were somewhere else than the rest or are
    /// new.
    fileprivate struct Bit {
        let snippet: Snippet
        var way: Way?
        /// When it came, if that hasn't been long.
        var arrival: TimeInterval?
    }

    /// How something gets to where it belongs.
    fileprivate struct Way {
        /// How far from there it was when it set out: across, down, and how much wider and taller than it is.
        var offset: SIMD4<Double>
        /// How fast that was changing.
        var speed: SIMD4<Double>
        var start: TimeInterval
    }

    fileprivate enum Fade: Equatable {
        case into(since: TimeInterval)
        case out(since: TimeInterval, from: Double)
    }

    /// A text that has always been there.
    init(_ lines: [LineFlow], of text: NSAttributedString, _ style: Style) {
        (self.text, self.style, resting) = (text, style, lines)
        rows = lines.map { Row(line: $0) }
    }

    /// Whether these are the lines it's about, so that there's nothing new.
    func shows(_ lines: [LineFlow], of text: NSAttributedString, _ style: Style) -> Bool {
        text === self.text && style == self.style && lines.count == rows.count
            && zip(lines, rows).allSatisfy { $0.isSame(as: $1.line) }
    }

    /// Whether it's the same change of the same text.
    func isSame(as motion: WordMotion) -> Bool { start == motion.start && text === motion.text && style == motion.style }

    /// The lines that are drawn as they are at a moment.
    func still(at time: TimeInterval) -> [LineFlow] { time < end ? resting : rows.map(\.line) }

    /// The same column after something has changed.
    func changed(to lines: [LineFlow], of text: NSAttributedString, at time: TimeInterval, _ style: Style,
                 _ finder: WordFinder) -> WordMotion {
        var next = WordMotion([], of: text, style)
        (next.start, next.gone) = (time, gone.filter { !isOver($0.fade, at: time) })
        let edit = TextEdit(from: self.text.string as NSString, to: text.string as NSString)
        let isSameText = text === self.text, isSoon = time - start < 0.1
        let places = Dictionary(rows.indices.map { (rows[$0].line.range.location, $0) }) { first, _ in first }
        let kept = lines.map { line -> Int? in
            guard let index = edit.origin(of: line.range).flatMap({ places[$0.location] }) else { return nil }
            let old = rows[index].line
            guard old.hasSameWords(as: line) else { return nil }
            return old.isInPlace(of: line) || isSoon && old.isNear(line, isSameText) ? index : nil
        }

        let others = Set(rows.indices).subtracting(kept.compactMap(\.self)).sorted()
        var before = Before(others.flatMap { index in
            bits(on: rows[index], at: time, finder) ?? finder.snippets(of: rows[index].line).map { Bit(snippet: $0) }
        })
        var last: Bit?
        for (line, index) in zip(lines, kept) {
            var bits: [Bit]?
            if let index {
                // Whatever is on its way there still is.
                bits = self.bits(on: rows[index], at: time, finder)?.map { bit in
                    Bit(snippet: finder.snippet(bit.snippet.letters, of: line), way: bit.way, arrival: bit.arrival)
                }
            } else {
                bits = finder.snippets(of: line).flatMap { whole in
                    before.origins(of: whole, edit).flatMap { letters, origin in
                        let snippet = letters == whole.letters ? whole : finder.snippet(letters, of: line)
                        let bits: [Bit]
                        if let origin,
                           let known = self.bits(for: snippet, from: origin.bit, origin.letters, at: time, style, finder) {
                            before.found(origin)
                            bits = known
                        } else {
                            // What wasn't there comes along with what's before it.
                            let way = style.onlyFades ? nil : last.flatMap { $0.way?.along(from: $0.snippet, to: snippet) }
                            bits = [Bit(snippet: snippet, way: way, arrival: time)]
                        }
                        last = bits.last
                        return bits
                    }
                }
            }
            next.rows.append(Row(line: line, bits: bits))
        }
        for (bit, letters) in before.lost {
            let snippet = letters == bit.snippet.letters ? bit.snippet : finder.snippet(letters, of: bit.snippet.line)
            next.gone.append(Piece(line: snippet.line, parts: snippet.parts, anchor: snippet.anchor,
                                   way: bit.way?.along(from: bit.snippet, to: snippet),
                                   fade: .out(since: time, from: opacity(of: bit.arrival.map { .into(since: $0) }, at: time))))
        }
        next.finish(at: time, before: self)
        return next
    }

    /// How some letters get to where they belong that were part of something else, or `nil` if they had better fade in there.
    private func bits(for snippet: Snippet, from bit: Bit, _ letters: Range<Int>, at time: TimeInterval, _ style: Style,
                      _ finder: WordFinder) -> [Bit]? {
        let old = letters == bit.snippet.letters ? bit.snippet : finder.snippet(letters, of: bit.snippet.line)
        let wider = snippet.width > 0.5 && old.width > 0.5 ? old.width / snippet.width : old.type.width / snippet.type.width
        let taller = old.type.height / snippet.type.height, stretch = wider * snippet.type.width / old.type.width
        if abs(stretch - 1) > 0.04 {
            // Its letters aren't as far apart as they were, like on another line of justified text. So each of them goes its own
            // way.
            let single = finder.contents(of: snippet.line).separate(snippet.letters)
            let bits = single.count == 1 ? [] : single.compactMap { own in
                self.bits(for: finder.snippet(own, of: snippet.line), from: bit,
                          own.moved(by: letters.lowerBound - snippet.letters.lowerBound),
                          at: time, style, finder)
            }
            // That can't be done with those that are joined.
            return bits.count == single.count ? Array(bits.joined()) : nil
        }
        var way = bit.way?.along(from: bit.snippet, to: old) ?? Way(offset: .zero, speed: .zero, start: time)
        way.offset = [way.offset.x + old.anchor.x - snippet.anchor.x, way.offset.y + old.anchor.y - snippet.anchor.y,
                      wider * (1 + way.offset.z) - 1, taller * (1 + way.offset.w) - 1]
        way.speed *= [1, 1, wider, taller]
        let distance = way.distance(for: snippet)
        if style.onlyFades, distance > 0.5 { return nil }
        let isThere = distance < 0.25 && hypot(way.speed.x, way.speed.y) < 1
        return [Bit(snippet: snippet, way: isThere ? nil : way, arrival: bit.arrival)]
    }

    /// Puts together what's drawn, and how long it takes.
    private mutating func finish(at time: TimeInterval, before: WordMotion) {
        var farthest = 0.0, fastest = 0.0
        for index in rows.indices {
            guard let bits = rows[index].bits, bits.contains(where: { $0.way != nil || $0.arrival != nil }) else {
                rows[index].bits = nil
                resting.append(rows[index].line)
                continue
            }
            var pieces: [Piece] = []
            for bit in bits {
                let snippet = bit.snippet
                if let way = bit.way {
                    farthest = max(farthest, way.distance(for: snippet))
                    fastest = max(fastest, hypot(way.speed.x, way.speed.y))
                }
                let piece = Piece(line: snippet.line, parts: snippet.parts, anchor: snippet.anchor, way: bit.way,
                                  fade: bit.arrival.map { .into(since: $0) })
                if let last = pieces.last, last.fade == piece.fade,
                   last.way.isSame(as: piece.way, from: last.anchor, to: piece.anchor) {
                    pieces[pieces.count - 1].add(piece.parts)
                } else {
                    pieces.append(piece)
                }
            }
            self.pieces += pieces
            moving.append(rows[index].line)
        }
        pieces += gone
        guard !pieces.isEmpty else { return }
        end = time + max(style.spring.rest(from: farthest, fastest), style.fading.in)
        let swing = style.spring.swing
        for index in pieces.indices { pieces[index].bounds = pieces[index].places(swing) }
        bounds = pieces.reduce(before.end > time ? before.bounds : .null) { $0.union($1.bounds) }
    }

    /// How much there is to see of something that fades.
    private func opacity(of fade: Fade?, at time: TimeInterval) -> Double {
        func share(of length: TimeInterval, since start: TimeInterval) -> Double {
            let k = length > 0 ? max(0, min(1, (time - start) / length)) : 1
            return k * k * (3 - 2 * k)
        }
        return switch fade {
        case nil: 1
        case .into(let start): share(of: style.fading.in, since: start)
        case .out(let start, let opacity): opacity * (1 - share(of: style.fading.out, since: start))
        }
    }

    private func isOver(_ fade: Fade?, at time: TimeInterval) -> Bool {
        switch fade {
        case nil: true
        case .into(let start): time >= start + style.fading.in
        case .out(let start, _): time >= start + style.fading.out
        }
    }

    /// What's left of a way at a moment.
    private func rest(of way: Way, at time: TimeInterval) -> Way {
        let time = max(0, time - way.start), spring = style.spring
        // A spring does the same whatever it pulls, so it's enough to know what it does with something that's 1 away or goes at 1.
        let left: Double = 1 - spring.value(target: 1.0, time: time)
        let push: Double = spring.value(target: 0.0, initialVelocity: 1.0, time: time)
        let leftSpeed: Double = -spring.velocity(target: 1.0, time: time)
        let pushSpeed: Double = spring.velocity(target: 0.0, initialVelocity: 1.0, time: time)
        return Way(offset: way.offset * left + way.speed * push, speed: way.offset * leftSpeed + way.speed * pushSpeed,
                   start: way.start + time)
    }

    /// What's on its way on a line, as it is at a moment. Letters of a word that are never apart from then on are one bit again.
    private func bits(on row: Row, at time: TimeInterval, _ finder: WordFinder) -> [Bit]? {
        row.bits?.reduce(into: []) { bits, bit in
            let own = bit.snippet, now = Bit(snippet: own, way: time < end ? bit.way.map { rest(of: $0, at: time) } : nil,
                                             arrival: bit.arrival.flatMap { isOver(.into(since: $0), at: time) ? nil : $0 })
            guard let last = bits.last, !own.isStart, !own.isHyphen, own.isReversed == last.snippet.isReversed,
                  last.arrival == now.arrival, last.way.isSame(as: now.way, from: last.snippet.anchor, to: own.anchor)
            else { return bits.append(now) }
            let all = finder.snippet(last.snippet.letters.lowerBound..<own.letters.upperBound, of: row.line)
            bits[bits.count - 1] = Bit(snippet: all, way: last.way?.along(from: last.snippet, to: all), arrival: last.arrival)
        }
    }

    private func look(from anchor: CGPoint, _ way: Way?, _ fade: Fade?, at time: TimeInterval) -> Look {
        guard time < end, let way = way.map({ rest(of: $0, at: time) }) else { return Look(opacity: opacity(of: fade, at: time)) }
        // What hurries across the text is fainter, so that the words it passes can be read.
        return Look(transform: way.transform(about: anchor),
                    opacity: opacity(of: fade, at: time) * (1 - 0.7 * min(1, abs(way.speed.x) / 600)))
    }

    /// How a piece is drawn.
    func look(of piece: Piece, at time: TimeInterval) -> Look { look(from: piece.anchor, piece.way, piece.fade, at: time) }

    /// How the words are drawn that begin with something that isn't as it should be yet, by where they start in the text.
    func looks(at time: TimeInterval) -> [Int: Look] {
        guard time < end else { return [:] }
        return Dictionary(rows.flatMap { $0.bits ?? [] }.filter(\.snippet.isStart).map { bit in
            (bit.snippet.range.lowerBound, look(from: bit.snippet.anchor, bit.way, bit.arrival.map { .into(since: $0) }, at: time))
        }) { first, _ in first }
    }
}

private extension WordMotion {
    /// What was on lines that aren't as they were, and which letters of it have been found again.
    struct Before {
        struct Origin {
            fileprivate let index: Int
            let bit: Bit
            let letters: Range<Int>
        }

        private let bits: [Bit]
        private var found: [[Range<Int>]]
        /// The one that was asked about last. It goes on from there, because letters are asked about in the order of the text.
        private var index = 0
        /// Where the letters were that were asked about last, if they were at the end of one.
        private var last: Int?

        init(_ bits: [Bit]) {
            self.bits = bits
            found = bits.map { _ in [] }
        }

        /// Some letters of the new text, cut up by what they were part of. There's no origin for those that weren't there.
        mutating func origins(of snippet: Snippet, _ edit: TextEdit) -> [(letters: Range<Int>, origin: Origin?)] {
            if snippet.isHyphen {
                // It's the same one if it comes after the same letter.
                guard let last, last + 1 < bits.count, bits[last + 1].snippet.isHyphen else { return [(snippet.letters, nil)] }
                return [(snippet.letters, Origin(index: last + 1, bit: bits[last + 1], letters: bits[last + 1].snippet.letters))]
            }
            var origins: [(letters: Range<Int>, origin: Origin?)] = [], place = snippet.range.lowerBound
            let start = snippet.line.range.location, end = snippet.range.upperBound
            while place < end {
                let from = place
                if let (old, count) = edit.origin(of: place), let bit = bit(at: old) {
                    let first = old - bit.snippet.line.range.location
                    place = min(end, place + count, place + bit.snippet.range.upperBound - old)
                    let letters = first..<(first + place - from)
                    origins.append(((from - start)..<(place - start), Origin(index: index, bit: bit, letters: letters)))
                    last = letters.upperBound == bit.snippet.letters.upperBound ? index : nil
                } else {
                    place += 1
                    let isMore = origins.last.map { $0.origin == nil } == true
                    let first = isMore ? origins.removeLast().letters.lowerBound : from - start
                    origins.append((first..<(place - start), nil))
                    last = nil
                }
            }
            return origins
        }

        private mutating func bit(at place: Int) -> Bit? {
            while index < bits.count, bits[index].snippet.isHyphen || bits[index].snippet.range.upperBound <= place { index += 1 }
            return index < bits.count && bits[index].snippet.range.contains(place) ? bits[index] : nil
        }

        mutating func found(_ origin: Origin) { found[origin.index].append(origin.letters) }

        /// The letters that haven't been found again.
        var lost: [(bit: Bit, letters: Range<Int>)] {
            zip(bits, found).flatMap { bit, found in
                let all = bit.snippet.letters
                let starts = [all.lowerBound] + found.map(\.upperBound), ends = found.map(\.lowerBound) + [all.upperBound]
                return zip(starts, ends).filter { $0 < $1 }.map { (bit, $0..<$1) }
            }
        }
    }
}

private extension WordMotion.Way {
    /// The way of something that goes along with something else as if they were on one sheet.
    func along(from one: Snippet, to other: Snippet) -> Self {
        let distance = SIMD4<Double>(other.anchor.x - one.anchor.x, other.anchor.y - one.anchor.y, 0, 0)
        return Self(offset: offset + distance * offset.zwzw, speed: speed + distance * speed.zwzw, start: start)
    }

    /// The furthest that any of it was away when it set out.
    func distance(for snippet: Snippet) -> Double {
        max(hypot(offset.x, offset.y), abs(offset.z) * snippet.width, abs(offset.w) * snippet.type.height)
    }

    func transform(about anchor: CGPoint, share: Double = 1) -> CGAffineTransform {
        let offset = offset * share
        return CGAffineTransform(a: 1 + offset.z, b: 0, c: 0, d: 1 + offset.w, tx: offset.x - anchor.x * offset.z,
                                 ty: offset.y - anchor.y * offset.w)
    }
}

private extension WordMotion.Way? {
    /// Whether something else always is where it would be if the two were on one sheet.
    func isSame(as other: Self, from anchor: CGPoint, to next: CGPoint) -> Bool {
        guard let self, let other else { return self == nil && other == nil }
        let distance = SIMD4<Double>(next.x - anchor.x, next.y - anchor.y, 0, 0)
        let offset = other.offset - self.offset - distance * self.offset.zwzw
        let speed = other.speed - self.speed - distance * self.speed.zwzw
        return self.start == other.start && max(offset.max(), -offset.min()) < 0.001 && max(speed.max(), -speed.min()) < 0.01
    }
}

private extension SIMD4<Double> {
    var zwzw: Self { [z, w, z, w] }
}

private extension Range<Int> {
    func moved(by distance: Int) -> Self { (lowerBound + distance)..<(upperBound + distance) }
}

extension WordMotion.Piece {
    /// The part of the line that's drawn for it.
    var box: CGRect { parts.reduce(.null) { $0.union($1) } }

    fileprivate mutating func add(_ parts: [CGRect]) {
        for part in parts {
            if let index = self.parts.firstIndex(where: { abs($0.maxX - part.minX) < 0.001 || abs($0.minX - part.maxX) < 0.001 }) {
                self.parts[index] = self.parts[index].union(part)
            } else {
                self.parts.append(part)
            }
        }
    }

    /// Everywhere it's drawn.
    fileprivate func places(_ swing: (past: Double, push: Double)) -> CGRect {
        let box = box
        guard let way, !box.isNull else { return box }
        return [1, -swing.past].reduce(box) { bounds, share in
            let place = box.applying(way.transform(about: anchor, share: share))
            return bounds.union(place.insetBy(dx: -abs(way.speed.x) * swing.push, dy: -abs(way.speed.y) * swing.push))
        }
    }
}

private extension Spring {
    /// How long it takes until something is at rest that's this far away and goes this fast.
    func rest(from distance: Double, _ speed: Double) -> TimeInterval {
        guard distance + speed > 0 else { return 0 }
        // SwiftUI gives up on what takes longer than some 100 seconds, so it's asked about the same thing with a second to a swing.
        let quick = Spring(duration: 1, bounce: bounce)
        return quick.settlingDuration(target: distance, initialVelocity: speed * duration, epsilon: 0.05) * duration
    }

    /// How far past its place it takes something that's 1 away, and how far away something gets that goes at 1.
    var swing: (past: Double, push: Double) {
        stride(from: 0, through: duration * 2, by: duration / 20).reduce((0, 0)) { most, time in
            (max(most.0, value(target: 1.0, time: time) - 1),
             max(most.1, abs(value(target: 0.0, initialVelocity: 1.0, time: time))))
        }
    }
}

private extension Snippet {
    /// Where its letters are in the story.
    var range: Range<Int> { (line.range.location + letters.lowerBound)..<(line.range.location + letters.upperBound) }
}

extension LineFlow {
    /// Whether it's the same line in the same place, and hasn't been set again.
    func isSame(as line: LineFlow) -> Bool { fragment === line.fragment && rect == line.rect && baseline == line.baseline }

    /// Whether as many letters are on another line, and it ends the same way. If the first is the same one, they all are.
    fileprivate func hasSameWords(as line: LineFlow) -> Bool {
        range.length == line.range.length && endsInHyphen == line.endsInHyphen && (words == nil) == (line.words == nil)
    }

    /// Whether another line that has the same words has them in the same places.
    fileprivate func isInPlace(of line: LineFlow) -> Bool {
        guard let words, let other = line.words else { return true }
        return abs(words.minX - other.minX) < 0.25 && abs(baseline - line.baseline) < 0.25 && abs(words.width - other.width) < 0.5
            && abs(rect.height - line.rect.height) < 0.01
    }

    /// Whether another line that has the same words can only be somewhere else because something pushes it.
    ///
    /// If the text is another one, the app can have changed how it looks, and that isn't the same thing.
    fileprivate func isNear(_ line: LineFlow, _ isSameText: Bool) -> Bool {
        guard let words, let other = line.words else { return true }
        let height = line.rect.height
        guard abs(baseline - line.baseline) <= height / 2, abs(words.minX - other.minX) <= height * 2 else { return false }
        return isSameText || abs(rect.height - height) < 0.01
            && abs(words.width / squeeze.width - other.width / line.squeeze.width) < 0.5
            && paragraphStyle == line.paragraphStyle
    }

    private var paragraphStyle: NSParagraphStyle? {
        let start = fragment.characterRange.location
        return fragment.attributedString.attribute(.paragraphStyle, at: start, effectiveRange: nil) as? NSParagraphStyle
    }
}
