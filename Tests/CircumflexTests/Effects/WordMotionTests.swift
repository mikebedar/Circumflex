import SwiftUI
import Testing
@testable import Circumflex

/// How words get from where they were to where they are.
@Suite("Words on their way") struct WordMotionTests {
    nonisolated(unsafe) private static let text = Sample.text(Sample.paragraphs(2))
    private static let size = CGSize(width: 340, height: 900)

    private static func lines(of text: NSAttributedString = text, _ width: CGFloat, around things: [PageItem] = [],
                              _ wrapping: TextWrapping = .standard) -> [LineFlow] {
        PageComposer().compose(.filled(with: text, width: width, height: 900, wrapping: wrapping, under: things)).stories[0].lines
    }

    /// A column that changes, and what there is to see of it.
    private struct Column {
        private(set) var motion: WordMotion
        private(set) var text: NSAttributedString
        private(set) var lines: [LineFlow]
        private let style: WordMotion.Style
        private let finder = WordFinder()

        init(_ lines: [LineFlow], of text: NSAttributedString = WordMotionTests.text, _ spring: Spring = .smooth,
             onlyFades: Bool = false) {
            (self.lines, self.text, style) = (lines, text, WordMotion.Style(spring, onlyFades: onlyFades)!)
            motion = WordMotion(lines, of: text, style)
        }

        mutating func change(to lines: [LineFlow], of text: NSAttributedString? = nil, at time: TimeInterval) {
            self.text = text ?? self.text
            self.lines = lines
            motion = motion.changed(to: lines, of: self.text, at: time, style, finder)
        }

        var words: [WordFlow] { finder.words(on: lines) }

        /// Where a word starts at a moment, on the baseline, and how much there is to see of it.
        func look(of word: WordFlow, at time: TimeInterval) -> (place: CGPoint, scale: CGFloat, opacity: Double) {
            let look = motion.looks(at: time)[word.range.location] ?? WordMotion.Look()
            return (CGPoint(x: word.rect.minX, y: word.baseline).applying(look.transform), look.transform.d, look.opacity)
        }

        func ink(at time: TimeInterval) -> Ink { Ink(WordMotionTests.size) { draw(at: time, in: $0) } }

        /// The place that looks the most different from another column at the same moment, and how different it looks.
        ///
        /// While other tests are drawing too, Core Graphics doesn't always draw a letter the same way that's been moved or made
        /// larger. What's really different is different every time.
        func jump(from other: Column, at time: TimeInterval) -> (amount: Float, place: CGPoint) {
            var least = ink(at: time).jump(from: other.ink(at: time))
            for _ in 0..<4 where least.amount > 0.2 {
                let next = ink(at: time).jump(from: other.ink(at: time))
                if next.amount < least.amount { least = next }
            }
            return least
        }

        func draw(at time: TimeInterval, in context: CGContext) {
            UIGraphicsPushContext(context)
            context.translateBy(x: 20, y: 20)
            for line in motion.resting { line.draw(in: context) }
            if time >= motion.end { for line in motion.moving { line.draw(in: context) } }
            for piece in time < motion.end ? motion.pieces : [] {
                let look = motion.look(of: piece, at: time)
                context.saveGState()
                context.setAlpha(look.opacity)
                context.concatenate(look.transform)
                context.beginTransparencyLayer(auxiliaryInfo: nil)
                piece.line.draw(piece.parts, in: context)
                context.endTransparencyLayer()
                context.restoreGState()
            }
            UIGraphicsPopContext()
        }
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    @Test("Each sets out from where it was and gets to where it belongs", arguments: [
        Spring.smooth, .snappy, .bouncy, .smooth(duration: 1.5), Spring(duration: 0.8, bounce: 0.6),
    ])
    func way(spring: Spring) {
        var column = Column(Self.lines(300), spring)
        let old = column.words
        // What's there from the beginning is where it belongs.
        #expect(column.motion.end == 0 && column.motion.pieces.isEmpty)
        column.change(to: Self.lines(230), at: 5)
        #expect(column.motion.end > 5.2 && column.motion.end < 12)
        for (word, before) in zip(column.words, old) {
            let place = column.look(of: word, at: 5).place
            #expect(Self.distance(place, CGPoint(x: before.rect.minX, y: before.baseline)) < 0.3, "\(word.text)")
            // In the last moment before it stops, there's hardly anything left to go.
            let last = column.look(of: word, at: column.motion.end - 0.001), there = CGPoint(x: word.rect.minX, y: word.baseline)
            #expect(Self.distance(last.place, there) < 0.3, "\(word.text): \(last)")
            #expect(column.look(of: word, at: column.motion.end) == (there, 1, 1))
        }
    }

    @Test("A spring that would swing or creep for much too long gets there as well", arguments: [
        Spring(duration: 0.5, bounce: 1), Spring(duration: 0.5, bounce: 2), Spring(duration: 0.5, bounce: -0.99),
        Spring(duration: -1, bounce: 0), Spring(mass: 1, stiffness: 100, damping: 0), .smooth(duration: 100),
    ])
    func endless(spring: Spring) {
        var column = Column(Self.lines(300), spring)
        column.change(to: Self.lines(230), at: 5)
        let end = column.motion.end
        #expect(end > 5 + spring.duration && end < 5 + 20 * spring.duration, "\(end)")
        for word in column.words {
            let place = column.look(of: word, at: end - 0.001).place
            #expect(Self.distance(place, CGPoint(x: word.rect.minX, y: word.baseline)) < 0.3, "\(word.text)")
        }
    }

    @Test("Sent somewhere else, a word goes on from where it is, as fast as it was going", arguments: [0.05, 0.15, 0.3])
    func interrupted(after: TimeInterval) {
        let now = 5 + after, step = 0.0005
        var column = Column(Self.lines(300))
        column.change(to: Self.lines(230), at: 5)
        let before = column
        column.change(to: Self.lines(260), at: now)
        var fastest: CGFloat = 0
        for (old, new) in zip(before.words, column.words) {
            let from = before.look(of: old, at: now).place, to = column.look(of: new, at: now).place
            #expect(Self.distance(from, to) < 0.3, "\(old.text)")
            let speed = (from.x - before.look(of: old, at: now - step).place.x) / step
            let next = (column.look(of: new, at: now + step).place.x - to.x) / step
            #expect(abs(speed - next) < 90, "\(old.text) goes at \(speed), and then at \(next)")
            fastest = max(fastest, abs(speed))
        }
        #expect(fastest > 250, "\(fastest)")
    }

    private static func ball(_ y: CGFloat, _ behavior: Runaround.Behavior) -> [PageItem] {
        [.picture(id: "ball", image: UIImage(), frame: CGRect(x: 0, y: y, width: 90, height: 90),
                  runaround: Runaround(.contour(.ellipse), side: .right, behavior: behavior))]
    }

    @Test("Lines keep up with what goes through them, even if words are added at the same time", arguments: [false, true])
    func pushed(isGrowing: Bool) {
        let words = Self.text.string.split(separator: " ")
        func text(_ step: Int) -> NSAttributedString {
            isGrowing ? Sample.text(words[..<(40 + step)].joined(separator: " ")) : Self.text
        }
        func lines(_ step: Int) -> [LineFlow] {
            Self.lines(of: text(step), 300, around: Self.ball(CGFloat(step) * 4, .slideAside))
        }
        var column = Column(lines(0), of: text(0)), latest: [CGFloat] = []
        for step in 1...60 {
            let time = 5 + Double(step) / 60
            column.change(to: lines(step), of: text(step), at: time)
            // It's only that the first push isn't felt at once.
            latest.append(column.words.prefix(30).map { word in
                Self.distance(column.look(of: word, at: time).place, CGPoint(x: word.rect.minX, y: word.baseline))
            }.max()!)
        }
        #expect(latest[0] > 0.5 && latest[0] < 10)
        #expect(zip(latest, latest.dropFirst()).allSatisfy { $0 >= $1 } && latest[59] < 0.05, "\(latest)")
    }

    @Test("Anything that isn't part of something longer has words travel, however short the way is")
    func moved() {
        var column = Column(Self.lines(300, around: Self.ball(100, .slideAside)))
        for (y, time) in [(104, 5.0), (108, 5.3), (100, 5.6)] {
            let before = column
            column.change(to: Self.lines(300, around: Self.ball(CGFloat(y), .slideAside)), at: time)
            #expect(column.jump(from: before, at: time).amount < 0.3 && !column.motion.pieces.isEmpty)
        }
    }

    @Test("New words fade in, and those that are there make room for them and take them along")
    func added() throws {
        let words = Self.text.string.split(separator: " ")
        func text(_ count: Int) -> NSAttributedString {
            Sample.text(words[..<count].joined(separator: " ")) { $0.alignment = .center }
        }
        var column = Column(Self.lines(of: text(9), 200, .balanced), of: text(9))
        let old = column.words
        column.change(to: Self.lines(of: text(14), 200, .balanced), of: text(14), at: 2)
        let new = column.words
        #expect(new.count == 14 && column.motion.end > 2)
        for (word, before) in zip(new, old) {
            let start = column.look(of: word, at: 2)
            let way = Self.distance(start.place, CGPoint(x: before.rect.minX, y: before.baseline))
            #expect(way < 0.3 && start.opacity == 1, "\(word.text)")
        }
        let last = column.look(of: new[8], at: 2).place, way = CGVector(dx: last.x - new[8].rect.minX, dy: last.y - new[8].baseline)
        #expect(hypot(way.dx, way.dy) > 5)
        for word in new[9...] {
            let start = column.look(of: word, at: 2)
            let place = CGPoint(x: word.rect.minX + way.dx, y: word.baseline + way.dy)
            #expect(Self.distance(start.place, place) < 0.01, "\(word.text)")
            #expect(start.opacity == 0 && column.look(of: word, at: column.motion.end).opacity == 1, "\(word.text)")
        }
    }

    @Test("What hurries across the text is faint, and what only goes up or down never is")
    func hurrying() throws {
        var column = Column(Self.lines(300))
        column.change(to: Self.lines(230), at: 2)
        let times = stride(from: 2, to: column.motion.end, by: 0.02)
        let faintest = column.words.map { word in times.map { column.look(of: word, at: $0).opacity }.min()! }
        #expect(faintest.min()! < 0.5 && faintest.min()! >= 0.3)
        for (word, faintest) in zip(column.words, faintest) {
            let way = abs(column.look(of: word, at: 2).place.x - word.rect.minX)
            #expect(way >= 0.01 || faintest == 1, "\(word.text)")
        }
    }

    @Test("Only the new letters of a word that gets longer fade in, even if it goes to the next line for them", arguments: [
        ("One typo", "One typographer", false), ("One typo", "One typographer and more", false), ("אחת מיל", "אחת מילים", true),
        ("واحد كت", "واحد كتاب", true),
    ])
    func longer(start: String, all: String, isRightToLeft: Bool) {
        func text(_ string: String) -> NSAttributedString {
            Sample.text(string, font: .systemFont(ofSize: 24, weight: .bold)) {
                $0.baseWritingDirection = isRightToLeft ? .rightToLeft : .natural
            }
        }
        let first = text(start), whole = text(all)
        var column = Column(Self.lines(of: first, 300), of: first)
        let before = column
        column.change(to: Self.lines(of: whole, 300), of: whole, at: 2)
        let after = column.ink(at: column.motion.end)
        // In the first moment there's nothing of them to see. The last letter of an Arabic word looks different when others come
        // after it.
        if start.hasPrefix("One") || start.hasPrefix("אחת") { #expect(column.jump(from: before, at: 2).amount < 0.3) }
        let part = column.ink(at: 2.15).difference(from: after).amount
        #expect(part > 0.2 && part < 0.9)
        #expect(column.look(of: column.words[1], at: 2).opacity == 1)

        // There's room for what there was of it here, but not for all of it.
        let width = column.words[1].rect.union(column.words[0].rect).width - 4
        var narrow = Column(Self.lines(of: first, width), of: first)
        let old = narrow.words[1], there = narrow
        narrow.change(to: Self.lines(of: whole, width), of: whole, at: 2)
        let new = narrow.words[1], look = narrow.look(of: new, at: 2)
        #expect(new.line == 1 && look.opacity == 1 && abs(look.place.y - old.baseline) < 0.01)
        #expect(narrow.jump(from: there, at: 2).amount < 0.3)
    }

    @Test("Another text takes the place of the one before: what's in both stays or travels, and the rest fades")
    func replaced() {
        let old = Sample.text("The quick brown fox jumps over the lazy dog")
        let new = Sample.text("The quick red fox jumps over the lazy dog")
        var column = Column(Self.lines(of: old, 300), of: old)
        let before = column
        column.change(to: Self.lines(of: new, 300), of: new, at: 2)
        #expect(column.jump(from: before, at: 2).amount < 0.3)
        let opacities = column.words.map { column.look(of: $0, at: 2).opacity }
        #expect(opacities.map { $0 == 0 } == [false, false, true] + Array(repeating: false, count: 6))
        #expect(column.look(of: column.words[3], at: 2).place.x > column.words[3].rect.minX + 5)

        let other = Sample.text("Something else altogether")
        column.change(to: Self.lines(of: other, 300), of: other, at: 10)
        #expect(column.words.allSatisfy { column.look(of: $0, at: 10).opacity == 0 })
        #expect(column.jump(from: Column(Self.lines(of: new, 300), of: new), at: 10).amount < 0.3)
        let end = column.motion.end
        #expect(column.ink(at: end).difference(from: Column(Self.lines(of: other, 300), of: other).ink(at: 0)).amount < 0.01)
        // It's over then, and nothing of it is left for the next time.
        column.change(to: Self.lines(of: other, 200), at: end + 1)
        #expect(column.motion.pieces.allSatisfy { column.motion.look(of: $0, at: end + 1).opacity == 1 })
    }

    @Test("Nor does what's there jump if only its looks change, and type that gets another size grows or shrinks on the way")
    func looks() {
        let string = Sample.paragraphs(1), small = Sample.text(string, font: .init(name: "Georgia", size: 14)!)
        let large = Sample.text(string, font: .init(name: "Georgia", size: 21)!)
        let red = NSMutableAttributedString(attributedString: small)
        red.addAttribute(.foregroundColor, value: UIColor.red, range: NSRange(location: 4, length: 20))
        var column = Column(Self.lines(of: small, 300), of: small)
        column.change(to: Self.lines(of: red, 300), of: red, at: 1)
        #expect(column.motion.pieces.isEmpty)
        let before = column.words
        column.change(to: Self.lines(of: large, 300), of: large, at: 2)
        for (word, old) in zip(column.words, before) {
            let look = column.look(of: word, at: 2)
            let way = Self.distance(look.place, CGPoint(x: old.rect.minX, y: old.baseline))
            #expect(abs(look.scale - 2 / 3) < 0.001 && way < 0.01, "\(word.text)")
        }
        #expect(column.jump(from: Column(Self.lines(of: small, 300), of: small), at: 2).amount < 0.3)
    }

    @Test("With Reduce Motion turned on nothing moves, and words fade in where they belong")
    func onlyFading() {
        let words = Self.text.string.split(separator: " "), short = Sample.text(words[..<30].joined(separator: " "))
        let long = Sample.text(words[..<40].joined(separator: " "))
        var column = Column(Self.lines(of: short, 300), of: short, onlyFades: true)
        let before = column
        column.change(to: Self.lines(of: long, 220), of: long, at: 2)
        #expect(column.jump(from: before, at: 2).amount < 0.3 && !column.motion.pieces.isEmpty)
        for time in stride(from: 2, through: column.motion.end, by: 0.05) {
            #expect(column.motion.pieces.allSatisfy { column.motion.look(of: $0, at: time).transform == .identity })
        }
        #expect(column.motion.end < 2.5)
    }

    /// What can happen to a text, one thing after another.
    private struct Script {
        private(set) var string: String
        private(set) var width: CGFloat = 250
        private(set) var alignment: NSTextAlignment
        private var random: Seeded
        private let source: [Character], isJoined: Bool
        /// Letters are stretched in justified Arabic.
        private var alignments: [NSTextAlignment] { isJoined ? [.natural, .center, .left] : [.natural, .center, .justified] }

        init(_ kind: Copy.Kind, seed: UInt64) {
            isJoined = kind == .arabic
            random = Seeded(seed)
            source = Array(Copy([.init(kind, 60, seed: seed)]).text.string)
            string = String(source.prefix(60))
            alignment = .natural
            alignment = random.pick(alignments)
        }

        /// Does something, and says what.
        mutating func step() -> String {
            let place = string.index(string.startIndex, offsetBy: random.number(0...string.count))
            let end = string.index(place, offsetBy: random.number(1...12), limitedBy: string.endIndex) ?? string.endIndex
            let first = random.number(0...source.count - 21), more = String(source[first..<first + random.number(1...20)])
            switch random.number(0...9) {
            // In Arabic, the last letter looks different when others come after it.
            case 0...4: string += isJoined ? " " + more : more; return "added “\(more)”"
            case 5 where !isJoined: string.insert(contentsOf: more, at: place); return "put in “\(more)”"
            case 6 where !isJoined: string.removeSubrange(place..<end); return "took something out"
            case 7 where !isJoined: string.replaceSubrange(place..<end, with: more); return "put in “\(more)” for something else"
            case 8: alignment = random.pick(alignments); return "aligned it"
            default: width = random.pick([150, 200, 250, 300].filter { $0 != width }); return "\(width) wide"
            }
        }
    }

    @Test("Nothing ever jumps, whatever happens and whatever is still on its way", arguments: [
        Copy.Kind.english, .hebrew, .arabic, .mixedDirections, .chinese, .thai, .softHyphens,
    ], [1, 2, 3] as [UInt64])
    func neverJumps(kind: Copy.Kind, seed: UInt64) {
        var script = Script(kind, seed: seed), time = 1.0, random = Seeded(seed)
        func text() -> NSAttributedString {
            // None of these letters overlap, so it can be told which one something is a part of.
            Sample.text(script.string, font: .monospacedSystemFont(ofSize: 15, weight: .regular)) {
                $0.alignment = script.alignment
                $0.hyphenationFactor = kind == .softHyphens ? 1 : 0
                $0.baseWritingDirection = kind == .hebrew || kind == .arabic ? .rightToLeft : .leftToRight
            }
        }
        var now = text(), column = Column(Self.lines(of: now, script.width), of: now), steps: [String] = []
        for _ in 0..<14 {
            time += random.pick([0.03, 0.1, 0.2, 2])
            let before = column
            steps.append(script.step())
            now = text()
            column.change(to: Self.lines(of: now, script.width), of: now, at: time)
            let jump = column.jump(from: before, at: time)
            #expect(jump.amount < 0.3, "\(jump.place) after \(steps.suffix(3))")
            let plain = Column(column.lines, of: now).ink(at: 0)
            #expect(column.ink(at: column.motion.end).difference(from: plain).amount < 0.01)
        }
    }

    @Test("What two texts have in common is found without cutting a letter in two")
    func edits() {
        func origin(_ old: String, _ new: String) -> [Int?] {
            let edit = TextEdit(from: old as NSString, to: new as NSString)
            return (0..<(new as NSString).length).map { edit.origin(of: $0)?.place }
        }
        #expect(origin("One two", "One two three") == [0, 1, 2, 3, 4, 5, 6] + Array(repeating: nil, count: 6))
        #expect(origin("One three", "One two three") == [0, 1, 2, 3, 4, nil, nil, nil, nil, 5, 6, 7, 8])
        #expect(origin("aaa", "aaaa").compactMap { $0 } == [0, 1, 2])
        #expect(origin("cafe", "cafe\u{301}") == [0, 1, 2, nil, nil])
        #expect(origin("a👩", "a👩‍🚀") == [0, nil, nil, nil, nil, nil])
        #expect(origin("", "new") == [nil, nil, nil] && origin("old", "").isEmpty)
        let edit = TextEdit(from: "One three", to: "One two three")
        #expect(edit.origin(of: NSRange(location: 9, length: 4)) == NSRange(location: 5, length: 4))
        #expect(edit.origin(of: NSRange(location: 2, length: 8)) == nil)
    }
}
