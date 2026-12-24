import UIKit

/// What the screen shows of a view.
struct Sight: Equatable {
    /// The parts of the view that are on the screen or near it, in the view's own coordinates.
    ///
    /// The first is where it's going to stay. There's another while it's still on its way there from somewhere else.
    private(set) var near: [CGRect]
    /// How much larger the view is on the screen than it is by itself. While it shrinks, that's how large it still is.
    private(set) var zoom: CGFloat
    /// The same, but leaving out what only makes it smaller for a while, as UIKit does with everything that's behind a sheet.
    let lastingZoom: CGFloat
    /// Whether it's being zoomed or is on its way somewhere, so that all of this is about to be different.
    private(set) var isChanging: Bool

    /// How far from what can be seen things are made ready, in points of the screen once nothing makes the view smaller any more.
    private static let ahead: CGFloat = 150

    @MainActor init(of layer: CALayer) {
        let layers = Array(layer.andAbove), zoom = layer.zoom
        (self.zoom, lastingZoom) = (zoom.now, max(zoom.now, zoom.inScrollView))
        let ahead = Self.ahead / lastingZoom
        near = [layer.part(within: ahead)]
        isChanging = layers.lazy.compactMap { $0.delegate as? UIScrollView }.contains { $0.isZooming || $0.isZoomBouncing }
        guard layers.contains(where: { $0.animationKeys() != nil }), let shown = layer.presentation() else { return }
        // Layers are where they'll be when an animation is over. What's presented is where they are until then.
        if !near[0].contains(shown.part(within: 0)) { near.append(shown.part(within: ahead)) }
        self.zoom = max(zoom.now, shown.zoom.now)
        isChanging = isChanging || near.count > 1 || abs(shown.zoom.now / zoom.now - 1) > 0.01
    }
}

/// Watches what's around a view for anything that makes a difference to what there is to see of it.
///
/// Nobody tells a view when a scroll view that it's in is scrolled or zoomed, or when everything it's in slides on to the screen.
/// But each of those changes the view's own layer or one above it, so those are what's watched.
@MainActor final class Surroundings {
    /// Called when there's something else to see of the view than there was when it last looked.
    var onChange: (() -> Void)?
    /// Whether something that's near isn't ready yet, so that every step it gets closer counts.
    var isWaiting = false

    private struct Watched { weak var layer: CALayer? }
    private var watched: [Watched] = []
    private var changes: [NSKeyValueObservation] = []
    private var last: Sight?
    private var willLookAgain = false

    /// Finds out what there is to see of a view now, and watches for changes from then on.
    func look(from layer: CALayer) -> Sight {
        let sight = see(layer)
        last = sight
        if !isWatchingAll(above: layer) {
            let layers = Array(layer.andAbove)
            watched = layers.map(Watched.init)
            changes = layers.flatMap(watch)
        }
        return sight
    }

    /// Lets go of every layer it has been watching.
    func stop() { (watched, changes, last) = ([], [], nil) }

    private func watch(_ layer: CALayer) -> [NSKeyValueObservation] {
        // SwiftUI doesn't change all of its layers on the main thread.
        let tell: @Sendable () -> Void = { [weak self] in
            guard Thread.isMainThread else { return DispatchQueue.main.async { [weak self] in self?.check() } }
            MainActor.assumeIsolated { self?.check() }
        }
        return [layer.observe(\.bounds) { _, _ in tell() }, layer.observe(\.position) { _, _ in tell() },
                layer.observe(\.transform) { _, _ in tell() }, layer.observe(\.sublayers) { _, _ in tell() },
                layer.observe(\.masksToBounds) { _, _ in tell() }]
    }

    private func isWatchingAll(above layer: CALayer) -> Bool {
        layer.andAbove.elementsEqual(watched) { $0 === $1.layer }
    }

    private func check() {
        guard let last, let layer = watched.first?.layer else { return }
        if isWaiting || see(layer) != last || !isWatchingAll(above: layer) { onChange?() }
    }

    /// Looks now, and once more in a moment if things are about to be different. Nothing says when an animation has got
    /// somewhere, or when a scroll view isn't zooming any more.
    private func see(_ layer: CALayer) -> Sight {
        let sight = Sight(of: layer)
        guard sight.isChanging, !willLookAgain else { return sight }
        willLookAgain = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1 / 60) { [weak self] in
            self?.willLookAgain = false
            self?.check()
        }
        return sight
    }
}

extension CALayer {
    /// The layer and those it's in, up to the window.
    ///
    /// There are more around the window, but they're UIKit's own. While anyone watches those, VoiceOver finds nothing in the app.
    fileprivate var andAbove: some Sequence<CALayer> {
        sequence(first: self) { $0.isWindow ? nil : $0.superlayer }
    }

    private var isWindow: Bool { model().delegate is UIWindow }

    /// How much larger the layer is on the screen than it is by itself, and how much of that is inside a scroll view.
    var zoom: (now: CGFloat, inScrollView: CGFloat) {
        var zoom: CGFloat = 1, inside: CGFloat = 1
        for layer in andAbove {
            if layer.delegate is UIScrollView { inside = zoom }
            let transform = layer.affineTransform()
            zoom *= hypot(transform.a, transform.b)
        }
        return (zoom, inside)
    }

    /// The part of the layer that's on the screen, or no further from that than a distance.
    ///
    /// Everything that clips cuts something off, and so does the window. If there's neither, it's what the layer above has room
    /// for.
    func part(within distance: CGFloat) -> CGRect {
        let edges = andAbove.filter { $0.masksToBounds || $0.isWindow }
        let part = (edges.isEmpty ? [superlayer ?? self] : edges).reduce(CGRect.infinite) {
            $0.intersection(convert($1.bounds, from: $1).insetBy(dx: -distance, dy: -distance))
        }
        // Squashed flat, there's nothing of the layer to see.
        guard part.canBeShown else { return .null }
        guard distance > 0 else { return part }
        // In steps, so that scrolling nearly always leaves it as it is.
        return part.applying(CGAffineTransform(scaleX: 1 / distance, y: 1 / distance)).integral
            .applying(CGAffineTransform(scaleX: distance, y: distance))
    }
}
