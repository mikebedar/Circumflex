import SwiftUI
import Testing
import UIKit
@testable import Circumflex

/// Frames that aren't told how tall to be share the text: they're all as tall as each other, and as low as they can be. What
/// says so here is SwiftUI, with the same layout and frames that have that for their ideal height. In a flow like that nothing
/// has to be found out, so it's enough to try which height is the least.
@Suite("Several text frames that aren't offered a height") @MainActor
struct SharedHeightTests {
    /// Ways to have a few frames in a layout, some of them next to things that make them taller or lower than they'd like to be.
    enum Arrangement: CaseIterable {
        case row, column, three, grid, lazyGrid, headline, picture, besideAPicture, divided, padded, limited, atLeast, columns
        case reversed, toldBefore, toldAfter, toldBetween, turned, scaled, inTheWay
        case besideAnEllipse, twoEllipses

        @MainActor @ViewBuilder fileprivate func callAsFunction(_ spread: Spread) -> some View {
            let first = Frame(spread: spread, number: 0), second = Frame(spread: spread, number: 1)
            switch self {
            case .row: HStack { first.frame(width: 120); second }
            case .column: VStack { first; Text("Between"); second.frame(width: 200) }
            case .three: VStack { HStack { first; second }; Frame(spread: spread, number: 2) }
            case .grid: Grid { GridRow { first; second }; GridRow { Color.gray.frame(height: 20); Text("Below") } }
            case .lazyGrid: LazyVGrid(columns: [GridItem(), GridItem()]) { first; second }
            case .headline: HStack { VStack { Text("A headline").font(.largeTitle); first }; second }
            case .picture: HStack { first; second; Color.gray.frame(width: 60, height: 420) }
            case .besideAPicture: VStack { HStack { first; Color.gray.frame(width: 200, height: 150) }; second }
            case .divided: VStack { HStack { first; Color.gray.frame(width: 30, height: 370) }; second }
            case .padded: HStack { first.padding(.top, 33); second.padding(20) }
            case .limited: HStack(alignment: .top) { first.frame(maxHeight: 90); second }
            case .atLeast: VStack { first.frame(minHeight: 130); second }
            case .columns: VStack { Frame(spread: spread, number: 0, columns: 3); second }
            case .reversed: HStack { Frame(spread: spread, number: 0, order: 1).frame(width: 140); second }
            case .toldBefore: VStack { Frame(spread: spread, number: 2, height: 70); HStack { first; second.frame(width: 90) } }
            case .toldAfter: VStack { HStack { first; second.frame(width: 90) }; Frame(spread: spread, number: 2, height: 70) }
            case .toldBetween: VStack { first; Frame(spread: spread, number: 2, height: 70); second.frame(width: 250) }
            case .turned: HStack { first.rotationEffect(.degrees(4)); second }
            case .scaled: HStack { first.scaleEffect(0.8, anchor: .top); second }
            case .inTheWay:
                HStack {
                    first.overlay(alignment: .topTrailing) { Color.red.frame(width: 90, height: 50).textFlowsAround() }
                    second.overlay(alignment: .top) { Color.red.frame(width: 40, height: 70).textFlowsAround(Circle()) }
                }
            case .besideAnEllipse: HStack { first; Frame(spread: spread, number: 1, isEllipse: true) }
            case .twoEllipses:
                VStack {
                    Frame(spread: spread, number: 0, isEllipse: true).frame(width: 260)
                    Frame(spread: spread, number: 1, columns: 2, isEllipse: true)
                }
            }
        }
    }

    /// Places that let what's in them be as tall as it likes.
    enum Surroundings: CaseIterable {
        case scrollView, lazyStack, stack, fixedSize, fixedSizeInList, list, form

        /// Whether it makes a row taller than it asked to be.
        var stretches: Bool { self == .list || self == .form }
        /// Whether what's in it is a row of a list.
        var isList: Bool { stretches || self == .fixedSizeInList }

        @MainActor @ViewBuilder func callAsFunction(_ content: some View) -> some View {
            switch self {
            case .scrollView: ScrollView { content }
            case .lazyStack: ScrollView { LazyVStack { content } }
            case .stack: NavigationStack { ScrollView { VStack { Text("Above"); content; Text("Below") }.padding() } }
            case .fixedSize: content.fixedSize(horizontal: false, vertical: true)
            case .fixedSizeInList: List { content.fixedSize(horizontal: false, vertical: true) }
            case .list: List { content }
            case .form: Form { content }
            }
        }
    }

    struct Layout: CustomTestStringConvertible {
        let surroundings: Surroundings
        let arrangement: Arrangement
        var testDescription: String { "\(surroundings) with \(arrangement)" }

        private static let every = Surroundings.allCases.flatMap { surroundings in
            Arrangement.allCases.map { Layout(surroundings: surroundings, arrangement: $0) }
        }

        /// A list doesn't notice when a lazy grid in it would like to be another height, whatever is in the grid.
        static let all = every.filter { !$0.isShaped && (!$0.surroundings.isList || $0.arrangement != .lazyGrid) }
        /// Those with a shape in them. Text can fit into a narrow shape at one height and not at a greater one, because a long
        /// word has to wait for a line that's wide enough. So there can be more than one height that's the least of those near
        /// it, and what a list adds can make the difference which it is.
        static let shaped = every.filter { $0.isShaped && !$0.surroundings.stretches }
        private var isShaped: Bool { [.besideAnEllipse, .twoEllipses].contains(arrangement) }

        /// All of them if there's time, or else every arrangement once: half of them in a list, where it's hardest, and the
        /// others in all the other places.
        static func some(inList isOdd: Bool) -> [Layout] {
            guard !isLong else { return all }
            let others = Surroundings.allCases.filter { $0 != .list }
            return Arrangement.allCases.enumerated().map { number, arrangement in
                let isInList = arrangement != .lazyGrid && (number % 2 == 1) == isOdd
                return Layout(surroundings: isInList ? .list : others[number / 2 % others.count], arrangement: arrangement)
            }.filter { layout in all.contains { $0.testDescription == layout.testDescription } }
        }
    }

    @Test("They're all as tall as each other and as low as they can be, whatever is around them and between them",
          arguments: Layout.some(inList: true))
    func shared(_ layout: Layout) async throws {
        let table = Table(layout)
        await table.settle()
        try await table.expectLeastHeight("At first")
        for paragraphs in [5, 1, 0, 3] {
            table.actual.text = Sample.text(Sample.paragraphs(paragraphs))
            await table.settle()
            try await table.expectLeastHeight("With \(paragraphs) paragraphs")
        }
        for width in [330, 500] as [CGFloat] {
            table.actual.width = width
            await table.settle()
            try await table.expectLeastHeight("\(width) points wide")
        }
    }

    @Test("One that's told how tall to be after all takes what fits, the others share the rest, and it can be let go again",
          arguments: Layout.some(inList: false))
    func told(_ layout: Layout) async throws {
        let table = Table(layout)
        await table.settle()
        for (number, height) in [(0, 40), (0, 60), (0, nil), (1, 900), (1, 0), (0, 50), (1, nil), (0, nil)] as [(Int, CGFloat?)] {
            table.actual.heights[number] = height
            await table.settle()
            try await table.expectLeastHeight("When frame \(number) is \(height.map { "\($0) tall" } ?? "let go")")
        }
    }

    @Test("Where nothing is stretched, an app hears of the text once, and before that nobody has seen it any other way",
          arguments: [Arrangement.row, .column, .three, .grid, .columns, .toldBefore, .toldAfter])
    func once(_ arrangement: Arrangement) async throws {
        let table = Table(Layout(surroundings: .scrollView, arrangement: arrangement))
        #expect(table.actual.flows.count == 1)
        await table.settle()
        #expect(table.actual.flows.count == 1)
        table.actual.text = Sample.text(Sample.paragraphs(4))
        await table.settle()
        #expect(table.actual.flows.count == 2)
        try await table.expectLeastHeight("At the end")
    }

    @Test("Whatever happens to them, all of the text is there in the end, and no frame is taller than it has to be",
          arguments: seeds(0...(isLong ? 299 : 19)))
    func anything(seed: UInt64) async throws { try await expectOrder(in: Layout.all, seed: seed) }

    @Test("That's no different if some of them have a shape that's stretched along with them",
          arguments: seeds(0...(isLong ? 99 : 11)))
    func shaped(seed: UInt64) async throws { try await expectOrder(in: Layout.shaped, seed: seed) }

    /// Everything at once, and in any order.
    private func expectOrder(in layouts: [Layout], seed: UInt64) async throws {
        var random = Seeded(seed), history: [String] = []
        let table = Table(try #require(layouts.randomElement(using: &random)))
        for _ in 1...8 {
            for _ in 1...random.number(1...2) {
                switch random.number(0...3) {
                case 0:
                    let paragraphs = random.number(0...6)
                    table.actual.text = Sample.text(Sample.paragraphs(paragraphs))
                    history.append("\(paragraphs) paragraphs")
                case 1:
                    table.actual.width = CGFloat(random.number(300...560))
                    history.append("\(table.actual.width) wide")
                default:
                    let number = random.number(0...1), height = random.number(0...2) == 0 ? nil : CGFloat(random.number(0...600))
                    table.actual.heights[number] = height
                    history.append("\(number) \(height.map { "\($0)" } ?? "free")")
                }
            }
            await table.settle()
            try await table.expectLeastHeight("\(table.layout.testDescription): \(history.joined(separator: ", "))")
        }
    }

    /// The pictures go where the frames' heights put them, and the frames' heights are up to the pictures.
    @Test("Pictures that move when the frames grow don't keep them from coming to rest with room for everything",
          arguments: seeds(0...(isLong ? 599 : 29)))
    func dependent(seed: UInt64) async throws {
        var random = Seeded(seed)
        let spread = Spread(), alignments = [Alignment.center, .bottom, .bottomTrailing, .topLeading]
        let layout = random.number(0...1) == 0 ? AnyLayout(HStackLayout()) : AnyLayout(VStackLayout())
        let surroundings = seed % 3 == 0 ? Surroundings.list : .scrollView
        func picture() -> some View {
            Color.red.frame(width: CGFloat(random.number(20...90)), height: CGFloat(random.number(20...160))).textFlowsAround()
        }
        let pictures = (picture(), picture())
        let places = (alignments.randomElement(using: &random)!, alignments.randomElement(using: &random)!)
        let stage = Stage(size: CGSize(width: 600, height: 700)) {
            surroundings(TextFlow(spread.text) {
                layout {
                    Frame(spread: spread, number: 0).overlay(alignment: places.0) { pictures.0 }
                    Frame(spread: spread, number: 1).overlay(alignment: places.1) { pictures.1 }
                }
            }
            .onFlowChange { spread.flows.append($0) })
        }
        for paragraphs in [3, 1, 6, 2, 4] {
            spread.text = Sample.text(Sample.paragraphs(paragraphs))
            for _ in 1...(surroundings.stretches ? 4 : 1) { await stage.update() }
            let flow = try #require(spread.flows.last), foot = flow.lines.map(\.rect.maxY).max() ?? 0
            #expect(!flow.isOverset && flow.lines.map(\.text).joined() == spread.text.string, "\(paragraphs) paragraphs")
            #expect(spread.sizes[0]?.height == spread.sizes[1]?.height && foot <= (spread.sizes[0]?.height ?? 0) + 0.01)
            let reports = spread.flows.count
            await stage.update()
            #expect(spread.flows.count == reports, "It's still changing.")
        }
    }

    @Test("While one of them is on its way to another height, the others keep up with it, and no text is ever missing")
    func animated() async throws {
        let spread = Spread()
        var seen: Set<CGFloat> = []
        spread.heights[0] = 40
        let stage = Stage(size: CGSize(width: 600, height: 700)) {
            ScrollView {
                TextFlow(spread.text) {
                    VStack {
                        Frame(spread: spread, number: 0)
                        HStack { Frame(spread: spread, number: 1); Frame(spread: spread, number: 2) }
                    }
                }
                .onFlowChange { flow in
                    spread.flows.append(flow)
                    seen.insert(flow.frames[0].columns[0].rect.height)
                    #expect(!flow.isOverset)
                    #expect(flow.frames[1].columns[0].rect.height == flow.frames[2].columns[0].rect.height)
                }
            }
        }
        await animate { spread.heights[0] = spread.heights[0] == 40 ? 200 : 40 } until: { seen.count > 12 }
        await stage.update()
        #expect(seen.count > 12)
        let feet = try #require(spread.flows.last).frames.dropFirst().compactMap { $0.lines.map(\.rect.maxY).max() }
        #expect(feet.count == 2 && abs(feet[0] - feet[1]) < 25, "\(feet)")
    }

    /// A list doesn't lay a row out again if it's going to be as tall as it was. In columns that are equally wide, a frame that
    /// has just been let go can be just that tall to begin with: as tall as it takes to have all of the text in it.
    @Test("A frame that's let go shares the text with the others again, even if that leaves the row as tall as it was by chance",
          arguments: [Arrangement.grid, .inTheWay, .turned])
    func chance(_ arrangement: Arrangement) async throws {
        let table = Table(Layout(surroundings: .list, arrangement: arrangement))
        await table.settle()
        let sizes = table.actual.sizes
        for (number, height) in [(1, 5), (0, 10), (1, 15), (0, 50), (1, 40)] as [(Int, CGFloat)] {
            table.actual.heights[number] = height
            await table.settle()
            table.actual.heights[number] = nil
            await table.settle()
            #expect(table.actual.sizes == sizes, "After frame \(number) was \(height) tall")
            #expect(table.actual.flows.last?.isOverset == false)
        }
    }

    @Test("Frames in different rows of a list share the text as well, and come to rest")
    func rows() async throws {
        let spread = Spread(), stage = Stage(size: CGSize(width: 600, height: 900)) {
            TextFlow(spread.text) { List { ForEach(0..<3) { Frame(spread: spread, number: $0) } } }
                .onFlowChange { spread.flows.append($0) }
        }
        for (paragraphs, height) in [(3, nil), (1, nil), (5, nil), (5, 90), (2, 90), (2, nil), (3, nil)] as [(Int, CGFloat?)] {
            (spread.text, spread.heights[1]) = (Sample.text(Sample.paragraphs(paragraphs)), height)
            for _ in 1...5 { await stage.update() }
            let flow = try #require(spread.flows.last), reports = spread.flows.count
            #expect(!flow.isOverset && flow.lines.map(\.text).joined() == spread.text.string)
            #expect(spread.sizes[0] == spread.sizes[2] && (height == nil) == (spread.sizes[1] == spread.sizes[2]))
            await stage.update()
            #expect(spread.flows.count == reports, "It's still changing.")
        }
    }

    // MARK: Working it out

    @Test("From what becomes of a few heights, it's known what will come of others, or that it won't be less", arguments: 0..<300)
    func stretch(seed: UInt64) {
        var random = Seeded(seed), stretch = Stretch(), highest: CGFloat = 0
        // Something else can be taller, there can be something above it, and a column can divide up what it has too much.
        let least = CGFloat(random.number(0...400)), isLimited = random.number(0...1) == 0, isList = random.number(0...1) == 0
        let more = isLimited ? 0 : CGFloat(random.number(0...80))
        let most = isLimited ? CGFloat(random.number(300...900)) : .infinity
        let tall = isLimited ? 0 : CGFloat(random.number(0...1) * random.number(0...900))
        func real(_ own: CGFloat) -> CGFloat { min(most, max(least, own + more, (own + tall) / 2)) }
        #expect(stretch.height(for: 123) == 123 && stretch.own(for: 123) == 123)
        for _ in 1...4 {
            // Rows of a list end on whole pixels.
            let own = CGFloat(random.number(0...1000)), pixels = CGFloat(isList ? random.number(-1...1) : 0)
            let height = max(0, real(own) + pixels / 3)
            stretch.learn(from: own, to: height)
            highest = max(highest, own)
            #expect(stretch.height(for: own) == height)
            let known = stretch
            stretch.learn(from: own, to: height)
            #expect(stretch == known)
            for _ in 1...10 {
                // If it was expected to be taller than it is, some of the text would have no room.
                let other = CGFloat(random.number(0...Int(highest)))
                #expect(isList || stretch.height(for: other) < real(other) + 0.001)
                // Where a line ends that has to have room.
                let foot = CGFloat(random.number(0...3 * Int(stretch.height(for: highest)))) / 3
                let lowest = stretch.own(for: foot)
                #expect(stretch.height(for: lowest) > foot - 0.02 && (lowest == 0 || stretch.height(for: lowest - 1) < foot))
            }
        }
    }

    @Test("What was known about a frame is forgotten when it was longest ago, or when something else is next to it")
    func forgotten() {
        var stretch = Stretch()
        for own in stride(from: 500, to: 0, by: -10) as StrideTo<CGFloat> { stretch.learn(from: own, to: max(own, 200)) }
        #expect(stretch.height(for: 15) == 200 && stretch.height(for: 75) == 200)
        stretch = Stretch()
        for own in [100, 200, 300] as [CGFloat] { stretch.learn(from: own, to: own + 40) }
        #expect(stretch.height(for: 250) == 290 && stretch.height(for: 500) == 540 && stretch.own(for: 500) == 460)
        stretch.learn(from: 200, to: 420)
        #expect(stretch.height(for: 200) == 420 && stretch.height(for: 500) == 500 && stretch.height(for: 150) == 370)
        stretch.learn(from: 150, to: 420)
        #expect(stretch.height(for: 170) == 420 && stretch.height(for: 100) == 420 && stretch.height(for: 600) == 600)
        stretch.learn(from: 200, to: 90)
        #expect(stretch.height(for: 80) == 80 && stretch.height(for: 95) == 90 && stretch.height(for: 1000) == 90)
    }
}

/// What's in the frames, and how SwiftUI has laid them out.
@Observable @MainActor private final class Spread {
    var text = Sample.text(Sample.paragraphs(3))
    var width: CGFloat = 420
    /// How tall frames are told to be, by their numbers.
    var heights: [Int: CGFloat] = [:]
    /// How tall those that aren't told would like to be. If this is `nil` they have to find out.
    var ideal: CGFloat?

    @ObservationIgnored fileprivate(set) var sizes: [Int: CGSize] = [:]
    @ObservationIgnored var flows: [StoryFlow] = []
}

private struct Frame: View {
    let spread: Spread
    let number: Int
    var columns = 1
    var isEllipse = false
    var order = 0
    var height: CGFloat?

    var body: some View {
        frame
            .background { GeometryReader { let _ = spread.sizes[number] = $0.size; Color.clear } }
            .frame(idealHeight: spread.ideal)
            .frame(height: spread.heights[number] ?? height)
    }

    @ViewBuilder private var frame: some View {
        if isEllipse {
            TextFlowFrame(columns: columns, shape: Ellipse(), order: order)
        } else {
            TextFlowFrame(columns: columns, order: order)
        }
    }
}

/// The same layout twice: with frames that find out how tall they have to be, and with frames that have an ideal height.
@MainActor private final class Table {
    let actual = Spread(), other = Spread()
    let layout: SharedHeightTests.Layout
    private let stage: Stage, otherStage: Stage

    init(_ layout: SharedHeightTests.Layout) {
        other.ideal = 100
        func stage(_ spread: Spread) -> Stage {
            Stage(size: CGSize(width: 600, height: 900)) {
                layout.surroundings(
                    TextFlow(spread.text, wrapping: .optimal) { layout.arrangement(spread) }
                        .onFlowChange { spread.flows.append($0) }
                        .frame(width: spread.width)
                )
            }
        }
        self.layout = layout
        (self.stage, otherStage) = (stage(actual), stage(other))
    }

    /// Lets everything come to rest. That happens at once, but not in a list.
    func settle() async { for _ in 1...(layout.surroundings.stretches ? 4 : 1) { await stage.update() } }

    /// Whether the text fits in the other layout if its frames have this for their ideal height, or if one of them is that tall.
    private func fits(_ height: CGFloat, in frame: Int?) async throws -> Bool {
        if let frame {
            other.heights[frame] = height
        } else {
            // A lazy stack never looks again at what has no height.
            other.ideal = max(height, 0x1p-10)
        }
        for _ in 1...(layout.surroundings.stretches ? 2 : 1) { await otherStage.update() }
        return try #require(other.flows.last).oversetRange == nil
    }

    /// The least height at which the text fits, or `nil` if there's none. The frames of the other layout are left with that.
    private func leastHeight(near guess: CGFloat, in frame: Int? = nil) async throws -> CGFloat? {
        var tooLow: CGFloat = -1, enough: CGFloat?, next = max(0, guess - 1), step: CGFloat = 1
        while true {
            let fits = try await fits(next, in: frame)
            if fits { enough = next } else { tooLow = next }
            if let enough, enough - tooLow <= 1 {
                if !fits { _ = try await self.fits(enough, in: frame) }
                return enough
            }
            next = enough.map { max(((tooLow + $0) / 2).rounded(.down), fits ? $0 - step : tooLow + step) } ?? tooLow + step
            next = min(max(next, tooLow + 1), (enough ?? .infinity) - 1)
            step *= 4
            if next > 20_000 { return nil }
        }
    }

    /// Checks that the text is where it is in the other layout with the least height at which it all fits.
    func expectLeastHeight(_ name: String, line: Int = #line) async throws {
        let place = SourceLocation(fileID: #fileID, filePath: #filePath, line: line, column: 1)
        (other.text, other.width, other.heights) = (actual.text, actual.width, actual.heights)
        let flow = try #require(actual.flows.last)
        let free = (layout.arrangement == .three ? [0, 1, 2] : [0, 1]).filter { actual.heights[$0] == nil }
        // Where there's more than one height that's the least of those near it, the one they've found is as good as any.
        let guess = free.compactMap { actual.sizes[$0]?.height }.min() ?? 100
        guard let least = try await leastHeight(near: guess.rounded(.up)) else {
            // There's no height at which it fits, so it's enough that the text goes as far as it can.
            #expect(flow.isOverset, "\(name): it doesn't fit", sourceLocation: place)
            return
        }
        #expect(!flow.isOverset && flow.lines.map(\.text).joined() == actual.text.string, "\(name): \(sizes)",
                sourceLocation: place)
        // If there's only one, it asks for what the text in it needs, though it may get more than that anyway. A list makes it
        // taller by 14 points on iOS 18, and by part of a pixel later on, which can be just what the last line would need.
        if free.count == 1, let height = other.sizes[free[0]]?.height, height > least + 0.01 {
            let needed = try #require(try await leastHeight(near: height.rounded(.up), in: free[0]))
            other.heights[free[0]] = nil
            _ = try await fits(needed, in: nil)
        }
        let expected: StoryFlow = try #require(other.flows.last), difference = flow.difference(from: expected)
        #expect(difference == nil, "\(name), with \(least) points: \(difference ?? "")\n\(sizes)", sourceLocation: place)
        for (number, size) in other.sizes {
            let actual = actual.sizes[number] ?? .zero
            #expect(abs(actual.height - size.height) < 0.6 && abs(actual.width - size.width) < 0.6,
                    "\(name): frame \(number) is \(actual) and not \(size)", sourceLocation: place)
        }
    }

    private var sizes: String {
        actual.sizes.keys.sorted().map { "\($0): \(actual.sizes[$0]!.height), \(other.sizes[$0]?.height ?? -1)" }
            .joined(separator: "; ")
    }
}
