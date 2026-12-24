import UIKit

/// The outlines of pictures, and the areas they close to text, kept so that they're only worked out again when something about
/// them changes. Moving a picture, or turning it, changes neither.
final class ContourCache {
    private var contours = RecentResults<Contour.Source, Contour>(limit: 100)
    private var areas = RecentResults<RunaroundArea.Source, RunaroundArea>(limit: 250)

    init() {}

    /// Call this whenever all of a page has been set. What has been asked for since the last time is kept, however much it is. Of
    /// the rest, only the latest is.
    func forgetUnused() {
        contours.forgetUnused()
        areas.forgetUnused()
    }

    /// An outline in the picture's unit square. Fill it, or clip to it, by the winding rule. It can be in several pieces, and
    /// it's empty if it's traced from a picture with nothing in it.
    func outline(_ path: ClippingPath, of image: UIImage) -> CGPath { contour(path, of: image).path }

    /// The edge of the area that text keeps out of because of an item, in the item's own coordinates, or of the area it keeps to
    /// if the runaround is inverted. `nil` if there isn't one.
    func runaroundPath(of item: PageItem) -> CGPath? { area(of: item)?.path }

    /// The area that an item closes to text, in the item's own coordinates. `nil` if it has no runaround. It's also `nil` if the
    /// item has no width or no height: then there's nothing inside it, and so nothing for an outset to be added to.
    ///
    /// An item doesn't know what lines are in it. A composer that does puts their outline in place of ``Runaround/Shape/lines``,
    /// and until then it's the box.
    func area(of item: PageItem) -> RunaroundArea? {
        let box = item.box
        guard let runaround = item.runaround, box.width > 0, box.height > 0 else { return nil }
        let isInverted = runaround.isInverted
        let outset = runaround.outset.map { max(-10_000, min(10_000, $0)) }
        let followed: ClippingPath? = switch runaround.shape {
        case .box, .lines: nil
        case .clippingPath: item.picture?.clippingPath
        case .contour(let path): item.picture == nil && path.isTraced ? nil : path
        }
        guard let followed else {
            // However much is added to a box, it stays a box, with square corners.
            let edge = Outline(box.inset(by: isInverted ? outset : outset.map { -$0 }))
            return RunaroundArea(shape: Outline(box), start: isInverted ? edge.inverted : edge)
        }
        let contour = contour(followed, of: item.picture?.image), place = item.picture?.imageRect(in: box.size) ?? box
        // An outline that was drawn for text to follow counts in full. Any other counts only where the picture shows.
        let isFree = if case .contour = runaround.shape { !followed.isTraced } else { false }
        let source = RunaroundArea.Source(contour: contour, place: place, limits: isFree ? nil : place.intersection(box),
                                          outset: outset, isInverted: isInverted, ignoresHoles: runaround.ignoresHoles)
        return areas.value(for: source) { RunaroundArea(source) }
    }

    private func contour(_ path: ClippingPath, of image: UIImage?) -> Contour {
        contours.value(for: Contour.Source(path, image)) { Contour(path.outline(of: image ?? UIImage())) }
    }
}

/// Where text can't go because of an item, in the item's own coordinates.
final class RunaroundArea {
    /// Everything it depends on.
    struct Source: Hashable {
        let contour: Contour
        /// Where the outline's unit square is.
        let place: CGRect
        let limits: CGRect?
        let outset: Edges
        let isInverted: Bool
        let ignoresHoles: Bool
    }

    /// The outline text runs around, or inside if it's inverted, before anything is added to it.
    let shape: Outline
    /// Everywhere that's closed to text.
    let closed: Outline
    /// The box that this can matter in, or `nil` if it never does. An inverted one closes everything around it, but only in the
    /// frames that it's over.
    let reach: CGRect?
    /// The edge of what's closed.
    private(set) lazy var path = start.grown(by: outset, simplified: true).path

    /// What grows by `outset` into what's closed.
    private let start: Outline
    private let outset: Edges

    init(shape: Outline, start: Outline, outset: Edges = .zero) {
        self.shape = shape
        self.start = start
        self.outset = outset
        closed = start.grown(by: outset)
        reach = closed.isInsideOut ? shape.bounds : closed.bounds
    }

    convenience init(_ source: Source) {
        let toPlace = CGAffineTransform(translationX: source.place.minX, y: source.place.minY)
            .scaledBy(x: source.place.width / Contour.side, y: source.place.height / Contour.side)
        var shape = (source.ignoresHoles ? source.contour.filled : source.contour.inside).applying(toPlace)
        if let limits = source.limits { shape = shape.clipped(to: limits) }
        // Text that's kept some way inside a shape is kept that far away from everything outside it.
        self.init(shape: shape, start: source.isInverted ? shape.inverted : shape,
                  outset: source.isInverted ? source.outset.mirrored : source.outset)
    }
}

/// An outline in the unit square, and what's inside it. It's equal only to itself, which makes it quick to look up things by.
final class Contour: Hashable {
    /// What it's made from: an outline that was drawn, or an image and how to trace it.
    struct Source: Hashable {
        private let path: ClippingPath
        /// Stands for the image, without keeping it.
        private let image: NSObject?

        init(_ path: ClippingPath, _ image: UIImage?) {
            self.path = path
            self.image = path.isTraced ? image?.mark : nil
        }
    }

    let path: CGPath
    /// What's inside it, when the unit square is `side` points wide and high. Working that out takes longer than scaling it to
    /// the size of a picture does, so it's done once, about as large as most pictures are on a page.
    private(set) lazy var inside: Outline = {
        var scale = CGAffineTransform(scaleX: Self.side, y: Self.side)
        return Outline(path.copy(using: &scale) ?? path)
    }()
    /// The same with its holes filled in.
    private(set) lazy var filled = inside.filled

    static let side: CGFloat = 500

    init(_ outline: UnitPath) { path = outline.cgPath(in: CGRect(x: 0, y: 0, width: 1, height: 1)) }

    static func == (first: Contour, second: Contour) -> Bool { first === second }

    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

nonisolated(unsafe) private var markKey: UInt8 = 0

private extension UIImage {
    /// An object that belongs to this image and no other. The image's address wouldn't tell it from others, because once it has
    /// gone, another can have that. Whoever keeps this object can be sure that nothing else is ever taken for it.
    var mark: NSObject {
        if let mark = objc_getAssociatedObject(self, &markKey) as? NSObject { return mark }
        let mark = NSObject()
        objc_setAssociatedObject(self, &markKey, mark, .OBJC_ASSOCIATION_RETAIN)
        return mark
    }
}

private extension ClippingPath {
    var isTraced: Bool { if case .path = self { false } else { true } }
}
