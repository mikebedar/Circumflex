import SwiftUI
import Testing
import UIKit
@testable import Circumflex

/// Text that goes around other text, line by line. What comes of it when a quote is turned, scaled or turned over is checked with
/// everything else there is to run around, in `TextFlowsAroundTests`.
@Suite("Text running around the lines of other text") @MainActor
struct TextLinesTests {
    nonisolated static let quotes = [
        "I went to the woods because I wished to live deliberately, to front only the essential facts of life.",
        "It is not down in any map; true places never are.",
        "Все счастливые семьи похожи друг на друга, каждая несчастливая семья несчастлива по-своему.",
        "הזמן אינו אלא הנחל שבו אני יוצא לדוג בו כל הבוקר ואני שותה ממנו",
        "الوقت ليس سوى الجدول الذي أذهب إليه لصيد السمك في كل صباح",
        "세 살 버릇 여든까지 간다는 말이 있듯이 어릴 때 몸에 밴 버릇은 늙어서도 고치기 힘들다",
        "A first paragraph that goes on\nand a second\n\nand a last one, after a gap, that takes a few lines",
        "He wrote שלום 123 and then עולם 4.50, and later on זה טקסט 12 or ארוך 3, and that was all of it.",
        "הוא כתב Words 12 ואז English 4.50 ועוד Several זה טקסט ארוך 123 מספיק לשלוש שורות",
        "example.com/\u{200B}some/\u{200B}long/\u{200B}path/\u{200B}that/\u{200B}goes/\u{200B}on/\u{200B}for/\u{200B}three/\u{200B}lines",
        "An incom\u{AD}pre\u{AD}hen\u{AD}sible counter\u{AD}revolu\u{AD}tion\u{AD}ary in an extra\u{AD}ordi\u{AD}nary situ\u{AD}ation is a char\u{AD}acter.",
    ]

    /// There's nothing to see of the space that most lines end in, and SwiftUI doesn't say that it's one.
    @Test("A line goes from its first letter to its last, wherever it is and in any script",
          arguments: quotes, [TextAlignment.leading, .center, .trailing])
    func words(of quote: String, _ alignment: TextAlignment) async throws {
        try await expectWordsWhereTheyAre(in: Text(quote), alignment)
    }

    @Test("Symbols and pictures in the text count like letters, and so does what's put where it's cut off",
          arguments: [TextAlignment.leading, .center, .trailing])
    func otherGlyphs(_ alignment: TextAlignment) async throws {
        let opening = Image(systemName: "quote.opening"), closing = Image(systemName: "quote.closing"), quote = Self.quotes[0]
        try await expectWordsWhereTheyAre(in: Text("\(opening) \(quote) \(closing)"), alignment)
        let picture = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 18)).image { $0.fill(CGRect(x: 0, y: 0, width: 40, height: 18)) }
        try await expectWordsWhereTheyAre(in: Text("\(Image(uiImage: picture)) \(quote) \(Image(uiImage: picture))"), alignment)
        try await expectWordsWhereTheyAre(in: Text(quote).lineLimit(2), alignment)
    }

    private func expectWordsWhereTheyAre(in quote: some View, _ alignment: TextAlignment) async throws {
        for font in ["Georgia", "Baskerville-Italic", "AvenirNext-Regular"] {
            let shown = Shown(), stage = Stage {
                quote.font(.custom(font, size: 24)).foregroundStyle(.black).multilineTextAlignment(alignment)
                    .frame(width: 290)
                    .tellingWhereTextIs()
                    .overlayPreferenceValue(TextFlowPart.Key.self) { parts in
                        GeometryReader { geometry in
                            let _ = shown.lines = parts.compactMap(\.text).flatMap { text in
                                text.lines.map { $0.offsetBy(dx: geometry[text.anchors][0].x, dy: geometry[text.anchors][0].y) }
                            }
                            Color.clear
                        }
                    }
                    .frame(width: 600, height: 400, alignment: .topLeading).background(.white)
            }
            await stage.update()
            let ink = stage.photograph().ink
            #expect(shown.lines.count > 1)
            for line in shown.lines {
                // Tails and accents of the lines above and below may reach into this one.
                let middle = Int(line.minY + line.height * 0.1)..<Int(line.minY + line.height * 0.9)
                let runs = ink[middle].joined(), left = try #require(runs.map(\.lowerBound).min())
                let right = try #require(runs.map(\.upperBound).max())
                // Letters don't fill all of the room they have, but there's less left than a space.
                #expect(abs(line.minX - CGFloat(left)) < 4.5 && abs(line.maxX - CGFloat(right)) < 4.5,
                        "\(font): the words are from \(left) to \(right), and \(line) is what text runs around")
            }
        }
    }

    @Test("There's no way through between two lines, however far apart they are")
    func betweenLines() throws {
        let flow = try Stage.flow {
            VStack(spacing: 120) {
                Text("Above")
                Text("Below")
            }
            .textFlowsAround(.lines, outset: 0)
        }
        #expect(flow.lines.contains { $0.rect.minX < 300 && $0.rect.maxX > 300 && $0.rect.maxY < 130 })
        #expect(flow.lines.contains { $0.rect.minX < 300 && $0.rect.maxX > 300 && $0.rect.minY > 270 })
        #expect(!flow.lines.contains { $0.rect.minX < 300 && $0.rect.maxX > 300 && $0.rect.minY > 130 && $0.rect.maxY < 270 })
    }

    @Test("Something beside the text isn't in the way, unless it has a runaround of its own", arguments: [false, true])
    func besideText(hasItsOwn: Bool) throws {
        let flow = try Stage.flow {
            HStack(spacing: 0) {
                let ornament = Color.clear.frame(width: 80, height: 100)
                if hasItsOwn { ornament.textFlowsAround(outset: 5) } else { ornament }
                Text("A quote").frame(width: 120)
            }
            .textFlowsAround(.lines, outset: 5)
        }
        func isClear(_ box: CGRect) -> Bool { !flow.lines.contains { $0.rect.intersects(box) } }
        #expect(isClear(CGRect(x: 200, y: 150, width: 80, height: 100).insetBy(dx: -4, dy: -4)) == hasItsOwn)
        #expect(isClear(CGRect(x: 330, y: 195, width: 20, height: 10)))
    }

    @Test("Text that has no words is no obstacle")
    func empty() throws {
        let plain = try Stage.flow { EmptyView() }
        let quote = try Stage.flow { Text("").frame(width: 200, height: 100).textFlowsAround(.lines) }
        let flow = try Stage.flow {
            TextFlow(AttributedString()) { TextFlowFrame() }.frame(width: 200, height: 100).textFlowsAround(.lines)
        }
        #expect(quote.lines.map(\.rect) == plain.lines.map(\.rect) && flow.lines.map(\.rect) == plain.lines.map(\.rect))
    }

    @Test("A view that SwiftUI tells of no text in is gone around by its box")
    func noText() throws {
        let box = try Stage.flow { Color.clear.frame(width: 200, height: 100).textFlowsAround(outset: 5) }
        for thing in [AnyView(Color.clear), AnyView(TextField("", text: .constant("Some words"), axis: .vertical))] {
            let flow = try Stage.flow { thing.frame(width: 200, height: 100).textFlowsAround(.lines, outset: 5) }
            #expect(flow.lines.map(\.rect) == box.lines.map(\.rect))
        }
    }

    /// SwiftUI doesn't say where the lines of a field are, but a text behind it with the same words has the same ones.
    @Test("Text makes room for a quote as it's typed into a field, and takes it back")
    func typed() async throws {
        let draft = Draft(), font = UIFont(name: "Georgia", size: 24)!
        func article(@ViewBuilder around quote: @escaping () -> some View, report: @escaping (StoryFlow) -> Void) -> Stage {
            Stage {
                TextFlow(Sample.text(Sample.paragraphs(12)), wrapping: .character) {
                    ZStack {
                        TextFlowFrame()
                        quote().font(Font(font)).multilineTextAlignment(.center).frame(width: 200)
                            .textFlowsAround(.lines, outset: 6)
                    }
                }
                .onFlowChange(report)
            }
        }
        var aroundText: StoryFlow?, aroundField: StoryFlow?, widths: [CGFloat] = []
        let text = article { Text(draft.words) } report: { aroundText = $0 }
        let field = article {
            TextField("", text: Bindable(draft).words, axis: .vertical).background { Text(draft.words).hidden() }
        } report: { aroundField = $0 }
        for words in ["", "A", "A pond", "A pond in the woods, and a cabin", "A pond in the woods", "A pond", ""] {
            draft.words = words
            await text.update()
            await field.update()
            let lines = try #require(aroundText).lines
            #expect(aroundField?.lines.map(\.rect) == lines.map(\.rect), "“\(words)”")
            let gap = zip(lines, lines.dropFirst()).filter { $0.rect.minY == $1.rect.minY }.map { $1.rect.minX - $0.rect.maxX }.max()
            widths.append(gap ?? 0)
            if !words.isEmpty, words.count < 10 {
                // There may be room left that the next letter was too wide for.
                let room = (gap ?? 0) - (words as NSString).size(withAttributes: [.font: font]).width - 12
                #expect(room > -0.1 && room < 14, "“\(words)”: \(room)")
            }
        }
        #expect(widths[0] == 0 && widths[1] < widths[2] && widths[2] < widths[4] && widths[4] < widths[3], "\(widths)")
        #expect(widths[5] == widths[2] && widths[6] == 0, "\(widths)")
    }

    enum Motion: CaseIterable { case ofTheView, inTheView, withItsBox }

    @Test("Text follows a quote's lines on every frame of an animation", arguments: [Thing.centered, .flow], Motion.allCases)
    func animation(_ thing: Thing, _ motion: Motion) async throws {
        let ride = Ride(), stage = Stage {
            TextFlow(Sample.text(Sample.paragraphs(12)), wrapping: .character) {
                ZStack {
                    TextFlowFrame()
                    let quote = Group { if thing == .flow { Thing.centeredFlow } else { Thing.centeredText } }
                        .anchorPreference(key: Corners.self, value: Corners.all) { $0 }
                    let way = CGSize(width: ride.isAway ? 160 : -170, height: ride.isAway ? 90 : -110)
                    switch motion {
                    case .ofTheView: quote.following().offset(way)
                    case .inTheView: quote.offset(way).following()
                    case .withItsBox:
                        quote.frame(width: ride.isAway ? 500 : 150, height: ride.isAway ? 340 : 130, alignment: .bottomTrailing)
                            .following()
                    }
                }
            }
            .onFlowChange { ride.flow = $0 }
            .background(.white)
            .onCorners { ride.corner = $0[0] }
        }
        await stage.update()
        let start = try #require(ride.frames.last).corner
        // A row of it for every row of pixels. They're all pixels that the quote touches, so it may be one smaller on every side.
        let most = stage.photograph().red.enumerated().compactMap { y, runs in
            runs.isEmpty ? nil : CGRect(x: CGFloat(runs[0].lowerBound) - start.x, y: CGFloat(y) - start.y,
                                        width: CGFloat(runs[runs.count - 1].upperBound - runs[0].lowerBound), height: 1)
        }
        try #require(most.count > 60)
        let least = most.indices.dropFirst().dropLast().map { row in
            let left = most[row - 1...row + 1].map(\.minX).max()! + 1, right = most[row - 1...row + 1].map(\.maxX).min()! - 1
            return CGRect(x: left, y: most[row].minY, width: right - left, height: 1)
        }
        var places: Set<CGFloat> { Set(ride.frames.map(\.corner.x)) }
        await animate { ride.isAway.toggle() } until: { places.count > 6 }
        await stage.update()
        try #require(places.count > 3)
        for frame in ride.frames {
            for line in frame.flow.lines {
                let line = (text: line.text, rect: line.rect.offsetBy(dx: -frame.corner.x, dy: -frame.corner.y))
                #expect(!least.contains { $0.intersects(line.rect) }, "“\(line.text)” lies over the quote")
                /// Where text can start that stays this far from some rows, the ones right above and below it included.
                func start(_ distance: CGFloat, from rows: [CGRect]) -> CGFloat {
                    rows.reduce(-frame.corner.x) { start, row in
                        let away = max(0, row.minY - line.rect.maxY, line.rect.minY - row.maxY)
                        return away < distance ? max(start, row.maxX + sqrt(distance * distance - away * away)) : start
                    }
                }
                // Where the quote is on the page is told to the nearest pixel, of which there are two or three to a point.
                let first = start(Thing.outset - 0.5, from: least) - 0.5, last = start(Thing.outset + 0.5, from: most) + 0.5
                #expect(line.rect.minX == -frame.corner.x || (first...last).contains(line.rect.minX),
                        "“\(line.text)” starts at \(line.rect.minX), and not between \(first) and \(last)")
            }
        }
    }
}

@MainActor private final class Shown {
    var lines: [CGRect] = []
}

@Observable @MainActor private final class Draft {
    var words = ""
    @ObservationIgnored var flow: StoryFlow?
}

@Observable @MainActor private final class Ride {
    var isAway = false
    /// Where the text went and where the quote was, for every frame that has been drawn.
    @ObservationIgnored private(set) var frames: [(flow: StoryFlow, corner: CGPoint)] = []
    @ObservationIgnored var corner = CGPoint.zero { didSet { note() } }
    @ObservationIgnored var flow: StoryFlow? { didSet { note() } }

    /// Both are told in the same update, but there's no saying which comes first.
    private func note() {
        DispatchQueue.main.async { if let flow = self.flow { self.frames.append((flow, self.corner)) } }
    }
}
