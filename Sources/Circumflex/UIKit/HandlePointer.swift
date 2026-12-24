import UIKit

/// Shows which way a handle goes when a pointer is over it.
final class HandlePointer: NSObject, UIPointerInteractionDelegate {
    private weak var canvas: LayoutCanvasView?

    init(_ canvas: LayoutCanvasView) {
        super.init()
        self.canvas = canvas
        canvas.addInteraction(UIPointerInteraction(delegate: self))
    }

    func pointerInteraction(_ interaction: UIPointerInteraction, regionFor request: UIPointerRegionRequest,
                            defaultRegion: UIPointerRegion) -> UIPointerRegion? {
        guard let canvas, let handle = canvas.handle(at: request.location), let place = canvas.position(of: handle) else {
            return nil
        }
        let reach = 22 / canvas.zoom
        return UIPointerRegion(rect: CGRect(origin: place, size: .zero).insetBy(dx: -reach, dy: -reach), identifier: handle)
    }

    func pointerInteraction(_ interaction: UIPointerInteraction, styleFor region: UIPointerRegion) -> UIPointerStyle? {
        guard let handle = region.identifier?.base as? Handle, let angle = canvas?.direction(of: handle) else { return nil }
        let style = UIPointerStyle.system()
        style.accessories = [angle, angle + .pi].map { .arrow(.init(offset: 6, angle: $0)) }
        return style
    }
}
