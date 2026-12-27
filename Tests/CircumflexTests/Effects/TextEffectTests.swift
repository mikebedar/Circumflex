import SwiftUI
import Testing
@testable import Circumflex

/// What effects do on the screen.
@MainActor @Suite("Effects on the screen") struct TextEffectTests {
    private static let size = CGSize(width: 320, height: 480)
    private static let words = Sample.paragraphs(2).split { " \n".contains($0) }.map(String.init)

    private static func text(_ count: Int, size: CGFloat = 19) -> NSAttributedString {
        Sample.text(words[..<count].joined(separator: " "), font: .systemFont(ofSize: size))
    }

    /// Something that a test changes while it's on the screen, and the time that words go by.
    @Observable final class Scene<Value> {
        var value: Value
        var time: TimeInterval?

        init(_ value: Value, at time: TimeInterval? = 1) { (self.value, self.time) = (value, time) }
    }

    private static func stage<Value>(_ scene: Scene<Value>, @ViewBuilder _ content: @escaping (Value) -> some View) -> Stage {
        Stage(size: size) { content(scene.value).environment(\.textTime, scene.time) }
    }

    private static func photograph(@ViewBuilder _ content: @escaping () -> some View) -> Photograph {
        Stage(size: size, content).photograph()
    }

    // MARK: Words your app draws

    @Test("Drawn one by one, words look as they do together, in one column after another",
          arguments: Copy.Kind.allCases.filter { $0 != .empty })
    func together(kind: Copy.Kind) {
        let flow = TextFlow(Copy([.init(kind, 40, seed: 6)]).text) { TextFlowFrame(columns: 2) }
        let plain = Self.photograph { flow }
        let drawn = Self.photograph { flow.drawsWords { word, context in word.draw(in: &context) } }
        #expect(plain.inkedPixels() > 300 && plain.rows(unlike: drawn) < 4, "\(plain.rows(unlike: drawn))")
    }

    @Test("Text stays exactly where it is when it gets an effect, in columns that start at a fraction of a point as well")
    func inPlace() {
        // It's enlarged so far that being off by one of the screen's pixels is more than `rows(unlike:)` lets pass.
        func photograph(@ViewBuilder _ flow: @escaping () -> some View) -> Photograph {
            Stage(size: CGSize(width: 320, height: 100), flow).photograph(scale: 4)
        }
        let flow = TextFlow(Self.text(40, size: 13)) { TextFlowFrame(columns: 3, gutter: 20) }, plain = photograph { flow }
        #expect(plain.inkedPixels(in: CGRect(x: 960, y: 0, width: 320, height: 400)) > 1000)
        #expect(photograph { flow.animatesChanges() }.rows(unlike: plain) == 0)
        #expect(photograph { flow.drawsWords { word, context in word.draw(in: &context) } }.rows(unlike: plain) == 0)
    }

    @Test("Each word comes once, in order, with its number and the box it's in")
    func inOrder() {
        var words: [Int: WordFlow] = [:], order: [Int] = []
        let photograph = Self.photograph {
            TextFlow(Self.text(40)) { TextFlowFrame(columns: 2).frame(height: 200) }.drawsWords { word, context in
                words[word.index] = word
                order.append(word.index)
                word.draw(in: &context)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        let count = words.count
        #expect(count > 20 && order.count % count == 0 && Array(order.prefix(count)) == Array(0..<count))
        #expect((0..<count).map { words[$0]?.text } == Self.words[..<count].map { $0 })
        // The second column starts at the top again.
        let next = (1..<count).filter { words[$0]!.rect.minY < words[$0 - 1]!.rect.minY }
        #expect(next.count == 1 && words[next[0]]!.line == 0 && photograph.inkedPixels(in: words[0]!.rect.integral) > 10)
    }

    @Test("A word can be left out, moved, or drawn over, and nothing else changes for it")
    func own() throws {
        let flow = TextFlow(Self.text(20)) { TextFlowFrame().padding(40) }, plain = Self.photograph { flow }
        var boxes: [Int: CGRect] = [:]
        func photograph(_ draw: @escaping (WordFlow, inout GraphicsContext) -> Void) -> Photograph {
            Self.photograph {
                flow.drawsWords { word, context in
                    boxes[word.index] = word.rect.offsetBy(dx: 40, dy: 40)
                    if word.index == 7 { draw(word, &context) } else { word.draw(in: &context) }
                }
            }
        }
        let without = photograph { _, _ in }, box = try #require(boxes[7]).insetBy(dx: 2, dy: 2).integral
        #expect(plain.inkedPixels(in: box) > 20 && without.inkedPixels(in: box) == 0)
        let around = box.insetBy(dx: -4, dy: -4), gone = plain.inkedPixels(in: around) - without.inkedPixels(in: around)
        #expect(plain.inkedPixels() - without.inkedPixels() == gone)
        let moved = photograph { word, context in
            context.translateBy(x: 0, y: 200)
            word.draw(in: &context)
        }
        #expect(moved.inkedPixels(in: box) == 0 && moved.inkedPixels(in: box.offsetBy(dx: 0, dy: 200)) > 20)
        let red = photograph { word, context in context.fill(Path(word.rect), with: .color(.red)) }
        #expect(red.red.joined().map(\.count).reduce(0, +) > Int(box.width * box.height))
    }

    @Test("What your app draws isn't cut off at the edge of a frame", arguments: [false, true])
    func outside(isLively: Bool) {
        let flow = TextFlow(Self.text(3)) { TextFlowFrame().padding(60) }
            .drawsWords { word, context in context.fill(Path(word.rect.insetBy(dx: -15, dy: -15)), with: .color(.red)) }
        let photograph = Self.photograph { if isLively { flow.animatesChanges() } else { flow } }
        #expect(photograph.color(x: 48, y: 48)[0] > 200 && photograph.color(x: 48, y: 48)[1] < 100)
    }

    @Test("An initial that's much taller than its line is all there, with effects and without")
    func initial() {
        let text = WordFlowTests.Outlier.initial.text
        let page = PageLayout(size: Self.size, items: [.text(id: "text", frame: CGRect(x: 0, y: 100, width: 320, height: 380))],
                              stories: [PageStory(id: "story", text: text, frames: ["text"])])
        let whole = Pixels(Render.text(of: page, PageComposer().compose(page), scale: 1))
        let flow = TextFlow(text) { TextFlowFrame().padding(.top, 100) }
        let drawn = flow.drawsWords { word, context in word.draw(in: &context) }
        for photograph in [Self.photograph { flow }, Self.photograph { flow.animatesChanges() }, Self.photograph { drawn }] {
            let (ink, missing, extra) = Pixels(photograph.image).compared(with: whole)
            #expect(ink > 500 && missing + extra < ink / 50, "\(missing) of \(ink) are missing, and \(extra) are too many")
        }
    }

    @Test("Text has the same colors as without effects, on a dark screen too", arguments: [ColorScheme.light, .dark])
    func colors(scheme: ColorScheme) {
        let text = Sample.text("■■■■■■", font: .systemFont(ofSize: 40))
        func brightest(_ flow: (TextFlow<TextFlowFrame>) -> TextFlow<TextFlowFrame>) -> [Int] {
            let flow = flow(TextFlow(text) { TextFlowFrame() })
            let photograph = Self.photograph {
                flow.background(scheme == .dark ? .black : .white).environment(\.colorScheme, scheme)
            }
            return photograph.color(x: 20, y: 28)
        }
        let plain = brightest { $0 }
        #expect(scheme == .dark ? plain[0] > 200 : plain[0] < 50)
        #expect(brightest { $0.drawsWords { word, context in word.draw(in: &context) } } == plain)
        #expect(brightest { $0.animatesChanges() } == plain)
    }

    // MARK: Changes

    @Test("The text looks as it did before in the first moment, and in the end as if it had always been that way",
          arguments: [1, 2])
    func reflowed(columns: Int) async {
        func flow(_ width: CGFloat) -> TextFlow<some View> {
            TextFlow(Self.text(60, size: 16)) {
                TextFlowFrame(columns: columns).frame(width: width, height: 480).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        let wide = Self.photograph { flow(310) }, narrow = Self.photograph { flow(240) }, scene = Scene(CGFloat(310))
        let stage = Self.stage(scene) { flow($0).animatesChanges(.smooth(duration: 0.4)) }
        #expect(wide.rows(unlike: narrow) > 60 && stage.photograph().rows(unlike: wide) == 0)
        (scene.value, scene.time) = (240, 2)
        await stage.update()
        #expect(stage.photograph().rows(unlike: wide) < 8, "\(stage.photograph().rows(unlike: wide))")
        scene.time = 2.12
        await stage.update()
        let middle = stage.photograph()
        #expect(middle.rows(unlike: wide) > 60 && middle.rows(unlike: narrow) > 60)
        scene.time = 4
        await stage.update()
        #expect(stage.photograph().rows(unlike: narrow) == 0)
    }

    @Test("What's in a column that wasn't there before fades in, like any other words that come")
    func anotherColumn() async {
        func flow(_ columns: Int) -> TextFlow<some View> { TextFlow(Self.text(100, size: 16)) { TextFlowFrame(columns: columns) } }
        let one = Self.photograph { flow(1) }, two = Self.photograph { flow(2) }, scene = Scene(1)
        let stage = Self.stage(scene) { flow($0).animatesChanges() }, right = CGRect(x: 170, y: 0, width: 150, height: 60)
        #expect(stage.photograph().rows(unlike: one) == 0 && two.inkedPixels(in: right) > 100)
        (scene.value, scene.time) = (2, 2)
        await stage.update()
        #expect(stage.photograph().rows(unlike: one) < 8, "\(stage.photograph().rows(unlike: one))")
        scene.time = 4
        await stage.update()
        #expect(stage.photograph().rows(unlike: two) == 0)
    }

    @Test("Words that come fade in, and what was there stays as it is", arguments: [false, true])
    func added(isDrawnByApp: Bool) async {
        let scene = Scene(12), stage = Self.stage(scene) { count in
            let flow = TextFlow(Self.text(count)) { TextFlowFrame() }.animatesChanges()
            if isDrawnByApp { flow.drawsWords { word, context in word.draw(in: &context) } } else { flow }
        }
        func plain(_ count: Int) -> Photograph { Self.photograph { TextFlow(Self.text(count)) { TextFlowFrame() } } }
        let short = plain(12), long = plain(18)
        #expect(stage.photograph().rows(unlike: short) < 4)
        (scene.value, scene.time) = (18, 2)
        await stage.update()
        #expect(stage.photograph().rows(unlike: short) < 4)
        var inked: [Int] = []
        for time in [2.1, 2.2, 2.3, 2.5, 3.5] {
            scene.time = time
            await stage.update()
            inked.append(stage.photograph().inkedPixels())
        }
        #expect(inked == inked.sorted() && inked[1] < long.inkedPixels(), "\(inked)")
        #expect(stage.photograph().rows(unlike: long) < 4)
    }

    @Test("With Reduce Motion turned on, there's never anything where no word was or will be", arguments: [false, true])
    func reduced(isReduced: Bool) async {
        func flow(_ width: CGFloat) -> some View {
            TextFlow(Self.text(24)) { TextFlowFrame().frame(width: width).frame(maxWidth: .infinity, alignment: .leading) }
                .animatesChanges()
                .environment(\._accessibilityReduceMotion, isReduced)
        }
        let scene = Scene(CGFloat(300)), stage = Self.stage(scene) { flow($0) }, before = stage.photograph()
        (scene.value, scene.time) = (210, 2)
        await stage.update()
        #expect(stage.photograph().rows(unlike: before) < 8)
        scene.time = 2.15
        await stage.update()
        let middle = stage.photograph()
        scene.time = 4
        await stage.update()
        let after = stage.photograph()
        let strays = zip(middle.ink, zip(before.ink, after.ink)).filter { row, rows in
            row.joined().contains { x in !(rows.0 + rows.1).contains { x >= $0.lowerBound - 1 && x <= $0.upperBound } }
        }
        #expect(isReduced ? strays.isEmpty : strays.count > 40, "\(strays.count)")
    }

    @Test("With a spring that takes no time, or none at all, everything is there at once", arguments: [
        nil, Spring(duration: 0), .smooth(duration: 0), Spring(duration: .nan), Spring(mass: 1, stiffness: 0, damping: 1),
        Spring(mass: 1, stiffness: 100, damping: .nan),
    ] as [Spring?])
    func atOnce(spring: Spring?) async {
        let scene = Scene(12), stage = Self.stage(scene) { count in
            TextFlow(Self.text(count)) { TextFlowFrame() }.animatesChanges(spring)
        }
        (scene.value, scene.time) = (30, 2)
        await stage.update()
        #expect(stage.photograph().rows(unlike: Self.photograph { TextFlow(Self.text(30)) { TextFlowFrame() } }) == 0)
    }

    @Test("Where words were while changes were animated is forgotten once they aren't")
    func turnedOff() async {
        let scene = Scene((count: 12, isLively: true)), stage = Self.stage(scene) { value in
            TextFlow(Self.text(value.count)) { TextFlowFrame() }.animatesChanges(value.isLively ? .smooth : nil)
        }
        let before = stage.photograph()
        for (value, time) in [((12, false), 2), ((30, false), 3), ((30, true), 4)] as [((Int, Bool), TimeInterval)] {
            (scene.value, scene.time) = (value, time)
            await stage.update()
        }
        let after = Self.photograph { TextFlow(Self.text(30)) { TextFlowFrame() } }
        #expect(stage.photograph().rows(unlike: after) == 0 && before.rows(unlike: after) > 60)
    }

    @Test("Text that stays as it is isn't drawn again when something else changes", arguments: [nil, .smooth] as [Spring?])
    func unchanged(spring: Spring?) async throws {
        nonisolated(unsafe) var draws = 0
        // A color like this is asked for whenever it's drawn with.
        let color = UIColor { _ in
            draws += 1
            return .black
        }
        func text(_ count: Int) -> NSAttributedString {
            let text = NSMutableAttributedString(attributedString: Self.text(count))
            text.addAttribute(.foregroundColor, value: color, range: NSRange(location: 0, length: text.length))
            return text
        }
        let texts = [text(20), text(24)], scene = Scene((text: 0, width: 5.0), at: nil), stage = Self.stage(scene) { value in
            TextFlow(texts[value.text]) {
                TextFlowFrame().overlay(alignment: .bottom) { Color.red.frame(width: value.width, height: 5) }
            }
            .animatesChanges(spring)
        }
        /// Waits until nothing has been drawn for a while.
        func settle() async throws -> Int {
            var before = -1
            for _ in 0..<100 where before != draws {
                before = draws
                try await Task.sleep(for: .seconds(0.3))
            }
            return draws
        }
        _ = stage.photograph()
        let first = try await settle()
        scene.value.width = 50
        await stage.update()
        #expect(try await settle() == first && first > 0)
        scene.value.text = 1
        await stage.update()
        #expect(try await settle() > first)
    }

    @Test("SwiftUI's own animations don't get in the way", arguments: [false, true])
    func animated(isDrawnByApp: Bool) async {
        let scene = Scene(12), stage = Self.stage(scene) { count in
            let flow = TextFlow(Self.text(count)) { TextFlowFrame() }.animatesChanges()
            if isDrawnByApp { flow.drawsWords { word, context in word.draw(in: &context) } } else { flow }
        }
        let before = stage.photograph()
        withAnimation(.linear(duration: 60)) { (scene.value, scene.time) = (18, 2) }
        await stage.update()
        #expect(stage.photograph().rows(unlike: before) < 4, "\(stage.photograph().rows(unlike: before))")
        withAnimation(.linear(duration: 60)) { scene.time = 4 }
        await stage.update()
        let after = Self.photograph { TextFlow(Self.text(18)) { TextFlowFrame() } }
        #expect(stage.photograph().rows(unlike: after) < 4, "\(stage.photograph().rows(unlike: after))")
    }

    @Test("A frame that's as tall as its text gets taller at once, and only what's new in it fades in")
    func tall() async {
        let scene = Scene(12), stage = Self.stage(scene) { count in
            ScrollView { TextFlow(Self.text(count)) { TextFlowFrame() }.animatesChanges() }
        }
        let before = stage.photograph()
        #expect(before.inkedPixels() > 300)
        (scene.value, scene.time) = (40, 2)
        await stage.update()
        #expect(stage.photograph().rows(unlike: before) < 4)
        scene.time = 4
        await stage.update()
        let still = Self.photograph { ScrollView { TextFlow(Self.text(40)) { TextFlowFrame() } } }
        #expect(stage.photograph().rows(unlike: still) == 0)
    }

    @Test("It goes on by itself until everything is where it belongs, and then it stops")
    func live() async throws {
        let scene = Scene(0, at: nil)
        var times = 0
        // Other tests can keep this thread busy for longer than the words take, and then there's nothing to see of them. So the
        // words get twice as long with each change.
        let stage = Self.stage(scene) { change in
            TextFlow(Self.text(40)) { TextFlowFrame().frame(width: change.isMultiple(of: 2) ? 300 : 200) }
                .animatesChanges(.smooth(duration: 0.25 * pow(2, Double(change))))
                .drawsWords { word, context in
                    if word.index == 0 { times += 1 }
                    word.draw(in: &context)
                }
        }
        /// Waits until something is so. There's no telling when that will be.
        func wait(for isSo: () async throws -> Bool) async throws -> Bool {
            for _ in 0..<100 {
                if try await isSo() { return true }
                try await Task.sleep(for: .seconds(0.1))
            }
            return false
        }
        func isStill() async throws -> Bool {
            let before = times
            try await Task.sleep(for: .seconds(0.5))
            return times == before
        }
        #expect(try await wait(for: isStill))
        #expect(times > 0 && times < 5, "\(times)")
        var goesOn = false
        for change in 1...6 where !goesOn {
            let first = times
            scene.value = change
            #expect(try await wait { times > first })
            _ = try await wait(for: isStill)
            goesOn = times > first + 2
        }
        #expect(goesOn)
        #expect(try await wait(for: isStill))
        withExtendedLifetime(stage) {}
    }
}

extension Photograph {
    /// How many rows of pixels don't look the same, give or take a pixel at the edge of a letter.
    func rows(unlike other: Photograph) -> Int {
        func covers(_ a: [Range<Int>], _ b: [Range<Int>]) -> Bool {
            b.joined().allSatisfy { x in a.contains { x >= $0.lowerBound - 1 && x <= $0.upperBound } }
        }
        return zip(ink, other.ink).filter { !covers($0, $1) || !covers($1, $0) }.count
    }
}
