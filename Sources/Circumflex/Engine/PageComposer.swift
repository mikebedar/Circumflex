import UIKit

/// Sets the text on a page.
///
/// Keep one for as long as you're showing a page, and give it the page again whenever something changes. It remembers how
/// the text was set, and only sets again what the change affects.
public final class PageComposer {
    private var composers: [PageStory.ID: StoryComposer] = [:]
    private var settings: [PageItem.ID: Setting] = [:]
    let contours = ContourCache()

    public init() {}

    public func compose(_ page: PageLayout) -> PageFlow {
        var page = WorkingPage(page, contours)
        var flows: [Int: StoryFlow] = [:], used: [PageStory.ID: StoryComposer] = [:], settings: [PageItem.ID: Setting] = [:]
        for chain in page.order {
            let (story, places) = page.chains[chain]
            let chained = places.map { place in
                let item = page.items[place], before = self.settings[item.id]
                let setting = Setting(item, nearby: page.inFront(of: place), contours, before: before)
                settings[item.id] = setting
                return setting
            }
            let composer = composers[story.id] ?? StoryComposer(), frames = chained.map(\.frame)
            used[story.id] = composer
            let flow = composer.compose(story, in: frames).slidAside(for: chained.map(\.passing), in: frames)
            flows[chain] = flow
            page.take(flow, of: chain)
        }
        (composers, self.settings) = (used, settings)
        contours.forgetUnused()
        return PageFlow(stories: page.chains.indices.compactMap { flows[$0] }, outlines: page.outlines)
    }

    /// A text frame and what's in front of it. When something is moved, most of the others stay as they are, so they're kept.
    private struct Setting {
        let frame: FlowFrame
        /// What its text isn't set around, because its lines only slide aside for it.
        let passing: [Obstacle]
        private let item: PageItem
        private let nearby: [PageItem]

        init(_ item: PageItem, nearby: [PageItem], _ contours: ContourCache, before: Setting?) {
            self.item = item
            self.nearby = nearby
            if let before, before.item == item, before.nearby == nearby {
                (frame, passing) = (before.frame, before.passing)
                return
            }
            let size = item.box.size
            let obstacles = (nearby + item.edge).compactMap { Obstacle($0, over: item, contours: contours, margin: size.width) }
            frame = FlowFrame(id: item.id, size: size, textFrame: item.textFrame ?? PageItem.TextFrame(),
                              obstacles: obstacles.filter { !$0.slidesLines })
            passing = obstacles.filter(\.slidesLines)
        }
    }

    /// Draws a page as it would be printed: every picture cut to its clipping path, and all the text that fits.
    ///
    /// Use it for a PDF, a printer or a thumbnail. In a PDF the text stays text, so it's sharp at any size and can be
    /// searched. Paper is white, so colors that aren't the same in light and dark are the ones for light. The context's origin
    /// has to be at the page's top left, with y running down, as it is in one that UIKit made:
    ///
    ///     let pdf = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: page.size)).pdfData {
    ///         $0.beginPage()
    ///         composer.draw(page, in: $0.cgContext)
    ///     }
    ///
    /// A document of several sheets is one page that's as tall as all of them together, because a story can't go on from one
    /// ``PageLayout`` to another. To print it, draw it once for every sheet, each time after moving the origin up by another
    /// sheet. Only what's on the sheet is drawn.
    public func draw(_ page: PageLayout, in context: CGContext) {
        let flow = compose(page)
        UIGraphicsPushContext(context)
        UITraitCollection.current.modifyingTraits { $0.userInterfaceStyle = .light }.performAsCurrent {
            for item in page.items {
                context.saveGState()
                context.concatenate(item.placement.toPage)
                // Letters can stick out of their frame, but never by as much as the size of it.
                let surroundings = item.box.insetBy(dx: -item.box.width, dy: -item.box.height)
                if context.boundingBoxOfClipPath.intersects(surroundings) {
                    if let picture = item.picture { draw(picture, in: item.box.size, context) }
                    flow[frame: item.id]?.draw(in: context)
                }
                context.restoreGState()
            }
        }
        UIGraphicsPopContext()
    }

    private func draw(_ picture: PageItem.Picture, in size: CGSize, _ context: CGContext) {
        let rect = picture.imageRect(in: size)
        context.clip(to: CGRect(origin: .zero, size: size))
        if let path = picture.clippingPath {
            var place = CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width, y: rect.height)
            // With nothing inside its outline, nothing of a picture shows. A context that's told to clip to nothing doesn't clip.
            guard let outline = contours.outline(path, of: picture.image).copy(using: &place), !outline.isEmpty else { return }
            context.addPath(outline)
            context.clip(using: .winding)
        }
        picture.image.draw(in: rect)
    }
}

private extension PageItem {
    /// What keeps a frame's text inside its shape: an item just as large, in front of it, that text only runs inside. There's
    /// none if the shape is the frame's box.
    var edge: [PageItem] {
        guard let textFrame, textFrame.shape != .rectangle else { return [] }
        return [.text(id: id, frame: frame, rotation: rotation, runaround: Runaround(
            .contour(.path(textFrame.shape)), outset: textFrame.insets, isInverted: true, ignoresHoles: false))]
    }
}
