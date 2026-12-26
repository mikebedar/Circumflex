import Testing
import UIKit
@testable import Circumflex

/// What people see is ink, so this looks at where it is and takes nobody's word for it.
@Suite("Pixels")
struct PixelAcceptance {
    // MARK: The same as TextKit

    /// Text in a plain column, drawn by TextKit alone. Circumflex gives every line a fiftieth of a point more than there is, so
    /// that rounding can't cost it a word.
    static func stock(_ text: NSAttributedString, _ size: CGSize) -> Ink {
        let storage = NSTextContentStorage(), manager = NSTextLayoutManager()
        let container = NSTextContainer(size: CGSize(width: size.width + 20 / 1024, height: 0))
        let own = NSMutableAttributedString(attributedString: text)
        for paragraph in Manuscript(PageStory(text: text, frames: [])).paragraphs where paragraph.range.length > 0 {
            guard let style = paragraph.style.mutableCopy() as? NSMutableParagraphStyle else { continue }
            // It has ideas of its own about where a paragraph should end, and the package leaves that to its wrapping modes.
            style.lineBreakStrategy = []
            // When text doesn't say which way it runs, the package goes by its letters. Before iOS 26 TextKit doesn't.
            if #unavailable(iOS 26) { style.baseWritingDirection = paragraph.isRightToLeft ? .rightToLeft : .leftToRight }
            own.addAttribute(.paragraphStyle, value: style, range: paragraph.range)
        }
        container.lineFragmentPadding = 0
        storage.addTextLayoutManager(manager)
        manager.textContainer = container
        storage.attributedString = own
        return Ink(size) { context in
            manager.enumerateTextLayoutFragments(from: nil, options: [.ensuresLayout]) { fragment in
                fragment.draw(at: fragment.layoutFragmentFrame.origin, in: context)
                return true
            }
        }
    }

    /// Not justified text, because TextKit squeezes a line's spaces to get another word on it, or leaves one out that would have
    /// fitted. In Circumflex a line takes as many words as fit it.
    @Test("In a plain column text looks just as it does when TextKit sets it by itself",
          arguments: Copy.Kind.allCases.filter { $0 != .justified })
    func sameAsTextKit(kind: Copy.Kind) {
        // Between two paragraphs TextKit leaves the line spacing of the second. Its predecessor left that of the first, which is
        // what Circumflex does. So here they all have the same.
        let between = kind == .spacedOut ? kind : .english
        let text = Copy([.init(kind, 45, seed: 3), .init(between, 12), .init(kind, 30, seed: 8)]).text
        let page = PageLayout.filled(with: text, width: 307, height: 900, wrapping: TextWrapping(spreadsLetters: true))
        let ink = Ink.text(of: page, PageComposer().compose(page))
        let difference = ink.difference(from: Self.stock(text, page.size))
        #expect(ink.most > 0.9)
        #expect(difference.amount < 0.1, "the most at \(difference.place)")
    }

    // MARK: Where ink may be

    /// Everything on a page that ink has to keep out of: all but the columns, and what's in front of each of them. Letters may
    /// stick out of their lines a little, like the tail of a j.
    private static func outOfBounds(_ frame: PageItem, on page: PageLayout, _ blocks: [PageItem.ID: Block]) -> Ink {
        let item = page.items.firstIndex { $0.id == frame.id }!, text = page.story(in: frame.id)!.text
        var size: CGFloat = 0
        text.enumerateAttribute(.font, in: NSRange(location: 0, length: text.length)) { font, _, _ in
            size = max(size, (font as? UIFont)?.pointSize ?? 0)
        }
        let slack = 0.17 * size
        return Ink(page.size) { context in
            context.setFillColor(UIColor.black.cgColor)
            context.fill(CGRect(origin: .zero, size: page.size))
            context.concatenate(frame.toPage)
            for column in Proofreader.columnRects(frame.textFrame!, in: frame.frame.size) where !column.isEmpty {
                context.clear(column.insetBy(dx: -slack, dy: -slack))
            }
            context.concatenate(frame.toPage.inverted())
            // A line that slides aside and has no room left is partly behind what it does that for. The proofreader knows when.
            let front = page.items[(item + 1)...].filter { $0.runaround?.isInverted == false && !$0.slidesLines }
            for other in front + frame.edge {
                guard let outline = KeepOut.Outline.edge(of: other, blocks[other.id]) else { continue }
                context.saveGState()
                context.concatenate(other.toPage)
                context.beginTransparencyLayer(auxiliaryInfo: nil)
                context.addPath(outline)
                // Everything around a frame's own shape is out of bounds, and only what's inside anything else.
                if other.runaround?.isInverted == true { context.addRect(CGRect(x: -2000, y: -2000, width: 5000, height: 5000)) }
                context.fillPath(using: .evenOdd)
                // As much again is taken off its edge.
                context.setBlendMode(.clear)
                context.addPath(outline)
                context.setLineWidth(2 * slack)
                context.strokePath()
                context.endTransparencyLayer()
                context.restoreGState()
            }
        }
    }

    @Test("On any page the ink stays inside the columns of its own frame and off everything that text runs around",
          arguments: PageScript.Theme.allCases, [31, 32] as [UInt64])
    func anyPage(theme: PageScript.Theme, seed: UInt64) {
        var page = PageScript(theme, seed: seed, steps: 12).page
        for index in page.stories.indices {
            let text = NSMutableAttributedString(attributedString: page.stories[index].text)
            text.removeAttribute(.textWrapping, range: NSRange(location: 0, length: text.length))
            page.stories[index].text = text
            page.stories[index].wrapping.hangsPunctuation = false
        }
        let flow = proofread(page, "\(theme) \(seed)"), blocks = Proofreader().blocks(in: flow, on: page)
        for item in page.items where flow[frame: item.id]?.lines.isEmpty == false {
            var alone = page
            alone.items.removeAll { $0.id != item.id }
            let ink = Ink.text(of: alone, flow), overlap = ink.overlap(with: Self.outOfBounds(item, on: page, blocks))
            #expect(ink.most > 0.5 || overlap.amount == 0, "“\(item.id)” has text and there's no ink")
            #expect(overlap.amount < 0.25, "ink from “\(item.id)” at \(overlap.place), on \(theme) \(seed)")
        }
    }

    /// Everywhere on a page that's further than some distance outside what shows of a picture.
    private static func beyond(_ distance: CGFloat, of item: PageItem, on page: PageLayout) -> Ink {
        Ink(page.size) { context in
            context.setFillColor(UIColor.black.cgColor)
            context.fill(CGRect(origin: .zero, size: page.size))
            // The picture is the rubber, and it goes that far every way there is.
            context.setBlendMode(.destinationOut)
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            context.setBlendMode(.normal)
            for step in 0..<32 {
                let angle = CGFloat(step) / 32 * 2 * .pi
                context.saveGState()
                context.translateBy(x: distance * cos(angle), y: distance * sin(angle))
                context.concatenate(item.toPage)
                Render.draw(item.picture, in: item.frame.size, context)
                context.restoreGState()
            }
            context.endTransparencyLayer()
        }
    }

    @Test("Text that's kept inside a picture stays on its pixels, as closely as they're traced",
          arguments: ["disc", "ring", "pear"])
    func inside(name: String) {
        let smoothness: CGFloat = 0.003, size = CGSize(width: 330, height: 260)
        let page = PageLayout.filled(with: Copy.shortWords(2500, size: 8), width: 420, height: 400, under: [
            .picture(id: "picture", image: Artwork.named[name]!.image,
                     frame: CGRect(origin: CGPoint(x: 45, y: 70), size: size), rotation: .radians(0.7), scaling: .stretch,
                     runaround: Runaround(.contour(.alphaChannel(smoothness: smoothness)), outset: 0, isInverted: true,
                                          ignoresHoles: false, minimumTextWidth: 8)),
        ])
        let ink = Ink.text(of: page, proofread(page, name)), stray = smoothness * size.width
        let outside = ink.overlap(with: Self.beyond(stray + 0.5, of: page.items[1], on: page))
        #expect(ink.most > 0.5 && outside.amount < 0.25, "there's ink outside the \(name) at \(outside.place)")
    }

    @Test("Text comes close to a picture on both sides, all the way down it", arguments: [0, 8, 20] as [CGFloat])
    func bothSides(outset: CGFloat) throws {
        let frame = CGRect(x: 140, y: 90, width: 200, height: 220)
        let page = PageLayout.filled(with: Copy.shortWords(1500), width: 480, height: 400, under: [
            .picture(id: "picture", image: Artwork.photograph.image, frame: frame, scaling: .stretch, clippingPath: .ellipse,
                     runaround: Runaround(.clippingPath, outset: Edges(outset))),
        ])
        let flow = PageComposer().compose(page), ink = Ink.text(of: page, flow), lines = flow.stories[0].lines
        let rows = Set(lines.map(\.rect.minY)).sorted().map { CGRect(x: 0, y: $0, width: 480, height: lines[0].rect.height) }
            .filter { $0.minY > frame.minY + 45 && $0.maxY < frame.maxY - 45 }
        #expect(rows.count > 6)
        for row in rows {
            // How far the ellipse reaches either way beside this line where it's widest.
            let nearest = min(max(frame.midY, row.minY), row.maxY), down = (nearest - frame.midY) / (frame.height / 2)
            let half = frame.width / 2 * (1 - down * down).squareRoot()
            let (left, right) = row.divided(atDistance: 240, from: .minXEdge)
            let before = try #require(ink.bounds(in: left)), after = try #require(ink.bounds(in: right))
            for gap in [frame.midX - half - before.maxX, after.minX - frame.midX - half] {
                #expect(gap > outset - 3 && gap < outset + 5, "the ink is \(gap) from the ellipse at \(row)")
            }
        }
    }
}
