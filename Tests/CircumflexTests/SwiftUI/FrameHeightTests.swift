import SwiftUI
import Testing
import UIKit
@testable import Circumflex

/// A frame that isn't told how tall to be has to be exactly as tall as its text needs. What says so here is the same flow in a
/// frame that is told: everything fits at that height, and doesn't a point lower.
@Suite("Text frames that aren't offered a height") @MainActor
struct FrameHeightTests {
    private let article = Article()

    /// Checks that the frame is as tall as it has to be, with what there is to spare on top, and that it was reported so.
    private func expectLeastHeight(_ name: String, spare: CGFloat = 0, in number: Int = 0, line: Int = #line) throws {
        let place = SourceLocation(fileID: #fileID, filePath: #filePath, line: line, column: 1)
        let flow = try #require(article.flows.last), height = try #require(article.sizes[number]).height
        #expect(!flow.isOverset && !flow.frames[number].lines.isEmpty, "\(name): there's text left over", sourceLocation: place)
        #expect(flow.frames[number].columns.allSatisfy { $0.rect.height == height },
                "\(name): the frame is \(height) tall, and its columns are \(flow.frames[number].columns.map(\.rect.height))",
                sourceLocation: place)
        let difference = flow.difference(from: article.flow(height: height))
        #expect(difference == nil, "\(name): \(difference ?? "")", sourceLocation: place)
        let least = height - spare
        #expect(article.flow(height: least)?.isOverset == false && article.flow(height: least - 1)?.isOverset == true,
                "\(name): \(least) isn't the least height, and the frame is \(height) tall", sourceLocation: place)
    }

    /// Places that let what's in them be as tall as it likes.
    enum Surroundings: CaseIterable {
        case scrollView, stack, lazyStack, list, form, grid, row, fixedSize, fixedSizeInList

        @MainActor @ViewBuilder func callAsFunction(_ content: some View) -> some View {
            switch self {
            case .scrollView: ScrollView { content }
            case .stack: ScrollView { VStack { Text("Above"); content; Text("Below") } }
            case .lazyStack: ScrollView { LazyVStack { content } }
            case .list: List { content }
            case .form: Form { content }
            case .grid: ScrollView { Grid { GridRow { content; Text("Beside it") } } }
            case .row: ScrollView { HStack { Text("Beside it"); content } }
            case .fixedSize: content.fixedSize(horizontal: false, vertical: true)
            case .fixedSizeInList: List { content.fixedSize(horizontal: false, vertical: true) }
            }
        }

        /// How much taller they make any view that would be 100 points tall and takes what it's offered.
        @MainActor var spare: CGFloat {
            var height: CGFloat = 0
            _ = Stage(size: CGSize(width: 600, height: 700)) {
                self(GeometryReader { let _ = height = $0.size.height; Color.clear }.frame(idealHeight: 100))
            }
            return height - 100
        }
    }

    @Test("It's as tall as its text from the first, wherever it is, and with several columns as low as they can be",
          arguments: Surroundings.allCases, 1...3)
    func leastHeight(_ surroundings: Surroundings, columns: Int) async throws {
        article.columns = columns
        let stage = Stage(size: CGSize(width: 600, height: 700)) { surroundings(ArticleView(article: article)) }
        // Nothing's drawn before this, so nobody has seen it any other way.
        try expectLeastHeight("At first", spare: surroundings.spare)
        #expect(article.flows.count == 1 && article.changes == 1)
        await stage.update()
        #expect(article.flows.count == 1 && article.changes == 1)
    }

    @Test("There's nothing to spare but in iOS 18's lists, and a flow that has a fixed size doesn't take it",
          arguments: Surroundings.allCases)
    func spare(_ surroundings: Surroundings) {
        if #unavailable(iOS 26), [.list, .form].contains(surroundings) {
            #expect(surroundings.spare > 0)
        } else {
            #expect(surroundings.spare == 0)
        }
    }

    @Test("An ellipse is as tall as it has to be for the text in it, whatever is in the way of that",
          arguments: [Surroundings.scrollView, .lazyStack, .fixedSize, .fixedSizeInList, .list], 1...3)
    func ellipse(_ surroundings: Surroundings, columns: Int) async throws {
        (article.columns, article.isEllipse) = (columns, true)
        let stage = Stage(size: CGSize(width: 600, height: 900)) { surroundings(ArticleView(article: article)) }
        let picture = CGRect(x: 150, y: 90, width: 100, height: 60)
        var heights: [CGFloat?] = []
        for (paragraphs, picture) in [(2, nil), (2, picture), (5, picture), (1, nil), (1, picture)] as [(Int, CGRect?)] {
            (article.text, article.picture) = (Sample.text(Sample.paragraphs(paragraphs)), picture)
            for _ in 1...2 { await stage.update() }
            let name = "With \(paragraphs) paragraphs\(picture == nil ? "" : " and a picture")"
            try expectLeastHeight(name, spare: surroundings.spare)
            heights.append(article.sizes[0]?.height)
        }
        #expect(Set(heights).count == 5, "\(heights)")
    }

    @Test("What's in the way of the text counts, and when it moves, grows or goes, the frame keeps up",
          arguments: [Surroundings.scrollView, .list, .fixedSizeInList], 1...3)
    func inTheWay(_ surroundings: Surroundings, columns: Int) async throws {
        article.columns = columns
        article.picture = CGRect(x: 60, y: 40, width: 120, height: 90)
        let stage = Stage(size: CGSize(width: 600, height: 700)) { surroundings(ArticleView(article: article)) }
        let spare = surroundings.spare
        await stage.update()
        try expectLeastHeight("At first", spare: spare)
        var heights = [article.sizes[0]?.height]
        for (name, picture) in [
            ("moved", CGRect(x: 200, y: 100, width: 120, height: 90)), ("larger", CGRect(x: 100, y: 60, width: 200, height: 160)),
            ("at the foot", CGRect(x: 0, y: 150, width: 390, height: 300)), ("gone", nil),
        ] {
            article.picture = picture
            await stage.update()
            try expectLeastHeight(name, spare: spare)
            heights.append(article.sizes[0]?.height)
        }
        #expect(Set(heights).count > 3, "\(heights)")
    }

    @Test("When the text changes, or the room it has, the frame's height does too", arguments: 1...2)
    func changes(columns: Int) async throws {
        article.columns = columns
        article.picture = CGRect(x: 60, y: 40, width: 120, height: 90)
        let stage = Stage(size: CGSize(width: 900, height: 700)) { ScrollView { ArticleView(article: article) } }
        var heights: [CGFloat?] = []
        for (name, paragraphs, width) in [("at first", 3, 400.0), ("turned", 3, 840), ("longer", 9, 840), ("turned back", 9, 400),
                                          ("shorter", 1, 400)] {
            (article.text, article.width) = (Sample.text(Sample.paragraphs(paragraphs)), width)
            await stage.update()
            try expectLeastHeight(name)
            heights.append(article.sizes[0]?.height)
        }
        #expect(Set(heights).count == 5)
        (article.text, article.picture) = (NSAttributedString(), nil)
        await stage.update()
        #expect(try #require(article.sizes[0]).height < 0.01)
    }

    @Test("When the text opens for something, the frame gets taller by what that takes, and goes back when it's gone",
          arguments: [Surroundings.scrollView, .list], 1...2)
    func opening(_ surroundings: Surroundings, columns: Int) async throws {
        (article.columns, article.behavior) = (columns, .makeRoom)
        let stage = Stage(size: CGSize(width: 600, height: 700)) { surroundings(ArticleView(article: article)) }
        let spare = surroundings.spare
        await stage.update()
        try expectLeastHeight("At first", spare: spare)
        let closed = try #require(article.sizes[0]).height, words = try #require(article.flows.last).lines.map(\.text)
        article.picture = CGRect(x: 0, y: 50, width: 400, height: 90)
        await stage.update()
        try expectLeastHeight("opened", spare: spare)
        let opened = try #require(article.sizes[0]).height
        #expect(opened >= closed + 90 && opened < closed + 150, "\(closed), \(opened)")
        #expect(try #require(article.flows.last).lines.map(\.text) == words)
        article.picture = nil
        await stage.update()
        #expect(try #require(article.sizes[0]).height == closed)
    }

    /// SwiftUI shows everything on whole pixels. That mustn't take anything from the width that the height was worked out for.
    @Test("It has room for its text at any width, even if a hair less would take another line")
    func hair() async throws {
        let alone = TextByItself(PageStory(id: "", text: article.text, frames: [], wrapping: .optimal), TextByItself.Composer())
        let stage = Stage(size: CGSize(width: 900, height: 700)) {
            ScrollView { ArticleView(article: article).frame(width: article.width) }
        }
        var last: CGFloat = 0, widths = 0
        for width in stride(from: 200.1, to: 400, by: 0.13) {
            let height = alone.height(in: [FrameShape(PageItem.TextFrame(), width: width)])
            defer { last = height }
            guard height < last else { continue }
            article.width = width
            await stage.update()
            try expectLeastHeight("\(width) points wide")
            widths += 1
        }
        #expect(widths > 10)
    }

    /// The picture goes where the frame's height puts it, and the frame's height is up to the picture.
    @Test("A picture that moves when the frame grows doesn't keep it from coming to rest with room for everything",
          arguments: [Alignment.center, .bottom, .bottomTrailing], 1...3)
    func dependent(_ alignment: Alignment, columns: Int) async throws {
        article.columns = columns
        article.alignment = alignment
        var random = Seeded(7)
        let stage = Stage(size: CGSize(width: 600, height: 700)) { ScrollView { ArticleView(article: article) } }
        for _ in 1...25 {
            let paragraphs = random.number(1...8), size = CGSize(width: random.number(20...380), height: random.number(20...200))
            article.text = Sample.text(Sample.paragraphs(paragraphs))
            article.picture = CGRect(origin: .zero, size: size)
            await stage.update()
            let name = "\(paragraphs) paragraphs, \(size)", flow = try #require(article.flows.last)
            let height = try #require(article.sizes[0]).height, foot = try #require(flow.lines.map(\.rect.maxY).max())
            #expect(!flow.isOverset && foot <= height + 0.01, "\(name): \(height), and the text ends at \(foot)")
            // Some lines are all that's too much, or as much as the picture is if it's below the text.
            let picture = try #require(article.picturePlace(height: height))
            #expect(height - max(foot, picture.maxY) < 70, "\(name): \(height), but the text ends at \(foot)")
            // The columns are as low as they can be all the same, unless the frame is only there to be as tall as the picture.
            let least = flow.frames[0].columns[0].rect.height
            let difference = flow.difference(from: article.flow(height: least, picture: picture))
            #expect(difference == nil, "\(name): \(difference ?? "")")
            #expect(least == size.height || article.flow(height: least - 1, picture: picture)?.isOverset == true,
                    "\(name): there's room for all of it in less than \(least)")
            let changes = article.changes, reports = article.flows.count
            await stage.update()
            #expect(article.changes == changes && article.flows.count == reports, "\(name): it's still changing")
        }
    }

    @Test("If there's no height at which the text fits, the frame is as tall as it would be with nothing in the way")
    func closed() async throws {
        let stage = Stage(size: CGSize(width: 600, height: 700)) {
            ScrollView {
                TextFlow(article.text, wrapping: .optimal) {
                    TextFlowFrame().overlay { if article.picture != nil { Color.red.textFlowsAround() } }
                        .measured(by: article, as: 0)
                }
                .onFlowChange { article.flows.append($0) }
            }
        }
        let height = try #require(article.sizes[0]).height
        #expect(height > 100 && article.flows.last?.isOverset == false)
        article.picture = .zero
        await stage.update()
        #expect(article.sizes[0]?.height == height && article.flows.last?.isOverset == true)
        let changes = article.changes, reports = article.flows.count
        await stage.update()
        #expect(article.changes == changes && article.flows.count == reports)
        article.picture = nil
        await stage.update()
        #expect(article.sizes[0]?.height == height && article.flows.last?.isOverset == false)
    }

    @Test("If there's a letter that no column could hold, the frame is as tall as what comes before it", arguments: 1...3)
    func tooWide(columns: Int) async throws {
        let words = "The quick brown fox jumps over the lazy dog, and the letter that comes next is wider than the page."
        (article.text, article.columns) = (Sample.text(words), columns)
        let stage = Stage(size: CGSize(width: 600, height: 700)) { ScrollView { ArticleView(article: article) } }
        let height = try #require(article.sizes[0]).height
        #expect(height > 0 && article.flows.last?.isOverset == false)
        let text = NSMutableAttributedString(attributedString: Sample.text(words + "\n"))
        text.append(Sample.text("W", font: .systemFont(ofSize: 600)))
        text.append(Sample.text(" is that letter."))
        article.text = text
        await stage.update()
        #expect(article.sizes[0]?.height == height && article.flows.last?.oversetRange?.location == words.count + 1)
    }

    @Test("In a chain, a frame takes the text that those with a height leave over, wherever it is, and gives way when they grow",
          arguments: [true, false])
    func chain(isLast: Bool) async throws {
        let stage = Stage(size: CGSize(width: 600, height: 700)) {
            ScrollView {
                TextFlow(article.text, wrapping: .optimal) {
                    VStack(spacing: 0) {
                        TextFlowFrame(order: isLast ? 0 : 1).frame(width: 300, height: article.height)
                            .measured(by: article, as: 0)
                        TextFlowFrame(columns: 2).frame(width: 400).measured(by: article, as: 1)
                    }
                }
                .onFlowChange { article.flows.append($0) }
            }
        }
        var heights: [CGFloat] = []
        for height in [100, 200, 40, 5000] as [CGFloat] {
            article.height = height
            await stage.update()
            let flow = try #require(article.flows.last), free = try #require(article.sizes[1]).height
            #expect(!flow.isOverset && flow.lines.map(\.text).joined() == article.text.string)
            let frame = flow.frames[isLast ? 1 : 0], foot = frame.lines.map(\.rect.maxY).max() ?? 0
            #expect(frame.columns.allSatisfy { abs($0.rect.height - free) < 0.01 } && foot > free - 18)
            heights.append(free)
        }
        #expect(heights[2] > heights[0] && heights[0] > heights[1] && heights[1] > 1 && heights[3] < 0.01, "\(heights)")
    }

    @Test("A frame that's told how tall to be after all is that tall, whether its text fits or not",
          arguments: [60, 900] as [CGFloat])
    func told(height: CGFloat) async throws {
        article.columns = 2
        let stage = Stage(size: CGSize(width: 600, height: 700)) {
            ScrollView {
                TextFlow(article.text, wrapping: .optimal) {
                    TextFlowFrame(columns: 2).measured(by: article, as: 0)
                        .frame(minHeight: height > 500 ? height : nil, maxHeight: height > 500 ? nil : height)
                }
                .onFlowChange { article.flows.append($0) }
            }
            .frame(width: article.width)
        }
        await stage.update()
        let flow = try #require(article.flows.last)
        #expect(article.sizes[0]?.height == height && article.flows.count == 1)
        #expect(flow.difference(from: article.flow(height: height)) == nil && flow.isOverset == (height < 500))
    }

    /// How a frame is changed, and how much of its height is left.
    enum Change: CaseIterable {
        case turned, larger, smaller, slanted, flipped

        var transform: CGAffineTransform {
            switch self {
            case .turned: CGAffineTransform(rotationAngle: 0.4)
            case .larger: CGAffineTransform(scaleX: 1.5, y: 1.5)
            case .smaller: CGAffineTransform(scaleX: 0.5, y: 0.8)
            case .slanted: CGAffineTransform(a: 1, b: 0, c: 0.3, d: 1, tx: 0, ty: 0)
            case .flipped: CGAffineTransform(scaleX: -1, y: 1)
            }
        }
        var scale: CGFloat { self == .turned ? 1 : transform.d }
    }

    @Test("A frame that's turned, scaled or slanted has room for its text", arguments: Change.allCases)
    func transformed(_ change: Change) async throws {
        let stage = Stage(size: CGSize(width: 600, height: 700)) {
            ScrollView {
                TextFlow(article.text, wrapping: .optimal) {
                    TextFlowFrame(columns: 2).measured(by: article, as: 0).transformEffect(change.transform)
                        .overlay { Color.red.frame(width: 100, height: 60).textFlowsAround() }
                }
                .onFlowChange { article.flows.append($0) }
            }
        }
        await stage.update()
        let flow = try #require(article.flows.last), height = try #require(article.sizes[0]).height
        let foot = try #require(flow.lines.map(\.rect.maxY).max()) / change.scale
        #expect(!flow.isOverset && foot <= height + 0.1 && foot > height - 60,
                "The text ends at \(foot) and the frame at \(height)")
    }

    // MARK: Working it out

    @Test("The least height is the least at which it fits, whatever the first guess", arguments: [1, 2, 7])
    func search(columns: Int) {
        for least in [1, 2, 3, 19, 20, 21, 40, 41, 340, 341, 9_999, 400_000] as [CGFloat] {
            for guess in [nil, 0, 1, least - 1, least, least + 1, 60, 500_000] as [CGFloat?] {
                for spread in [1, 1.7, CGFloat(columns)] {
                    var tries = 0
                    let found = Circumflex.leastHeight(columns: columns, near: guess) { height in
                        tries += 1
                        return height < least ? nil : columns == 1 ? least : min(height, least * spread)
                    }
                    #expect(found == least && tries < (guess == least ? 3 : 45),
                            "\(found ?? -1) and not \(least), after \(tries), from \(guess ?? -1)")
                }
            }
        }
        #expect(Circumflex.leastHeight(columns: columns) { _ in nil } == nil)
        #expect(Circumflex.leastHeight(columns: columns) { _ in 0 } == 0)
        #expect(Circumflex.leastHeight(columns: columns) { _ in .nan } == 0)
    }

    /// Tells frames that would be 500 points tall by themselves how tall they have to be.
    private func meet(_ height: CGFloat?, by heights: FrameHeights) {
        heights.meet(FrameHeights.Need(rule: heights.rule, sharers: [], stretches: [], byThemselves: 500, height: height))
    }

    /// What a frame needs at each height is drawn at random, so there's no sense in it whatever.
    @Test("A frame comes to rest in a few steps, whatever its height does to what it needs", arguments: 0..<300)
    func settles(seed: UInt64) {
        var random = Seeded(seed), needs: [CGFloat: CGFloat?] = [:], steps = 0
        let heights = FrameHeights()
        func height() -> CGFloat { 500 + (heights.rule.extra ?? 0) }
        func need() -> CGFloat? {
            if let known = needs[height()] { return known }
            let need = Int.random(in: 0..<20, using: &random) == 0 ? nil : CGFloat(Int.random(in: 440...560, using: &random))
            needs[height()] = need
            return need
        }
        while steps < 30 {
            let rule = heights.rule
            meet(need(), by: heights)
            if heights.rule == rule { break }
            steps += 1
        }
        #expect(steps <= 13)
        if heights.rule.extra != nil {
            #expect(need().map { $0 <= height() } == true, "It came to rest without being tall enough.")
        }
        // When something else changes, what went before doesn't matter.
        for height in [300, 700, 301] as [CGFloat] {
            meet(height, by: heights)
            meet(height, by: heights)
            #expect(heights.rule.extra == height - 500)
        }
    }

    @Test("Frames that keep each other from coming to rest are stopped until the app has had time for something else")
    func stopped() async {
        let heights = FrameHeights()
        func change() -> Int {
            var changes = 0
            for step in 1...1000 {
                let rule = heights.rule, height: CGFloat = [510, 501, 502, 503][step % 4]
                meet(height, by: heights)
                if heights.rule != rule { changes += 1 }
                meet(height, by: heights)
            }
            return changes
        }
        #expect((10...50).contains(change()))
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
        #expect(change() > 10)
    }
}

extension StoryFlow {
    /// What's in the first place where another flow goes a different way, or `nil` if it's the same.
    func difference(from other: StoryFlow?) -> String? {
        guard let other else { return "there's nothing to compare it with" }
        for (a, b) in zip(lines, other.lines) where a.range != b.range || abs(a.rect.minX - b.rect.minX) > 0.01
            || abs(a.rect.minY - b.rect.minY) > 0.01 {
            return "“\(a.text)” is at \(a.rect.origin), and “\(b.text)” at \(b.rect.origin)"
        }
        return lines.count == other.lines.count && oversetRange == other.oversetRange ? nil : "one has more lines than the other"
    }
}

/// An article with a picture, as large as it's told to be or as its text needs.
@Observable @MainActor private final class Article {
    var text = Sample.text(Sample.paragraphs(3))
    var columns = 1
    var isEllipse = false
    var width: CGFloat = 400
    var height: CGFloat?
    /// Where it is from the top left, or how large it is if it's somewhere else.
    var picture: CGRect?
    var alignment = Alignment.topLeading
    var behavior = Runaround.Behavior.beside

    /// How large SwiftUI has made the frames.
    @ObservationIgnored private(set) var sizes: [Int: CGSize] = [:]
    /// How often that has changed.
    @ObservationIgnored private(set) var changes = 0
    /// What has been reported.
    @ObservationIgnored var flows: [StoryFlow] = []

    func note(_ size: CGSize, of frame: Int) {
        guard sizes[frame] != size else { return }
        sizes[frame] = size
        changes += 1
    }

    /// Where the picture is, from the frame's top left, when the frame is this tall.
    func picturePlace(height: CGFloat) -> CGRect? {
        guard let picture, let width = sizes[0]?.width, alignment != .topLeading else { return picture }
        let x = width - picture.width, y = height - picture.height
        return CGRect(x: alignment == .bottomTrailing ? x : x / 2, y: alignment == .center ? y / 2 : y,
                      width: picture.width, height: picture.height)
    }

    /// Where the text goes in the same article, if its frame is told to be this tall, and its picture perhaps to be here.
    func flow(height: CGFloat, picture place: CGRect? = nil) -> StoryFlow? {
        let copy = Article()
        (copy.text, copy.columns, copy.isEllipse) = (text, columns, isEllipse)
        (copy.width, copy.height) = (sizes[0]?.width ?? width, height)
        (copy.picture, copy.alignment) = place == nil ? (picture, alignment) : (place, .topLeading)
        copy.behavior = behavior
        _ = Stage(size: CGSize(width: 900, height: 900)) { ArticleView(article: copy) }
        return copy.flows.last
    }
}

private struct ArticleView: View {
    let article: Article

    var body: some View {
        TextFlow(article.text, wrapping: .optimal) {
            ZStack(alignment: article.alignment) {
                Group {
                    if article.isEllipse {
                        TextFlowFrame(columns: article.columns, shape: Ellipse())
                    } else {
                        TextFlowFrame(columns: article.columns)
                    }
                }
                .frame(height: article.height).measured(by: article, as: 0)
                if let picture = article.picture {
                    Color.red.frame(width: picture.width, height: picture.height)
                        .textFlowsAround(behavior: article.behavior)
                        .offset(x: picture.minX, y: picture.minY)
                }
            }
        }
        .onFlowChange { article.flows.append($0) }
        .frame(maxWidth: article.width)
    }
}

private extension View {
    func measured(by article: Article, as number: Int) -> some View { background { Ruler(article: article, number: number) } }
}

/// Finds out how large SwiftUI has made what it's behind.
private struct Ruler: View {
    let article: Article
    let number: Int

    // `onChange` would miss some of what happens in a single update.
    var body: some View { GeometryReader { let _ = article.note($0.size, of: number); Color.clear } }
}
