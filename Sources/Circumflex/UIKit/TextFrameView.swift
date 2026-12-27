import UIKit

/// A text frame on screen.
///
/// Each line has a layer of its own. When a picture is dragged through a story, most of the lines below it only move, and
/// moving a layer costs next to nothing. Only lines that read differently, or are set to a different width, are drawn again.
/// Lines that are far from the screen have no layer at all.
final class TextFrameView: ItemView {
    private let text = UIView()
    private var lines: [ShownLine] = []
    /// The words that are on their way somewhere, if the canvas animates changes.
    private var moving: MovingText?

    override init(_ item: PageItem) {
        super.init(item)
        addSubview(text)
        registerForTraitChanges(UITraitCollection.systemTraitsAffectingColorAppearance) { (view: Self, _) in view.redraw() }
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()
        redraw()
    }

    /// Draws every line again, because its colors may look different now.
    private func redraw() {
        for line in lines { line.draw(with: traitCollection) }
        moving?.draw(with: traitCollection)
    }

    override func show(_ flow: PageFlow, reach: CGFloat, contours: ContourCache, fit: PageFit) {
        // A baseline can be a little way outside its line, so this is more than it could ever be.
        let margin = -2 * reach, isNear = fit.shows(extent.insetBy(dx: margin, dy: margin))
        let near = isNear ? fit.near.map { $0.applying(item.placement.fromPage) } : []
        let columns = isNear ? flow[frame: item.id]?.columns ?? [] : [], old = lines
        let new = still(columns, of: flow, isNear: isNear).filter { line in
            let ink = line.rect.insetBy(dx: margin, dy: margin)
            return line.canBeShown && near.contains { $0.intersects(ink) }
        }
        guard !new.isEmpty || !old.isEmpty || moving != nil else { return }

        // Lines are drawn in whole pixels, so the corner they're measured from has to be at a whole pixel of the screen too.
        // Otherwise every letter would be smeared over its neighbors.
        let pixels = fit.density / fit.transform.a
        let toPixels = item.placement.toPage.concatenating(fit.transform)
            .concatenating(CGAffineTransform(scaleX: pixels, y: pixels))
        text.frame.origin = CGPoint(x: toPixels.tx.rounded(), y: toPixels.ty.rounded()).applying(toPixels.inverted())

        // Lines that only moved still have the fragments they had. A paragraph that was set again has new ones, but most of its
        // lines usually come out just as they were.
        var byFragment = Dictionary(old.map { ($0.line.map { ObjectIdentifier($0.fragment) }, $0) }) { first, _ in first }
        var known = new.map { byFragment.removeValue(forKey: ObjectIdentifier($0.fragment)) }
        var byStart = Dictionary(byFragment.values.map { ($0.line?.range.location, $0) }) { first, _ in first }
        for (index, line) in new.enumerated() where known[index] == nil {
            known[index] = byStart.removeValue(forKey: line.range.location)
        }
        lines = zip(new, known).map { line, known in
            let shown = known ?? ShownLine()
            shown.show(line, near: near, fit: fit, traits: traitCollection, in: text.layer)
            return shown
        }
        let kept = Set(lines.map(ObjectIdentifier.init))
        for line in old where !kept.contains(ObjectIdentifier(line)) { line.remove() }
        moving?.show(near: near, fit: fit, traits: traitCollection, in: text.layer, isWaiting: canvas?.textTime != nil)
    }

    /// The lines that are shown as they are. That's all of them, unless changes are animated.
    private func still(_ columns: [ColumnFlow], of flow: PageFlow, isNear: Bool) -> [LineFlow] {
        guard let canvas,
              let style = WordMotion.Style(canvas.animatesChanges, onlyFades: UIAccessibility.isReduceMotionEnabled) else {
            forgetChanges()
            return columns.flatMap(\.lines)
        }
        let moving = moving ?? MovingText()
        self.moving = moving
        moving.onEnd = { [weak canvas] in canvas?.setNeedsLayout() }
        guard isNear else {
            moving.forget()
            return []
        }
        let text = flow.stories.first { $0.frames.contains { $0.id == item.id } }?.text ?? NSAttributedString()
        return moving.follow(columns.map(\.lines), of: text, at: canvas.textTime ?? CACurrentMediaTime(), style)
    }

    /// Has the text that's shown next be there at once.
    func forgetChanges() {
        moving?.forget()
        moving = nil
    }

    override var accessibilityLabel: String? {
        get {
            let text = canvas?.flow[frame: item.id]?.spokenText ?? ""
            return text.isEmpty ? String(localized: "Empty text frame") : text
        }
        set {}
    }

    override var accessibilityValue: String? {
        get {
            let isOverset = canvas?.flow.stories.contains { $0.isOverset && $0.frames.last?.id == item.id } ?? false
            return isOverset ? String(localized: "Some of the text doesn't fit") : nil
        }
        set {}
    }
}
