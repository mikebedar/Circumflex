import UIKit

/// How the page lies on the screen, and what of it there is to draw.
struct PageFit {
    /// From the page's coordinates to the canvas's.
    let transform: CGAffineTransform
    /// How large a point of the screen is on the page.
    let point: CGFloat
    /// How thick the thinnest line the screen can show is on the page.
    let hairline: CGFloat
    /// The parts of the page that are on the screen or near it. Nothing else is drawn.
    let near: [CGRect]
    /// The part of the page that's on the screen.
    let seen: CGRect
    /// How many pixels a point of the page is drawn with, which is as many as it covers on the screen.
    let density: CGFloat
    /// Whether all this is about to be different, so that nothing is worth drawing again for it.
    let isChanging: Bool

    /// The most pixels that all of what's near is drawn with. No screen comes close to that.
    static let mostPixels: CGFloat = 200_000_000

    /// Whether any of a part of the page is near the screen.
    func shows(_ part: CGRect) -> Bool { near.contains { $0.intersects(part) } }
}

/// The page as it would be printed, with a view for each item, back to front.
///
/// Everything in it is in the page's coordinates, and it's scaled as a whole to fit the canvas.
///
/// Every item has its view wherever the screen is, so that VoiceOver can get to it. But there's only something in a view while
/// it's near the screen.
final class PageView: UIView {
    private(set) var items: [ItemView] = []
    private var shown: [PageItem] = []
    private var texts: [NSAttributedString] = []
    /// How far from its baseline there can be ink, anywhere on the page.
    private var reach: CGFloat = 0
    /// Whether there's an image near the screen that's still being made.
    private(set) var isWaiting = false

    /// Brings the page up to date. A view stays with its item, and only what looks different is drawn again.
    func show(_ page: PageLayout, _ flow: PageFlow, contours: ContourCache, fit: PageFit) {
        if page.items != shown { arrange(page.items) }
        measure(page.stories.map(\.text))
        for view in items { view.show(flow, reach: reach, contours: contours, fit: fit) }
        // The images are being made by now, beginning with the first. The page isn't complete without those that can be seen, so
        // this helps by beginning with the last.
        isWaiting = false
        for case let picture as PictureView in items.reversed() {
            picture.finish(fit)
            isWaiting = isWaiting || picture.isWaiting
        }
    }

    private func arrange(_ items: [PageItem]) {
        shown = items
        var known = Dictionary(self.items.map { ($0.item.id, $0) }) { first, _ in first }
        let wanted: [UIView] = items.map { item in
            guard let view = known.removeValue(forKey: item.id), view.canShow(item) else {
                return item.picture == nil ? TextFrameView(item) : PictureView(item)
            }
            view.item = item
            return view
        }
        self.items = wanted.compactMap { $0 as? ItemView }
        guard subviews != wanted else { return }
        for view in subviews where !wanted.contains(view) { view.removeFromSuperview() }
        wanted.forEach(addSubview)
    }

    private func measure(_ texts: [NSAttributedString]) {
        guard !texts.elementsEqual(self.texts, by: ===) else { return }
        self.texts = texts
        reach = texts.map { text in
            let ink = text.reach(in: NSRange(location: 0, length: text.length))
            return max(ink.above, ink.below, ink.beside)
        }.max() ?? 0
    }

    subscript(id: PageItem.ID) -> ItemView? { items.first { $0.item.id == id } }
}

/// A shape that changes at once. A layer that isn't a view's own would otherwise fade and slide from one look to the next.
final class MarkLayer: CAShapeLayer {
    override func action(forKey event: String) -> (any CAAction)? { nil }
}
