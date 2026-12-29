import Circumflex
import SwiftUI
import Testing
import UIKit

/// The README's first example, as it stands there.
private struct Article: View {
    let story: AttributedString
    let amphora: UIImage
    @State private var place = CGPoint(x: 300, y: 260)

    var body: some View {
        TextFlow(story, wrapping: .optimal) {
            TextFlowFrame(columns: 2, gutter: 20)
            Image(uiImage: amphora)
                .resizable()
                .scaledToFit()
                .frame(width: 180)
                .textFlowsAround(outlineOf: amphora, outset: 14)
                .position(place)
                .gesture(DragGesture().onChanged { place = $0.location })
        }
    }
}

/// The one with a quote.
private struct Essay: View {
    let story: AttributedString
    let quote: AttributedString

    var body: some View {
        TextFlow(story, wrapping: .optimal) {
            TextFlowFrame(columns: 2, gutter: 28)
            Text(quote)
                .font(.title.italic())
                .multilineTextAlignment(.center)
                .frame(width: 280)
                .textFlowsAround(.lines, outset: 16)
        }
    }
}

/// The same with another kind of quote.
private struct OtherEssay<Quote: View>: View {
    let story: AttributedString
    let quote: Quote

    var body: some View {
        TextFlow(story, wrapping: .optimal) {
            TextFlowFrame(columns: 2, gutter: 28)
            quote
                .font(.title.italic())
                .multilineTextAlignment(.center)
                .frame(width: 280)
                .textFlowsAround(.lines, outset: 16)
        }
    }
}

/// One with balanced lines.
private struct BalancedQuote: View {
    let quote: AttributedString

    var body: some View {
        TextFlow(quote, wrapping: .balanced) { TextFlowFrame() }
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// One to type in.
private struct TypedQuote: View {
    @State var quote: String

    var body: some View {
        TextField("Quote", text: $quote, axis: .vertical)
            .background(alignment: .center) { Text(quote.isEmpty ? "Quote" : quote).hidden() }
            .foregroundStyle(.red)
    }
}

/// The one with something that moves.
private struct Ascent: View {
    let poem: AttributedString
    let balloon: UIImage
    @State private var isAloft = false

    var body: some View {
        TextFlow(poem) {
            TextFlowFrame()
            Image(uiImage: balloon)
                .resizable()
                .scaledToFit()
                .frame(width: 120)
                .textFlowsAround(outlineOf: balloon, side: .right, behavior: .slideAside)
                .offset(x: -120, y: isAloft ? -60 : 600)
                .animation(.easeOut(duration: 8), value: isAloft)
        }
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { isAloft = true }
    }
}

/// The one with text that makes room.
private struct Opening: View {
    let story: AttributedString
    let hills: UIImage
    let isOpen: Bool

    var body: some View {
        TextFlow(story) {
            TextFlowFrame()
            Image(uiImage: hills)
                .resizable()
                .scaledToFill()
                .frame(height: isOpen ? 110 : 0)
                .clipped()
                .textFlowsAround(outset: isOpen ? 12 : 0, behavior: .makeRoom)
        }
        .animation(.smooth, value: isOpen)
    }
}

/// The one with text that changes.
private struct Answer: View {
    let answer: AttributedString

    var body: some View {
        TextFlow(answer) { TextFlowFrame() }
            .animatesChanges()
    }
}

/// The one with type that fills its frame.
private struct Recap: View {
    let recap: AttributedString

    var body: some View {
        TextFlow(recap) { TextFlowFrame(shape: Circle()) }
            .scalesText(0.5...3)
    }
}

/// The one with words that the app draws.
private struct ReadAloud: View {
    let poem: AttributedString
    let spoken: Int

    var body: some View {
        TextFlow(poem) { TextFlowFrame() }
            .drawsWords { word, context in
                context.opacity = word.index < spoken ? 1 : 0.3
                word.draw(in: &context)
            }
    }
}

/// The page that people can edit.
private struct Editor: View {
    @State private var page: PageLayout

    init(guitar: UIImage, headline: AttributedString, article: AttributedString) {
        var page = PageLayout(size: CGSize(width: 612, height: 792), items: [
            .text(id: "headline", frame: CGRect(x: 36, y: 36, width: 540, height: 80)),
            .text(id: "left", frame: CGRect(x: 36, y: 130, width: 340, height: 626), columns: 2),
            .text(id: "right", frame: CGRect(x: 396, y: 330, width: 180, height: 426)),
            .picture(id: "guitar", image: guitar, frame: CGRect(x: 200, y: 260, width: 260, height: 260),
                     clippingPath: .alphaChannel()),
        ])
        page.stories = [
            PageStory(id: "title", text: headline, frames: ["headline"], wrapping: .balanced),
            PageStory(id: "body", text: article, frames: ["left", "right"], wrapping: .optimal),
        ]
        _page = State(initialValue: page)
    }

    var body: some View {
        LayoutCanvas(page: $page, tool: .items)
            .guides([.frames, .links])
            .background(.white)
    }
}

/// Only what an app can reach is used here, so nothing in this file has `@testable`.
@Suite("The README's examples") @MainActor
struct ReadmeTests {
    private static let words = AttributedString((1...600).map { "word\($0)" }.joined(separator: " "))
    private static let pear = Artwork(.pear, size: CGSize(width: 240, height: 320), ink: .red).image

    @Test("They're here word for word, or in the cookbook", .enabled(if: PackageFile.areThere))
    func code() throws {
        let tests = try PackageFile("Tests/CircumflexTests/ReadmeTests.swift")
        let recipes = try PackageFile("Tests/CircumflexTests/Cookbook/Recipes.swift")
        let blocks = try PackageFile("README.md").code.filter { $0.first != "dependencies: [" }
        #expect(blocks.count > 15)
        for block in blocks { #expect(tests.has(block) || recipes.has(block), "\(block.joined(separator: "\n"))") }
    }

    @Test("Text runs around the picture in an article")
    func article() async throws {
        let stage = Stage(size: CGSize(width: 700, height: 560)) {
            Article(story: Self.words, amphora: Self.pear).background(.white)
        }
        await stage.update()
        let photograph = stage.photograph()
        Render.save(photograph.image, as: "readme article")
        let beside = (0..<560).filter { !photograph.red[$0].isEmpty && !photograph.ink[$0].isEmpty }
        #expect(photograph.red.count { !$0.isEmpty } > 200 && beside.count > 100)
        for y in beside {
            let picture = (photograph.red[y].map(\.lowerBound).min() ?? 0)..<(photograph.red[y].map(\.upperBound).max() ?? 0)
            #expect(!photograph.ink[y].contains { $0.overlaps(picture) }, "\(y) points down")
        }
    }

    private static func red(_ words: String) -> AttributedString {
        AttributedString(words, attributes: AttributeContainer([.foregroundColor: UIColor.red]))
    }

    enum Quote: CaseIterable { case text, balanced, typed }

    @Test("Text comes up to every line of a quote", arguments: Quote.allCases)
    func essay(_ kind: Quote) async throws {
        let quote = "Time\nis but\nthe stream that I go\na-fishing in."
        let stage = Stage(size: CGSize(width: 700, height: 560)) {
            Group {
                switch kind {
                case .text: Essay(story: Self.words, quote: Self.red(quote))
                case .balanced: OtherEssay(story: Self.words, quote: BalancedQuote(quote: Self.red(quote)))
                case .typed: OtherEssay(story: Self.words, quote: TypedQuote(quote: quote))
                }
            }
            .background(.white)
        }
        await stage.update()
        let photograph = stage.photograph(), lines = photograph.lines(of: \.red)
        let box = lines.reduce(CGRect.null) { $0.union($1) }
        Render.save(photograph.image, as: "readme essay \(kind)")
        #expect(lines.count > 2)
        #expect(photograph.inkedPixels(in: box) > 100, "Nothing comes into the box the quote is in, beside its shorter lines")
        for line in lines {
            // Letters can lean out of the room they have, on either side.
            #expect(photograph.inkedPixels(in: line.insetBy(dx: -10, dy: 0)) == 0, "There's text too near the line at \(line)")
        }
    }

    @Test("Lines slide aside for something that moves, into the room that a paragraph style leaves them")
    func ascent() async throws {
        var story = Self.words
        let style = NSMutableParagraphStyle()
        style.tailIndent = -60
        story.mergeAttributes(AttributeContainer([.paragraphStyle: style]))
        let stage = Stage(size: CGSize(width: 500, height: 560)) {
            Ascent(poem: story, balloon: Self.pear).background(.white)
        }
        await stage.update()
        // The pear is 160 tall, and comes to rest 60 above the middle.
        var photograph = stage.photograph()
        for _ in 0..<1200 {
            let top = photograph.red.firstIndex { !$0.isEmpty } ?? 560
            // Whatever's far above it is where it was set.
            let above = photograph.ink[..<max(0, top - 140)]
            #expect(above.allSatisfy { ($0.last?.upperBound ?? 0) <= 441 }, "with the pear at \(top)")
            if top == 140 { break }
            try await Task.sleep(for: .milliseconds(50))
            photograph = stage.photograph()
        }
        let rows = photograph.red.indices.filter { !photograph.red[$0].isEmpty }
        Render.save(photograph.image, as: "readme ascent")
        #expect(rows.first == 140 && rows.count > 150)
        for y in rows where !photograph.ink[y].isEmpty {
            #expect(photograph.ink[y][0].lowerBound > photograph.red[y].map(\.upperBound).max()!, "\(y) points down")
        }
        #expect(photograph.ink[rows[0]...].contains { ($0.last?.upperBound ?? 0) > 450 })
    }

    @Test("An answer is there, a recap fills its circle, and only what has been said is dark")
    func effects() async {
        func photograph(_ view: some View) async -> Photograph {
            let stage = Stage(size: CGSize(width: 300, height: 300)) { view.background(.white) }
            await stage.update()
            return stage.photograph()
        }
        func darkness(_ photograph: Photograph) -> Int {
            (0..<300).reduce(0) { sum, y in (0..<300).reduce(sum) { $0 + 255 - photograph.color(x: $1, y: y)[0] } }
        }
        let few = AttributedString("Your longest run since May"), many = Self.words
        let written = await photograph(TextFlow(few) { TextFlowFrame() }), answer = await photograph(Answer(answer: few))
        #expect(answer.inkedPixels() == written.inkedPixels() && answer.inkedPixels() > 0)
        let recap = await photograph(Recap(recap: few))
        #expect(recap.inkedPixels() > written.inkedPixels() * 4)
        let plain = await photograph(TextFlow(many) { TextFlowFrame() })
        let closed = await photograph(Opening(story: many, hills: Self.pear, isOpen: false))
        let open = await photograph(Opening(story: many, hills: Self.pear, isOpen: true))
        #expect(closed.inkedPixels() == plain.inkedPixels() && closed.red.allSatisfy(\.isEmpty))
        #expect(open.inkedPixels() < plain.inkedPixels() && !open.red.allSatisfy(\.isEmpty))
        let silent = await photograph(ReadAloud(poem: many, spoken: 0)), all = await photograph(ReadAloud(poem: many, spoken: 600))
        let begun = await photograph(ReadAloud(poem: many, spoken: 20))
        #expect(0 < darkness(silent) && darkness(silent) < darkness(begun) && darkness(begun) < darkness(all))
    }

    @Test("A page is on a canvas in SwiftUI and in UIKit, and can be changed from code")
    func canvas() async throws {
        let stage = Stage(size: CGSize(width: 612, height: 792)) {
            Editor(guitar: Self.pear, headline: "Pictures came later", article: Self.words)
        }
        await stage.update()
        Render.save(stage.photograph().image, as: "readme editor")
        let shown = try #require(stage.find(LayoutCanvasView.self))
        #expect(shown.guides == [.frames, .links] && shown.flow[story: "body"]?.lines.isEmpty == false)

        final class Document { var page = PageLayout(size: .zero, items: []) }
        let document = Document()
        var page = shown.page
        let canvas = LayoutCanvasView(page: page)
        canvas.guides = [.frames, .links]
        canvas.onPageChange = { document.page = $0 }
        canvas.frame = CGRect(x: 0, y: 0, width: 612, height: 792)

        page["left"]?.textFrame?.columns = 3
        page["guitar"]?.runaround = Runaround(.clippingPath, outset: 16, side: .largest)
        page[story: "body"]?.wrapping = TextWrapping(.optimal, hyphenates: true, hangsPunctuation: true)
        let quote = Self.red("Time is but the stream I go a-fishing in")
        page.items.append(.text(id: "quote", frame: CGRect(x: 106, y: 560, width: 200, height: 120),
                                runaround: Runaround(.lines)))
        page.stories.append(PageStory(id: "quote", text: quote, frames: ["quote"], wrapping: .balanced))
        canvas.page = page
        canvas.layoutIfNeeded()
        #expect(canvas.flow[frame: "left"]?.columns.count == 3)
        let around = try #require(canvas.flow[frame: "left"]).lines.map { $0.rect.offsetBy(dx: 36, dy: 130) }
        let lines = try #require(canvas.flow[frame: "quote"]).lines.map { $0.rect.offsetBy(dx: 106, dy: 560) }
        #expect(!lines.isEmpty && around.contains { $0.intersects(CGRect(x: 106, y: 560, width: 200, height: 120)) })
        #expect(!around.contains { text in lines.contains { $0.insetBy(dx: -11, dy: 0).intersects(text) } })

        page["right"]?.textFrame = PageItem.TextFrame(insets: 8, shape: .ellipse)
        canvas.page = page
        canvas.layoutIfNeeded()
        let oval = CGPath(ellipseIn: CGRect(x: 0, y: 0, width: 180, height: 426), transform: nil)
        let within = try #require(canvas.flow[frame: "right"]).lines.map { CGPath(rect: $0.rect, transform: nil) }
        #expect(within.count > 10 && within.allSatisfy { $0.subtracting(oval).isEmpty })

    }

    @Test("A page can be printed, all of it or a sheet at a time, and says where its text went")
    func printing() throws {
        var text = AttributedString("Words by the hundred\n")
        let headline = text.startIndex..<text.endIndex
        text[headline].textWrapping = .balanced
        text += Self.words
        let page = PageLayout(size: CGSize(width: 612, height: 792), items: [
            .text(id: "left", frame: CGRect(x: 36, y: 36, width: 340, height: 420)),
        ], stories: [PageStory(id: "body", text: text, frames: ["left"])])
        func pages(_ pdf: Data) -> Int? { CGDataProvider(data: pdf as CFData).flatMap(CGPDFDocument.init)?.numberOfPages }

        let composer = PageComposer()
        let pdf = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: page.size)).pdfData {
            $0.beginPage()
            composer.draw(page, in: $0.cgContext)
        }

        let flow = composer.compose(page)
        let lines = flow[frame: "left"]?.lines          // with their text, and where each one is
        let isOverset = flow[story: "body"]?.isOverset  // whether some of it didn't fit
        let rest = flow[story: "body"]?.oversetText     // what didn't fit
        #expect(pages(pdf) == 1 && lines?.isEmpty == false && isOverset == true)
        #expect((flow[frame: "left"]?.text ?? "") + (rest?.string ?? "") == String(text.characters))

        func sheets(of sheet: CGSize) -> Data {
            let pdf = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: sheet)).pdfData {
                for top in stride(from: 0, to: page.size.height, by: sheet.height) {
                    $0.beginPage()
                    $0.cgContext.translateBy(x: 0, y: -top)
                    composer.draw(page, in: $0.cgContext)
                }
            }
            return pdf
        }
        #expect(pages(sheets(of: CGSize(width: 612, height: 396))) == 2)
    }
}
