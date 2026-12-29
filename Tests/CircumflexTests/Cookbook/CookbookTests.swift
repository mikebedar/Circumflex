import PDFKit
import SwiftUI
import Testing
import UIKit
@testable import Circumflex

/// `Docs/Cookbook.md`: its code is in `Recipes.swift`, and its pictures are drawn here, by that code. `Scripts/cookbook.sh` puts
/// them into the document.
@MainActor @Suite("The cookbook") struct CookbookTests {
    @Test("Its code is what draws its pictures", .enabled(if: PackageFile.areThere))
    func code() throws {
        let recipes = try PackageFile("Tests/CircumflexTests/Cookbook/Recipes.swift")
        let code = try PackageFile("Docs/Cookbook.md").code
        #expect(code.count > Picture.allCases.count)
        for block in code { #expect(recipes.has(block), "\(block.joined(separator: "\n"))") }
    }

    @Test("Every recipe has a picture, and a place in the table at the top", .enabled(if: PackageFile.areThere))
    func recipes() throws {
        let text = try PackageFile("Docs/Cookbook.md").text
        let pictures = text.matches(of: /\n<p><img src="Images\/Cookbook\/([a-z-]+)\.webp" width="720" alt="[^"]+"><\/p>\n/)
        #expect(pictures.map { String($0.1) } == Picture.allCases.map(\.rawValue))
        let recipes = text.matches(of: /\n### (.+)\n\n<p><img src="Images\/Cookbook\/([a-z-]+)\.webp"/)
        #expect(recipes.count == text.ranges(of: "\n### ").count)
        let cells = text.matches(
            of: /<a href="#([^"]+)"><img src="Images\/Cookbook\/([a-z-]+)\.webp" alt=""><\/a><br><a href="#([^"]+)">(.+)<\/a>/)
        #expect(cells.map { [$0.1, $0.2, $0.3, $0.4] }
            == recipes.map { [Self.place(of: $0.1), $0.2, Self.place(of: $0.1), $0.1] })
        // A heading that has recipes under it is a row of its own there.
        let groups = text.split(separator: "\n## ").dropFirst().filter { $0.contains("\n### ") }.map { $0.prefix { $0 != "\n" } }
        let names = groups.map { $0.replacing(/`(.+?)`/) { "<code>\($0.1)</code>" } }
        #expect(groups.count > 5 && text.matches(of: /<th .*><a href="#([^"]+)">(.+)<\/a><\/th>/).map { [$0.1, $0.2] }
            == zip(groups, names).map { [Self.place(of: $0), $1] })
    }

    @Test("Every link to a recipe goes somewhere", .enabled(if: PackageFile.areThere))
    func links() throws {
        let text = try PackageFile("Docs/Cookbook.md").text
        let places = text.matches(of: /\n#+ (.+)/).map { Self.place(of: $0.1) }
        #expect(Set(places).count == places.count)
        let links = text.matches(of: /(?:\]\(|href=")#([^")]+)/).map(\.1)
        let others = try PackageFile("README.md").text.matches(of: /Docs\/Cookbook\.md#([^")]+)/).map(\.1)
        #expect(links.count > 2 * Picture.allCases.count && others.count > 5)
        for link in links + others { #expect(places.contains(link), "#\(link)") }
        let headings = try PackageFile("README.md").text.matches(of: /\n#+ (.+)/).map { Self.place(of: $0.1) }
        let back = text.matches(of: /\]\(\.\.\/README\.md#([^)]+)\)/).map(\.1)
        #expect(!back.isEmpty)
        for link in back { #expect(headings.contains(link), "README.md#\(link)") }
    }

    /// Where on GitHub a link to a heading goes.
    private static func place(of heading: Substring) -> Substring {
        Substring(heading.lowercased().filter { $0.isLetter || $0.isNumber || " -_".contains($0) }.replacing(" ", with: "-"))
    }

    @Test("Its pictures are what its code draws, on every version of iOS", arguments: Picture.allCases)
    func draws(_ picture: Picture) async throws {
        let sheet = picture.sheet, scene = Scene()
        let stage = Stage(size: CGSize(width: 720, height: sheet.height)) {
            sheet.content
                .environment(\.step, scene.step)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(28)
                .background(Cookbook.paper)
        }
        for step in 0..<3 {
            scene.step = step
            await stage.update()
        }
        let photograph = stage.photograph(scale: 2)
        Render.save(photograph.image, as: "cookbook " + picture.rawValue)
        #expect(photograph.inkedPixels() > 1000)
        guard PackageFile.areThere else { return }
        let file = PackageFile.url("Docs/Images/Cookbook/\(picture.rawValue).webp")
        let shown = try #require(UIImage(contentsOfFile: file.path())?.cgImage)
        #expect(Self.difference(between: photograph.image, and: shown) < 0.0003,
                "If it's the document that should change, run Scripts/cookbook.sh.")
    }

    /// How much of a picture has a shade that isn't in the other one, neither at the same place nor right beside it, with two
    /// points to a pixel. Some versions of iOS set a line half a point lower than others do, and that's nothing here. A word
    /// that's missing is twice as much as what's allowed, and a line with other words on it is many times as much.
    private static func difference(between a: CGImage, and b: CGImage) -> Double {
        let width = a.width / 4, height = a.height / 4
        let shades = [a, b].map { image in
            var shades = [UInt8](repeating: 0, count: width * height)
            shades.withUnsafeMutableBytes {
                let context = CGContext(data: $0.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
                context.interpolationQuality = .high
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            }
            return shades.map(Int.init)
        }
        func strangers(in one: [Int], to other: [Int]) -> Int {
            one.indices.count { place in
                guard abs(one[place] - other[place]) > 48 else { return false }
                let rows = [place - width, place, place + width], places = rows.flatMap { [$0 - 1, $0, $0 + 1] }
                let around = places.filter { other.indices.contains($0) }.map { other[$0] }
                let near = around.min()! - 48...around.max()! + 48
                return !near.contains(one[place])
            }
        }
        let most = max(strangers(in: shades[0], to: shades[1]), strangers(in: shades[1], to: shades[0]))
        return Double(most) / Double(width * height)
    }

    @Test("Frames can be linked from code, and all of a story is on the pages it continues on")
    func pages() async throws {
        #expect(try Cookbook.withoutTheCircle(Cookbook.chain).stories.map(\.frames) == [["a", "b", "d"]])
        let pages = Cookbook.pages(for: Cookbook.story, size: Leaves.size)
        let set = pages.map { PageComposer().compose($0)[frame: "text"]?.text ?? "" }
        #expect(pages.count > 2 && set.joined() == String(Cookbook.story.characters))
        #expect(Cookbook.pages(for: Cookbook.story, size: CGSize(width: 60, height: 60)).count == 1000)
        let stage = Stage(size: Leaves.size) { Cookbook.Booklet(pages: pages) }
        await stage.update()
        #expect(stage.find(LayoutCanvasView.self)?.page == pages[0])
        #expect(Photograph(Cookbook.image(of: Cookbook.page)).inkedPixels() > 1000)
    }

    @Test("An image of a flow has all of its text, also when the text goes around something")
    func flowAsAnImage() async throws {
        func compare(_ flow: some View, width: CGFloat) async throws {
            // In a scroll view, a flow is as tall as its text.
            var size = CGSize.zero
            let stage = Stage(size: CGSize(width: width, height: 800)) {
                ScrollView {
                    flow.padding(12).onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
                }
            }
            await stage.update()
            let image = try #require(Cookbook.image(of: flow, width: width))
            #expect(size.height > 200 && image.size == size)
            #expect(Photograph(image).inkedPixels() > 1000)
        }
        try await compare(Cookbook.columns, width: 664)
        try await compare(Cookbook.FirstFlow(), width: 312)
        try await compare(Cookbook.picture, width: 664)
    }

    @Test("What people have done to a page can be saved, and is there again afterwards")
    func saving() throws {
        let file = URL.temporaryDirectory.appending(path: "\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        var page = Cookbook.changed
        page["right"]?.textFrame?.shape = .rectangle
        page.unlink(after: "left")
        page.remove("title")
        try Cookbook.save(page, to: file)
        var again = Cookbook.page
        try Cookbook.restore(&again, from: file)
        #expect(again == page && again != Cookbook.page)
        Cookbook.changeMore(of: &again)
        #expect(again.items.map(\.id) == ["left", "right", "pear", "hills"] && again["pear"]?.picture?.image == Cookbook.balloon)
    }

    @Test("An answer grows as its pieces come in")
    func chat() async throws {
        let (pieces, sender) = AsyncStream.makeStream(of: String.self)
        let stage = Stage { Cookbook.Chat(pieces: pieces) }
        await stage.update()
        let before = stage.photograph().inkedPixels()
        for piece in ["## Pears\nThey **ri", "pen** from the ", "inside out."] { sender.yield(piece) }
        sender.finish()
        for _ in 0..<200 where stage.photograph().inkedPixels() < before + 200 {
            try await Task.sleep(for: .milliseconds(10))
            await stage.update()
        }
        #expect(stage.photograph().inkedPixels() > before + 200)
    }

    @Test("Markdown keeps its paragraphs, headings and lists, and what isn't finished stays as it is")
    func markdown() {
        let answer = Cookbook.text(fromMarkdown: "## Ripe?\n\nPress the **neck**.\n- *Soft*: eat it.\n- Hard: wait.")
        #expect(String(answer.characters) == "Ripe?\nPress the neck.\n•\tSoft: eat it.\n•\tHard: wait.")
        for text in [Cookbook.markdown, answer] {
            #expect(text.characters.contains("\n") && !text.characters.contains("*"))
            #expect(text.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
        }
        #expect(String(Cookbook.text(fromMarkdown: "One **pe").characters) == "One **pe")
    }

    @Test("What someone writes is on the card, in the color they've chosen")
    func card() async throws {
        let stage = Stage { Cookbook.CardEditor(greeting: "Get well soon", color: .red) }
        await stage.update()
        let text = try #require(stage.find(LayoutCanvasView.self)?.page[story: "greeting"]?.text)
        #expect(text.string == "Get well soon")
        // Not every version of iOS keeps the color itself, so it's what the color looks like that counts.
        let color = try #require(text.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor)
        var (red, green, blue) = (CGFloat(), CGFloat(), CGFloat())
        color.getRed(&red, green: &green, blue: &blue, alpha: nil)
        #expect(red > 0.9 && green < 0.4 && blue < 0.4)
    }

    @Test("A page can be shared as a PDF, and its text is text there")
    func sharing() async throws {
        let provider = NSItemProvider(), flyer = Cookbook.Flyer(page: Cookbook.page)
        provider.register(flyer)
        let data = try await withCheckedThrowingContinuation { (done: CheckedContinuation<Data, any Error>) in
            _ = provider.loadDataRepresentation(for: .pdf) { data, error in
                done.resume(with: data.map(Result.success) ?? .failure(error ?? CocoaError(.fileReadUnknown)))
            }
        }
        let pdf = try #require(PDFDocument(data: data))
        #expect(pdf.pageCount == 1 && pdf.string?.contains("Where I Lived") == true)
    }

    /// What there is to see comes about in a few steps, if it's something that changes.
    @Observable fileprivate final class Scene { var step = 0 }

    /// The document's pictures in the order they're in there, by the names of their files.
    enum Picture: String, CaseIterable {
        case types, firstFlow = "first-flow"
        case fontAndColor = "font-and-color", coloredWords = "colored-words", markdown, withHeadline = "with-headline"
        case paragraphs, list, headings, plainText = "plain-text", symbol
        case headlines, body, article, pi
        case columns, frames, shapes, recap, photo, scrolling, readMore = "read-more"
        case picture, dragged, portrait, figure, oneSide = "one-side", narrowGaps = "narrow-gaps", quote, initial, skipped
        case ring, inside, twoStories = "two-stories"
        case passing, opening, answer
        case readAloud = "read-aloud", found, cloud, numbered
        case page, changed, editor, card, saved, cutOuts = "cut-outs", turned, cover, chain, effects, uikit
        case pages, pdf, image

        @MainActor var sheet: Sheet {
            switch self {
            case .types: Sheet(330) { Types() }
            case .firstFlow: Sheet(354) { Steps() }

            case .fontAndColor:
                Sheet(130) {
                    HStack(spacing: 40) {
                        Cookbook.Greeting().labeled("text.font")
                        TextFlow(Cookbook.ownFont) { TextFlowFrame() }.labeled("text.uiKit.font")
                    }
                }
            case .coloredWords: Sheet(150) { TextFlow(Cookbook.coloredWords) { TextFlowFrame() } }
            case .markdown: Sheet(180) { TextFlow(Cookbook.markdown) { TextFlowFrame() } }
            case .withHeadline: Sheet(150) { TextFlow(Cookbook.withHeadline) { TextFlowFrame() } }
            case .paragraphs:
                Sheet(300) {
                    HStack(spacing: 40) {
                        TextFlow(Plain.passage) { TextFlowFrame() }.labeled("Without a paragraph style")
                        TextFlow(Cookbook.bookText(Cookbook.first + "\n") + Cookbook.bookText(Cookbook.second, indent: 16)) {
                            TextFlowFrame()
                        }
                        .labeled("bookText(…)")
                    }
                }
            case .list: Sheet(168) { Cookbook.bullets.frame(width: 480) }
            case .headings:
                Sheet(256) {
                    HStack(spacing: 40) {
                        Text(verbatim: Cookbook.advice).font(.custom("Menlo", size: 12)).lineSpacing(5).labeled("markdown")
                        TextFlow(Cookbook.text(fromMarkdown: Cookbook.advice)) { TextFlowFrame() }
                            .labeled("text(fromMarkdown: markdown)")
                    }
                }
            case .plainText:
                Sheet(220) {
                    HStack(spacing: 40) {
                        Cookbook.plainText.dynamicTypeSize(.large).labeled("The usual size")
                        Cookbook.plainText.dynamicTypeSize(.accessibility1).labeled("A larger one, chosen in Settings")
                    }
                }
            case .symbol: Sheet(90) { TextFlow(Cookbook.withSymbol) { TextFlowFrame() } }

            case .headlines:
                Sheet(240) {
                    HStack(spacing: 40) {
                        TextFlow(Cookbook.headline) { TextFlowFrame() }.labeled(".standard")
                        Cookbook.balanced.labeled(".balanced")
                    }
                }
            case .body:
                Sheet(360) {
                    HStack(spacing: 80) {
                        TextFlow(Cookbook.paragraph) { TextFlowFrame() }.labeled(".standard").frame(width: 250)
                        Cookbook.asInABook.labeled(".optimal, with hyphens").frame(width: 250)
                    }
                }
            case .article: Sheet(330) { TextFlow(Cookbook.eachInItsOwnWay) { TextFlowFrame() } }
            case .pi: Sheet(356) { Cookbook.pi }

            case .columns: Sheet { Cookbook.columns }
            case .frames: Sheet { Cookbook.frames }
            case .shapes: Sheet(270) { Cookbook.shapes }
            case .recap:
                Sheet(270) { HStack(spacing: 16) { ForEach(Cookbook.recaps, id: \.self) { Cookbook.Recap(text: $0) } } }
            case .photo: Sheet { Cookbook.Welcome().clipped() }
            case .scrolling: Sheet(350) { Cookbook.scrolling }
            case .readMore: Sheet(200) { Cookbook.ReadMore() }

            case .picture: Sheet { Cookbook.picture }
            case .dragged:
                Sheet {
                    HStack(spacing: 40) {
                        Cookbook.DraggedPear(place: CGSize(width: -88, height: -36))
                        Cookbook.DraggedPear(place: CGSize(width: 88, height: 36))
                    }
                }
            case .portrait: Sheet { Cookbook.portrait }
            case .figure: Sheet { Cookbook.figure }
            case .oneSide:
                Sheet(320) {
                    HStack(spacing: 40) {
                        Variation(shows: .bothSides).labeled("side: .both")
                        Cookbook.oneSide.labeled("side: .right")
                    }
                }
            case .narrowGaps:
                Sheet(340) {
                    HStack(spacing: 40) {
                        Variation(shows: .narrowGaps).labeled("minimumTextWidth: 24")
                        Cookbook.narrowGaps.labeled("minimumTextWidth: 120")
                    }
                }
            case .quote: Sheet(360) { Cookbook.quote }
            case .initial: Sheet(230) { Cookbook.DropCap() }
            case .skipped:
                Sheet {
                    HStack(spacing: 40) {
                        Cookbook.skipped.labeled("behavior: .jumpOver")
                        Variation(shows: .nextColumn).labeled("behavior: .jumpToNextColumn")
                    }
                }
            case .ring: Sheet(320) { Cookbook.ring }
            case .inside: Sheet(520) { Cookbook.inside }
            case .twoStories: Sheet(330) { Cookbook.twoStories }

            case .passing:
                Sheet(300) {
                    HStack(spacing: 24) { ForEach([90, 0, -90] as [CGFloat], id: \.self) { Cookbook.Sunrise(y: $0) } }
                }
            case .opening:
                Sheet { HStack(spacing: 40) { ForEach([false, true], id: \.self) { Cookbook.Opening(isOpen: $0) } } }
            case .answer: Sheet(168) { Moments() }

            case .readAloud:
                Sheet(284) {
                    HStack(spacing: 24) {
                        // At “ribbon”, at “squirrels” and at “said”
                        ForEach([35, 98, 174], id: \.self) {
                            Cookbook.ReadAloud(text: Cookbook.poem, spoken: NSRange(location: $0, length: 4))
                        }
                    }
                }
            case .found: Sheet(330) { Cookbook.Found(search: "life") }
            case .cloud: Sheet(520) { Cookbook.WordCloud(harvest: Cookbook.harvest) }
            case .numbered: Sheet(330) { Cookbook.Numbered() }

            // These two have margins of their own.
            case .page: Sheet(386) { Cookbook.Leaflet(page: Cookbook.page).overlay { Names(page: Cookbook.page) }.padding(-28) }
            case .changed: Sheet(386) { LayoutCanvas(page: .constant(Cookbook.changed)).padding(-28) }
            case .editor: Sheet(454) { Cookbook.Editor(page: Cookbook.page, selection: "pear").padding([.top, .horizontal], -52) }
            case .card: Sheet(272) { Cards() }
            case .saved: Sheet(250) { Restored() }
            case .cutOuts: Sheet(386) { LayoutCanvas(page: .constant(Cookbook.cutOuts)) }
            case .turned: Sheet(386) { LayoutCanvas(page: .constant(Cookbook.turned)) }
            case .cover: Sheet(386) { LayoutCanvas(page: .constant(Cookbook.cover)) }
            case .chain:
                Sheet(440) { LayoutCanvas(page: .constant(Cookbook.chain)).guides([.frames, .links]).padding(.vertical, 12) }
            case .effects: Sheet(424) { Quoted() }
            case .uikit: Sheet(386) { Controller().padding(-24) }

            case .pages: Sheet(346) { Leaves(pages: Cookbook.pages(for: Cookbook.story, size: Leaves.size)) }
            case .pdf:
                Sheet(250) {
                    HStack(spacing: 40) {
                        Print(data: Cookbook.pdf(of: [Cookbook.page], size: Cookbook.page.size), scale: 312 / 720)
                            .labeled("A page of a PDF")
                        Print(data: Cookbook.pdf(of: [Cookbook.page], size: Cookbook.page.size), scale: 1.3, corner: (465, 88))
                            .labeled("The same page, zoomed in")
                    }
                }
            case .image:
                Sheet(304) {
                    HStack(spacing: 40) {
                        Image(uiImage: Cookbook.image(of: Cookbook.page)).resizable().scaledToFit().paper()
                            .labeled("image(of: page)")
                        Image(uiImage: Cookbook.image(of: Cookbook.FirstFlow(), width: 312) ?? UIImage()).resizable().scaledToFit()
                            .paper().labeled("image(of: FirstFlow(), width: 312)")
                    }
                }
            }
        }
    }

    /// The paper that a picture is on, and how tall that is.
    @MainActor struct Sheet {
        let height: CGFloat
        let content: AnyView

        init(_ height: CGFloat = 360, @ViewBuilder _ content: () -> some View) {
            (self.height, self.content) = (height, AnyView(content()))
        }
    }
}

private extension EnvironmentValues {
    @Entry var step = 0
}

private extension View {
    /// Says over it what's different about it.
    func labeled(_ label: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label).font(.custom("Menlo", size: 12)).foregroundStyle(Cookbook.faint)
            frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    /// Puts it on a white sheet with an edge.
    func paper() -> some View { background(.white).border(Cookbook.faint.opacity(0.4)) }

    /// Puts it on a screen of its own.
    func onScreen(width: CGFloat) -> some View {
        frame(width: width, height: 236).background(.white, in: .rect(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Cookbook.faint.opacity(0.5)) }
    }
}

/// What's different about a flow and a page: both on a narrow screen and on a wide one.
private struct Types: View {
    private static let words = Cookbook.text(String(Cookbook.shortStory.characters), size: 12, lineSpacing: 1)
    private static let page = PageLayout(size: CGSize(width: 178, height: 236), items: [
        .text(id: "text", frame: CGRect(x: 12, y: 12, width: 154, height: 212)),
        .picture(image: Cookbook.pear, frame: CGRect(x: 122, y: 86, width: 44, height: 64), clippingPath: .alphaChannel(),
                 runaround: Runaround(.clippingPath, outset: 8)),
    ], stories: [PageStory(text: words, frames: ["text"], wrapping: .optimal)])

    var body: some View {
        HStack(alignment: .top, spacing: 40) {
            HStack(spacing: 16) { ForEach([118, 178], id: \.self) { flow.padding(12).onScreen(width: $0) } }
                .labeled("TextFlow")
            HStack(spacing: 16) {
                ForEach([118, 178], id: \.self) { LayoutCanvas(page: .constant(Self.page)).onScreen(width: $0) }
            }
            .labeled("PageLayout")
        }
    }

    private var flow: some View {
        TextFlow(Self.words, wrapping: .optimal) {
            ZStack(alignment: .trailing) {
                TextFlowFrame()
                Image(uiImage: Cookbook.pear).resizable().scaledToFit().frame(width: 44, height: 64)
                    .textFlowsAround(outlineOf: Cookbook.pear, outset: 8)
            }
        }
    }
}

/// How the first flow comes about.
private struct Steps: View {
    var body: some View {
        HStack(spacing: 28) {
            TextFlow(Cookbook.FirstFlow().story) { TextFlowFrame() }
                .fixedSize(horizontal: false, vertical: true)
                .labeled("1")
            TextFlow(Cookbook.FirstFlow().story) {
                ZStack(alignment: .trailing) {
                    TextFlowFrame()
                    Circle().fill(.orange).frame(width: 72, height: 72)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .labeled("2")
            // It comes with a padding.
            Cookbook.FirstFlow().padding(-16).labeled("3")
        }
    }
}

/// What a passage looks like that says nothing about its paragraphs.
private enum Plain {
    @MainActor static var passage: AttributedString {
        var text = AttributedString(Cookbook.first + "\n" + Cookbook.second)
        text.uiKit.font = UIFont(name: "Baskerville", size: 16)
        return text
    }
}

/// What a recipe would look like with another setting, to be shown beside it.
private struct Variation: View {
    enum Setting { case bothSides, nextColumn, narrowGaps }
    let shows: Setting

    var body: some View {
        switch shows {
        case .bothSides:
            TextFlow(Cookbook.story) {
                TextFlowFrame()
                Image(uiImage: Cookbook.balloon).resizable().scaledToFit().frame(height: 230)
                    .textFlowsAround(outlineOf: Cookbook.balloon)
                    .offset(x: -60)
            }
        case .nextColumn:
            TextFlow(Cookbook.story) {
                ZStack(alignment: .leading) {
                    TextFlowFrame(columns: 2)
                    Image(uiImage: Cookbook.hills).resizable().scaledToFit().frame(width: 110)
                        .textFlowsAround(behavior: .jumpToNextColumn)
                        .offset(x: 20)
                }
            }
        case .narrowGaps:
            TextFlow(Cookbook.story) {
                TextFlowFrame()
                Image(uiImage: Cookbook.balloon).resizable().scaledToFit().frame(height: 200)
                    .textFlowsAround(outlineOf: Cookbook.balloon)
                    .offset(x: 50)
            }
        }
    }
}

/// An answer that gets longer, a little later each time.
private struct Moments: View {
    @Environment(\.step) private var step

    var body: some View {
        HStack(spacing: 24) {
            ForEach([0.08, 0.2, 1], id: \.self) { delay in
                Cookbook.Answer(text: Cookbook.answers[min(step, 1)])
                    .environment(\.textTime, step == 2 ? 2 + delay : Double(1 + step))
            }
        }
    }
}

/// What the items of a page are called, each at its upper left corner.
private struct Names: View {
    let page: PageLayout

    var body: some View {
        ForEach(page.items) { item in
            Text(verbatim: "\"\(item.id)\"")
                .font(.custom("Menlo", size: 11))
                .foregroundStyle(.white)
                .padding(.horizontal, 4)
                .background(.blue)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .offset(x: item.frame.minX, y: item.frame.minY - 14)
        }
    }
}

/// A page as the app makes it, and how somebody has left it.
private struct Restored: View {
    var body: some View {
        HStack(spacing: 40) {
            sheet(Cookbook.page).labeled("The page as your app makes it")
            if let page { sheet(page).labeled("The same page after apply(to:)") }
        }
    }

    private var page: PageLayout? {
        var left = Cookbook.page
        left["pear"]?.frame.origin = CGPoint(x: 165, y: 112)
        left["pear"]?.rotation = .degrees(-24)
        guard let data = try? JSONEncoder().encode(Cookbook.Arrangement(of: left)),
              let arrangement = try? JSONDecoder().decode(Cookbook.Arrangement.self, from: data) else { return nil }
        var page = Cookbook.page
        arrangement.apply(to: &page)
        return page
    }

    private func sheet(_ page: PageLayout) -> some View {
        LayoutCanvas(page: .constant(page)).aspectRatio(page.size, contentMode: .fit).paper()
    }
}

/// Two cards that say something else, without the controls below them. Those look different on every version of iOS.
private struct Cards: View {
    var body: some View {
        HStack(spacing: 8) {
            Cookbook.CardEditor()
            Cookbook.CardEditor(greeting: "See you soon, Ben", color: Cookbook.clay)
        }
        .padding(-16)
        .frame(height: 400, alignment: .top)
        .frame(height: 216, alignment: .top)
        .clipped()
    }
}

/// The first pages of some, side by side.
private struct Leaves: View {
    static let size = CGSize(width: 205, height: 290)
    let pages: [PageLayout]

    var body: some View {
        HStack(spacing: 24) {
            ForEach(0..<3) { index in
                LayoutCanvas(page: .constant(pages[index]))
                    .frame(width: Self.size.width, height: Self.size.height)
                    .paper()
            }
        }
    }
}

/// The first page of a PDF, or a part of it, as large as you like.
private struct Print: View {
    let data: Data
    let scale: CGFloat
    var corner: (x: CGFloat, y: CGFloat) = (0, 0)

    var body: some View {
        Canvas { context, _ in
            guard let page = CGDataProvider(data: data as CFData).flatMap(CGPDFDocument.init)?.page(at: 1) else { return }
            context.withCGContext { context in
                context.scaleBy(x: scale, y: -scale)
                context.translateBy(x: -corner.x, y: corner.y - page.getBoxRect(.mediaBox).height)
                context.drawPDFPage(page)
            }
        }
        .clipped()
        .paper()
    }
}

/// A page before and after there's a quote on it.
private struct Quoted: View {
    var body: some View {
        HStack(spacing: 40) {
            Cookbook.LivelyPage(page: Cookbook.plain)
            Cookbook.LivelyPage(page: page)
        }
    }

    private var page: PageLayout {
        var page = Cookbook.plain
        Cookbook.addQuote(to: &page)
        return page
    }
}

private struct Controller: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Cookbook.PosterViewController { Cookbook.PosterViewController() }
    func updateUIViewController(_ controller: Cookbook.PosterViewController, context: Context) {}
}
