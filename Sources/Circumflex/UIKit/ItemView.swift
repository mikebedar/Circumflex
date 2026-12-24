import UIKit

/// An item on screen. Its bounds are the item's box, and it's placed and turned as the item is.
class ItemView: UIView {
    var item: PageItem { didSet { if item != oldValue { place() } } }
    /// All of the page that what's in it can take up.
    private(set) var extent = CGRect.null

    init(_ item: PageItem) {
        self.item = item
        super.init(frame: .zero)
        isAccessibilityElement = true
        accessibilityIdentifier = item.id
        place()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Whether this is the right kind of view for an item. One that turns from text into a picture needs another.
    final func canShow(_ item: PageItem) -> Bool { (item.picture == nil) == (self.item.picture == nil) }

    /// Draws what there is of the item, if that's near the screen. If it isn't, there's nothing in the view.
    ///
    /// - Parameter reach: How far from its baseline there can be ink.
    func show(_ flow: PageFlow, reach: CGFloat, contours: ContourCache, fit: PageFit) {}

    private func place() {
        isHidden = !item.canBeShown
        extent = isHidden ? .null : item.extent
        guard !isHidden else { return }
        bounds.size = item.box.size
        center = CGPoint(x: item.frame.midX, y: item.frame.midY)
        transform = item.rotation == 0 ? .identity : CGAffineTransform(rotationAngle: item.rotation)
    }

    /// Shakes the item from side to side, as if to say no.
    final func shake(by distance: CGFloat) {
        let shake = CAKeyframeAnimation(keyPath: "position.x")
        shake.values = [0, -distance, distance, -distance * 0.6, distance * 0.6, 0]
        shake.duration = 0.4
        shake.isAdditive = true
        layer.add(shake, forKey: "shake")
    }

    // MARK: Accessibility

    final var canvas: LayoutCanvasView? { superview?.superview as? LayoutCanvasView }

    override var accessibilityTraits: UIAccessibilityTraits {
        get {
            let kind: UIAccessibilityTraits = item.picture == nil ? .staticText : .image
            return canvas?.isChosen(item.id) == true ? [kind, .selected] : kind
        }
        set {}
    }

    /// Whether a tap does anything to it. Voice Control and Switch Control pass over an item otherwise.
    override var accessibilityRespondsToUserInteraction: Bool {
        get { canvas?.isEditable == true }
        set {}
    }

    override var accessibilityCustomActions: [UIAccessibilityCustomAction]? {
        get {
            guard let canvas, canvas.isEditable else { return nil }
            func action(_ name: String,
                        _ change: @escaping (LayoutCanvasView, PageItem.ID) -> Void) -> UIAccessibilityCustomAction {
                UIAccessibilityCustomAction(name: name) { [weak canvas, id = item.id] _ in
                    guard let canvas else { return false }
                    change(canvas, id)
                    return true
                }
            }
            return [
                action(String(localized: "Move left")) { $0.move($1, by: CGVector(dx: -10, dy: 0)) },
                action(String(localized: "Move right")) { $0.move($1, by: CGVector(dx: 10, dy: 0)) },
                action(String(localized: "Move up")) { $0.move($1, by: CGVector(dx: 0, dy: -10)) },
                action(String(localized: "Move down")) { $0.move($1, by: CGVector(dx: 0, dy: 10)) },
                action(String(localized: "Make wider")) { $0.resize($1, by: CGVector(dx: 10, dy: 0)) },
                action(String(localized: "Make narrower")) { $0.resize($1, by: CGVector(dx: -10, dy: 0)) },
                action(String(localized: "Make taller")) { $0.resize($1, by: CGVector(dx: 0, dy: 10)) },
                action(String(localized: "Make shorter")) { $0.resize($1, by: CGVector(dx: 0, dy: -10)) },
                action(String(localized: "Bring to front")) { canvas, id in canvas.change { $0.bringToFront(id) } },
                action(String(localized: "Send to back")) { canvas, id in canvas.change { $0.sendToBack(id) } },
            ]
        }
        set {}
    }

    override func accessibilityActivate() -> Bool {
        guard let canvas, canvas.isEditable else { return false }
        canvas.choose(item.id)
        return true
    }
}

extension PageItem {
    /// Whether the item is somewhere it can be shown. UIKit stops an app that puts a view at a place that isn't a number.
    var canBeShown: Bool { frame.canBeShown && abs(rotation) < 1e9 }

    /// All of the page that the item can take up. Its image can be larger than its box, and its columns can be outside it.
    var extent: CGRect {
        let image = picture.map { [$0.imageRect(in: box.size)] } ?? [], columns = textFrame?.columnRects(in: box.size) ?? []
        return (image + columns).filter(\.canBeShown).reduce(box) { $0.union($1) }.applying(placement.toPage)
    }
}

extension CGRect {
    /// Whether it's somewhere that can be shown, which it isn't if it's endless or isn't made of numbers.
    var canBeShown: Bool { [origin.x, origin.y, size.width, size.height].allSatisfy { abs($0) < 1e9 } }
}
