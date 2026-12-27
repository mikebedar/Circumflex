import Circumflex
import SwiftUI

// The code of `Docs/Cookbook.md`, as it stands there. `CookbookTests` draws the document's pictures with it, and makes sure that
// the two are the same. An app could write all of it, so nothing here is `@testable`.

// MARK: - Columns and frames

extension Cookbook {
    static var columns: some View {
        TextFlow(story) {
            TextFlowFrame(columns: 3, gutter: 24)
        }
    }

    static var frames: some View {
        TextFlow(story) {
            HStack(spacing: 24) {
                TextFlowFrame()
                    .frame(width: 180)
                VStack(spacing: 16) {
                    Image(uiImage: hills)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 140)
                        .clipped()
                    TextFlowFrame(columns: 2, gutter: 24)
                }
            }
        }
    }

    static var shapes: some View {
        TextFlow(story) {
            HStack(spacing: 16) {
                ForEach(0..<3) { _ in
                    TextFlowFrame(shape: Circle().inset(by: 14))
                        .background(sand, in: .circle)
                }
            }
        }
    }

    static var scrolling: some View {
        ScrollView {
            TextFlow(opening) {
                VStack(spacing: 14) {
                    Text("The Stream").font(title)
                    TextFlowFrame(columns: 2, gutter: 28)
                    Text("Henry David Thoreau, 1854").font(caption)
                }
            }
        }
    }

    struct ReadMore: View {
        @State private var isOpen = false
        @State private var hasMore = false

        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                TextFlow(story) { TextFlowFrame(columns: 2, gutter: 28) }
                    .onFlowChange { hasMore = $0.isOverset }
                    .frame(height: isOpen ? nil : 102)
                if hasMore {
                    Button("Read more") { isOpen = true }
                }
            }
        }
    }

    static var plainText: some View {
        TextFlow(plain) { TextFlowFrame() }
            .font(.body)
            .lineSpacing(4)
            .multilineTextAlignment(.leading)
    }
}

// MARK: - Around things

extension Cookbook {
    static var picture: some View {
        TextFlow(story) {
            TextFlowFrame(columns: 2, gutter: 28)
            Image(uiImage: pear)
                .resizable()
                .scaledToFit()
                .frame(height: 280)
                .textFlowsAround(outlineOf: pear, outset: 14)
        }
    }

    static var pictureOnWhite: some View {
        Image(uiImage: pearOnWhite)
            .resizable()
            .scaledToFit()
            .textFlowsAround(outlineOf: pearOnWhite, tracing: .nonWhiteAreas(), outset: 14)
    }

    static var portrait: some View {
        TextFlow(story) {
            TextFlowFrame(columns: 2, gutter: 28)
            Image(uiImage: hills)
                .resizable()
                .scaledToFill()
                .frame(width: 190, height: 190)
                .clipShape(.circle)
                .textFlowsAround(Circle(), outset: 14)
        }
    }

    static var figure: some View {
        TextFlow(story) {
            ZStack(alignment: .topTrailing) {
                TextFlowFrame()
                VStack(alignment: .leading, spacing: 6) {
                    Image(uiImage: hills)
                        .resizable()
                        .scaledToFit()
                    Text("The hills behind the pond, early in the morning").font(caption)
                }
                .frame(width: 250)
                .textFlowsAround(outset: Edges(left: 24, bottom: 10))
            }
        }
    }

    static var oneSide: some View {
        TextFlow(story) {
            TextFlowFrame()
            Image(uiImage: balloon)
                .resizable()
                .scaledToFit()
                .frame(height: 300)
                .textFlowsAround(outlineOf: balloon, outset: 18, side: .largest)
                .offset(x: -180)
        }
    }

    static var quote: some View {
        TextFlow(story) {
            TextFlowFrame(columns: 2, gutter: 28)
            Text("Our life\nis frittered away\nby detail.")
                .font(.custom("Baskerville-Italic", size: 32))
                .foregroundStyle(clay)
                .multilineTextAlignment(.center)
                .textFlowsAround(.lines, outset: 14)
        }
    }

    static var initial: some View {
        TextFlow(withoutItsFirstLetter) {
            ZStack(alignment: .topLeading) {
                TextFlowFrame(columns: 2, gutter: 28)
                Text("T")
                    .font(.custom("Baskerville", size: 44))
                    .foregroundStyle(paper)
                    .frame(width: 48, height: 48)
                    .background(clay)
                    .textFlowsAround(outset: Edges(right: 8))
            }
        }
    }

    static var skipped: some View {
        TextFlow(story, wrapping: likeABook) {
            ZStack(alignment: .leading) {
                TextFlowFrame(columns: 2)
                Image(uiImage: hills)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 110)
                    .textFlowsAround(behavior: .jumpOver)
                    .offset(x: 20)
            }
        }
    }

    static var narrowGaps: some View {
        TextFlow(story) {
            TextFlowFrame()
            Image(uiImage: balloon)
                .resizable()
                .scaledToFit()
                .frame(height: 200)
                .textFlowsAround(outlineOf: balloon, minimumTextWidth: 120)
                .offset(x: 44)
        }
    }

    static var ring: some View {
        TextFlow(opening) {
            let ring = Circle().inset(by: 4).stroke(lineWidth: 8)
            TextFlowFrame()
            ring
                .fill(clay)
                .frame(width: 168, height: 168)
                .textFlowsAround(ring, ignoresHoles: false)
        }
    }

    static var inside: some View {
        TextFlow(story) {
            TextFlowFrame()
            Image(uiImage: balloon)
                .resizable()
                .scaledToFit()
                .opacity(0.3)
                .textFlowsAround(outlineOf: balloon, outset: 9, isInverted: true, minimumTextWidth: 90)
        }
    }

    static var twoStories: some View {
        TextFlow(story) {
            TextFlowFrame()
                .padding(.trailing, 346)
            TextFlow(inItalics) {
                TextFlowFrame()
                    .padding(.leading, 346)
                Image(uiImage: pear)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 220)
                    .textFlowsAround(outlineOf: pear, outset: 14)
            }
        }
    }
}

// MARK: - Lines

extension Cookbook {
    static var headlines: some View {
        HStack(alignment: .top, spacing: 48) {
            TextFlow(headline) { TextFlowFrame() }
            TextFlow(headline, wrapping: .balanced) { TextFlowFrame() }
        }
    }

    static let likeABook = TextWrapping(.optimal, hyphenates: true, hangsPunctuation: true)

    static var body: some View {
        TextFlow(story, wrapping: likeABook) {
            TextFlowFrame(columns: 3, gutter: 24)
        }
    }

    static var article: AttributedString {
        var title = headline, body = story
        title.textWrapping = .balanced
        body.textWrapping = likeABook
        return title + "\n" + body
    }

    static var pi: some View {
        TextFlow(digits, wrapping: .character) {
            TextFlowFrame(shape: Circle())
        }
    }
}

// MARK: - Things that move

extension Cookbook {
    struct Passing: View {
        let y: CGFloat

        var body: some View {
            TextFlow(poem) {
                TextFlowFrame()
                Circle()
                    .fill(clay)
                    .frame(width: 70)
                    .textFlowsAround(Circle(), side: .right, behavior: .slideAside)
                    .offset(x: -84, y: y)
            }
        }
    }

    struct Opening: View {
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

    struct Answer: View {
        let text: AttributedString

        var body: some View {
            TextFlow(text) { TextFlowFrame() }
                .animatesChanges()
        }
    }

    struct Recap: View {
        let text: AttributedString

        var body: some View {
            TextFlow(text) { TextFlowFrame(shape: Circle().inset(by: 16)) }
                .scalesText(0.5...4)
                .background(clay, in: .circle)
        }
    }

    struct ReadAloud: View {
        let spoken: Int

        var body: some View {
            TextFlow(largePoem) { TextFlowFrame(columns: 2) }
                .drawsWords { word, context in
                    context.opacity = word.index < spoken ? 1 : 0.3
                    word.draw(in: &context)
                }
        }
    }

    static var cloud: some View {
        TextFlow(harvest) {
            TextFlowFrame()
            Image(uiImage: pear)
                .resizable()
                .scaledToFit()
                .opacity(0.15)
                .textFlowsAround(outlineOf: pear, outset: 6, isInverted: true)
        }
        .scalesText(0.2...4)
    }
}

// MARK: - Pages

extension Cookbook {
    static let page = PageLayout(size: CGSize(width: 664, height: 330), items: [
        .text(id: "title", frame: CGRect(x: 0, y: 0, width: 664, height: 34)),
        .text(id: "left", frame: CGRect(x: 0, y: 50, width: 430, height: 280), columns: 2, gutter: 24),
        .text(id: "right", frame: CGRect(x: 454, y: 50, width: 210, height: 280)),
        .picture(id: "pear", image: pear, frame: CGRect(x: 364, y: 76, width: 156, height: 223),
                 clippingPath: .alphaChannel()),
    ], stories: [
        PageStory(id: "headline", text: chapter, frames: ["title"]),
        PageStory(id: "story", text: story, frames: ["left", "right"], wrapping: likeABook),
    ])

    struct Editor: View {
        @State var page: PageLayout
        @State var selection: PageItem.ID?

        var body: some View {
            LayoutCanvas(page: $page, selection: $selection, tool: .items)
                .guides(.frames)
        }
    }

    static var changed: PageLayout {
        var page = page
        page["pear"]?.frame.origin.x = 137
        page["pear"]?.rotation = .degrees(-60)
        page["pear"]?.runaround?.minimumTextWidth = 60
        page["right"]?.textFrame?.shape = .ellipse
        page[story: "story"]?.wrapping = .optimal
        return page
    }

    static var cutOuts: PageLayout {
        let around = Runaround(.clippingPath, side: .largest)
        let page = PageLayout(size: CGSize(width: 664, height: 330), items: [
            .text(id: "story", frame: CGRect(x: 0, y: 0, width: 664, height: 330), columns: 2, gutter: 28),
            .picture(image: hills, frame: CGRect(x: 0, y: 6, width: 150, height: 100), runaround: around),
            .picture(image: hills, frame: CGRect(x: 162, y: 174, width: 156, height: 112),
                     clippingPath: .ellipse, runaround: around),
            .picture(image: pear, frame: CGRect(x: 350, y: 4, width: 112, height: 160),
                     clippingPath: .alphaChannel(), runaround: around),
            .picture(image: hills, frame: CGRect(x: 500, y: 156, width: 164, height: 164),
                     scaling: .fill, clippingPath: .path(star), runaround: around),
        ], stories: [PageStory(text: story, frames: ["story"], wrapping: likeABook)])
        return page
    }

    static var star: UnitPath {
        let box = CGRect(x: 0, y: 0, width: 100, height: 100)
        let star = UnitPath(Star().path(in: box).cgPath, in: box)
        return star
    }

    static let turned = PageLayout(size: CGSize(width: 664, height: 330), items: [
        .text(id: "story", frame: CGRect(x: 0, y: 0, width: 664, height: 330), columns: 2, gutter: 28),
        .text(id: "quote", frame: CGRect(x: 182, y: 110, width: 300, height: 110),
              rotation: .degrees(-12), runaround: Runaround(.lines, outset: 14, side: .largest)),
    ], stories: [
        PageStory(text: story, frames: ["story"], wrapping: likeABook),
        PageStory(text: quotation, frames: ["quote"], wrapping: .balanced),
    ])

    static let cover = PageLayout(size: CGSize(width: 664, height: 330), items: [
        .picture(image: hills, frame: CGRect(x: 0, y: 0, width: 664, height: 330), scaling: .fill),
        .text(id: "title", frame: CGRect(x: 24, y: 24, width: 380, height: 120)),
    ], stories: [PageStory(text: headline, frames: ["title"], wrapping: .balanced)])

    static let chain = PageLayout(size: CGSize(width: 664, height: 330), items: [
        .text(id: "a", frame: CGRect(x: 0, y: 0, width: 200, height: 330)),
        .text(id: "b", frame: CGRect(x: 232, y: 0, width: 200, height: 130)),
        .text(id: "c", frame: CGRect(x: 464, y: 0, width: 200, height: 200),
              insets: 22, shape: .ellipse),
        .text(id: "d", frame: CGRect(x: 232, y: 226, width: 432, height: 104), columns: 2, gutter: 32),
    ], stories: [PageStory(text: story, frames: ["a", "b", "c", "d"], wrapping: .optimal)])

    static func withoutTheCircle(_ page: PageLayout) throws -> PageLayout {
        var page = page
        page.unlink(after: "b")
        try page.link("b", to: "d")
        return page
    }

    static let effects = PageLayout(size: CGSize(width: 664, height: 330), items: [
        .text(id: "story", frame: CGRect(x: 0, y: 0, width: 664, height: 330)),
        .text(id: "quote", frame: CGRect(x: 454, y: 66, width: 210, height: 210),
              insets: 12, shape: .ellipse, runaround: Runaround(.contour(.ellipse), behavior: .makeRoom)),
    ], stories: [
        PageStory(text: story, frames: ["story"], wrapping: likeABook),
        PageStory(id: "quote", text: quotation, frames: ["quote"], scaling: 0.5...3),
    ])

    struct Lively: View {
        @State var page: PageLayout

        var body: some View {
            LayoutCanvas(page: $page)
                .animatesChanges()
        }
    }

    final class PageController: UIViewController {
        private var page = Cookbook.page

        override func loadView() {
            let canvas = LayoutCanvasView(page: page)
            canvas.guides = .all
            canvas.selection = "left"
            canvas.onPageChange = { [weak self] in self?.page = $0 }
            canvas.onFlowChange = { flow in
                print(flow[story: "story"]?.isOverset == true ? "There's text left over" : "It all fits")
            }
            view = canvas
        }
    }
}

// MARK: - Printing, and finding out where text went

extension Cookbook {
    static func pages(for story: NSAttributedString, size: CGSize) -> [PageLayout] {
        let composer = PageComposer(), frame = CGRect(origin: .zero, size: size).insetBy(dx: 20, dy: 24)
        var pages: [PageLayout] = [], rest: NSAttributedString? = story
        while let text = rest {
            let page = PageLayout(size: size, items: [.text(id: "text", frame: frame)], stories: [
                PageStory(id: "story", text: text, frames: ["text"], wrapping: likeABook),
            ])
            pages.append(page)
            rest = composer.compose(page)[story: "story"]?.oversetText
            // On a page that's too small for a single line this would go on forever.
            if rest?.length == text.length { break }
        }
        return pages
    }

    struct Booklet: View {
        let pages: [PageLayout]

        var body: some View {
            TabView {
                ForEach(pages.indices, id: \.self) { index in
                    LayoutCanvas(page: .constant(pages[index]))
                        .disabled(true)
                }
            }
            .tabViewStyle(.page)
        }
    }

    static func pdf(of pages: [PageLayout], size: CGSize) -> Data {
        let composer = PageComposer()
        return UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: size)).pdfData { pdf in
            for page in pages {
                pdf.beginPage()
                composer.draw(page, in: pdf.cgContext)
            }
        }
    }

    struct Found: View {
        let search: String

        var body: some View {
            TextFlow(story) { TextFlowFrame(columns: 2, gutter: 28) }
                .drawsWords { word, context in
                    if word.text.localizedStandardContains(search) {
                        let box = Path(roundedRect: word.rect.insetBy(dx: -3, dy: 0), cornerRadius: 4)
                        context.fill(box, with: .color(ochre.opacity(0.5)))
                    }
                    word.draw(in: &context)
                }
        }
    }

    struct Numbered: View {
        @State private var lines: [LineFlow] = []

        var body: some View {
            TextFlow(story) { TextFlowFrame() }
                .onFlowChange { lines = $0.lines }
                .overlay(alignment: .topLeading) {
                    ForEach(Array(stride(from: 4, to: lines.count, by: 5)), id: \.self) { line in
                        Text("\(line + 1)")
                            .font(caption)
                            .position(x: -24, y: lines[line].rect.midY)
                    }
                }
                .padding(.leading, 40)
        }
    }
}
