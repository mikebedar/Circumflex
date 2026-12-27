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
        let recipes = text.matches(
            of: /\n### (.+)\n\n<p><img src="Images\/Cookbook\/([a-z-]+)\.webp" width="720" alt="[^"]+"><\/p>\n/)
        #expect(recipes.map { String($0.2) } == Picture.allCases.map(\.rawValue))
        #expect(recipes.count == text.ranges(of: "\n### ").count)
        /// Where a link to a heading goes.
        func place(_ heading: Substring) -> Substring {
            Substring(heading.lowercased().filter { $0.isLetter || " -".contains($0) }.replacing(" ", with: "-"))
        }
        let cells = text.matches(
            of: /<a href="#([a-z-]+)"><img src="Images\/Cookbook\/([a-z-]+)\.webp" alt=""><\/a><br><a href="#([a-z-]+)">(.+)<\/a>/)
        #expect(cells.map { [$0.1, $0.2, $0.3, $0.4] } == recipes.map { [place($0.1), $0.2, place($0.1), $0.1] })
        #expect(text.matches(of: /<th .*><a href="#([a-z-]+)">(.+)<\/a><\/th>/).map { [$0.1, $0.2] }
            == text.matches(of: /\n## (.+)\n/).map { [place($0.1), $0.1] })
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
        #expect(Self.difference(between: photograph.image, and: shown) < 0.0008,
                "If it's the document that should change, run Scripts/cookbook.sh.")
    }

    /// How much of a picture has another shade in another one, with two points to a pixel. Where a single line breaks somewhere
    /// else that's a hundredth or more.
    private static func difference(between a: CGImage, and b: CGImage) -> Double {
        let size = CGSize(width: a.width / 4, height: a.height / 4)
        let shades = [a, b].map { image in
            var shades = [UInt8](repeating: 0, count: Int(size.width) * Int(size.height))
            shades.withUnsafeMutableBytes {
                let context = CGContext(data: $0.baseAddress, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                        bytesPerRow: Int(size.width), space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
                context.interpolationQuality = .high
                context.draw(image, in: CGRect(origin: .zero, size: size))
            }
            return shades
        }
        return Double(zip(shades[0], shades[1]).count { abs(Int($0) - Int($1)) > 48 }) / Double(shades[0].count)
    }

    @Test("Frames can be linked from code, and all of a story is on the pages it continues on")
    func others() async throws {
        #expect(try Cookbook.withoutTheCircle(Cookbook.chain).stories.map(\.frames) == [["a", "b", "d"]])
        let pages = Cookbook.pages(for: NSAttributedString(Cookbook.story), size: Leaves.size)
        let set = pages.map { PageComposer().compose($0)[frame: "text"]?.text ?? "" }
        #expect(pages.count > 2 && set.joined() == String(Cookbook.story.characters))
        let stage = Stage(size: Leaves.size) { Cookbook.Booklet(pages: pages) }
        await stage.update()
        #expect(stage.find(LayoutCanvasView.self)?.page == pages[0])
    }

    /// What there is to see comes about in a few steps, if it's something that changes.
    @Observable fileprivate final class Scene { var step = 0 }

    /// The pictures of the recipes, by the names of their files.
    enum Picture: String, CaseIterable {
        case columns, frames, shapes, scrolling, readMore = "read-more", plainText = "plain-text"
        case picture, portrait, figure, oneSide = "one-side", quote, initial, skipped, narrowGaps = "narrow-gaps", ring, inside
        case twoStories = "two-stories"
        case headlines, body, article, pi
        case passing, opening, answer, recap, readAloud = "read-aloud", cloud
        case page, editor, changed, cutOuts = "cut-outs", turned, cover, chain, effects, uikit
        case pages, pdf, found, numbered

        @MainActor var sheet: Sheet {
            switch self {
            case .columns: Sheet { Cookbook.columns }
            case .frames: Sheet { Cookbook.frames }
            case .shapes: Sheet(270) { Cookbook.shapes }
            case .scrolling: Sheet(270) { Cookbook.scrolling }
            case .readMore: Sheet(190) { Cookbook.ReadMore() }
            case .plainText:
                Sheet(280) {
                    HStack(alignment: .top, spacing: 40) {
                        ForEach([.large, .accessibility1] as [DynamicTypeSize], id: \.self) {
                            Cookbook.plainText.dynamicTypeSize($0)
                        }
                    }
                }
            case .picture: Sheet { Cookbook.picture }
            case .portrait: Sheet { Cookbook.portrait }
            case .figure: Sheet { Cookbook.figure }
            case .oneSide: Sheet { Cookbook.oneSide }
            case .quote: Sheet(330) { Cookbook.quote }
            case .initial: Sheet(194) { Cookbook.initial }
            case .skipped: Sheet { HStack(spacing: 40) { Cookbook.skipped; Variation(shows: .nextColumn) } }
            case .narrowGaps: Sheet(320) { HStack(spacing: 28) { Variation(shows: .narrowGaps); Cookbook.narrowGaps } }
            case .ring: Sheet(230) { Cookbook.ring }
            case .inside: Sheet(520) { Cookbook.inside }
            case .twoStories: Sheet(300) { Cookbook.twoStories }
            case .headlines: Sheet(140) { Cookbook.headlines }
            case .body: Sheet { Cookbook.body }
            case .article: Sheet { TextFlow(Cookbook.article) { TextFlowFrame() } }
            case .pi: Sheet(356) { Cookbook.pi }
            case .passing:
                Sheet(280) { HStack(spacing: 24) { ForEach([90, 0, -90] as [CGFloat], id: \.self) { Cookbook.Passing(y: $0) } } }
            case .opening:
                Sheet { HStack(spacing: 48) { ForEach([false, true], id: \.self) { Cookbook.Opening(isOpen: $0) } } }
            case .answer: Sheet(192) { Moments() }
            case .recap:
                Sheet(270) { HStack(spacing: 16) { ForEach(Cookbook.recaps, id: \.self) { Cookbook.Recap(text: $0) } } }
            case .readAloud: Sheet(202) { Cookbook.ReadAloud(spoken: 15) }
            case .cloud: Sheet(520) { Cookbook.cloud }
            case .page: Sheet(386) { LayoutCanvas(page: .constant(Cookbook.page)) }
            case .editor: Sheet(386) { Cookbook.Editor(page: Cookbook.page, selection: "pear") }
            case .changed: Sheet(386) { LayoutCanvas(page: .constant(Cookbook.changed)) }
            case .cutOuts: Sheet(386) { LayoutCanvas(page: .constant(Cookbook.cutOuts)) }
            case .turned: Sheet(386) { LayoutCanvas(page: .constant(Cookbook.turned)) }
            case .cover: Sheet(386) { LayoutCanvas(page: .constant(Cookbook.cover)) }
            case .chain: Sheet(430) { LayoutCanvas(page: .constant(Cookbook.chain)).guides([.frames, .links]) }
            case .effects: Sheet(386) { Cookbook.Lively(page: Cookbook.effects) }
            case .uikit: Sheet(386) { Controller() }
            case .pages: Sheet(346) { Leaves(pages: Cookbook.pages(for: NSAttributedString(Cookbook.story), size: Leaves.size)) }
            case .pdf: Sheet(386) { Print(data: Cookbook.pdf(of: [Cookbook.page], size: Cookbook.page.size)) }
            case .found: Sheet(330) { Cookbook.Found(search: "life") }
            case .numbered: Sheet(300) { Cookbook.Numbered() }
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

/// What a recipe would look like with another setting, to be shown beside it.
private struct Variation: View {
    enum Setting { case nextColumn, narrowGaps }
    let shows: Setting

    var body: some View {
        switch shows {
        case .nextColumn:
            TextFlow(Cookbook.story, wrapping: Cookbook.likeABook) {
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
                    .offset(x: 44)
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

/// The first pages of some, side by side.
private struct Leaves: View {
    static let size = CGSize(width: 205, height: 290)
    let pages: [PageLayout]

    var body: some View {
        HStack(spacing: 24) {
            ForEach(0..<3) { index in
                LayoutCanvas(page: .constant(pages[index]))
                    .frame(width: Self.size.width, height: Self.size.height)
                    .background(.white)
            }
        }
    }
}

/// A part of the first page of a PDF, larger than it was made.
private struct Print: View {
    let data: Data

    var body: some View {
        Canvas { context, _ in
            guard let page = CGDataProvider(data: data as CFData).flatMap(CGPDFDocument.init)?.page(at: 1) else { return }
            context.withCGContext { context in
                context.scaleBy(x: 2.4, y: -2.4)
                context.translateBy(x: -270, y: 60 - page.getBoxRect(.mediaBox).height)
                context.drawPDFPage(page)
            }
        }
        .clipped()
    }
}

private struct Controller: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Cookbook.PageController { Cookbook.PageController() }
    func updateUIViewController(_ controller: Cookbook.PageController, context: Context) {}
}
