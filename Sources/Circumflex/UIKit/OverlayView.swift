import UIKit

/// What's drawn over the page: guides, and marks that show what's selected and what a finger is doing to it.
///
/// None of it is part of the page. It's in the page's coordinates, so that it stays with the page at any scale, but how
/// thick its lines are and how large its handles are depends only on the screen.
final class OverlayView: UIView {
    /// Everything there is to draw besides the guides.
    struct Marks {
        /// The selected item, and where its handles are.
        var selection: (item: PageItem, handles: HandleLayout)?
        var settled: [SettledLine] = []
        /// The text frame a link will start from, and those it could go to.
        var source: PageItem?
        var targets: [PageItem] = []
    }

    private let frames = MarkLayer(), runarounds = MarkLayer(), clippingPaths = MarkLayer()
    private let targets = MarkLayer(), source = MarkLayer(), refused = MarkLayer()
    private let linkEdges = MarkLayer(), links = MarkLayer(), overset = MarkLayer()
    private let settled = MarkLayer(), outline = MarkLayer(), handles = MarkLayer(), turnHandle = MarkLayer()

    private static let blue = UIColor(red: 0, green: 0.4, blue: 1, alpha: 1)
    private static let red = UIColor(red: 0.9, green: 0, blue: 0, alpha: 1)
    private static let green = UIColor(red: 0, green: 0.65, blue: 0.15, alpha: 1)
    private static let magenta = UIColor(red: 1, green: 0, blue: 0.9, alpha: 1)

    override init(frame: CGRect) {
        super.init(frame: frame)
        func add(_ mark: MarkLayer, stroke: UIColor?, fill: UIColor? = nil) {
            mark.strokeColor = stroke?.cgColor
            mark.fillColor = fill?.cgColor
            layer.addSublayer(mark)
        }
        add(frames, stroke: Self.blue)
        add(runarounds, stroke: Self.magenta)
        add(clippingPaths, stroke: Self.green)
        add(targets, stroke: Self.blue, fill: Self.blue.withAlphaComponent(0.08))
        add(source, stroke: Self.blue, fill: Self.blue.withAlphaComponent(0.25))
        add(refused, stroke: Self.red, fill: Self.red.withAlphaComponent(0.15))
        add(linkEdges, stroke: .white, fill: .white)
        add(links, stroke: nil, fill: Self.blue)
        add(overset, stroke: Self.red, fill: .white)
        add(settled, stroke: .orange)
        add(outline, stroke: Self.blue)
        add(handles, stroke: Self.blue, fill: .white)
        add(turnHandle, stroke: .white, fill: Self.blue)
        refused.opacity = 0
        for mark in [handles, turnHandle] {
            mark.shadowOpacity = 0.3
            mark.shadowOffset = .zero
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(_ guides: LayoutCanvasView.Guides, _ marks: Marks, page: PageLayout, _ flow: PageFlow,
              contours: ContourCache, fit: PageFit) {
        let point = fit.point
        for case let mark as MarkLayer in layer.sublayers ?? [] {
            mark.contentsScale = fit.density
            mark.lineWidth = 1.5 * point
        }
        for mark in [frames, runarounds, clippingPaths, settled] { mark.lineWidth = fit.hairline }
        overset.lineWidth = point
        linkEdges.lineWidth = 3 * point
        targets.lineDashPattern = [5 * point, 3 * point].map { $0 as NSNumber }

        // An outline takes a while to find, so nobody should have to wait for one that's far away.
        lazy var near = page.items.filter { fit.shows($0.extent) }
        frames.path = guides.contains(.frames) ? path(of: near) { item, path in
            path.addRect(item.box)
            guard let textFrame = item.textFrame else { return }
            textFrame.columnRects(in: item.box.size).forEach { path.addRect($0) }
            if textFrame.shape != .rectangle { path.addPath(textFrame.shape.cgPath(in: item.box)) }
        } : nil
        let inTheWay = guides.contains(.runarounds) ? page.items.map(flow.followed).filter { item in
            Obstacle.reach(of: item, contours: contours).map(fit.shows) == true
        } : []
        runarounds.path = path(of: inTheWay) { item, path in
            if let runaround = contours.runaroundPath(of: item) { path.addPath(runaround) }
        }
        clippingPaths.path = guides.contains(.clippingPaths) ? path(of: near) { item, path in
            guard let picture = item.picture, let clippingPath = picture.clippingPath else { return }
            let rect = picture.imageRect(in: item.box.size)
            path.addPath(contours.outline(clippingPath, of: picture.image),
                         transform: CGAffineTransform(a: rect.width, b: 0, c: 0, d: rect.height, tx: rect.minX, ty: rect.minY))
        } : nil
        links.path = guides.contains(.links) ? arrows(flow, on: page, fit: fit) : nil
        linkEdges.path = links.path
        let overfull = flow.stories.filter(\.isOverset).compactMap { story in story.frames.last.flatMap { page[$0.id] } }
        overset.path = guides.contains(.overset) ? path(of: overfull) { item, path in
            let box = CGRect(x: item.box.maxX - 13 * point, y: item.box.maxY - 13 * point, width: 10 * point, height: 10 * point)
            path.addRect(box)
            path.addLines(between: [CGPoint(x: box.minX, y: box.minY), CGPoint(x: box.maxX, y: box.maxY)])
            path.addLines(between: [CGPoint(x: box.maxX, y: box.minY), CGPoint(x: box.minX, y: box.maxY)])
        } : nil

        targets.path = path(of: marks.targets) { $1.addRect($0.box) }
        source.path = path(of: marks.source.map { [$0] } ?? []) { $1.addRect($0.box) }
        settled.path = lines(marks.settled, across: page.size)
        show(marks.selection, point: point)
    }

    private func show(_ selection: (item: PageItem, handles: HandleLayout)?, point: CGFloat) {
        guard let (item, layout) = selection else {
            for mark in [outline, handles, turnHandle] { (mark.path, mark.shadowPath) = (nil, nil) }
            return
        }
        outline.path = path(of: [item]) { item, path in
            path.addRect(item.box)
            path.addLines(between: [layout.position(of: layout.turnPlace == .below ? .bottom : .top), layout.position(of: .turn)])
        }
        func dots(_ wanted: [Handle], radius: CGFloat) -> CGPath {
            path(of: [item]) { _, path in
                for position in wanted.map(layout.position(of:)) {
                    path.addEllipse(in: CGRect(origin: position, size: .zero).insetBy(dx: -radius, dy: -radius))
                }
            }
        }
        handles.path = dots(Handle.allCases.filter { $0 != .turn }, radius: 5 * point)
        turnHandle.path = dots([.turn], radius: 6 * point)
        for mark in [handles, turnHandle] {
            mark.shadowPath = mark.path
            mark.shadowRadius = 1.5 * point
        }
    }

    /// Colors an item red for a moment.
    func refuse(_ item: PageItem) {
        refused.path = path(of: [item]) { $1.addRect($0.box) }
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [1, 1, 0]
        fade.duration = 0.6
        refused.add(fade, forKey: "refusal")
    }

    /// One path for several items, each drawing its part in its own coordinates.
    private func path(of items: [PageItem], _ draw: (PageItem, CGMutablePath) -> Void) -> CGPath {
        let whole = CGMutablePath()
        for item in items where item.canBeShown {
            let own = CGMutablePath()
            draw(item, own)
            whole.addPath(own, transform: item.placement.toPage)
        }
        return whole
    }

    private func lines(_ lines: [SettledLine], across page: CGSize) -> CGPath {
        let path = CGMutablePath()
        for line in lines {
            path.addLines(between: line.isVertical
                ? [CGPoint(x: line.position, y: 0), CGPoint(x: line.position, y: page.height)]
                : [CGPoint(x: 0, y: line.position), CGPoint(x: page.width, y: line.position)])
        }
        return path
    }

    /// An arrow for every link, from the foot of a frame to the head of the next.
    ///
    /// It leaves the foot downwards and comes into the head from above, as the text does. That gives it a bend, which keeps it
    /// in sight when the frames touch or overlap and a straight one would be too short to see. The further back it has to go,
    /// the wider it turns.
    private func arrows(_ flow: PageFlow, on page: PageLayout, fit: PageFit) -> CGPath {
        let whole = CGMutablePath(), point = fit.point
        let items = Dictionary(page.items.map { ($0.id, $0) }) { first, _ in first }
        for story in flow.stories {
            let chain = story.frames.compactMap { items[$0.id] }.filter(\.canBeShown)
            for (from, to) in zip(chain, chain.dropFirst()) {
                let out = from.placement.toPage.translatedBy(x: from.box.maxX - min(10 * point, from.box.midX), y: from.box.maxY)
                let into = to.placement.toPage.translatedBy(x: min(10 * point, to.box.midX), y: 0)
                let foot = CGPoint.zero.applying(out), head = CGPoint.zero.applying(into)
                let back = max(0, -head.applying(out.inverted()).y)
                let bend = min(max(hypot(head.x - foot.x, head.y - foot.y) * 0.35, 28 * point), 60 * point) + back * 0.3
                let line = CGMutablePath()
                line.move(to: foot)
                line.addCurve(to: CGPoint(x: 0, y: -7 * point).applying(into), control1: CGPoint(x: 0, y: bend).applying(out),
                              control2: CGPoint(x: 0, y: -7 * point - bend).applying(into))
                guard fit.shows(line.boundingBox.insetBy(dx: -10 * point, dy: -10 * point)) else { continue }
                let tip = [CGPoint.zero, CGPoint(x: -4.5 * point, y: -10 * point), CGPoint(x: 4.5 * point, y: -10 * point)]
                let ends = CGMutablePath()
                ends.addEllipse(in: CGRect(origin: foot, size: .zero).insetBy(dx: -3 * point, dy: -3 * point))
                ends.addLines(between: tip.map { $0.applying(into) })
                ends.closeSubpath()
                // Joined properly, because pieces that run opposite ways would make holes where they overlap.
                let shaft = line.copy(strokingWithWidth: 1.75 * point, lineCap: .round, lineJoin: .round, miterLimit: 1)
                whole.addPath(shaft.union(ends))
            }
        }
        return whole
    }
}
