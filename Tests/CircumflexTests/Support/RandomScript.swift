import Testing
import UIKit
@testable import Circumflex

extension PageScript {
    /// What somebody is working on, which decides what's on the page and what's done to it.
    enum Theme: String, CaseIterable, Sendable, CustomTestStringConvertible {
        case clippingPaths, runarounds, wrapping, columns, links, text
        /// Columns, links and shapes, in stories most of which are read from right to left.
        case rightToLeft
        /// Text that goes around the lines of other text.
        case quotes
        /// Wrapping, columns, links and text at once, with nothing but plain boxes in the way.
        case pages
        case everything
        /// Everything again, and lines slide aside for most of what's in front of them.
        case sliding
        /// Everything once more, and text opens for most of it.
        case opening

        var testDescription: String { rawValue }
    }

    /// A page made up at random and a number of things to do to it. The same seed always gives the same script.
    init(_ theme: Theme, seed: UInt64, steps count: Int) {
        var editor = RandomEditor(theme: theme, seed: seed)
        editor.makePage()
        while editor.steps.count < count { editor.fidget() }
        self.init(start: editor.start, steps: editor.steps)
    }
}

private struct RandomEditor {
    let theme: PageScript.Theme
    private(set) var start: [PageEdit] = []
    private(set) var steps: [[PageEdit]] = []
    private var random: Seeded
    private var desk = PageScript.Desk()
    private var copies: [PageStory.ID: Copy] = [:]
    /// What's to come when one thing leads to another, as when something is dragged.
    private var coming: [[PageEdit]] = []
    private var added = 0

    init(theme: PageScript.Theme, seed: UInt64) {
        self.theme = theme
        random = Seeded(seed)
    }

    private var page: PageLayout { desk.page }
    /// Whether it's a bit of all the others.
    private var isMixed: Bool { [.everything, .sliding, .opening].contains(theme) }
    private var hasShapes: Bool { isMixed || [.clippingPaths, .runarounds, .rightToLeft, .quotes].contains(theme) }
    private var hasChains: Bool { isMixed || [.links, .rightToLeft, .pages].contains(theme) }
    private var hasWrapping: Bool { isMixed || [.wrapping, .rightToLeft, .quotes, .pages].contains(theme) }
    /// What there was before lines could slide aside. Themes that are older than that go on with these, so that a seed that once
    /// found a mistake still gives the page that had it.
    private static let behaviors: [Runaround.Behavior] = [.beside, .jumpOver, .jumpToNextColumn]

    private mutating func take(_ step: [PageEdit]) {
        desk.take(step)
        for case .write(let story, let copy) in step { copies[story] = copy }
    }

    // MARK: The page

    mutating func makePage() {
        if theme == .quotes { return makeQuotes() }
        let count = hasChains ? random.number(3...6) : random.number(1...3)
        var frames = (0..<count).map { textItem("text\($0 + 1)", $0, of: count) }
        let pictures = random.number(theme == .links ? 0...2 : 1...3)
        start = frames.map { .add($0) } + (0..<pictures).map { .add(pictureItem("picture\($0 + 1)")) }
        var story = 0
        while !frames.isEmpty {
            story += 1
            let chain = hasChains ? min(frames.count, random.number(1...3)) : frames.count
            start += [.write("story\(story)", copy()), .place("story\(story)", in: frames.prefix(chain).map(\.id))]
            if hasWrapping { start.append(.wrap("story\(story)", wrapping())) }
            frames.removeFirst(chain)
            if theme == .links, random.chance(0.2) { break }
        }
        take(start)
    }

    /// An article, and quotes that lie on top of it.
    private mutating func makeQuotes() {
        let count = random.number(1...2), frames = (0..<count).map { textItem("text\($0 + 1)", $0, of: count) }
        let quotes = (0..<random.number(1...4)).map { quoteItem("quote\($0 + 1)") }
        start = (frames + quotes).map { .add($0) }
        if random.chance(0.4) { start.append(.add(pictureItem("picture1"))) }
        // It's no way to make a page, but the article can go on in a quote.
        let isPart = quotes.map { _ in random.chance(0.12) }
        let article = frames.map(\.id) + zip(quotes, isPart).filter(\.1).map(\.0.id)
        start += [.write("article", copy()), .place("article", in: article), .wrap("article", wrapping())]
        for quote in zip(quotes, isPart).filter({ !$0.1 }).map(\.0.id) {
            start += [.write("words of \(quote)", copy()), .place("words of \(quote)", in: [quote]),
                      .wrap("words of \(quote)", wrapping())]
        }
        take(start)
    }

    private mutating func quoteItem(_ id: String) -> PageItem {
        let frame = CGRect(x: length(0...500), y: length(0...760), width: length(60...320), height: length(30...260))
        var item = PageItem.text(id: id, frame: frame, rotation: .radians(random.chance(0.3) ? angle() : 0))
        item.textFrame = random.chance(0.8) ? PageItem.TextFrame() : textFrame()
        item.runaround = random.chance(0.9) ? runaround() : nil
        return item
    }

    /// The frames of a page are dealt out over it in a rough grid, so that most of them have some room to themselves.
    private mutating func textItem(_ id: String, _ index: Int, of count: Int) -> PageItem {
        let across = count > 1 ? 2 : 1, down = (count + across - 1) / across
        let cell = CGSize(width: 740 / across, height: 960 / down)
        let frame = CGRect(x: 10 + cell.width * CGFloat(index % across) + length(0...20),
                           y: 10 + cell.height * CGFloat(index / across) + length(0...20),
                           width: cell.width - length(20...80), height: cell.height - length(20...90))
        var item = PageItem.text(id: id, frame: frame, rotation: .radians(hasShapes && random.chance(0.3) ? angle() : 0))
        item.textFrame = textFrame()
        if random.chance(0.15) { item.runaround = runaround() }
        return item
    }

    private mutating func pictureItem(_ id: String) -> PageItem {
        PageItem(id: id, frame: CGRect(x: length(0...600), y: length(0...800), width: length(40...240), height: length(40...240)),
                 rotation: .radians(hasShapes && random.chance(0.4) ? angle() : 0), runaround: runaround(),
                 content: .picture(picture()))
    }

    private mutating func textFrame() -> PageItem.TextFrame {
        var frame = PageItem.TextFrame(columns: random.number(theme == .columns ? 1...8 : theme == .rightToLeft ? 2...4 : 1...3),
                                       gutter: random.pick([0, 6, 14, 30]),
                                       insets: random.pick([0, 0, 8, Edges(top: 4, left: 10, bottom: 12, right: 2)]))
        if hasShapes, random.chance(0.25) { frame.shape = random.chance(0.4) ? .ellipse : unitPath() }
        return frame
    }

    private mutating func picture() -> PageItem.Picture {
        guard hasShapes, theme != .runarounds || random.chance(0.5) else { return PageItem.Picture(Artwork.photograph.image) }
        let traced = random.pick(Artwork.cutOut.keys.sorted())
        let drawn = (0..<4).map { _ in (Artwork.photograph, outline()) }
        let (artwork, path): (Artwork, ClippingPath?) = random.pick([(.photograph, nil), (.photograph, .ellipse)] + drawn + [
            (.disc, .alphaChannel()), (.pear, .alphaChannel()), (.ring, .alphaChannel()),
            (.discOnWhite, .nonWhiteAreas()), (.pearOnWhite, .nonWhiteAreas()),
            (Artwork.cutOut[traced]!, .alphaChannel()), (Artwork.onPaper[traced]!, .nonWhiteAreas()),
        ])
        return PageItem.Picture(artwork.image, scaling: random.pick(PageItem.Picture.Scaling.allCases), clippingPath: path)
    }

    /// Any outline there is, most of which nobody would think of.
    private mutating func outline() -> ClippingPath { .path(unitPath()) }
    private mutating func unitPath() -> UnitPath { UnitPath.named[random.pick(UnitPath.named.keys.sorted())]! }

    private mutating func runaround() -> Runaround {
        switch theme {
        case .clippingPaths:
            let shape: Runaround.Shape = random.pick([.clippingPath, .clippingPath, .clippingPath, .contour(outline()),
                                                      .contour(.alphaChannel()), .box])
            return Runaround(shape, outset: random.pick([0, 6, 12, 20]), ignoresHoles: random.chance(0.5))
        case .runarounds, .rightToLeft, .everything:
            let edges = Edges(top: length(0...20), left: length(0...20), bottom: length(0...20), right: length(0...20))
            return Runaround(random.pick([.box, .clippingPath, .clippingPath, .contour(outline()), .contour(.alphaChannel())]
                                             + (theme == .everything ? [.lines, .lines] : [])),
                             outset: random.chance(0.3) ? edges : Edges(random.pick([0, 5, 12, 25])),
                             side: random.pick([.both, .both] + Runaround.Side.allCases),
                             behavior: random.pick([.beside, .beside, .beside] + Self.behaviors),
                             isInverted: random.chance(0.06), ignoresHoles: random.chance(0.6),
                             minimumTextWidth: random.pick([24, 24, 0, 60]))
        case .sliding, .opening:
            let shape: Runaround.Shape = random.pick([.box, .clippingPath, .clippingPath, .lines, .contour(outline()),
                                                      .contour(.alphaChannel())])
            return Runaround(shape,
                             outset: random.pick([0, 5, 12, 25, Edges(top: 4, left: 16, bottom: 9, right: 2)]),
                             side: random.pick(Runaround.Side.allCases),
                             behavior: theme == .opening ? random.chance(0.6) ? .makeRoom : random.pick(Runaround.Behavior.allCases)
                                 : random.chance(0.6) ? .slideAside : random.pick(Self.behaviors + [.slideAside]),
                             isInverted: random.chance(0.04), ignoresHoles: random.chance(0.6))
        case .quotes:
            return Runaround(random.pick([.lines, .lines, .lines, .lines, .lines, .box, .clippingPath]),
                             outset: random.chance(0.2) ? Edges(top: length(0...20), left: length(0...20)) : random.pick([0, 6, 14]),
                             side: random.pick([.both, .both, .both] + Runaround.Side.allCases),
                             behavior: random.pick([.beside, .beside, .beside, .beside] + Self.behaviors),
                             isInverted: random.chance(0.04), minimumTextWidth: random.pick([24, 24, 0, 60]))
        default:
            return Runaround(.box, outset: random.pick([0, 6, 12]),
                             side: random.pick([.both, .both, .both] + Runaround.Side.allCases),
                             behavior: random.pick([.beside, .beside, .beside, .beside] + Self.behaviors))
        }
    }

    private mutating func copy() -> Copy {
        Copy((0..<random.number(2...6)).map { _ in paragraph() })
    }

    private mutating func paragraph() -> Copy.Paragraph {
        let isAwkward = theme == .text || [.quotes, .pages, .everything].contains(theme) && random.chance(0.3)
        let kind = random.pick(theme == .rightToLeft ? [.hebrew, .hebrew, .hebrew, .arabic, .arabic, .mixedDirections, .english]
            : isAwkward ? Copy.Kind.allCases : [.english, .english, .justified, .centered, .headline])
        let most = theme == .quotes && random.chance(0.6) ? 20 : 110
        var paragraph = Copy.Paragraph(kind, kind == .headline ? random.number(2...12) : random.number(1...most),
                                       seed: random.next() % 1000)
        if hasWrapping, random.chance(0.2) { paragraph.wrapping = wrapping() }
        return paragraph
    }

    private mutating func wrapping() -> TextWrapping {
        TextWrapping(random.pick(TextWrapping.Mode.allCases), hyphenates: random.chance(0.4),
                     hangsPunctuation: random.chance(0.4), spreadsLetters: random.chance(0.3))
    }

    /// A length in quarter points, as they come from a finger on a screen with more pixels than points.
    private mutating func length(_ range: ClosedRange<Int>) -> CGFloat {
        CGFloat(random.number((range.lowerBound * 4)...(range.upperBound * 4))) / 4
    }

    private mutating func angle() -> CGFloat {
        CGFloat(random.chance(0.6) ? random.number(-30...30) : random.number(-314...314)) / 100
    }

    // MARK: What's done to it

    /// Takes one more step.
    mutating func fidget() {
        if coming.isEmpty { coming = idea() }
        var step = coming.removeFirst()
        // Sometimes more than one thing has changed by the time anybody looks.
        while random.chance(0.15) { step += idea()[0] }
        take(step)
        steps.append(step)
    }

    private mutating func idea() -> [[PageEdit]] {
        guard let item = page.items.randomElement(using: &random) else { return [[addition()]] }
        if random.chance(0.45), let idea = themed(item) { return idea }
        switch random.number(0...13) {
        case 0...3:
            let by = CGPoint(x: length(-14...14), y: length(-14...14)), origin = item.frame.origin
            return (1...random.number(2...10)).map {
                [.move(item.id, to: CGPoint(x: origin.x + by.x * CGFloat($0), y: origin.y + by.y * CGFloat($0)))]
            }
        case 4: return [[.move(item.id, to: CGPoint(x: length(-80...680), y: length(-80...900)))]]
        case 5, 6: return [[.resize(item.id, to: size(of: item))]]
        case 7: return [[.resize(item.id, to: CGSize(width: length(0...40), height: length(0...40)))],
                        [.resize(item.id, to: item.frame.size)]]
        case 8: return [[hasShapes ? .turn(item.id, to: angle()) : .resize(item.id, to: size(of: item))]]
        case 9: return [[.bringToFront(item.id)]]
        case 10: return [[.sendToBack(item.id)]]
        case 11, 12: return [[.goBack(random.number(1...9))]]
        default:
            let frame = page.items.filter { $0.textFrame != nil }.randomElement(using: &random)
            return [[frame.map { .divide($0.id, textFrame()) } ?? addition()]]
        }
    }

    private mutating func size(of item: PageItem) -> CGSize {
        item.textFrame != nil ? CGSize(width: length(60...420), height: length(60...600))
            : CGSize(width: length(0...300), height: length(0...300))
    }

    /// Something to do with what the script is about, if this item is any use for it.
    private mutating func themed(_ item: PageItem) -> [[PageEdit]]? {
        let isText = item.textFrame != nil
        var themes: [PageScript.Theme] = [theme]
        if theme == .rightToLeft { themes = [.columns, .links, .text] }
        if theme == .quotes { themes = [.runarounds, .wrapping, .columns, .links, .text, .text] }
        if theme == .pages { themes = [.wrapping, .columns, .links, .text] }
        if isMixed {
            themes = [.clippingPaths, .runarounds, .wrapping, .columns, .links, .text]
        }
        switch random.pick(themes) {
        case .clippingPaths where isText: return nil
        case .clippingPaths:
            return [[random.chance(0.7) ? .picture(item.id, picture()) : .runaround(item.id, runaround())]]
        case .runarounds: return [[.runaround(item.id, isText && random.chance(0.7) ? nil : runaround())]]
        case .wrapping: return page.stories.randomElement(using: &random).map { [[.wrap($0.id, wrapping())]] }
        case .columns: return isText ? [[.divide(item.id, textFrame())]] : nil
        case .links: return relink()
        default: return rewrite()
        }
    }

    private mutating func addition() -> PageEdit {
        added += 1
        if theme == .quotes, random.chance(0.6) { return .add(quoteItem("new\(added)")) }
        return .add(random.chance(0.5) ? textItem("new\(added)", random.number(0...3), of: 4) : pictureItem("new\(added)"))
    }

    /// Changes a paragraph's words or only its looks, adds one or takes one out, or cuts the story short and puts it back.
    private mutating func rewrite() -> [[PageEdit]]? {
        guard let story = page.stories.randomElement(using: &random)?.id, let old = copies[story] else { return nil }
        var copy = old
        let index = random.number(0...max(0, copy.paragraphs.count - 1)), hasText = !copy.paragraphs.isEmpty
        switch random.number(0...6) {
        case 0 where hasText: copy.paragraphs.remove(at: index)
        case 1 where hasText: copy.paragraphs[index].words += 1
        case 2 where hasText: copy.paragraphs[index] = paragraph()
        case 3 where hasText:
            copy.paragraphs[index].kind = random.pick([.english, .justified, .centered, .headline, .indents, .spacedOut, .tallLines,
                                                       .decorated, .mixedSizes])
        case 4: return [[.write(story, Copy(Array(old.paragraphs.prefix(random.number(0...1)))))], [.write(story, old)]]
        default: copy.paragraphs.insert(paragraph(), at: hasText ? index : 0)
        }
        return [[.write(story, copy)]]
    }

    private mutating func relink() -> [[PageEdit]]? {
        let frames = page.items.filter { $0.textFrame != nil }.map(\.id)
        guard let frame = frames.randomElement(using: &random) else { return nil }
        switch random.number(0...9) {
        case 0...2:
            let loose = frames.filter { page.story(in: $0) == nil }.randomElement(using: &random)
            return [[.link(frame, to: loose ?? random.pick(frames))]]
        case 3: return [[.unlink(frame)]]
        case 4: return page.items.randomElement(using: &random).map { [[.remove($0.id)]] }
        case 5, 6: return [[addition()]]
        case 7:
            guard let story = page.stories.randomElement(using: &random) else { return nil }
            return [[.place(story.id, in: story.frames.shuffled(using: &random))]]
        default:
            // From one story to another.
            guard let from = page.story(in: frame) else { return nil }
            guard let to = page.stories.filter({ $0.id != from.id }).randomElement(using: &random) else { return nil }
            var arrived = to.frames
            arrived.insert(frame, at: random.number(0...arrived.count))
            return [[.place(from.id, in: from.frames.filter { $0 != frame }), .place(to.id, in: arrived)]]
        }
    }
}
