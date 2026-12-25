import UIKit
@testable import Circumflex

/// A document of many sheets in a scroll view that zooms, in a window of 300 by 400 with two pixels to a point.
@MainActor
final class ScrollSample: NSObject, UIScrollViewDelegate {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 300, height: 400))
    /// What the scroll view is in, as it's always in something in an app.
    let container = UIView(frame: CGRect(x: 0, y: 0, width: 300, height: 400))
    let scroll: UIScrollView, canvas: LayoutCanvasView
    /// A layer that isn't any view's, so UIKit doesn't tell the canvas what happens to it. Once it's asked for, it has everything
    /// in it.
    private(set) lazy var aside = {
        let layer = CALayer()
        layer.actions = ["position": NSNull()]
        window.layer.addSublayer(layer)
        layer.addSublayer(container.layer)
        return layer
    }()
    private let composer = PageComposer()

    init(_ page: PageLayout = .document(sheets: 6), in scroll: UIScrollView = UIScrollView()) {
        canvas = LayoutCanvasView(page: page)
        self.scroll = scroll
        super.init()
        canvas.traitOverrides.displayScale = 2
        canvas.frame.size = page.size
        scroll.frame = container.bounds
        scroll.contentSize = page.size
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.showsVerticalScrollIndicator = false
        scroll.showsHorizontalScrollIndicator = false
        scroll.delegate = self
        (scroll.minimumZoomScale, scroll.maximumZoomScale) = (0.1, 10)
        scroll.addSubview(canvas)
        container.addSubview(scroll)
        window.addSubview(container)
        window.isHidden = false
        show()
    }

    deinit {
        MainActor.assumeIsolated {
            // UIKit has to find the layers of its views where it left them.
            window.layer.addSublayer(container.layer)
            window.isHidden = true
        }
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { canvas }

    /// Brings everything up to date and draws what has to be drawn, as happens each time the screen changes.
    func show() {
        window.layoutIfNeeded()
        CATransaction.flush()
    }

    /// Lets the app go on to the next event, over and over, until something is so.
    ///
    /// After ten seconds it gives up. But other tests can take longer than that to let it have its next turn, so not before it
    /// has had a hundred.
    func wait(until isSo: () -> Bool) async {
        let end = ContinuousClock.now + .seconds(10)
        var turns = 0
        while !isSo(), turns < 100 || ContinuousClock.now < end {
            await withCheckedContinuation { next in DispatchQueue.main.async { next.resume() } }
            show()
            turns += 1
        }
    }

    /// Where on the screen a place on the page is.
    func onScreen(_ place: CGPoint) -> CGPoint {
        CGPoint(x: place.x * scroll.zoomScale - scroll.contentOffset.x, y: place.y * scroll.zoomScale - scroll.contentOffset.y)
    }

    /// What's on the screen, over white.
    func screen() -> CGImage { image { window.layer.render(in: $0) } }

    /// The part of the page that belongs there, as it would be printed.
    func printed() -> CGImage { image { composer.draw(canvas.page, in: onPage($0)) } }

    /// The same part of a canvas that has all of its page drawn.
    func whole(_ canvas: LayoutCanvasView) -> CGImage {
        canvas.layoutIfNeeded()
        return image { canvas.layer.render(in: onPage($0)) }
    }

    private func onPage(_ context: CGContext) -> CGContext {
        context.translateBy(x: -scroll.contentOffset.x, y: -scroll.contentOffset.y)
        context.scaleBy(x: scroll.zoomScale, y: scroll.zoomScale)
        return context
    }

    private func image(_ draw: (CGContext) -> Void) -> CGImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { context in
            UIColor.white.setFill()
            context.fill(window.bounds)
            draw(context.cgContext)
        }.cgImage!
    }
}

/// A scroll view that says it's being zoomed when a test wants it to.
final class Pinched: UIScrollView {
    var isPinched = false
    override var isZooming: Bool { isPinched }
}

extension PageLayout {
    /// Sheets of 300 by 400, one below another. Each has two columns of text around a black disc, and on every third they're
    /// turned a little. One story goes through all of them.
    static func document(sheets: Int) -> PageLayout {
        let disc = PageItem.Picture(.black(CGSize(width: 90, height: 90)), clippingPath: .ellipse)
        var page = PageLayout(size: CGSize(width: 300, height: 400 * CGFloat(sheets)))
        for sheet in 0..<sheets {
            let top = 400 * CGFloat(sheet)
            page.items.append(.text(id: "text \(sheet)", frame: CGRect(x: 20, y: top + 20, width: 260, height: 360),
                                    rotation: .radians(sheet % 3 == 2 ? 0.1 : 0), columns: 2, gutter: 12))
            page.items.append(PageItem(id: "disc \(sheet)", frame: CGRect(x: 105, y: top + 150, width: 90, height: 90),
                                       runaround: Runaround(.clippingPath, outset: 6), content: .picture(disc)))
        }
        page.stories = [PageStory(id: "story", text: Sample.text(Sample.paragraphs(sheets * 9),
                                                                 font: UIFont(name: "Georgia", size: 8)!),
                                  frames: (0..<sheets).map { "text \($0)" })]
        return page
    }
}
